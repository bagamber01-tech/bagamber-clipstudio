package com.bagamber.clipstudio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/** Foreground dataSync service keeping bulk downloads and clip renders alive on Android. */
class DownloadForegroundService : Service() {
    override fun onCreate() {
        super.onCreate()
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP_ALL -> {
                onStopAllRequested?.invoke()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_STOP_IDLE -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            else -> {
                val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Bagamber ClipStudio"
                val text = intent?.getStringExtra(EXTRA_TEXT) ?: "Working in background..."
                val pct = intent?.getIntExtra(EXTRA_PCT, -1) ?: -1
                val active = intent?.getIntExtra(EXTRA_ACTIVE, 0) ?: 0
                if (active <= 0 && intent?.action == ACTION_UPDATE) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                    return START_NOT_STICKY
                }
                startForeground(NOTIF_ID, buildNotification(title, text, pct))
                return START_STICKY
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Downloads & Clip Renders",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "Shows background progress for bulk video downloads and clips."
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(title: String, text: String, pct: Int): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            100,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val stopIntent = Intent(this, DownloadForegroundService::class.java).apply {
            action = ACTION_STOP_ALL
        }
        val stopPending = PendingIntent.getService(
            this,
            101,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(openPending)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(100, pct.coerceIn(0, 100), pct < 0)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Stop All", stopPending)
            .build()
    }

    companion object {
        const val CHANNEL_ID = "bagamber_clipstudio_sync"
        const val NOTIF_ID = 4201
        const val ACTION_UPDATE = "com.bagamber.clipstudio.ACTION_UPDATE"
        const val ACTION_STOP_ALL = "com.bagamber.clipstudio.ACTION_STOP_ALL"
        const val ACTION_STOP_IDLE = "com.bagamber.clipstudio.ACTION_STOP_IDLE"
        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT = "text"
        const val EXTRA_PCT = "pct"
        const val EXTRA_ACTIVE = "active"

        @Volatile
        var onStopAllRequested: (() -> Unit)? = null
    }
}
