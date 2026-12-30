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
import android.os.PowerManager
import java.util.concurrent.TimeUnit

/**
 * Keeps Otter running while it installs Debian or Windows and the person is
 * in another app or the screen is off, with a notification that shows how far
 * it is. The install itself is Dart's: this only keeps the process awake.
 */
class InstallService : Service() {
    private var awake: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val notification = notification(this)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(ID, notification)
        }
        awake = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "otter:install")
            .apply {
                setReferenceCounted(false)
                acquire(TimeUnit.HOURS.toMillis(6))
            }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // It may have ended before the service came up.
        if (!wanted) stopSelf()
        return START_NOT_STICKY
    }

    // Otter was swiped away, which ends the install. The next one goes on
    // from what was downloaded.
    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    // Android gives such a service six hours a day.
    override fun onTimeout(startId: Int, fgsType: Int) {
        spent = true
        stopSelf()
    }

    override fun onDestroy() {
        running = false
        awake?.release()
        super.onDestroy()
    }

    companion object {
        private const val ID = 1
        private const val CHANNEL = "installs"

        // All on the main thread, as services and channels are.
        private var wanted = false
        private var running = false
        private var spent = false
        private var channel = ""
        private var title = ""
        private var percent: Int? = null

        fun show(context: Context, channel: String, title: String, percent: Int?) {
            // Android stops no app in the background before 8.
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || spent) return
            this.channel = channel
            this.title = title
            this.percent = percent
            wanted = true
            if (running) {
                context.getSystemService(NotificationManager::class.java).notify(ID, notification(context))
                return
            }
            try {
                context.startForegroundService(Intent(context, InstallService::class.java))
                running = true
            } catch (_: IllegalStateException) {
                // Not from the background. The next step tries again.
            }
        }

        fun hide(context: Context) {
            wanted = false
            spent = false
            if (!running) return
            try {
                // Not stopService: one that hasn't come up yet has to first.
                context.startService(Intent(context, InstallService::class.java))
            } catch (_: IllegalStateException) {
                context.stopService(Intent(context, InstallService::class.java))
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
                .setSmallIcon(android.R.drawable.stat_sys_download)
                .setContentTitle(title)
                .setProgress(100, percent ?: 0, percent == null)
                .setContentIntent(open)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .build()
        }
    }
}
