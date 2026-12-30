package com.mindpilot.app

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.mindpilot.app/permissions"
    private val PRAYER_ALARM_CHANNEL = "com.mindpilot.app/prayer_alarm"

    private var prayerAlarmChannel: MethodChannel? = null
    private var initialPrayerPayload: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        extractPrayerPayload(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractPrayerPayload(intent)
        if (payload != null) {
            prayerAlarmChannel?.invokeMethod("onPrayerAlarmTriggered", payload)
            initialPrayerPayload = null
        }
    }

    private fun extractPrayerPayload(intent: Intent?): String? {
        if (intent == null) return null
        val payload = intent.getStringExtra(PrayerAlarmReceiver.EXTRA_PAYLOAD)
        if (!payload.isNullOrEmpty()) {
            initialPrayerPayload = payload
            intent.removeExtra(PrayerAlarmReceiver.EXTRA_PAYLOAD)
            return payload
        }
        return null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        prayerAlarmChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PRAYER_ALARM_CHANNEL,
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedulePrayerAlarm" -> {
                        val id = call.argument<Int>("id") ?: 10
                        val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                            ?: (System.currentTimeMillis() + 5000L)
                        val payload = call.argument<String>("payload") ?: "prayer_alarm_morning"
                        val title = call.argument<String>("title") ?: "Prayer Time 🙏"
                        val body = call.argument<String>("body")
                            ?: "Open MindPilot to begin your spoken prayer."
                        val hour = call.argument<Int>("hour") ?: -1
                        val minute = call.argument<Int>("minute") ?: -1
                        val repeating = call.argument<Boolean>("repeating") ?: false

                        PrayerAlarmReceiver.schedule(
                            context = applicationContext,
                            id = id,
                            triggerAtMillis = triggerAtMillis,
                            payload = payload,
                            title = title,
                            body = body,
                            hour = hour,
                            minute = minute,
                            repeating = repeating,
                        )
                        result.success(true)
                    }
                    "cancelPrayerAlarm" -> {
                        val id = call.argument<Int>("id") ?: 10
                        PrayerAlarmReceiver.cancel(applicationContext, id)
                        result.success(true)
                    }
                    "getInitialPrayerPayload" -> {
                        val payload = initialPrayerPayload
                        initialPrayerPayload = null
                        result.success(payload)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "canUseFullScreenIntent" -> {
                    if (Build.VERSION.SDK_INT >= 34) {
                        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        result.success(notificationManager.canUseFullScreenIntent())
                    } else {
                        result.success(true)
                    }
                }
                "openFullScreenIntentSettings" -> {
                    if (Build.VERSION.SDK_INT >= 34) {
                        try {
                            val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                            intent.data = Uri.fromParts("package", packageName, null)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                intent.data = Uri.fromParts("package", packageName, null)
                                startActivity(intent)
                                result.success(true)
                            } catch (ex: Exception) {
                                result.error("ERROR", ex.message, null)
                            }
                        }
                    } else {
                        result.success(false)
                    }
                }
                "canDrawOverlays" -> {
                    result.success(Settings.canDrawOverlays(this))
                }
                "openOverlaySettings" -> {
                    try {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                            startActivity(intent)
                            result.success(true)
                        } catch (ex: Exception) {
                            result.error("ERROR", ex.message, null)
                        }
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
