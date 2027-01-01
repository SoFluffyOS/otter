package dev.sofluffy.otter

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.os.OutcomeReceiver
import android.util.Log
import android.view.Display
import android.window.OnBackInvokedDispatcher
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import dev.sofluffy.otter_display.DisplayHub
import dev.sofluffy.otter_display.displayIdOrNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Otter's desktop on a monitor attached to the phone. It takes the engine
 * the desktop runs in from the phone, with every window and program in it,
 * and gives it back. It never shows on the phone's own screen: if Android
 * moves it there, as it does when a monitor goes, it closes.
 */
class MonitorActivity : FlutterActivity() {
    private var channels: OtterChannels? = null

    /** The desktop's engine went to another activity. */
    private var evicted = false

    /** This activity ends, whoever has the engine next. */
    private var leaving = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        leaveThePhonesScreen()
        stayOnBack()
        hearKeyboard()
    }

    /**
     * There is nothing behind the desktop on a monitor, so Back on it does
     * nothing. Android would end this activity, and send the desktop to the
     * phone. While Flutter has something to go back from, it hears it first.
     */
    private fun stayOnBack() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        onBackInvokedDispatcher.registerOnBackInvokedCallback(
            OnBackInvokedDispatcher.PRIORITY_DEFAULT,
        ) {}
    }

    // The same before Android 13, where Flutter asks here.
    override fun popSystemNavigator(): Boolean = true

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        DisplayHub.monitorEngine(this) {
            FlutterEngine(applicationContext, flutterEngineFlags.toTypedArray())
        }

    override fun detachFromFlutterEngine() {
        evicted = true
        super.detachFromFlutterEngine()
        DisplayHub.evicted(this)
    }

    override fun shouldDispatchAppLifecycleState(): Boolean =
        !evicted && !((leaving || isFinishing) && DisplayHub.outlives(this, flutterEngine))

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        DisplayHub.monitorActivity = MonitorActivity::class.java
        channels = OtterChannels(this).also { it.attach(flutterEngine) }
        DesktopChannels.follow(this, flutterEngine)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channels?.leave()
        channels = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Flutter's activity hands results through here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        channels?.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        channels?.onRequestPermissionsResult(requestCode)
    }

    /**
     * The phone keeps the system's focus while it is the touchpad, yet the
     * monitor is where the person works: to Flutter, the monitor's window
     * always has focus, so its desktop takes the input the phone sends.
     */
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(true)
    }

    override fun onPostResume() {
        super.onPostResume()
        hideSystemBars()
    }

    // Otter is the desktop on the monitor: no system bars over it. A swipe
    // from an edge still shows them for a moment.
    private fun hideSystemBars() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        leaveThePhonesScreen()
    }

    override fun onResume() {
        super.onResume()
        leaveThePhonesScreen()
        fillTheMonitor()
    }

    /**
     * Where the system runs its own desktop on the monitor, Otter opens in
     * one of its windows. Otter is the desktop there, so it asks for the
     * whole screen.
     */
    private fun fillTheMonitor() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        if (!isInMultiWindowMode || isFinishing) return
        requestFullscreenMode(
            Activity.FULLSCREEN_MODE_REQUEST_ENTER,
            object : OutcomeReceiver<Void, Throwable> {
                override fun onResult(result: Void?) {}

                override fun onError(error: Throwable) {
                    Log.w("Otter", "The monitor kept Otter in a window: ${error.message}")
                }
            },
        )
    }

    // Android grants the whole screen in answer to a person's own click or
    // key on the monitor, such as a mouse plugged into the phone.
    override fun onUserInteraction() {
        super.onUserInteraction()
        fillTheMonitor()
    }

    // A monitor's display turns to windows a moment after it appears, when
    // Otter may already be open there.
    override fun onMultiWindowModeChanged(isInMultiWindowMode: Boolean, newConfig: Configuration) {
        super.onMultiWindowModeChanged(isInMultiWindowMode, newConfig)
        if (isInMultiWindowMode) fillTheMonitor()
    }

    override fun onDestroy() {
        leaving = true
        super.onDestroy()
        DisplayHub.monitorGone(this)
    }

    private fun leaveThePhonesScreen() {
        if (displayIdOrNull() == Display.DEFAULT_DISPLAY && !isFinishing) finish()
    }
}
