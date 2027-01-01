package dev.sofluffy.otter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Lets a Linux program go on hearing the microphone, such as during a call,
 * while the person is in another app, with a notification that says so.
 * [MicrophonePipe] does the recording.
 */
class MicrophoneService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val notification = notification(this)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            } else {
                startForeground(ID, notification)
            }
        } catch (_: SecurityException) {
            // The permission went, or Otter did to the background, in between.
            stopSelf()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // The program may have stopped before the service came up.
        if (!wanted) stopSelf()
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    override fun onDestroy() {
        running = false
        super.onDestroy()
    }

    companion object {
        private const val ID = 2
        private const val CHANNEL = "microphone"

        // All on the main thread, as services and channels are.
        private var wanted = false
        private var running = false
        private var channel = ""
        private var title = ""

        fun show(context: Context, channel: String, title: String) {
            // Android silences no app in the background before 9.
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
            this.channel = channel
            this.title = title
            wanted = true
            if (running) return
            try {
                context.startForegroundService(Intent(context, MicrophoneService::class.java))
                running = true
            } catch (_: IllegalStateException) {
                // Not from the background, where Android gives no sound
                // either.
            }
        }

        fun hide(context: Context) {
            wanted = false
            if (!running) return
            try {
                // Not stopService: one that hasn't come up yet has to first.
                context.startService(Intent(context, MicrophoneService::class.java))
            } catch (_: IllegalStateException) {
                context.stopService(Intent(context, MicrophoneService::class.java))
            }
        }

        private fun notification(context: Context): Notification {
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .setAction(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_LAUNCHER)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE,
            )
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, channel, NotificationManager.IMPORTANCE_LOW),
            )
            return Notification.Builder(context, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                .setContentTitle(title)
                .setContentIntent(open)
                .setOngoing(true)
                .build()
        }
    }
}
