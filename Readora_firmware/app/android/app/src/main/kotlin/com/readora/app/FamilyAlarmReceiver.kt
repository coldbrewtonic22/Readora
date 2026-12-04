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
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.time.ZonedDateTime

class FamilyAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION) {
            reschedule(context)
            return
        }
        val id = intent.data?.lastPathSegment ?: return
        val entries = entries(context)
        val item = (0 until entries.length()).map { entries.getJSONObject(it) }
            .firstOrNull { it.getString("id") == id } ?: return
        if (notificationsAllowed(context)) {
            val manager = context.getSystemService(NotificationManager::class.java)
            val name = context.getString(R.string.readora_family_alarm_title)
            manager.createNotificationChannel(NotificationChannel(CHANNEL, name, NotificationManager.IMPORTANCE_DEFAULT))
            val open = PendingIntent.getActivity(
                context, 0, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val notification = Notification.Builder(context, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(name)
                .setContentText(item.getString("text"))
                .setStyle(Notification.BigTextStyle().bigText(item.getString("text")))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            manager.notify(id, 0, notification)
        }
        schedule(context, item)
    }

    companion object {
        private const val ACTION = "com.readora.app.FAMILY_ALARM"
        private const val CHANNEL = "readora_family_alarms"
        private const val PREFS = "readora_family_alarms"

        private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        private fun entries(context: Context) = JSONArray(prefs(context).getString("items", "[]"))

        fun notificationsAllowed(context: Context): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            return manager.areNotificationsEnabled() &&
                (Build.VERSION.SDK_INT < 33 ||
                    context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
        }

        fun exactAllowed(context: Context): Boolean =
            Build.VERSION.SDK_INT < 31 || context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

        fun setOwner(context: Context, owner: String?) {
            if (prefs(context).getString("owner", null) == owner) return
            cancelExisting(context)
            prefs(context).edit().clear().putString("owner", owner).apply()
        }

        fun apply(context: Context, owner: String, rows: List<Map<String, Any?>>): Map<String, Boolean> {
            if (prefs(context).getString("owner", null) != owner) return mapOf("notifications" to false, "exact" to false)
            val items = JSONArray()
            for (row in rows) {
                val id = row["id"] as? String ?: continue
                val hour = row["hour"] as? Int ?: continue
                val minute = row["minute"] as? Int ?: continue
                val days = row["days"] as? Int ?: continue
                val text = row["text"] as? String ?: continue
                if (!id.matches(Regex("[A-Za-z0-9]{20}")) || hour !in 0..23 ||
                    minute !in 0..59 || days !in 1..127 || text.isBlank() || text.length > 160) continue
                items.put(JSONObject(mapOf("id" to id, "hour" to hour, "minute" to minute, "days" to days, "text" to text)))
            }
            cancelExisting(context)
            prefs(context).edit().putString("items", items.toString()).apply()
            reschedule(context)
            return mapOf(
                "notifications" to notificationsAllowed(context),
                "exact" to exactAllowed(context),
            )
        }

        private fun cancelExisting(context: Context) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            val old = entries(context)
            for (index in 0 until old.length()) {
                val id = old.getJSONObject(index).getString("id")
                alarms.cancel(pending(context, id))
            }
        }

        private fun reschedule(context: Context) {
            val items = entries(context)
            for (index in 0 until items.length()) schedule(context, items.getJSONObject(index))
        }

        private fun pending(context: Context, id: String): PendingIntent {
            val intent = Intent(context, FamilyAlarmReceiver::class.java).apply {
                action = ACTION
                data = Uri.Builder().scheme("readora").authority("family-alarm").appendPath(id).build()
            }
            return PendingIntent.getBroadcast(
                context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun schedule(context: Context, item: JSONObject) {
            val now = ZonedDateTime.now()
            val days = item.getInt("days")
            val alarmAt = (0L..7L).asSequence().map {
                now.plusDays(it).withHour(item.getInt("hour")).withMinute(item.getInt("minute"))
                    .withSecond(0).withNano(0)
            }.firstOrNull { candidate ->
                candidate.isAfter(now) && days and (1 shl (candidate.dayOfWeek.value - 1)) != 0
            } ?: return
            val alarms = context.getSystemService(AlarmManager::class.java)
            val trigger = alarmAt.toInstant().toEpochMilli()
            val intent = pending(context, item.getString("id"))
            if (exactAllowed(context)) {
                try {
                    alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, intent)
                    return
                } catch (_: SecurityException) {
                    // The user may revoke access between inspection and scheduling.
                }
            }
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, intent)
        }
    }
}
