package dev.sofluffy.otter.apps

import android.content.ComponentName
import android.content.Context
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.os.Build
import android.os.IBinder
import dev.sofluffy.otter.DesktopChannels
import dev.sofluffy.otter.onPhone
import rikka.shizuku.Shizuku

/**
 * Starts the helper without a computer, through Shizuku: an app that has the
 * rights of `adb shell` and lends them to apps the person allows. Used on the
 * main thread.
 */
class AppsStarter(private val context: Context, private val onChanged: (String) -> Unit) {
    private val came = Shizuku.OnBinderReceivedListener { changed() }
    private val went = Shizuku.OnBinderDeadListener { changed() }
    private val answered = Shizuku.OnRequestPermissionResultListener { _, _ -> changed() }

    private val service = Shizuku.UserServiceArgs(ComponentName(context, AppsService::class.java))
        .tag("apps")
        .processNameSuffix("apps")
        .daemon(false)

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName, binder: IBinder?) {
            if (binder != null && binder.pingBinder()) AppsLink.attach(IAppsHelper.Stub.asInterface(binder))
        }

        override fun onServiceDisconnected(name: ComponentName) = Unit
    }

    init {
        Shizuku.addBinderReceivedListenerSticky(came)
        Shizuku.addBinderDeadListener(went)
        Shizuku.addRequestPermissionResultListener(answered)
    }

    fun dispose() {
        Shizuku.removeBinderReceivedListener(came)
        Shizuku.removeBinderDeadListener(went)
        Shizuku.removeRequestPermissionResultListener(answered)
    }

    /** What Shizuku is up to, by the names of the Dart side's `Shizuku`. */
    val state: String
        get() = when {
            !Shizuku.pingBinder() -> if (installed) "stopped" else "missing"
            Shizuku.isPreV11() -> "missing"
            Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED -> "allowed"
            Shizuku.shouldShowRequestPermissionRationale() -> "refused"
            else -> "running"
        }

    /** Starts the helper, once the person allows it. */
    fun start() {
        when (state) {
            "allowed" -> bind()
            "running" -> Shizuku.requestPermission(0)
            else -> context.packageManager.getLaunchIntentForPackage(SHIZUKU)?.let {
                context.startActivity(it, onPhone())
                DesktopChannels.openedOnPhone()
            }
        }
    }

    /** Once allowed, the helper starts by itself. */
    private fun changed() {
        val now = state
        if (now == "allowed") bind()
        onChanged(now)
    }

    private fun bind() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || AppsLink.helper != null) return
        Shizuku.bindUserService(service, connection)
    }

    private val installed: Boolean
        get() = try {
            context.packageManager.getPackageInfo(SHIZUKU, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }

    private companion object {
        const val SHIZUKU = "moe.shizuku.privileged.api"
    }
}
