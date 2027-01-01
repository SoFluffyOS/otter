package dev.sofluffy.otter

import android.content.Intent
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * What the phone's activity and the monitor's share: the channels, and a
 * mouse's side buttons.
 */
abstract class OtterActivity : FlutterActivity() {
    protected var channels: OtterChannels? = null

    /**
     * Android makes keys of the buttons at a mouse's side, and its own Back
     * of the first, which would minimize the window in front or leave Otter.
     * Here they belong to what is under the pointer, as on any desktop.
     *
     * From Android 16 on, a Back goes past this unless the manifest turns
     * `enableOnBackInvokedCallback` off, and doesn't say what made it.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val button = when (event.keyCode) {
            KeyEvent.KEYCODE_BACK -> MotionEvent.BUTTON_BACK
            KeyEvent.KEYCODE_FORWARD -> MotionEvent.BUTTON_FORWARD
            else -> 0
        }
        if (button == 0 || !event.isFromSource(InputDevice.SOURCE_MOUSE)) return super.dispatchKeyEvent(event)
        if (event.repeatCount == 0) channels?.mouse?.side(button, event.action == KeyEvent.ACTION_DOWN)
        return true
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
}
