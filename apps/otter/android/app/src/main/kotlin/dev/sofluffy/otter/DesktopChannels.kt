package dev.sofluffy.otter

import android.content.Context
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

    override fun onPreEngineRestart() = Unit

    override fun onEngineWillDestroy() {
        if (current === this) current = null
        apps.dispose()
        sound.dispose()
        microphone.dispose()
        clipboard.dispose()
        volume.dispose()
        screenshots.dispose()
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
