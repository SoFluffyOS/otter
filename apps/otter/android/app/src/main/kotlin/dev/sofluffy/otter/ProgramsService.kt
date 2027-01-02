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

/**
 * Keeps what runs in Otter going while the person is in another app: commands
 * in the Terminal, and Linux and Windows programs. Android freezes an app's
 * processes about a minute after it's left, and ends them when it wants the
 * memory, unless the app shows a notification. This one is there only while
 * the person is away.
 *
 * With the screen off the phone sleeps, and programs with it, until the
 * person asks in the notification to keep it awake.
 */
class ProgramsService : Service() {
    /** What the notification says, in the person's language. */
    class Words(
        val channel: String,
        val title: String,
        val body: String,
        val stayAwake: String,
        val awakeBody: String,
        val sleep: String,
    )

    private var awake: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val notification = notification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(ID, notification)
            }
        } catch (_: RuntimeException) {
            // Otter was in the background for too long already.
            stopSelf()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when {
            // The person may have come back before the service came up.
            !wanted -> stopSelf()
            intent?.action == STAY_AWAKE -> stayAwake(true)
            intent?.action == SLEEP -> stayAwake(false)
        }
        return START_NOT_STICKY
    }

    private fun stayAwake(on: Boolean) {
        awake?.release()
        awake = if (!on) null else getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "otter:programs")
            .apply { acquire() }
        getSystemService(NotificationManager::class.java).notify(ID, notification())
    }

    private fun notification(): Notification {
        val words = words
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL, words?.channel ?: "Otter", NotificationManager.IMPORTANCE_LOW),
        )
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val on = awake != null
        val change = PendingIntent.getService(
            this,
            0,
            Intent(this, ProgramsService::class.java).setAction(if (on) SLEEP else STAY_AWAKE),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(words?.title)
            .setContentText(if (on) words?.awakeBody else words?.body)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .addAction(
                Notification.Action.Builder(null, if (on) words?.sleep else words?.stayAwake, change).build(),
            )
            .build()
    }

    // Otter was swiped away, and its programs end with it.
    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    override fun onDestroy() {
        running = false
        awake?.release()
        super.onDestroy()
    }

    companion object {
        private const val ID = 3
        private const val CHANNEL = "programs"
        private const val STAY_AWAKE = "dev.sofluffy.otter.STAY_AWAKE"
        private const val SLEEP = "dev.sofluffy.otter.SLEEP"

        // All on the main thread, as services and channels are.
        private var wanted = false
        private var running = false
        private var words: Words? = null

        fun show(context: Context, words: Words) {
            // Android stops no app in the background before 8.
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            this.words = words
            wanted = true
            if (running) return
            try {
                context.startForegroundService(Intent(context, ProgramsService::class.java))
                running = true
            } catch (_: IllegalStateException) {
                // Left too long ago: Android starts none from the background.
            }
        }

        fun hide(context: Context) {
            wanted = false
            if (!running) return
            try {
                // Not stopService: one that hasn't come up yet has to first.
                context.startService(Intent(context, ProgramsService::class.java))
            } catch (_: IllegalStateException) {
                context.stopService(Intent(context, ProgramsService::class.java))
            }
        }
    }
}
