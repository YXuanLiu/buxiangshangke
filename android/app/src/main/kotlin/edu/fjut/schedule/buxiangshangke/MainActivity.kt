package edu.fjut.schedule.buxiangshangke

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
            try {
                when (call.method) {
                    "updateWidget" -> {
                        CourseAppWidgetProvider.updateAllWidgets(applicationContext)
                        MemoCountdownWidgetProvider.updateAllWidgets(applicationContext)
                        result.success(true)
                    }
                    "syncLockscreenCard" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val seedColor = (call.argument<Number>("seedColor")?.toInt()) ?: 0xFF0D9488.toInt()
                        val themeMode = call.argument<String>("themeMode") ?: "system"
                        val isDark = call.argument<Boolean>("isDark") ?: false
                        val leadMinutes = call.argument<Number>("leadMinutes")?.toInt() ?: 15
                        val showNext = call.argument<Boolean>("showNextCourse") ?: true
                        val showProgress = call.argument<Boolean>("showProgress") ?: true
                        val showDayEnd = call.argument<Boolean>("showDayEnd") ?: true
                        val privacy = call.argument<Boolean>("privacyMode") ?: false
                        CourseLiveCardManager.saveConfigAndRefresh(
                            context = applicationContext,
                            enabled = enabled,
                            seedColor = seedColor,
                            themeMode = themeMode,
                            isDark = isDark,
                            leadMinutes = leadMinutes,
                            showNextCourse = showNext,
                            showProgress = showProgress,
                            showDayEnd = showDayEnd,
                            privacyMode = privacy
                        )
                        result.success(true)
                    }
                    "sendLockscreenPreview" -> {
                        val stateKey = call.argument<String>("state") ?: "ongoing"
                        val seedColor = (call.argument<Number>("seedColor")?.toInt()) ?: 0xFF0D9488.toInt()
                        val showNext = call.argument<Boolean>("showNextCourse") ?: true
                        val showProgress = call.argument<Boolean>("showProgress") ?: true
                        val privacy = call.argument<Boolean>("privacyMode") ?: false
                        val ok = CourseLiveCardManager.sendPreviewNotification(
                            context = applicationContext,
                            stateKey = stateKey,
                            seedColor = seedColor,
                            showNextCourse = showNext,
                            showProgress = showProgress,
                            privacyMode = privacy
                        )
                        result.success(ok)
                    }
                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    "syncBgGradeCheck" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val intervalHours = call.argument<Number>("intervalHours")?.toInt() ?: 6
                        GradeBgCheckJobService.configurePeriodicCheck(
                            context = applicationContext,
                            enabled = enabled,
                            intervalHours = intervalHours
                        )
                        result.success(true)
                    }
                    "syncWebViewCookies" -> {
                        GradeBgCheckJobService.syncCookiesSnapshot(applicationContext)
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
                    "installApk" -> {
                        val filePath = call.argument<String>("path")
                        if (filePath.isNullOrEmpty()) {
                            result.error("INVALID_PATH", "安装包路径为空", null)
                            return@setMethodCallHandler
                        }
                        val apkFile = File(filePath)
                        if (!apkFile.exists()) {
                            result.error("NOT_FOUND", "未找到已下载的安装包文件", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val permIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(permIntent)
                            result.success("NEED_PERMISSION")
                            return@setMethodCallHandler
                        }
                        val apkUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            apkFile
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(apkUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success("LAUNCHED")
                    }
                    else -> result.notImplemented()
                }
            } catch (t: Throwable) {
                try {
                    result.success(false)
                } catch (_: Throwable) {}
            }
        }
    }
}
