package com.mindpilot.app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import java.util.Calendar

class PrayerAlarmReceiver : BroadcastReceiver() {
    companion object {
        const val TAG = "PrayerAlarmReceiver"
        const val ACTION_PRAYER_ALARM = "com.mindpilot.app.ACTION_PRAYER_ALARM"
        const val EXTRA_PAYLOAD = "prayer_alarm_payload"
        const val EXTRA_TITLE = "prayer_alarm_title"
        const val EXTRA_BODY = "prayer_alarm_body"
        const val EXTRA_ID = "prayer_alarm_id"
        const val EXTRA_HOUR = "prayer_alarm_hour"
        const val EXTRA_MINUTE = "prayer_alarm_minute"
        const val EXTRA_REPEATING = "prayer_alarm_repeating"
        const val CHANNEL_ID = "task_alarm_channel_v5"

        fun schedule(
            context: Context,
            id: Int,
            triggerAtMillis: Long,
            payload: String,
            title: String,
            body: String,
            hour: Int,
            minute: Int,
            repeating: Boolean,
        ) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                action = ACTION_PRAYER_ALARM
                putExtra(EXTRA_ID, id)
                putExtra(EXTRA_PAYLOAD, payload)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
                putExtra(EXTRA_HOUR, hour)
                putExtra(EXTRA_MINUTE, minute)
                putExtra(EXTRA_REPEATING, repeating)
            }

            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val pendingIntent = PendingIntent.getBroadcast(context, id, intent, flags)

            val showIntent = Intent(context, MainActivity::class.java).apply {
                action = ACTION_PRAYER_ALARM
                putExtra(EXTRA_PAYLOAD, payload)
                this.flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val showPendingIntent = PendingIntent.getActivity(context, id + 1000, showIntent, flags)

            try {
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerAtMillis, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
                Log.i(TAG, "Scheduled native alarmClock id=$id at $triggerAtMillis payload=$payload")
            } catch (e: Exception) {
                Log.e(TAG, "setAlarmClock failed, falling back to setExactAndAllowWhileIdle: ${e.message}")
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        alarmManager.setExactAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAtMillis,
                            pendingIntent,
                        )
                    } else {
                        alarmManager.setExact(
                            AlarmManager.RTC_WAKEUP,
                            triggerAtMillis,
                            pendingIntent,
                        )
                    }
                } catch (ex: Exception) {
                    Log.e(TAG, "Fallback exact alarm failed: ${ex.message}")
                }
            }
        }

        fun cancel(context: Context, id: Int) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                action = ACTION_PRAYER_ALARM
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val pendingIntent = PendingIntent.getBroadcast(context, id, intent, flags)
            alarmManager.cancel(pendingIntent)
            Log.i(TAG, "Cancelled native prayer alarm id=$id")
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, 10)
        val payload = intent.getStringExtra(EXTRA_PAYLOAD) ?: "prayer_alarm_morning"
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "Prayer Time 🙏"
        val body = intent.getStringExtra(EXTRA_BODY) ?: "Open MindPilot to begin your spoken prayer."
        val hour = intent.getIntExtra(EXTRA_HOUR, -1)
        val minute = intent.getIntExtra(EXTRA_MINUTE, -1)
        val repeating = intent.getBooleanExtra(EXTRA_REPEATING, false)

        Log.i(TAG, "onReceive prayer alarm id=$id payload=$payload repeating=$repeating")

        // Wake the screen briefly
        try {
            val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            @Suppress("DEPRECATION")
            val wakeLock = powerManager.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                    PowerManager.ACQUIRE_CAUSES_WAKEUP or
                    PowerManager.ON_AFTER_RELEASE,
                "mindpilot:PrayerAlarmWakeLock",
            )
            wakeLock.acquire(10_000L)
        } catch (e: Exception) {
            Log.w(TAG, "WakeLock failed: ${e.message}")
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_PRAYER_ALARM
            putExtra(EXTRA_PAYLOAD, payload)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
        }

        // 1. Post high-priority alarm notification with fullScreenIntent + alarm sound
        try {
            showAlarmNotification(context, id, title, body, launchIntent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to post alarm notification: ${e.message}")
        }

        // 2. Directly launch MainActivity (works when SYSTEM_ALERT_WINDOW / fullScreen is allowed)
        try {
            context.startActivity(launchIntent)
            Log.i(TAG, "Called startActivity for prayer alarm payload=$payload")
        } catch (e: Exception) {
            Log.e(TAG, "Direct startActivity failed: ${e.message}")
        }

        // 3. Reschedule next day if repeating
        if (repeating && hour in 0..23 && minute in 0..59) {
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_YEAR, 1)
            }
            schedule(
                context = context,
                id = id,
                triggerAtMillis = next.timeInMillis,
                payload = payload,
                title = title,
                body = body,
                hour = hour,
                minute = minute,
                repeating = true,
            )
        }
    }

    private fun showAlarmNotification(
        context: Context,
        id: Int,
        title: String,
        body: String,
        launchIntent: Intent,
    ) {
        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val alarmSound = Uri.parse("android.resource://${context.packageName}/raw/alarm")

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (notificationManager.getNotificationChannel(CHANNEL_ID) == null) {
                val audioAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Task Alarms",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Alarms for scheduled tasks and daily prayers"
                    setSound(alarmSound, audioAttributes)
                    enableVibration(true)
                }
                notificationManager.createNotificationChannel(channel)
            }
        }

        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val fullScreenPendingIntent = PendingIntent.getActivity(
            context,
            id + 2000,
            launchIntent,
            flags,
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setSound(alarmSound)
            .setContentIntent(fullScreenPendingIntent)
            .setFullScreenIntent(fullScreenPendingIntent, true)
            .build()

        notificationManager.notify(id, notification)
    }
}
