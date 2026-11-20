package com.readora.app

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.time.ZonedDateTime

class CheckinReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val owner = settings(context).getString(OWNER, null) ?: return
        val now = ZonedDateTime.now()
        if (intent.action == ACTION_REMIND &&
            intent.getLongExtra(EXTRA_TIME, 0) > 0 &&
            CheckinReminderClock.due(now, intent.getLongExtra(EXTRA_DAY, -1),
                settings(context).getString(QUALIFIED_DAY, null))) {
            show(context, owner)
        }
        schedule(context, now)
    }

    companion object {
        const val ACTION_OPEN = "com.readora.app.OPEN_CHECKIN"
        const val OWNER = "owner"

        private const val ACTION_REMIND = "com.readora.app.CHECKIN_REMINDER"
        private const val QUALIFIED_DAY = "qualifiedDay"
        private const val EXTRA_TIME = "time"
        private const val EXTRA_DAY = "day"
        private const val NOTIFICATION_ID = 17028
        private const val CHANNEL_ID = "readora_checkin"

        private fun settings(context: Context) =
            context.getSharedPreferences("readora.checkin.reminder", Context.MODE_PRIVATE)

        fun configure(context: Context, owner: String?, qualifiedDay: String?) {
            val prefs = settings(context)
            val previous = prefs.getString(OWNER, null)
            prefs.edit().putString(OWNER, owner).putString(QUALIFIED_DAY, qualifiedDay).apply()
            val today = ZonedDateTime.now().toLocalDate().toString()
            if (owner == null || previous != owner || qualifiedDay == today) {
                context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
            }
            schedule(context, ZonedDateTime.now())
        }


        private fun alarmIntent(context: Context) =
            Intent(context, CheckinReminderReceiver::class.java).setAction(ACTION_REMIND)

        private fun schedule(context: Context, now: ZonedDateTime) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            if (settings(context).getString(OWNER, null) == null) {
                PendingIntent.getBroadcast(context, NOTIFICATION_ID, alarmIntent(context),
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)?.let {
                    alarms.cancel(it)
                    it.cancel()
                }
                return
            }
            val target = CheckinReminderClock.next(now)
            val millis = target.toInstant().toEpochMilli()
            val intent = alarmIntent(context)
                .putExtra(EXTRA_TIME, millis)
                .putExtra(EXTRA_DAY, target.toLocalDate().toEpochDay())
            val pending = PendingIntent.getBroadcast(context, NOTIFICATION_ID, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
                try {
                    alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, pending)
                    return
                } catch (_: SecurityException) {
                    // Android may revoke exact alarms between the check and scheduling.
                }
            }
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, pending)
        }

        private fun show(context: Context, owner: String) {
            if (Build.VERSION.SDK_INT >= 33 &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
            val notifications = context.getSystemService(NotificationManager::class.java)
            if (!notifications.areNotificationsEnabled()) return
            notifications.createNotificationChannel(NotificationChannel(
                CHANNEL_ID, context.getString(R.string.checkin_reminder_channel),
                NotificationManager.IMPORTANCE_DEFAULT))
            val open = Intent(context, MainActivity::class.java)
                .setAction(ACTION_OPEN)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra(OWNER, owner)
            val tap = PendingIntent.getActivity(context, NOTIFICATION_ID, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            notifications.notify(NOTIFICATION_ID, Notification.Builder(context, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_menu_today)
                .setContentTitle(context.getString(R.string.checkin_reminder_title))
                .setContentText(context.getString(R.string.checkin_reminder_body))
                .setContentIntent(tap)
                .setAutoCancel(true)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .build())
        }
    }
}