package edu.fjut.schedule.buxiangshangke

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.webkit.CookieManager
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL

/**
 * 免开 App 后台定时静默查分服务（纯 Android 系统原生 JobScheduler，零第三方依赖、零 R8 反射风险）
 * - 系统内置框架 API（minSdk 24 全兼容），仅在联网时按周期触发，重启后自动保留
 * - 不唤醒 Flutter 引擎，直接复用 WebVPN + 教务长效登录 Cookie 请求成绩 JSON
 * - 与 Flutter 端共用一致的成绩指纹去重规则，发现新出分立刻推通知栏
 */
class GradeBgCheckJobService : JobService() {

    @Volatile
    private var cancelled = false

    override fun onStartJob(params: JobParameters?): Boolean {
        cancelled = false
        val appCtx = applicationContext
        val worker = Thread {
            try {
                runCheckSync(appCtx)
            } catch (_: Throwable) {
            } finally {
                try {
                    jobFinished(params, false)
                } catch (_: Throwable) {}
            }
        }
        worker.isDaemon = true
        worker.start()
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        cancelled = true
        return false
    }

    private fun runCheckSync(ctx: Context) {
        if (cancelled) return
        val sp = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!sp.getBoolean("enabled", false)) return

        val cookieHeader = resolveCookieHeader(sp) ?: return
        val gradeJsonText = fetchGradesJson(cookieHeader) ?: return
        if (cancelled) return

        val trimmed = gradeJsonText.trim()
        if (!trimmed.startsWith("{")) return

        val root = JSONObject(trimmed)
        val items = root.optJSONArray("items") ?: return
        if (items.length() == 0) return

        val fsp = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val knownSet = readKnownGradeKeys(ctx, fsp)
        if (knownSet.isEmpty()) {
            saveKnownGradeKeys(ctx, extractAllKeys(items))
            return
        }

        val freshList = mutableListOf<Triple<String, String, String>>()
        val updatedKeys = HashSet(knownSet)

        for (i in 0 until items.length()) {
            val g = items.optJSONObject(i) ?: continue
            val invalid = g.optString("cjsfzf", "否").trim() == "是"
            if (invalid) continue
            val xnm = g.optString("xnm", "")
            val xqm = g.optString("xqm", "")
            val code = g.optString("kch", "").trim()
            val name = g.optString("kcmc", "未知课程").trim()
            val score = g.optString("cj", "").trim()
            val credit = g.optString("xf", "").trim()
            val jd = g.optString("jd", "").trim()

            val sig = "${xnm}_${xqm}_${code}_${name}_$score"
            updatedKeys.add(sig)
            if (!knownSet.contains(sig)) {
                val extra = buildString {
                    if (credit.isNotEmpty()) append("${credit}学分")
                    if (jd.isNotEmpty()) {
                        if (isNotEmpty()) append(" · ")
                        append("绩点 $jd")
                    }
                }
                freshList.add(Triple(name, score, extra))
            }
        }

