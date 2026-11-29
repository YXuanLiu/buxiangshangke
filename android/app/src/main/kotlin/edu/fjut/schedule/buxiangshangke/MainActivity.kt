package edu.fjut.schedule.buxiangshangke

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "edu.fjut.schedule/widget"
        ).setMethodCallHandler { call, result ->
            if (call.method == "updateWidget") {
                CourseAppWidgetProvider.updateAllWidgets(applicationContext)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }
    }
}
