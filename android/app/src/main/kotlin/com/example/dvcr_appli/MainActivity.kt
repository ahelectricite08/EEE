package com.example.dvcr_appli

import android.app.ActivityManager
import com.example.live_activities.LiveActivityManagerHolder
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        val liveManager = DvcrLiveActivityManager(this)
        liveManager.ensureNotificationChannel()
        LiveActivityManagerHolder.instance = liveManager
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "fr.dvcr.app/live_score_card",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    @Suppress("UNCHECKED_CAST")
                    val data = call.arguments as? Map<String, Any?>
                    if (data == null) {
                        result.success(false)
                    } else {
                        result.success(DvcrLiveScoreNotifier.show(this, data))
                    }
                }
                "dismiss" -> {
                    DvcrLiveScoreNotifier.dismiss(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dvcr/device",
        ).setMethodCallHandler { call, result ->
            if (call.method == "runtimeProfile") {
                val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
                val info = ActivityManager.MemoryInfo()
                am.getMemoryInfo(info)
                val low = am.isLowRamDevice || am.memoryClass <= 192
                result.success(
                    hashMapOf(
                        "lowRam" to low,
                        "memoryClass" to am.memoryClass,
                        "availMem" to info.availMem,
                        "totalMem" to info.totalMem,
                    ),
                )
            } else {
                result.notImplemented()
            }
        }
    }
}
