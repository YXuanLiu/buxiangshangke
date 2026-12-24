package edu.fjut.schedule.buxiangshangke

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.graphics.ColorUtils
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit

class CourseLiveCardReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            CourseLiveCardManager.ACTION_TICK,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> {
                CourseLiveCardManager.refreshAndScheduleNext(context.applicationContext)
            }
        }
    }
}

/**
 * Android 原生低功耗动态锁屏课程卡片管理器
 * - 与桌面小组件、Flutter 课表共用同一份有效课表（flutter.fjut_effective_courses_v1）
 * - 纯原生执行，绝不拉起 Flutter 引擎、绝不每秒轮询、绝不申请悬浮窗或假前台服务
 * - 使用 NotificationCompat.DecoratedCustomViewStyle 最大化兼容各品牌 ROM 与 Android 7~15
 */
object CourseLiveCardManager {
    const val CHANNEL_ID = "fjut_live_course_card_v1"
    const val NOTIFICATION_ID = 7701
    const val ACTION_TICK = "edu.fjut.schedule.buxiangshangke.ACTION_LIVE_CARD_TICK"
    private const val PREFS_NAME = "bxsk_live_card_native"

    private val DEFAULT_STARTS = mapOf(
        1 to "08:20", 2 to "09:15", 3 to "10:15", 4 to "11:05",
        5 to "14:00", 6 to "14:55", 7 to "15:55", 8 to "16:50",
        9 to "18:30", 10 to "19:25", 11 to "20:20"
    )
    private val DEFAULT_ENDS = mapOf(
        1 to "09:05", 2 to "10:00", 3 to "11:00", 4 to "11:50",
        5 to "14:45", 6 to "15:40", 7 to "16:40", 8 to "17:35",
        9 to "19:15", 10 to "20:10", 11 to "21:05"
    )

    private data class NativeCourse(
        val name: String,
        val room: String,
        val campus: String,
        val startPeriod: Int,
        val endPeriod: Int,
        val startStr: String,
        val endStr: String,
        val startMin: Int,
        val endMin: Int
    )

    private data class CardConfig(
        val enabled: Boolean,
        val seedColor: Int,
        val isDarkPref: Boolean,
        val themeMode: String,
        val leadMinutes: Int,
        val showNextCourse: Boolean,
        val showProgress: Boolean,
        val showDayEnd: Boolean,
        val privacyMode: Boolean
    )

    fun saveConfigAndRefresh(
        context: Context,
        enabled: Boolean,
        seedColor: Int,
        themeMode: String,
        isDark: Boolean,
        leadMinutes: Int,
        showNextCourse: Boolean,
        showProgress: Boolean,
        showDayEnd: Boolean,
        privacyMode: Boolean
    ) {
        val sp = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        sp.edit()
            .putBoolean("enabled", enabled)
            .putInt("seedColor", seedColor)
            .putString("themeMode", themeMode)
            .putBoolean("isDark", isDark)
            .putInt("leadMinutes", leadMinutes.coerceIn(5, 60))
            .putBoolean("showNextCourse", showNextCourse)
            .putBoolean("showProgress", showProgress)
            .putBoolean("showDayEnd", showDayEnd)
            .putBoolean("privacyMode", privacyMode)
            .apply()

        if (!enabled) {
            cancelNotificationAndAlarm(context)
        } else {
            refreshAndScheduleNext(context)
        }
    }

    private fun loadConfig(context: Context): CardConfig {
        val sp = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        // 如果 native prefs 未写入过，兼容从 FlutterSharedPreferences 恢复主题色
        var enabled = sp.getBoolean("enabled", false)
        var seed = sp.getInt("seedColor", 0xFF0D9488.toInt())
        val themeMode = sp.getString("themeMode", "system") ?: "system"
        val isDarkPref = sp.getBoolean("isDark", false)
        val leadMinutes = sp.getInt("leadMinutes", 15).coerceIn(5, 60)
        val showNext = sp.getBoolean("showNextCourse", true)
        val showProgress = sp.getBoolean("showProgress", true)
        val showDayEnd = sp.getBoolean("showDayEnd", true)
        val privacy = sp.getBoolean("privacyMode", false)

        if (!sp.contains("enabled")) {
            val fsp = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val themeRaw = fsp.getString("flutter.fjut_theme_v1", null)
            if (!themeRaw.isNullOrEmpty()) {
                try {
                    val obj = JSONObject(themeRaw)
                    enabled = obj.optBoolean("lockscreenCardEnabled", false)
                    if (!obj.isNull("customSeedValue")) {
                        seed = obj.optInt("customSeedValue", seed)
                    }
                } catch (_: Exception) {}
            }
        }
        return CardConfig(
            enabled = enabled,
            seedColor = seed,
            isDarkPref = isDarkPref,
            themeMode = themeMode,
            leadMinutes = leadMinutes,
            showNextCourse = showNext,
            showProgress = showProgress,
            showDayEnd = showDayEnd,
            privacyMode = privacy
        )
    }

