package edu.fjut.schedule.buxiangshangke

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.webkit.CookieManager
import androidx.core.app.NotificationCompat
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.TimeUnit

/**
 * 免开 App 后台定时静默查分 Worker（基于 Jetpack WorkManager，全机型高兼容、极低功耗）
 * - 仅在联网时运行，不唤醒 Flutter 引擎，不强行保活
 * - 优先直接复用已登录的 WebVPN + 教务有效 Cookie 请求成绩 JSON
 * - 与 Flutter 端共用完全一致的成绩指纹去重规则，发现新出分立刻推通知栏
 * - 会话过期或遇到验证码时优雅静默跳过，绝不反复尝试触发锁号
 */
class GradeBgCheckWorker(
    appContext: Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result {
        val ctx = applicationContext
        val sp = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!sp.getBoolean("enabled", false)) return Result.success()

        // 读取最近同步的教务有效 Cookie（先试实时 WebView CookieManager，再回退快照）
        val cookieHeader = resolveCookieHeader(sp) ?: return Result.success()

        try {
            val gradeJsonText = fetchGradesJson(cookieHeader) ?: return Result.success()
            val trimmed = gradeJsonText.trim()
            if (!trimmed.startsWith("{")) {
                // 会话已过期（返回了 HTML 登录页），静默等待下次用户进 App 刷新会话
                return Result.success()
            }

            val root = JSONObject(trimmed)
            val items = root.optJSONArray("items") ?: return Result.success()
            if (items.length() == 0) return Result.success()

            val fsp = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val knownSet = readKnownGradeKeys(fsp)
            if (knownSet.isEmpty()) {
                // 尚未建立历史基线时只记基线不误报历史老成绩
                saveKnownGradeKeys(fsp, extractAllKeys(items))
                return Result.success()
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
                saveKnownGradeKeys(fsp, updatedKeys)
                sendNewGradeNotification(ctx, freshList)
            }
        } catch (_: Exception) {
            // 网络波动时优雅忽略，等待下一个周期
        }
        return Result.success()
    }

    private fun resolveCookieHeader(sp: android.content.SharedPreferences): String? {
        try {
            val live = CookieManager.getInstance()
                ?.getCookie("https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/")
            if (!live.isNullOrBlank()) {
                sp.edit().putString("jw_cookie", live).apply()
                return live
            }
        } catch (_: Exception) {}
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

    /**
     * 兼容 Flutter SharedPreferences 的 StringList 存储格式
     */
    private fun readKnownGradeKeys(fsp: android.content.SharedPreferences): Set<String> {
        val sp = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val nativeSet = sp.getStringSet("known_grade_keys", null)
        if (!nativeSet.isNullOrEmpty()) return HashSet(nativeSet)

        // 兜底从 flutter.fjut_grades_v1 重建已知成绩指纹集合
        val gradesRaw = fsp.getString("flutter.fjut_grades_v1", null) ?: return emptySet()
        val set = HashSet<String>()
        try {
            val arr = JSONArray(gradesRaw)
            for (i in 0 until arr.length()) {
                val g = arr.optJSONObject(i) ?: continue
                val sig = "${g.optString("xnm", "")}_${g.optString("xqm", "")}_${g.optString("courseCode", "")}_${g.optString("courseName", "")}_${g.optString("score", "")}"
                set.add(sig)
            }
        } catch (_: Exception) {}
        return set
    }

    private fun saveKnownGradeKeys(fsp: android.content.SharedPreferences, keys: Set<String>) {
        val sp = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        sp.edit().putStringSet("known_grade_keys", keys).apply()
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
        } catch (_: Exception) {}
    }

    companion object {
        private const val PREFS_NAME = "bxsk_bg_grade_check"
        private const val UNIQUE_WORK_NAME = "bxsk_periodic_grade_check"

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
            } catch (_: Exception) {}
            // 同时同步一次当前已知成绩指纹基线，防止首次触发误报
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
            } catch (_: Exception) {}
        }

        fun configurePeriodicCheck(
            context: Context,
            enabled: Boolean,
            intervalHours: Int
        ) {
            val sp = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            sp.edit()
                .putBoolean("enabled", enabled)
                .putInt("intervalHours", intervalHours)
                .apply()

            val wm = WorkManager.getInstance(context)
            if (!enabled || intervalHours <= 0) {
                wm.cancelUniqueWork(UNIQUE_WORK_NAME)
                return
            }

            syncCookiesSnapshot(context)

            val hours = intervalHours.coerceIn(4, 24).toLong()
            val constraints = Constraints.Builder()
                .setRequiredNetworkType(NetworkType.CONNECTED)
                .build()

            val request = PeriodicWorkRequestBuilder<GradeBgCheckWorker>(
                hours,
                TimeUnit.HOURS
            )
                .setConstraints(constraints)
                .build()

            wm.enqueueUniquePeriodicWork(
                UNIQUE_WORK_NAME,
                ExistingPeriodicWorkPolicy.UPDATE,
                request
            )
        }
    }
}
