package dev.sofluffy.otter

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.content.pm.PackageInstaller.SessionParams
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Has Android install Otter's new version over this one. Android asks the
 * person, first for the right to install apps if Otter hasn't got it, and
 * refuses an APK signed with another key.
 */
object Updates {
    private const val STATUS = "dev.sofluffy.otter.UPDATE_STATUS"

    private class Asked(val result: MethodChannel.Result) {
        var session = 0
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var asked: Asked? = null
    private var receiver: BroadcastReceiver? = null

    /** [open] shows Android's prompt. [result] hears how it ended. */
    fun install(activity: Context, apk: File, open: (Intent) -> Unit, result: MethodChannel.Result) {
        val context = activity.applicationContext
        finish(context, "cancelled")
        val mine = Asked(result)
        asked = mine
        listen(context, open)
        // Android keeps a copy of the file, which takes a moment.
        worker.execute {
            val installer = context.packageManager.packageInstaller
            try {
                // One the person left unanswered isn't of use any more.
                for (old in installer.mySessions) installer.abandonSession(old.sessionId)
                val id = write(context, installer, apk)
                main.post {
                    if (asked === mine) {
                        mine.session = id
                        commit(context, installer, id)
                    }
                }
            } catch (_: IOException) {
                val full = context.filesDir.usableSpace < apk.length()
                main.post { if (asked === mine) finish(context, if (full) "space" else "failed") }
            } catch (_: RuntimeException) {
                main.post { if (asked === mine) finish(context, "failed") }
            }
        }
    }

    private fun write(context: Context, installer: PackageInstaller, apk: File): Int {
        val params = SessionParams(SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(context.packageName)
        params.setSize(apk.length())
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            session.openWrite("otter.apk", 0, apk.length()).use { out ->
                apk.inputStream().use { it.copyTo(out) }
                session.fsync(out)
            }
        }
        return id
    }

    private fun commit(context: Context, installer: PackageInstaller, id: Int) {
        // Android fills in how it went, so it has to be able to change it.
        val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        val status = PendingIntent.getBroadcast(
            context,
            id,
            Intent(STATUS).setPackage(context.packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or mutable,
        )
        try {
            installer.openSession(id).use { it.commit(status.intentSender) }
        } catch (_: IOException) {
            finish(context, "failed")
        } catch (_: RuntimeException) {
            finish(context, "failed")
        }
    }

    private fun listen(context: Context, open: (Intent) -> Unit) {
        val listener = object : BroadcastReceiver() {
            override fun onReceive(from: Context, intent: Intent) {
                if (intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, 0) != asked?.session) return
                when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
                    PackageInstaller.STATUS_PENDING_USER_ACTION -> try {
                        prompt(intent)?.let(open)
                    } catch (_: RuntimeException) {
                        finish(context, "failed")
                    }
                    PackageInstaller.STATUS_SUCCESS -> finish(context, "installed")
                    PackageInstaller.STATUS_FAILURE_ABORTED -> finish(context, "cancelled")
                    PackageInstaller.STATUS_FAILURE_STORAGE -> finish(context, "space")
                    else -> finish(context, "failed")
                }
            }
        }
        receiver = listener
        ContextCompat.registerReceiver(
            context,
            listener,
            IntentFilter(STATUS),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
    }

    private fun prompt(intent: Intent): Intent? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_INTENT)
        }

    private fun finish(context: Context, outcome: String) {
        receiver?.let(context::unregisterReceiver)
        receiver = null
        asked?.result?.success(outcome)
        asked = null
    }
}