    fun cancelNotificationAndAlarm(context: Context) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.cancel(NOTIFICATION_ID)
        } catch (_: Throwable) {}
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            am?.cancel(buildTickPendingIntent(context))
        } catch (_: Throwable) {}
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = nm.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "锁屏课程卡片",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "在锁屏与通知栏静默显示当前上课状态、倒计时与下节教室"
                    setSound(null, null)
                    enableVibration(false)
                    enableLights(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    setShowBadge(false)
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    /**
     * 对主题强调色做可读性亮度钳位，确保极浅/极深自选色在浅色与深色通知栏下都清晰优雅
     */
    private fun readableAccentColor(context: Context, seedColor: Int): Int {
        val nightMode =
            (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES
        val hsl = FloatArray(3)
        ColorUtils.colorToHSL(seedColor, hsl)
        hsl[1] = hsl[1].coerceIn(0.35f, 0.85f)
        hsl[2] = if (nightMode) {
            hsl[2].coerceIn(0.56f, 0.74f)
        } else {
            hsl[2].coerceIn(0.30f, 0.46f)
        }
        return ColorUtils.HSLToColor(hsl)
    }

    private fun parseMinutes(hhmm: String): Int {
        val parts = hhmm.split(":")
        if (parts.size < 2) return 0
        return (parts[0].toIntOrNull() ?: 0) * 60 + (parts[1].toIntOrNull() ?: 0)
    }

    private fun loadCoursesForDate(
        context: Context,
        date: LocalDate
    ): Pair<Boolean, List<NativeCourse>> {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        var totalWeeks = 20
        var startDay = LocalDate.of(2026, 9, 7)
        val profileRaw = prefs.getString("flutter.fjut_profile_v1", null)
        if (!profileRaw.isNullOrEmpty()) {
            try {
                val prof = JSONObject(profileRaw)
                totalWeeks = prof.optInt("totalWeeks", 20).coerceAtLeast(1)
                val startIso = prof.optString("semesterStartMonday", "2026-09-07")
                val datePart = if (startIso.length >= 10) startIso.substring(0, 10) else "2026-09-07"
                startDay = LocalDate.parse(datePart)
            } catch (_: Exception) {}
        }

        val diffDays = ChronoUnit.DAYS.between(startDay, date).toInt()
        // 假期模式（学期开始前或全部教学周结束后）不显示锁屏课程卡片
        if (diffDays < 0 || diffDays >= totalWeeks * 7) {
            return true to emptyList()
        }
        val week = (diffDays / 7) + 1
        val weekday = date.dayOfWeek.value

        val startMap = HashMap(DEFAULT_STARTS)
        val endMap = HashMap(DEFAULT_ENDS)
        val periodsRaw = prefs.getString("flutter.fjut_periods_v1", null)
        if (!periodsRaw.isNullOrEmpty()) {
            try {
                val arr = JSONArray(periodsRaw)
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    val p = obj.optInt("period", 0)
                    if (p > 0) {
                        startMap[p] = obj.optString("start", startMap[p] ?: "08:20")
                        endMap[p] = obj.optString("end", endMap[p] ?: "09:05")
                    }
                }
            } catch (_: Exception) {}
        }

        // 优先读合并本地调课后的单一真相源
        val coursesRaw = prefs.getString("flutter.fjut_effective_courses_v1", null)
            ?: prefs.getString("flutter.fjut_courses_v1", null)
        if (coursesRaw.isNullOrEmpty()) return false to emptyList()

        val list = mutableListOf<NativeCourse>()
        try {
            val arr = JSONArray(coursesRaw)
            for (i in 0 until arr.length()) {
                val c = arr.getJSONObject(i)
                if (c.optInt("weekday", 0) != weekday) continue
                val weeksArr = c.optJSONArray("weeks") ?: continue
                var inWeek = false
                for (w in 0 until weeksArr.length()) {
                    if (weeksArr.optInt(w) == week) {
                        inWeek = true
                        break
                    }
                }
                if (!inWeek) continue
                val sp = c.optInt("startPeriod", 1)
                val ep = c.optInt("endPeriod", sp)
                val sStr = startMap[sp] ?: "08:20"
                val eStr = endMap[ep] ?: "09:50"
                list.add(
                    NativeCourse(
                        name = c.optString("name", "课程"),
                        room = c.optString("room", ""),
                        campus = c.optString("campus", ""),
                        startPeriod = sp,
                        endPeriod = ep,
                        startStr = sStr,
                        endStr = eStr,
                        startMin = parseMinutes(sStr),
                        endMin = parseMinutes(eStr)
                    )
                )
            }
        } catch (_: Exception) {}
        list.sortBy { it.startMin }
        return false to list
    }

    fun refreshAndScheduleNext(context: Context) {
        val cfg = loadConfig(context)
        if (!cfg.enabled) {
            cancelNotificationAndAlarm(context)
            return
        }

        val now = LocalDateTime.now()
        val today = now.toLocalDate()
        val nowMin = now.hour * 60 + now.minute
        val (isVacation, todayCourses) = loadCoursesForDate(context, today)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (isVacation || todayCourses.isEmpty()) {
            nm.cancel(NOTIFICATION_ID)
            scheduleNextDayMorningCheck(context, today.plusDays(1))
            return
        }

        val ongoingIdx = todayCourses.indexOfFirst { nowMin >= it.startMin && nowMin < it.endMin }
        val nextIdx = todayCourses.indexOfFirst { it.startMin > nowMin }
        val prevCourse = todayCourses.lastOrNull { it.endMin <= nowMin }
        val nextCourse = if (nextIdx >= 0) todayCourses[nextIdx] else null

        var nextRefreshAt: LocalDateTime? = null

        if (ongoingIdx >= 0) {
            val cur = todayCourses[ongoingIdx]
            val following = if (ongoingIdx + 1 < todayCourses.size) todayCourses[ongoingIdx + 1] else null
            val remaining = (cur.endMin - nowMin).coerceAtLeast(1)
            val totalDur = (cur.endMin - cur.startMin).coerceAtLeast(1)
            val elapsed = (nowMin - cur.startMin).coerceIn(0, totalDur)
            val progress = ((elapsed * 100) / totalDur).coerceIn(2, 99)

            val isEndingSoon = remaining <= 5
            val statusLabel = if (isEndingSoon) "即将下课" else "正在上课"
            val timerLabel = if (isEndingSoon) "还有 $remaining min" else "$remaining min"

            var nextLeft = ""
            var nextRight = ""
            if (isEndingSoon) {
                if (following == null) {
                    nextLeft = "今天的最后一节课"
                    nextRight = "下课就自由啦"
                } else if (following.room.isNotEmpty() && following.room == cur.room) {
                    nextLeft = "下一节仍在 ${shortenRoom(cur.room)}"
                    nextRight = "不用换教室"
                } else {
                    nextLeft = "下一节  ${following.name}"
                    nextRight = if (cur.room.isNotEmpty() && following.room.isNotEmpty()) {
                        "${shortenRoom(cur.room)} → ${shortenRoom(following.room)}"
                    } else if (following.room.isNotEmpty()) {
                        "${shortenRoom(following.room)} ›"
                    } else {
                        following.startStr
                    }
                }
            } else if (cfg.showNextCourse && following != null) {
                nextLeft = "下一节  ${following.name}"
                nextRight = if (following.room.isNotEmpty()) "${shortenRoom(following.room)} ›" else following.startStr
            }

            postNotification(
                context = context,
                cfg = cfg,
                statusText = statusLabel,
                timerText = timerLabel,
                courseTitle = cur.name,
                metaText = buildMetaLine(cur.room, "${cur.startStr} - ${cur.endStr}"),
                progress = if (cfg.showProgress) progress else -1,
                nextLeft = nextLeft,
                nextRight = nextRight,
                navRoom = cur.room,
                navCampus = cur.campus
            )

            // 低功耗分段调度：距下课前 5 分钟前每 4 分钟刷新一次，最后 5 分钟直接约到下课瞬间
            nextRefreshAt = if (isEndingSoon) {
                today.atTime(LocalTime.of(cur.endMin / 60, cur.endMin % 60))
            } else {
                val fiveMinBeforeEnd = cur.endMin - 5
                val nextStepMin = (nowMin + 4).coerceAtMost(fiveMinBeforeEnd)
                today.atTime(LocalTime.of(nextStepMin / 60, nextStepMin % 60))
            }
        } else if (prevCourse != null && nextCourse != null &&
            (nextCourse.startMin - prevCourse.endMin) <= 35
        ) {
            // 课间休息（相邻两门课间隔 <= 35 分钟，不打断午休与长空闲）
            val waitMin = (nextCourse.startMin - nowMin).coerceAtLeast(1)
            postNotification(
                context = context,
                cfg = cfg,
                statusText = "课间休息",
                timerText = "还有 $waitMin min",
                courseTitle = "下一节 · ${nextCourse.name}",
                metaText = buildMetaLine(nextCourse.room, "${nextCourse.startStr} - ${nextCourse.endStr}"),
                progress = -1,
                nextLeft = if (nextCourse.room.isNotEmpty() && prevCourse.room.isNotEmpty() && nextCourse.room != prevCourse.room) {
                    "需换教室"
                } else {
                    ""
                },
                nextRight = if (nextCourse.room.isNotEmpty() && prevCourse.room.isNotEmpty() && nextCourse.room != prevCourse.room) {
                    "${shortenRoom(prevCourse.room)} → ${shortenRoom(nextCourse.room)}"
                } else {
                    ""
                },
                navRoom = nextCourse.room,
                navCampus = nextCourse.campus
            )
            val nextMin = (nowMin + 3).coerceAtMost(nextCourse.startMin)
            nextRefreshAt = today.atTime(LocalTime.of(nextMin / 60, nextMin % 60))
        } else if (nextCourse != null && (nextCourse.startMin - nowMin) <= cfg.leadMinutes) {
            // 即将上课（课前 leadMinutes 分钟内）
            val waitMin = (nextCourse.startMin - nowMin).coerceAtLeast(1)
            postNotification(
                context = context,
                cfg = cfg,
                statusText = "即将上课",
                timerText = "${waitMin}分钟后",
                courseTitle = nextCourse.name,
                metaText = buildMetaLine(nextCourse.room, "${nextCourse.startStr} - ${nextCourse.endStr}"),
                progress = -1,
                nextLeft = "",
                nextRight = "",
                navRoom = nextCourse.room,
                navCampus = nextCourse.campus
            )
            val nextMin = (nowMin + 3).coerceAtMost(nextCourse.startMin)
            nextRefreshAt = today.atTime(LocalTime.of(nextMin / 60, nextMin % 60))
        } else if (nextCourse == null && prevCourse != null && cfg.showDayEnd &&
            (nowMin - prevCourse.endMin) in 0..2
        ) {
            // 今日最后一节课刚结束（短暂展示 2 分钟后自动消失）
            val (_, tomorrowCourses) = loadCoursesForDate(context, today.plusDays(1))
            val sub = if (tomorrowCourses.isEmpty()) {
                "明天不用上课，好好休息吧"
            } else {
                val first = tomorrowCourses.first()
                if (first.startPeriod >= 3) {
                    "明天无早八 · 第一节 ${first.startStr}"
                } else {
                    "明天第一节 · ${first.startStr} ${first.name}"
                }
            }
            postNotification(
                context = context,
                cfg = cfg,
                statusText = "今日课程结束",
                timerText = "已结课",
                courseTitle = "今天的课上完啦",
                metaText = sub,
                progress = -1,
                nextLeft = "",
                nextRight = "",
                navRoom = "",
                navCampus = ""
            )
            val vanishMin = (prevCourse.endMin + 3).coerceAtMost(23 * 60 + 59)
            nextRefreshAt = today.atTime(LocalTime.of(vanishMin / 60, vanishMin % 60))
        } else {
            // 午休 / 长空闲 / 今日全部结束超过 2 分钟 -> 移除通知，仅预约下一次开课前提醒点
            nm.cancel(NOTIFICATION_ID)
            if (nextCourse != null) {
                val triggerMin = (nextCourse.startMin - cfg.leadMinutes).coerceAtLeast(nowMin + 1)
                nextRefreshAt = today.atTime(LocalTime.of(triggerMin / 60, triggerMin % 60))
            } else {
                scheduleNextDayMorningCheck(context, today.plusDays(1))
                return
            }
        }

        if (nextRefreshAt != null) {
            scheduleAlarmAt(context, nextRefreshAt)
        }
    }

    /**
     * 一键发送指定状态的真实通知栏测试卡片（用于设置页实机验收）
     */
    fun sendPreviewNotification(
        context: Context,
        stateKey: String,
        seedColor: Int,
        showNextCourse: Boolean,
        showProgress: Boolean,
        privacyMode: Boolean
    ): Boolean {
        val cfg = CardConfig(
            enabled = true,
            seedColor = seedColor,
            isDarkPref = false,
            themeMode = "system",
            leadMinutes = 15,
            showNextCourse = showNextCourse,
            showProgress = showProgress,
            showDayEnd = true,
            privacyMode = privacyMode
        )
        when (stateKey) {
            "upcoming" -> postNotification(
                context, cfg, "即将上课", "12分钟后",
                "水力学", "博学7-205  ·  10:15 - 11:50",
                -1, "", "", "博学7-205", "旗山北校区"
            )
            "ending" -> postNotification(
                context, cfg, "即将下课", "还有 5 min",
                "水力学", "博学7-205  ·  10:15 - 11:50",
                if (showProgress) 94 else -1,
                "下一节  大学英语", "博学7 → 至真C201",
                "至真C201", "旗山北校区"
            )
            "break" -> postNotification(
                context, cfg, "课间休息", "还有 8 min",
                "下一节 · 大学英语", "至真C201  ·  14:00 - 15:40",
                -1, "需换教室", "博学7 → 至真C201",
                "至真C201", "旗山北校区"
            )
            "day_end" -> postNotification(
                context, cfg, "今日课程结束", "已结课",
                "今天的课上完啦", "明天无早八 · 第一节 10:15",
                -1, "", "", "", ""
            )
            else -> postNotification(
                context, cfg, "正在上课", "28 min",
                "水力学", "博学7-205  ·  10:15 - 11:50",
                if (showProgress) 58 else -1,
                if (showNextCourse) "下一节  大学英语" else "",
                if (showNextCourse) "至真C201 ›" else "",
                "博学7-205", "旗山北校区"
            )
        }
        return true
    }

    private fun postNotification(
        context: Context,
        cfg: CardConfig,
        statusText: String,
        timerText: String,
        courseTitle: String,
        metaText: String,
        progress: Int,
        nextLeft: String,
        nextRight: String,
        navRoom: String,
        navCampus: String
    ) {
        ensureChannel(context)
        val accent = readableAccentColor(context, cfg.seedColor)
        val isPrivacy = cfg.privacyMode

        val safeTitle = if (isPrivacy) statusText else courseTitle
        val safeMeta = if (isPrivacy) "已开启锁屏隐私保护 · $timerText" else metaText
        val safeCollapsedTitle = if (isPrivacy) {
            statusText
        } else {
            val sr = shortenRoom(navRoom)
            if (sr.isNotEmpty() && !courseTitle.contains(sr)) "$courseTitle · $sr" else courseTitle
        }
        val safeCollapsedSub = if (isPrivacy) "点击查看详情" else "$statusText · $metaText"
        val safeNextLeft = if (isPrivacy) "" else nextLeft
        val safeNextRight = if (isPrivacy) "" else nextRight

        val collapsed = RemoteViews(context.packageName, R.layout.notif_course_collapsed).apply {
            setInt(R.id.notif_dot, "setColorFilter", accent)
            setTextViewText(R.id.notif_collapsed_title, safeCollapsedTitle)
            setTextViewText(R.id.notif_collapsed_timer, timerText)
            setTextColor(R.id.notif_collapsed_timer, accent)
            setTextViewText(R.id.notif_collapsed_sub, safeCollapsedSub)
        }

        val expanded = RemoteViews(context.packageName, R.layout.notif_course_expanded).apply {
            setInt(R.id.notif_exp_dot, "setColorFilter", accent)
            setTextViewText(R.id.notif_exp_status, statusText)
            setTextViewText(R.id.notif_exp_timer, timerText)
            setTextColor(R.id.notif_exp_timer, accent)
            setTextViewText(R.id.notif_exp_course, safeTitle)
            setTextViewText(R.id.notif_exp_meta, safeMeta)

            if (progress in 0..100) {
                setViewVisibility(R.id.notif_exp_progress, View.VISIBLE)
                setProgressBar(R.id.notif_exp_progress, 100, progress, false)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    try {
                        setColorStateList(
                            R.id.notif_exp_progress,
                            "setProgressTintList",
                            ColorStateList.valueOf(accent)
                        )
                    } catch (_: Exception) {}
                }
            } else {
                setViewVisibility(R.id.notif_exp_progress, View.GONE)
            }

            if (safeNextLeft.isNotEmpty() || safeNextRight.isNotEmpty()) {
                setViewVisibility(R.id.notif_exp_next_row, View.VISIBLE)
                setTextViewText(R.id.notif_exp_next_left, safeNextLeft)
                setTextViewText(R.id.notif_exp_next_right, safeNextRight)
                setTextColor(R.id.notif_exp_next_right, accent)
            } else {
                setViewVisibility(R.id.notif_exp_next_row, View.GONE)
            }
        }

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            context,
            7702,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setColor(accent)
            .setContentTitle(safeCollapsedTitle)
            .setContentText(safeMeta)
            .setCustomContentView(collapsed)
            .setCustomBigContentView(expanded)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setContentIntent(openPending)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setVisibility(
                if (isPrivacy) NotificationCompat.VISIBILITY_PRIVATE
                else NotificationCompat.VISIBILITY_PUBLIC
            )

        // 隐私模式下同时提供简洁的公开替代通知，完全尊重系统锁屏隐私设置
        if (isPrivacy) {
            val publicVersion = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setColor(accent)
                .setContentTitle(statusText)
                .setContentText(timerText)
                .setSilent(true)
                .setShowWhen(false)
                .build()
            builder.setPublicVersion(publicVersion)
        } else if (navRoom.trim().isNotEmpty()) {
            // 展开态提供简洁的「教室导航」快捷入口
            val keyword = Uri.encode("福建理工大学 ${navCampus.trim()} ${navRoom.trim()}".trim())
            val geoIntent = Intent(Intent.ACTION_VIEW, Uri.parse("geo:26.0272,119.2039?q=$keyword")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val navPending = PendingIntent.getActivity(
                context,
                7703,
                geoIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(0, "教室导航", navPending)
        }

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(NOTIFICATION_ID, builder.build())
        } catch (_: Exception) {}
    }

    private fun buildMetaLine(room: String, timeRange: String): String {
        val sr = shortenRoom(room)
        return if (sr.isNotEmpty()) "$sr  ·  $timeRange" else timeRange
    }

    private fun shortenRoom(raw: String): String {
        return raw.trim()
            .replace("旗山北校区", "")
            .replace("旗山南校区", "南区")
            .replace("北校区", "")
            .replace("南校区", "南区")
            .trim()
    }

    private fun buildTickPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, CourseLiveCardReceiver::class.java).apply {
            action = ACTION_TICK
        }
        return PendingIntent.getBroadcast(
            context,
            7705,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun scheduleNextDayMorningCheck(context: Context, nextDate: LocalDate) {
        val (isVac, nextCourses) = loadCoursesForDate(context, nextDate)
        val cfg = loadConfig(context)
        val targetTime = if (!isVac && nextCourses.isNotEmpty()) {
            val triggerMin = (nextCourses.first().startMin - cfg.leadMinutes).coerceAtLeast(6 * 60)
            nextDate.atTime(LocalTime.of(triggerMin / 60, triggerMin % 60))
        } else {
            nextDate.atTime(LocalTime.of(7, 30))
        }
        scheduleAlarmAt(context, targetTime)
    }

    private fun scheduleAlarmAt(context: Context, target: LocalDateTime) {
        val triggerMillis = target
            .atZone(ZoneId.systemDefault())
            .toInstant()
            .toEpochMilli()
            .coerceAtLeast(System.currentTimeMillis() + 30_000L)

        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = buildTickPendingIntent(context)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (am.canScheduleExactAlarms()) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
                }
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
            }
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
        } catch (_: Exception) {}
    }
}
