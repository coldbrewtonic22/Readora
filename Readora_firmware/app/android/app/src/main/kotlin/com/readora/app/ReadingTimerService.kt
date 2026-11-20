package com.readora.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import java.util.UUID

class ReadingTimerService : Service() {
    companion object {
        const val ACTION_FINISH = "com.readora.app.action.FINISH_READING"
        const val EXTRA_SESSION = "sessionId"
        const val EXTRA_TOKEN = "readingNotificationToken"
        private const val ACTION_TOGGLE = "com.readora.app.action.TOGGLE_READING"
        private const val CHANNEL = "readora.reading"
        private const val NOTIFICATION_ID = 1682

        var onToggle: ((String) -> Unit)? = null
        private var sessionId: String? = null
        private var token: String? = null

        val running: Boolean get() = sessionId != null

        fun sessionFrom(intent: Intent?): String? {
            val id = intent?.getStringExtra(EXTRA_SESSION)
            return id?.takeIf { it == sessionId && token != null && intent.getStringExtra(EXTRA_TOKEN) == token }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_TOGGLE) {
            sessionFrom(intent)?.let { onToggle?.invoke(it) }
            if (!running) stopSelf(startId)
            return START_NOT_STICKY
        }
        val id = intent?.getStringExtra(EXTRA_SESSION)
        if (id.isNullOrBlank()) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        if (id != sessionId) {
            sessionId = id
            token = UUID.randomUUID().toString()
        }
        val notification = buildNotification(
            id,
            intent.getStringExtra("bookTitle").orEmpty(),
            intent.getLongExtra("seconds", 0),
            intent.getBooleanExtra("paused", false),
        )
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        return START_NOT_STICKY
    }

    private fun buildNotification(id: String, title: String, seconds: Long, paused: Boolean): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.reading_timer_channel), NotificationManager.IMPORTANCE_LOW),
        )
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), flags)
        val end = PendingIntent.getActivity(this, 1, action(Intent(this, MainActivity::class.java), id, ACTION_FINISH)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), flags)
        val toggle = PendingIntent.getService(this, 2, action(Intent(this, ReadingTimerService::class.java), id, ACTION_TOGGLE), flags)
        val builder = Notification.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_menu_recent_history)
            .setContentTitle(title)
            .setContentText(getString(if (paused) R.string.reading_timer_paused else R.string.reading_timer_running))
            .setWhen(System.currentTimeMillis() - seconds * 1000)
            .setUsesChronometer(!paused)
            .setShowWhen(!paused)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(Notification.Action.Builder(null, getString(if (paused) R.string.reading_timer_resume else R.string.reading_timer_pause), toggle).build())
            .addAction(Notification.Action.Builder(null, getString(R.string.reading_timer_finish), end).build())
        if (paused) {
            val elapsed = "%d:%02d".format(seconds / 60, seconds % 60)
            builder.setSubText(elapsed)
        }
        return builder.build()
    }

    private fun action(intent: Intent, id: String, event: String) = intent
        .setAction(event)
        .putExtra(EXTRA_SESSION, id)
        .putExtra(EXTRA_TOKEN, token)

    override fun onDestroy() {
        sessionId = null
        token = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