        if (freshList.isNotEmpty()) {
            saveKnownGradeKeys(ctx, updatedKeys)
            sendNewGradeNotification(ctx, freshList)
        }
    }

    private fun resolveCookieHeader(sp: android.content.SharedPreferences): String? {
        try {
            val live = CookieManager.getInstance()
                ?.getCookie("https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/")
            if (!live.isNullOrBlank()) {
                sp.edit().putString("jw_cookie", live).apply()
                return live
            }
        } catch (_: Throwable) {}
        val saved = sp.getString("jw_cookie", null)
        return if (saved.isNullOrBlank()) null else saved
    }

    private fun fetchGradesJson(cookieHeader: String): String? {
        val url = URL(
            "https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/cjcx/cjcx_cxXsgrcj.html?doType=query&gnmkdm=N305005"
        )
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 10_000
            readTimeout = 12_000
            instanceFollowRedirects = false
            doOutput = true
            setRequestProperty("Cookie", cookieHeader)
            setRequestProperty("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8")
            setRequestProperty("X-Requested-With", "XMLHttpRequest")
            setRequestProperty(
                "User-Agent",
                "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"
            )
        }
        return try {
            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                writer.write(
                    "xnm=&xqm=&queryModel.showCount=500&queryModel.currentPage=1&queryModel.sortName=&queryModel.sortOrder=asc&time=0"
                )
                writer.flush()
            }
            if (conn.responseCode != 200) return null
            BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }

    private fun extractAllKeys(items: JSONArray): Set<String> {
        val set = HashSet<String>()
        for (i in 0 until items.length()) {
            val g = items.optJSONObject(i) ?: continue
            val sig = "${g.optString("xnm", "")}_${g.optString("xqm", "")}_${g.optString("kch", "").trim()}_${g.optString("kcmc", "").trim()}_${g.optString("cj", "").trim()}"
            set.add(sig)
        }
        return set
    }

    private fun readKnownGradeKeys(
        ctx: Context,
        fsp: android.content.SharedPreferences
    ): Set<String> {
        val sp = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val nativeSet = sp.getStringSet("known_grade_keys", null)
        if (!nativeSet.isNullOrEmpty()) return HashSet(nativeSet)

        val gradesRaw = fsp.getString("flutter.fjut_grades_v1", null) ?: return emptySet()
        val set = HashSet<String>()
        try {
            val arr = JSONArray(gradesRaw)
            for (i in 0 until arr.length()) {
                val g = arr.optJSONObject(i) ?: continue
                val sig = "${g.optString("xnm", "")}_${g.optString("xqm", "")}_${g.optString("courseCode", "")}_${g.optString("courseName", "")}_${g.optString("score", "")}"
                set.add(sig)
            }
        } catch (_: Throwable) {}
        return set
    }

    private fun saveKnownGradeKeys(ctx: Context, keys: Set<String>) {
        ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putStringSet("known_grade_keys", keys)
            .apply()
    }

    private fun sendNewGradeNotification(
        context: Context,
        freshList: List<Triple<String, String, String>>
    ) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "fjut_grade_alerts"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (nm.getNotificationChannel(channelId) == null) {
                val ch = NotificationChannel(
                    channelId,
                    "新成绩出分提醒",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "当教务系统发布新的课程成绩时在通知栏提醒"
                }
                nm.createNotificationChannel(ch)
            }
        }

        val first = freshList.first()
        val title = if (freshList.size == 1) {
            "新成绩出分：${first.first}"
        } else {
            "发现 ${freshList.size} 门新成绩已发布！"
        }
        val body = if (freshList.size == 1) {
            val extra = if (first.third.isNotEmpty()) "（${first.third}）" else ""
            "成绩：${first.second}$extra"
        } else {
            freshList.take(4).joinToString("、") { "${it.first} ${it.second}" }
        }

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            9002,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notif = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()

        try {
            nm.notify(9001, notif)
        } catch (_: Throwable) {}
    }

    companion object {
        private const val PREFS_NAME = "bxsk_bg_grade_check"
        private const val JOB_ID = 7781

        fun syncCookiesSnapshot(context: Context) {
            try {
                val live = CookieManager.getInstance()
                    ?.getCookie("https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/")
                if (!live.isNullOrBlank()) {
                    context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        .edit()
                        .putString("jw_cookie", live)
                        .apply()
                }
            } catch (_: Throwable) {}
            try {
                val fsp = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val gradesRaw = fsp.getString("flutter.fjut_grades_v1", null)
                if (!gradesRaw.isNullOrEmpty()) {
                    val arr = JSONArray(gradesRaw)
                    val set = HashSet<String>()
                    for (i in 0 until arr.length()) {
                        val g = arr.optJSONObject(i) ?: continue
                        set.add(
                            "${g.optString("xnm", "")}_${g.optString("xqm", "")}_${g.optString("courseCode", "")}_${g.optString("courseName", "")}_${g.optString("score", "")}"
                        )
                    }
                    if (set.isNotEmpty()) {
                        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putStringSet("known_grade_keys", set)
                            .apply()
                    }
                }
            } catch (_: Throwable) {}
        }

        fun configurePeriodicCheck(
            context: Context,
            enabled: Boolean,
            intervalHours: Int
        ) {
            try {
                val sp = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                sp.edit()
                    .putBoolean("enabled", enabled)
                    .putInt("intervalHours", intervalHours)
                    .apply()

                val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler
                    ?: return

                if (!enabled || intervalHours <= 0) {
                    scheduler.cancel(JOB_ID)
                    return
                }

                syncCookiesSnapshot(context)

                val periodMs = intervalHours.coerceIn(4, 24).toLong() * 3600L * 1000L
                val comp = ComponentName(context, GradeBgCheckJobService::class.java)
                val job = JobInfo.Builder(JOB_ID, comp)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(periodMs)
                    .setPersisted(true)
                    .build()

                scheduler.schedule(job)
            } catch (_: Throwable) {}
        }
    }
}
