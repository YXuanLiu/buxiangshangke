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
import java.time.LocalDate
import java.time.temporal.ChronoUnit

class MemoCountdownWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, id)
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
            ACTION_COMPLETE_MEMO -> {
                val memoId = intent.getStringExtra(EXTRA_MEMO_ID)
                if (!memoId.isNullOrEmpty()) {
                    markMemoCompletedInPrefs(context, memoId)
                    updateAllWidgets(context)
                }
            }
        }
    }

    companion object {
        const val ACTION_REFRESH = "edu.fjut.schedule.buxiangshangke.ACTION_REFRESH_MEMO_WIDGET"
        const val ACTION_COMPLETE_MEMO = "edu.fjut.schedule.buxiangshangke.ACTION_COMPLETE_MEMO"
        const val EXTRA_MEMO_ID = "memo_id"

        fun updateAllWidgets(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(
                ComponentName(context, MemoCountdownWidgetProvider::class.java)
            )
            for (id in ids) {
                updateSingleWidget(context, mgr, id)
            }
        }

        private fun markMemoCompletedInPrefs(context: Context, targetId: String) {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val raw = prefs.getString("flutter.fjut_memos_v1", null) ?: return
            try {
                val arr = JSONArray(raw)
                var changed = false
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    if (obj.optString("id") == targetId) {
                        obj.put("isDone", true)
                        changed = true
                    }
                }
                if (changed) {
                    prefs.edit().putString("flutter.fjut_memos_v1", arr.toString()).apply()
                }
            } catch (_: Exception) {}
        }

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.memo_countdown_widget)

            // 点击主体打开 App
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                200,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.memo_widget_root, openPending)

            // 点击刷新
            val refreshIntent = Intent(context, MemoCountdownWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            val refreshPending = PendingIntent.getBroadcast(
                context,
                201,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.memo_widget_refresh, refreshPending)

            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val today = LocalDate.now()

            // 1. 解析自定义倒数日
            data class CdEntry(val title: String, val days: Int, val pinned: Boolean)
            val cdList = mutableListOf<CdEntry>()
            val cdRaw = prefs.getString("flutter.fjut_countdowns_v1", null)
            if (!cdRaw.isNullOrEmpty()) {
                try {
                    val arr = JSONArray(cdRaw)
                    for (i in 0 until arr.length()) {
                        val o = arr.getJSONObject(i)
                        val title = o.optString("title", "").trim()
                        val dStr = o.optString("targetDate", "")
                        if (title.isEmpty() || dStr.length < 10) continue
                        val targetDate = LocalDate.parse(dStr.substring(0, 10))
                        val diff = ChronoUnit.DAYS.between(today, targetDate).toInt()
                        if (diff >= 0) {
                            cdList.add(CdEntry(title, diff, o.optBoolean("isPinned", false)))
                        }
                    }
                } catch (_: Exception) {}
            }
            cdList.sortWith(compareByDescending<CdEntry> { it.pinned }.thenBy { it.days })

            if (cdList.isNotEmpty()) {
                val top = cdList.first()
                val dayLabel = if (top.days == 0) "就在今天" else "${top.days}天"
                views.setTextViewText(R.id.memo_widget_countdown, "距${top.title} $dayLabel")
            } else {
                views.setTextViewText(R.id.memo_widget_countdown, "暂无倒数日")
            }

            // 2. 解析未完成待办备忘录
            data class MemoEntry(val id: String, val title: String, val due: String, val pinned: Boolean, val created: Long)
            val pendingMemos = mutableListOf<MemoEntry>()
            val memoRaw = prefs.getString("flutter.fjut_memos_v1", null)
            if (!memoRaw.isNullOrEmpty()) {
                try {
                    val arr = JSONArray(memoRaw)
                    for (i in 0 until arr.length()) {
                        val o = arr.getJSONObject(i)
                        if (o.optBoolean("isDone", false)) continue
                        val title = o.optString("title", "").trim()
                        if (title.isEmpty()) continue
                        pendingMemos.add(
                            MemoEntry(
                                id = o.optString("id", "$i"),
                                title = title,
                                due = o.optString("dueLabel", ""),
                                pinned = o.optBoolean("isPinned", false),
                                created = o.optLong("createdAtMs", 0L)
                            )
                        )
                    }
                } catch (_: Exception) {}
            }
            pendingMemos.sortWith(compareByDescending<MemoEntry> { it.pinned }.thenByDescending { it.created })

            views.setTextViewText(R.id.memo_widget_title, "待办备忘 (${pendingMemos.size})")

            val rowIds = listOf(R.id.memo_row_1, R.id.memo_row_2, R.id.memo_row_3)
            val checkIds = listOf(R.id.memo_check_1, R.id.memo_check_2, R.id.memo_check_3)
            val textIds = listOf(R.id.memo_text_1, R.id.memo_text_2, R.id.memo_text_3)
            val dueIds = listOf(R.id.memo_due_1, R.id.memo_due_2, R.id.memo_due_3)

            if (pendingMemos.isEmpty()) {
                views.setViewVisibility(R.id.memo_widget_empty, View.VISIBLE)
                for (rid in rowIds) views.setViewVisibility(rid, View.GONE)
            } else {
                views.setViewVisibility(R.id.memo_widget_empty, View.GONE)
                for (idx in 0 until 3) {
                    if (idx < pendingMemos.size) {
                        val m = pendingMemos[idx]
                        views.setViewVisibility(rowIds[idx], View.VISIBLE)
                        views.setTextViewText(textIds[idx], m.title)
                        views.setTextViewText(dueIds[idx], m.due)

                        // 点按左侧 ☐ 直接在桌面完成该条待办
                        val checkIntent = Intent(context, MemoCountdownWidgetProvider::class.java).apply {
                            action = ACTION_COMPLETE_MEMO
                            putExtra(EXTRA_MEMO_ID, m.id)
                        }
                        val checkPending = PendingIntent.getBroadcast(
                            context,
                            210 + idx,
                            checkIntent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                        views.setOnClickPendingIntent(checkIds[idx], checkPending)
                    } else {
                        views.setViewVisibility(rowIds[idx], View.GONE)
                    }
                }
            }

            val extraCd = if (cdList.size > 1) {
                val sec = cdList[1]
                "次要日程：距离 ${sec.title} 还有 ${sec.days} 天"
            } else {
                "点左侧方框可直接打勾完成 · 点卡片打开不想上课"
            }
            views.setTextViewText(R.id.memo_widget_footer, extraCd)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
