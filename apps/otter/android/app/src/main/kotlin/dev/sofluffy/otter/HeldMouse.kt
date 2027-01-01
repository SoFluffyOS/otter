package dev.sofluffy.otter

import android.app.Activity
import android.content.Context
import android.hardware.input.InputManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewTreeObserver
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Takes a mouse or trackpad from Android while a game holds it: its pointer
 * goes away, and it tells how far it moved instead of where it is, so no edge
 * of the screen stops it. Android gives it to a window in focus only, and
 * takes it back with the focus.
 */
class HeldMouse(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/mouse")
    private var view: View? = null
    private val focused = ViewTreeObserver.OnWindowFocusChangeListener { if (it) view?.let(::take) }

    private val inputs = activity.getSystemService(Context.INPUT_SERVICE) as InputManager
    private val main = Handler(Looper.getMainLooper())

    /**
     * Android shows the pointer of a mouse that is plugged in while a game
     * already holds the mouse. Taking it once more hides that one too, after
     * Android has let go of it.
     */
    private val plugged =
        object : InputManager.InputDeviceListener {
            override fun onInputDeviceAdded(id: Int) {
                val device = InputDevice.getDevice(id) ?: return
                if (!device.supportsSource(InputDevice.SOURCE_MOUSE)) return
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) view?.releasePointerCapture()
                main.postDelayed({ view?.let(::take) }, 200)
            }

            override fun onInputDeviceRemoved(id: Int) {}

            override fun onInputDeviceChanged(id: Int) {}
        }

    /** Where the finger was on a trackpad that tells that, before Android 17. */
    private var lastX = 0f
    private var lastY = 0f

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "hold") {
                hold(call.arguments == true)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        // The desktop may have come here from another screen in a game.
        channel.invokeMethod("attached", null)
    }

    fun hold(on: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || on == (view != null)) return
        if (on) {
            val flutter = activity.findViewById<View>(FlutterActivity.FLUTTER_VIEW_ID) ?: return
            view = flutter
            flutter.setOnCapturedPointerListener { _, event -> moved(event) }
            flutter.viewTreeObserver.addOnWindowFocusChangeListener(focused)
            inputs.registerInputDeviceListener(plugged, main)
            take(flutter)
        } else {
            inputs.unregisterInputDeviceListener(plugged)
            view?.apply {
                viewTreeObserver.removeOnWindowFocusChangeListener(focused)
                setOnCapturedPointerListener(null)
                releasePointerCapture()
            }
            view = null
        }
    }

    private fun take(view: View) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        view.requestFocus()
        view.requestPointerCapture()
    }

    /** A button at the mouse's side, for back or forward, went down or up. */
    fun side(button: Int, pressed: Boolean) = channel.invokeMethod("side", listOf(button, pressed))

    private fun moved(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_SCROLL) {
            channel.invokeMethod(
                "scrolled",
                listOf(
                    event.getAxisValue(MotionEvent.AXIS_HSCROLL).toDouble(),
                    event.getAxisValue(MotionEvent.AXIS_VSCROLL).toDouble(),
                ),
            )
            return true
        }
        var x = 0f
        var y = 0f
        if (event.isFromSource(InputDevice.SOURCE_TOUCHPAD)) {
            if (event.actionMasked == MotionEvent.ACTION_MOVE) {
                x = event.x - lastX
                y = event.y - lastY
            }
            lastX = event.x
            lastY = event.y
        } else if (event.actionMasked == MotionEvent.ACTION_MOVE || event.actionMasked == MotionEvent.ACTION_HOVER_MOVE) {
            // A fast mouse has moved several times since the last event.
            for (i in 0 until event.historySize) {
                x += event.getHistoricalX(i)
                y += event.getHistoricalY(i)
            }
            x += event.x
            y += event.y
        }
        val density = activity.resources.displayMetrics.density
        val buttons = if (event.actionMasked == MotionEvent.ACTION_CANCEL) 0 else event.buttonState
        channel.invokeMethod("moved", listOf((x / density).toDouble(), (y / density).toDouble(), buttons))
        return true
    }
}
