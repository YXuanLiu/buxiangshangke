package edu.fjut.schedule.buxiangshangke

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private val ICON_ALIASES = mapOf(
            "icon_default" to ".IconDefault",
            "icon_pout" to ".IconPout",
            "icon_sleepy" to ".IconSleepy",
            "icon_tower" to ".IconTower",
            "icon_calendar" to ".IconCalendar",
            "icon_aurora" to ".IconAurora"
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "edu.fjut.schedule/widget"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    CourseAppWidgetProvider.updateAllWidgets(applicationContext)
                    result.success(true)
                }
                "setLauncherIcon" -> {
                    val key = call.argument<String>("key") ?: "icon_default"
                    val targetSuffix = ICON_ALIASES[key] ?: ".IconDefault"
                    val pm = applicationContext.packageManager
                    val pkg = applicationContext.packageName
                    for ((_, suffix) in ICON_ALIASES) {
                        val state = if (suffix == targetSuffix) {
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                        } else {
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        }
                        pm.setComponentEnabledSetting(
                            ComponentName(pkg, "$pkg$suffix"),
                            state,
                            PackageManager.DONT_KILL_APP
                        )
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
