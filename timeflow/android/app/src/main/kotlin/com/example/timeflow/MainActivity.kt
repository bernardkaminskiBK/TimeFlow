package com.example.timeflow

import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var timerChannel: MethodChannel

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (TimerReceiver.live === timerChannel) TimerReceiver.live = null
        timerChannel.setMethodCallHandler(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        if (intent.action == "timeflow.open") timerChannel.invokeMethod("open", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        timerChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "timeflow/timer")
        timerChannel.setMethodCallHandler { call, result ->
            if (call.method == "show") {
                TimerReceiver.live = timerChannel
                TimerReceiver.show(this, call.arguments())
                result.success(null)
            } else result.notImplemented()
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "timeflow/screen_awake",
        ).setMethodCallHandler { call, result ->
            if (call.method != "setEnabled") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val enabled = call.arguments as? Boolean
            if (enabled == null) {
                result.error("invalid_argument", "Expected a boolean value", null)
                return@setMethodCallHandler
            }

            if (enabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
            result.success(null)
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "timeflow/session_clock",
        ).setMethodCallHandler { call, result ->
            if (call.method != "getSnapshot") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val bootCount = runCatching {
                Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT)
            }.getOrNull()
            result.success(
                mapOf(
                    "elapsedRealtimeMillis" to SystemClock.elapsedRealtime(),
                    "bootCount" to bootCount,
                ),
            )
        }
    }
}
