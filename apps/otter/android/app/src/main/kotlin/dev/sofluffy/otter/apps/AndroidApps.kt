package dev.sofluffy.otter.apps

import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.AdaptiveIconDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.InputDevice
import android.view.KeyCharacterMap
import android.view.KeyEvent
import android.view.MotionEvent
import dev.sofluffy.otter.DesktopChannels
import dev.sofluffy.otter.onPhone
import io.flutter.embedding.android.KeyboardMap
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry.SurfaceProducer
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/** The phone's apps for Otter's launcher, each running in an Otter window. */
class AndroidApps(private val context: Context, engine: FlutterEngine) {
    private class Shown(val texture: SurfaceProducer) {
        var downTime = 0L
    }

    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "dev.sofluffy.otter/apps")
    private val renderer = engine.renderer
    private val shown = HashMap<Int, Shown>()
    private val main = Handler(Looper.getMainLooper())
    private var meta = 0
    private val starter = AppsStarter(context) { channel.invokeMethod("shizuku", it) }

    /** Whether Otter's desktop is on a monitor, with the phone its keyboard. */
    private var onMonitor = false

    init {
        channel.setMethodCallHandler(::answer)
        AppsLink.onChanged = {
            if (AppsLink.helper == null) forgetAll() else tellMonitor()
            channel.invokeMethod("connected", AppsLink.helper != null)
        }
        AppsLink.onEnded = { display ->
            forget(display)
            channel.invokeMethod("ended", display)
        }
        AppsLink.onWants = { display, orientation ->
            channel.invokeMethod("wants", mapOf("display" to display, "shape" to shape(orientation)))
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        starter.dispose()
        AppsLink.onChanged = null
        AppsLink.onEnded = null
        AppsLink.onWants = null
        for (display in shown.keys) AppsLink.ask { close(display) }
        forgetAll()
    }

    // Moving open apps takes a moment: off the main thread.
    private fun tellMonitor() {
        val apart = onMonitor
        worker.execute { AppsLink.ask { setApart(apart) } }
    }

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "state" -> result.success(
                mapOf(
                    "supported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU),
                    "connected" to (AppsLink.helper != null),
                    // An app's display can only leave the keyboard to Otter
                    // from Android 14 on.
                    "alone" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
                    "package" to context.packageName,
                    "shizuku" to starter.state,
                ),
            )
            "start" -> {
                starter.start()
                result.success(null)
            }
            "monitor" -> {
                onMonitor = call.argument<Boolean>("on")!!
                tellMonitor()
                result.success(null)
            }
            "alone" -> {
                val display = call.argument<Int>("display")!!
                val on = call.argument<Boolean>("on")!!
                // Moving the app takes a moment: off the main thread.
                worker.execute { AppsLink.ask { setAlone(display, on) } }
                result.success(null)
            }
            "list" -> later(result) { list() }
            "icon" -> {
                val app = call.argument<String>("app")!!
                val size = call.argument<Int>("size")!!
                later(result) { icon(app, size) }
            }
            "launch" -> result.success(launch(call.argument<String>("app")!!))
            "open" -> open(call, result)
            "resize" -> {
                val shown = shown[call.argument<Int>("display")]
                if (shown != null) {
                    val (width, height, density) = size(call)
                    shown.texture.setSize(width, height)
                    AppsLink.ask {
                        resize(call.argument<Int>("display")!!, shown.texture.surface, width, height, density)
                    }
                }
                result.success(null)
            }
            "touch" -> {
                touch(call)
                result.success(null)
            }
            "scroll" -> {
                scroll(call)
                result.success(null)
            }
            "key" -> {
                key(call)
                result.success(null)
            }
            "type" -> {
                type(call.argument<Int>("display")!!, call.argument<String>("text")!!)
                result.success(null)
            }
            "back" -> {
                press(call.argument<Int>("display")!!, KeyEvent.KEYCODE_BACK)
                result.success(null)
            }
            "toPhone" -> {
                val display = call.argument<Int>("display")!!
                worker.execute {
                    AppsLink.ask { toPhone(display) }
                    main.post { forget(display) }
                }
                result.success(null)
            }
            "close" -> {
                val display = call.argument<Int>("display")!!
                AppsLink.ask { close(display) }
                forget(display)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** What [orientation], one of [ActivityInfo]'s, means for a window. */
    private fun shape(orientation: Int) = when (orientation) {
        ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
        ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE,
        ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
        ActivityInfo.SCREEN_ORIENTATION_USER_LANDSCAPE -> "wide"
        ActivityInfo.SCREEN_ORIENTATION_PORTRAIT,
        ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT,
        ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT,
        ActivityInfo.SCREEN_ORIENTATION_USER_PORTRAIT -> "tall"
        else -> "any"
    }

    /** Reading apps and starting one take a moment: off the main thread. */
    private fun later(result: MethodChannel.Result, what: () -> Any?) = worker.execute {
        val answer = try {
            what()
        } catch (_: PackageManager.NameNotFoundException) {
            null
        }
        main.post { result.success(answer) }
    }

    private fun list(): List<Map<String, String>> {
        val packages = context.packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packages.queryIntentActivities(launcher, 0)
            .filter { it.activityInfo.packageName != context.packageName }
            .map {
                mapOf(
                    "id" to ComponentName(it.activityInfo.packageName, it.activityInfo.name).flattenToString(),
                    "name" to it.loadLabel(packages).toString(),
                )
            }
    }

    /** Opens [app] on the phone's own screen, as any launcher does. */
    private fun launch(app: String): Boolean {
        val open = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .setComponent(ComponentName.unflattenFromString(app) ?: return false)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
        return try {
            // Else it covers the monitor, when the desktop is on one.
            context.startActivity(open, onPhone())
            DesktopChannels.openedOnPhone()
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    private fun icon(app: String, size: Int): ByteArray? {
        val component = ComponentName.unflattenFromString(app) ?: return null
        val icon = context.packageManager.getActivityIcon(component)
        val picture = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(picture)
        if (icon is AdaptiveIconDrawable) {
            // Its layers without the launcher's mask, a quarter larger on
            // each side as Android draws them: Otter gives every app icon
            // the same shape.
            val edge = (size * AdaptiveIconDrawable.getExtraInsetFraction()).toInt()
            for (layer in listOfNotNull(icon.background, icon.foreground)) {
                layer.setBounds(-edge, -edge, size + edge, size + edge)
                layer.draw(canvas)
            }
        } else {
            icon.setBounds(0, 0, size, size)
            icon.draw(canvas)
        }
        val out = ByteArrayOutputStream()
        picture.compress(Bitmap.CompressFormat.PNG, 100, out)
        picture.recycle()
        return out.toByteArray()
    }

    private fun size(call: MethodCall) = Triple(
        call.argument<Int>("width")!!,
        call.argument<Int>("height")!!,
        call.argument<Int>("density")!!,
    )

    private fun open(call: MethodCall, result: MethodChannel.Result) {
        val app = call.argument<String>("app")!!
        val (width, height, density) = size(call)
        val alone = call.argument<Boolean>("alone")!!
        val texture = renderer.createSurfaceProducer()
        texture.setSize(width, height)
        val surface = texture.surface
        worker.execute {
            val display = AppsLink.ask { open(app, surface, width, height, density, alone) } ?: -1
            main.post {
                if (display < 0) {
                    texture.release()
                    result.success(null)
                    return@post
                }
                shown[display] = Shown(texture)
                // Android takes the picture's memory back while Otter is
                // out of sight.
                texture.setCallback(object : SurfaceProducer.Callback {
                    override fun onSurfaceAvailable() {
                        AppsLink.ask { show(display, texture.surface) }
                    }

                    override fun onSurfaceCleanup() {
                        AppsLink.ask { show(display, null) }
                    }
                })
                result.success(mapOf("display" to display, "texture" to texture.id()))
            }
        }
    }

    private fun forget(display: Int) {
        shown.remove(display)?.texture?.release()
    }

    private fun forgetAll() {
        for (display in shown.keys.toList()) forget(display)
    }

    /**
     * One touch event: [action][MotionEvent.getActionMasked], which of the
     * pointers it is about, and every pointer that is down as id, x and y.
     */
    private fun touch(call: MethodCall) {
        val display = call.argument<Int>("display")!!
        val shown = shown[display] ?: return
        val action = call.argument<Int>("action")!!
        val index = call.argument<Int>("index")!!
        val mouse = call.argument<Boolean>("mouse")!!
        val pointers = call.argument<DoubleArray>("pointers")!!
        val count = pointers.size / 3
        val now = SystemClock.uptimeMillis()
        if (action == MotionEvent.ACTION_DOWN) shown.downTime = now
        val event = MotionEvent.obtain(
            shown.downTime,
            now,
            action or (index shl MotionEvent.ACTION_POINTER_INDEX_SHIFT),
            count,
            Array(count) {
                MotionEvent.PointerProperties().apply {
                    id = pointers[it * 3].toInt()
                    // A mouse's press as a finger's: apps made for a phone
                    // only know that one.
                    toolType = if (mouse) MotionEvent.TOOL_TYPE_MOUSE else MotionEvent.TOOL_TYPE_FINGER
                }
            },
            Array(count) {
                MotionEvent.PointerCoords().apply {
                    x = pointers[it * 3 + 1].toFloat()
                    y = pointers[it * 3 + 2].toFloat()
                    pressure = 1f
                    size = 1f
                }
            },
            meta, 0, 1f, 1f, 0, 0, InputDevice.SOURCE_TOUCHSCREEN, 0,
        )
        AppsLink.ask { touch(display, event) }
        event.recycle()
    }

    private fun scroll(call: MethodCall) {
        val display = call.argument<Int>("display")!!
        val now = SystemClock.uptimeMillis()
        val event = MotionEvent.obtain(
            now, now, MotionEvent.ACTION_SCROLL, 1,
            arrayOf(
                MotionEvent.PointerProperties().apply {
                    // Android turns away an event whose pointer has no id.
                    id = 0
                    toolType = MotionEvent.TOOL_TYPE_MOUSE
                },
            ),
            arrayOf(
                MotionEvent.PointerCoords().apply {
                    x = call.argument<Double>("x")!!.toFloat()
                    y = call.argument<Double>("y")!!.toFloat()
                    setAxisValue(MotionEvent.AXIS_HSCROLL, call.argument<Double>("across")!!.toFloat())
                    setAxisValue(MotionEvent.AXIS_VSCROLL, call.argument<Double>("up")!!.toFloat())
                },
            ),
            meta, 0, 1f, 1f, 0, 0, InputDevice.SOURCE_MOUSE, 0,
        )
        AppsLink.ask { touch(display, event) }
        event.recycle()
    }

    /** A key as Flutter names it, turned back into Android's. */
    private fun key(call: MethodCall) {
        val code = androidKeys[(call.argument<Number>("logical")!!).toLong()]
            ?: return
        val down = call.argument<Boolean>("down")!!
        val bit = when (code) {
            KeyEvent.KEYCODE_SHIFT_LEFT, KeyEvent.KEYCODE_SHIFT_RIGHT -> KeyEvent.META_SHIFT_ON
            KeyEvent.KEYCODE_CTRL_LEFT, KeyEvent.KEYCODE_CTRL_RIGHT -> KeyEvent.META_CTRL_ON
            KeyEvent.KEYCODE_ALT_LEFT, KeyEvent.KEYCODE_ALT_RIGHT -> KeyEvent.META_ALT_ON
            else -> 0
        }
        meta = if (down) meta or bit else meta and bit.inv()
        send(
            call.argument<Int>("display")!!,
            if (down) KeyEvent.ACTION_DOWN else KeyEvent.ACTION_UP,
            code,
            if (call.argument<Boolean>("repeat")!!) 1 else 0,
        )
    }

    /** Types [text] with the keys for it, or as text no key types. */
    private fun type(display: Int, text: String) {
        val keys = KeyCharacterMap.load(KeyCharacterMap.VIRTUAL_KEYBOARD).getEvents(text.toCharArray())
            ?: arrayOf(KeyEvent(SystemClock.uptimeMillis(), text, KeyCharacterMap.VIRTUAL_KEYBOARD, 0))
        for (key in keys) AppsLink.ask { key(display, key) }
    }

    private fun press(display: Int, code: Int) {
        send(display, KeyEvent.ACTION_DOWN, code, 0)
        send(display, KeyEvent.ACTION_UP, code, 0)
    }

    private fun send(display: Int, action: Int, code: Int, repeat: Int) {
        val now = SystemClock.uptimeMillis()
        val event = KeyEvent(
            now, now, action, code, repeat, KeyEvent.normalizeMetaState(meta),
            KeyCharacterMap.VIRTUAL_KEYBOARD, 0, 0, InputDevice.SOURCE_KEYBOARD,
        )
        AppsLink.ask { key(display, event) }
    }

    private companion object {
        val worker = Executors.newSingleThreadExecutor()

        /** Android's key for each of Flutter's logical keys. */
        val androidKeys: Map<Long, Int> by lazy {
            KeyboardMap.keyCodeToLogical.entries.associate { (code, logical) -> logical to code.toInt() }
        }
    }
}
