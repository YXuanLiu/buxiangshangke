package edu.fjut.schedule.buxiangshangke

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalTime
import java.time.temporal.ChronoUnit

class CourseAppWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (widgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, widgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_REFRESH,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> {
                updateAllWidgets(context)
            }
        }
    }

    companion object {
        const val ACTION_REFRESH = "edu.fjut.schedule.buxiangshangke.ACTION_REFRESH_WIDGET"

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

        private val QUOTES = listOf(
            "Little by little, a little becomes a lot." to "涓滴积累，聚沙成塔。 —— 坦桑尼亚谚语",
            "莫听穿林打叶声，何妨吟啸且徐行。" to "一蓑烟雨任平生。 —— 苏轼《定风波》",
            "认清生活的真相后依然热爱生活。" to "—— 罗曼·罗兰《米开朗琪罗传》",
            "希望是一件美好的事，美好的事物永不消逝。" to "—— 电影《肖申克的救赎》",
            "长风破浪会有时，直挂云帆济沧海。" to "—— 李白《行路难》",
            "Stay hungry, stay foolish." to "求知若饥，虚心若愚。 —— 乔布斯",
            "不积跬步，无以至千里；不积小流，无以成江海。" to "—— 荀子《劝学》",
            "生活就像一盒巧克力，你永远不知道下一颗是什么味道。" to "—— 电影《阿甘正传》",
            "给岁月以文明，而不是给文明以岁月。" to "—— 刘慈欣《三体》",
            "追求卓越，成功自然会追着你跑。" to "—— 电影《三傻大闹宝莱坞》"
        )

        fun updateAllWidgets(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, CourseAppWidgetProvider::class.java))
            for (id in ids) {
                updateSingleWidget(context, mgr, id)
            }
        }

        private fun parseMinutes(hhmm: String): Int {
            val parts = hhmm.split(":")
            if (parts.size < 2) return 0
            return (parts[0].toIntOrNull() ?: 0) * 60 + (parts[1].toIntOrNull() ?: 0)
        }

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.course_app_widget)

            // 点击卡片主体打开 App
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                0,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, openPending)

            // 点击右上角刷新按钮触发小组件实时重算
            val refreshIntent = Intent(context, CourseAppWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            val refreshPending = PendingIntent.getBroadcast(
                context,
                1,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_refresh_btn, refreshPending)

            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val today = LocalDate.now()
            val nowTime = LocalTime.now()
            val nowMin = nowTime.hour * 60 + nowTime.minute
            val weekNames = arrayOf("周一", "周二", "周三", "周四", "周五", "周六", "周日")
            val weekday = today.dayOfWeek.value // 1..7

            // 读取校历计算当前教学周
            var currentWeek = 12
            var totalWeeks = 19
            val profileRaw = prefs.getString("flutter.fjut_profile_v1", null)
            if (!profileRaw.isNullOrEmpty()) {
                try {
                    val prof = JSONObject(profileRaw)
                    totalWeeks = prof.optInt("totalWeeks", 19).coerceAtLeast(1)
                    val startIso = prof.optString("semesterStartMonday", "2026-09-07")
                    val datePart = if (startIso.length >= 10) startIso.substring(0, 10) else "2026-09-07"
                    val startDay = LocalDate.parse(datePart)
                    val diffDays = ChronoUnit.DAYS.between(startDay, today).toInt()
                    currentWeek = if (diffDays < 0) 1 else ((diffDays / 7) + 1).coerceIn(1, totalWeeks)
                } catch (_: Exception) {}
            }

            // 读取作息表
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

            // 读取今日尚未结束或全部今日课程
            data class WidgetCourse(
                val startPeriod: Int,
                val endPeriod: Int,
                val name: String,
                val room: String,
                val startStr: String,
                val endStr: String,
                val endMin: Int,
                val startMin: Int
            )

            val todayList = mutableListOf<WidgetCourse>()
            var hasAnyCourseData = false
            // 优先读取合并本地调课后的最终有效课表，保证与周课表及锁屏卡片完全一致
            val coursesRaw = prefs.getString("flutter.fjut_effective_courses_v1", null)
                ?: prefs.getString("flutter.fjut_courses_v1", null)
            if (!coursesRaw.isNullOrEmpty()) {
                try {
                    val arr = JSONArray(coursesRaw)
                    hasAnyCourseData = arr.length() > 0
                    for (i in 0 until arr.length()) {
                        val c = arr.getJSONObject(i)
                        if (c.optInt("weekday", 0) != weekday) continue
                        val weeksArr = c.optJSONArray("weeks")
                        var inWeek = false
                        if (weeksArr != null) {
                            for (wIdx in 0 until weeksArr.length()) {
                                if (weeksArr.optInt(wIdx) == currentWeek) {
                                    inWeek = true
                                    break
                                }
                            }
                        }
                        if (!inWeek) continue
                        val sp = c.optInt("startPeriod", 1)
                        val ep = c.optInt("endPeriod", sp)
                        val sStr = startMap[sp] ?: "08:20"
                        val eStr = endMap[ep] ?: "09:50"
                        todayList.add(
                            WidgetCourse(
                                startPeriod = sp,
                                endPeriod = ep,
                                name = c.optString("name", "课程"),
                                room = c.optString("room", ""),
                                startStr = sStr,
                                endStr = eStr,
                                startMin = parseMinutes(sStr),
                                endMin = parseMinutes(eStr)
                            )
                        )
                    }
                } catch (_: Exception) {}
            }
            todayList.sortBy { it.startPeriod }

            // 优先展示还没下课的课；若今天课全上完了，则展示今天的课并标示“今日已结课”
            val upcomingOrOngoing = todayList.filter { it.endMin >= nowMin }
            val displayCourses = if (upcomingOrOngoing.isNotEmpty()) upcomingOrOngoing else todayList

            views.setTextViewText(
                R.id.widget_title,
                "今日课程 (${todayList.size}) · 第${currentWeek}周"
            )
            views.setTextViewText(
                R.id.widget_subtitle,
                "${today.monthValue}月${today.dayOfMonth}日 ${weekNames[weekday - 1]}"
            )

            val rowIds = listOf(R.id.widget_course_1, R.id.widget_course_2, R.id.widget_course_3)
            val timeIds = listOf(R.id.widget_c1_time, R.id.widget_c2_time, R.id.widget_c3_time)
            val nameIds = listOf(R.id.widget_c1_name, R.id.widget_c2_name, R.id.widget_c3_name)
            val roomIds = listOf(R.id.widget_c1_room, R.id.widget_c2_room, R.id.widget_c3_room)

            if (displayCourses.isEmpty()) {
                views.setViewVisibility(R.id.widget_empty_text, View.VISIBLE)
                views.setTextViewText(
                    R.id.widget_empty_text,
                    if (hasAnyCourseData) "今天没有排课，自在放松充个电吧~"
                    else "点击卡片进入「不想上课」登录同步课表"
                )
                for (rid in rowIds) views.setViewVisibility(rid, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_empty_text, View.GONE)
                for (idx in 0 until 3) {
                    if (idx < displayCourses.size) {
                        val item = displayCourses[idx]
                        views.setViewVisibility(rowIds[idx], View.VISIBLE)
                        val statusPrefix = when {
                            nowMin in item.startMin..item.endMin -> "上课中 "
                            nowMin > item.endMin -> "已结课 "
                            else -> ""
                        }
                        views.setTextViewText(timeIds[idx], "${item.startStr}-${item.endStr}")
                        views.setTextViewText(nameIds[idx], "$statusPrefix${item.name}")
                        views.setTextViewText(
                            roomIds[idx],
                            if (item.room.isNotEmpty()) "@${item.room}" else "${item.startPeriod}-${item.endPeriod}节"
                        )
                    } else {
                        views.setViewVisibility(rowIds[idx], View.GONE)
                    }
                }
            }

            // 底部每日名句 / 每日单词栏：联动 App 内 dailyCardMode 设置（quote / word / off）
            val dailyMode = prefs.getString("flutter.fjut_widget_daily_mode", "quote") ?: "quote"
            if (dailyMode == "off") {
                views.setViewVisibility(R.id.widget_quote_container, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_quote_container, View.VISIBLE)
                var quoteEn: String? = null
                var quoteZh: String? = null
                val savedQuoteDate = prefs.getString("flutter.fjut_widget_quote_date", null)
                if (savedQuoteDate == today.toString()) {
                    quoteEn = prefs.getString("flutter.fjut_widget_quote_en", null)
                    quoteZh = prefs.getString("flutter.fjut_widget_quote_zh", null)
                }
                if (dailyMode == "word" && !quoteEn.isNullOrBlank() && !quoteZh.isNullOrBlank()) {
                    views.setTextViewText(R.id.widget_quote_en, quoteEn)
                    views.setTextViewText(R.id.widget_quote_zh, quoteZh)
                } else {
                    if (quoteEn.isNullOrBlank() || quoteZh.isNullOrBlank()) {
                        val qIdx = ((today.dayOfYear + today.year * 7) % QUOTES.size + QUOTES.size) % QUOTES.size
                        quoteEn = QUOTES[qIdx].first
                        quoteZh = QUOTES[qIdx].second
                    }
                    views.setTextViewText(R.id.widget_quote_en, "“$quoteEn”")
                    views.setTextViewText(R.id.widget_quote_zh, quoteZh)
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
