package dev.sofluffy.otter

import android.content.Context
import android.os.Handler
import android.os.Looper
import dev.sofluffy.otter.apps.AndroidApps
import dev.sofluffy.otter_display.DisplayHub
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * What only the desktop's engine has: Android apps in Otter windows,
 * Linux programs' sound and microphone, the phone's volume, pictures of the
 * desktop, and pictures on the clipboard. They belong to the engine and not
 * to an activity, so they go on while the desktop moves between the phone and
 * a monitor.
 */
class DesktopChannels private constructor(
    context: Context,
    private val engine: FlutterEngine,
) : FlutterEngine.EngineLifecycleListener {
    private val apps = AndroidApps(context, engine)
    private val sound = SoundPipe(engine.dartExecutor.binaryMessenger)
    private val microphone = MicrophonePipe(context, engine.dartExecutor.binaryMessenger)
    private val clipboard = PictureClipboard(context, engine.dartExecutor.binaryMessenger)
    private val volume = DeviceVolume(context, engine.dartExecutor.binaryMessenger)
    private val screenshots = Screenshots(context, engine.dartExecutor.binaryMessenger)
    private val phone = MethodChannel(engine.dartExecutor.binaryMessenger, "dev.sofluffy.otter/phone")
    private val running = MethodChannel(engine.dartExecutor.binaryMessenger, "dev.sofluffy.otter/running")

    init {
        running.setMethodCallHandler { call, result ->
            fun word(key: String) = call.argument<String>(key).orEmpty()
            when (call.method) {
                "keep" -> {
                    // The person may be back already.
                    if (left) {
                        ProgramsService.show(
                            context,
                            ProgramsService.Words(
                                channel = word("channel"),
                                title = word("title"),
                                body = word("body"),
                                stayAwake = word("stayAwake"),
                                awakeBody = word("awakeBody"),
                                sleep = word("sleep"),
                            ),
                        )
                    }
                    result.success(null)
                }
                "end" -> {
                    ProgramsService.hide(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onPreEngineRestart() = Unit

    override fun onEngineWillDestroy() {
        if (current === this) current = null
        apps.dispose()
        sound.dispose()
        microphone.dispose()
        clipboard.dispose()
        volume.dispose()
        screenshots.dispose()
        running.setMethodCallHandler(null)
    }

    companion object {
        private var current: DesktopChannels? = null

        /**
         * Something opened on the phone's screen. On a monitor the desktop
         * says so, as nothing changes there.
         */
        fun openedOnPhone() {
            if (DisplayHub.away) current?.phone?.invokeMethod("opened", null)
        }

        /** The person is done with it: what they changed may matter to the desktop. */
        fun backOnPhone() {
            if (DisplayHub.away) current?.phone?.invokeMethod("back", null)
        }

        /** Whether the person is in another app, or the screen is off. */
        private var left = false

        /** The phone's screen shows something else from now on. What runs in the desktop may go on. */
        fun left() {
            left = true
            current?.running?.invokeMethod("left", null)
        }

        /**
         * Otter shows on the phone again, or only seems to: with a monitor
         * unplugged while the person is in another app, Android makes the
         * activity anew and resumes it for an instant. The notification gone,
         * none could start from the background, so it waits for that to pass.
         */
        fun returned(context: Context) {
            left = false
            current?.running?.invokeMethod("back", null)
            val app = context.applicationContext
            main.postDelayed({ if (!left) ProgramsService.hide(app) }, 1000)
        }

        private val main = Handler(Looper.getMainLooper())

        private var listOpen = false

        /**
         * A list of Android's opened over Otter on the phone. Otter goes on
         * underneath, so only its window's focus says when the list is gone.
         */
        fun listOpened() {
            listOpen = true
            openedOnPhone()
        }

        fun listClosed() {
            if (listOpen) backOnPhone()
            listOpen = false
        }

        /** Gives [engine] these channels, if it is the desktop's and has none yet. */
        fun follow(context: Context, engine: FlutterEngine) {
            if (!DisplayHub.isDesktop(engine) || current?.engine === engine) return
            current = DesktopChannels(context.applicationContext, engine)
                .also(engine::addEngineLifecycleListener)
        }
    }
}
