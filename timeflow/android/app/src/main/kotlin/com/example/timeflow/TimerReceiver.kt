package com.example.timeflow

import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.*

class TimerReceiver : BroadcastReceiver() {
    companion object {
        private const val ID = 731
        private const val LEGACY_CHANNEL = "tracking"
        private const val CHANNEL = "stopwatch_v2"
        private const val PERMISSION = "android.permission.POST_NOTIFICATIONS"
        private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        var live: MethodChannel? = null

        fun show(context: Context, data: Map<String, Any?>?) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (data == null) {
                manager.cancel(ID)
                return
            }

            if (Build.VERSION.SDK_INT >= 33 &&
                context.checkSelfPermission(PERMISSION) != PackageManager.PERMISSION_GRANTED
            ) {
                val prefs = context.getSharedPreferences(LEGACY_CHANNEL, Context.MODE_PRIVATE)
                if (context is Activity && data["ask"] == true && !prefs.getBoolean("asked", false)) {
                    prefs.edit().putBoolean("asked", true).apply()
                    context.requestPermissions(arrayOf(PERMISSION), ID)
                }
                return
            }

            val builder = if (Build.VERSION.SDK_INT >= 26) {
                // Android cannot raise an existing channel's importance. Keep user
                // overrides, including disabled notifications, on the original channel.
                val previous = manager.getNotificationChannel(LEGACY_CHANNEL)
                val customized = previous != null && (
                    previous.importance != NotificationManager.IMPORTANCE_LOW ||
                        previous.lockscreenVisibility in Notification.VISIBILITY_SECRET..Notification.VISIBILITY_PUBLIC ||
                        (Build.VERSION.SDK_INT >= 29 && previous.hasUserSetImportance())
                    )
                val channel = if (customized) LEGACY_CHANNEL else CHANNEL
                if (channel == CHANNEL && manager.getNotificationChannel(channel) == null) {
                    // Low importance notifications can be hidden on the lock screen.
                    val stopwatch = NotificationChannel(
                        channel, "Stopwatch", NotificationManager.IMPORTANCE_DEFAULT
                    ).apply {
                        setSound(null, null)
                        enableVibration(false)
                    }
                    manager.createNotificationChannel(stopwatch)
                }
                Notification.Builder(context, channel)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context).setPriority(Notification.PRIORITY_DEFAULT)
            }

            val running = data["status"] == "running"
            val elapsed = (data["elapsed"] as Number).toLong()
            val seconds = elapsed / 1000
            val open = Intent(context, MainActivity::class.java)
                .setAction("timeflow.open").addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)

            builder.setSmallIcon(R.drawable.ic_timer)
                .setCategory(Notification.CATEGORY_STOPWATCH)
                .setContentTitle(data["name"] as String)
                .setContentText(
                    if (running) "Running" else
                        String.format(
                            Locale.ROOT,
                            "Paused · %02d:%02d:%02d",
                            seconds / 3600,
                            seconds / 60 % 60,
                            seconds % 60
                        )
                )
                .setWhen(System.currentTimeMillis() - elapsed)
                .setShowWhen(running).setUsesChronometer(running)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setOngoing(true).setOnlyAlertOnce(true)
                .setContentIntent(PendingIntent.getActivity(context, ID, open, FLAGS))

            for (action in listOf(if (running) "Pause" else "Resume", "Stop")) {
                val intent = Intent(context, TimerReceiver::class.java).setAction(action)
                    .putExtra("start", data["start"] as String)
                    .putExtra("name", data["name"] as String)
                    .putExtra("status", data["status"] as String)

                val pending = PendingIntent.getBroadcast(context, ID, intent, FLAGS)

                @Suppress("DEPRECATION")
                builder.addAction(R.drawable.ic_timer, action, pending)
            }

            manager.notify(ID, builder.build())
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val start = intent.getStringExtra("start") ?: return
        val status = intent.getStringExtra("status") ?: return

        live?.let {
            it.invokeMethod(action, mapOf("start" to start, "status" to status))
            return
        }

        // Without a Flutter engine, update the legacy SharedPreferences session directly.
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val key = "flutter.active_stopwatch_session_v1"
        val session = runCatching { JSONObject(prefs.getString(key, null) ?: return) }.getOrNull() ?: return

        if (session.optString("startedAt") != start || session.optString("status") != status) return

        val next = when (action) {
            "Pause" -> "paused"
            "Resume" -> "running"
            "Stop" -> "stopped"
            else -> return
        }

        val now = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US).format(Date())
        val ticks = SystemClock.elapsedRealtime() * 1000
        val anchor = "lastResumedElapsedRealtimeMicroseconds"
        var total = session.optLong("accumulatedMicroseconds")

        if (status == "running") {
            if (session.isNull(anchor)) return
            total += (ticks - session.getLong(anchor)).coerceAtLeast(0)
        }

        val boot = runCatching {
            Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT)
        }.getOrNull()

        session.put("status", next).put("accumulatedMicroseconds", total)
            .put("endedAt", now.takeIf { next == "stopped" })
            .put("lastResumedAt", now.takeIf { next == "running" })
            .put(anchor, ticks.takeIf { next == "running" })
            .put("bootCount", boot.takeIf { next == "running" })

        prefs.edit().putString(key, session.toString()).apply()

        show(
            context, if (next == "stopped") null else mapOf(
                "status" to next, "name" to (intent.getStringExtra("name") ?: "TimeFlow"),
                "start" to start, "elapsed" to total / 1000
            )
        )
    }
}
