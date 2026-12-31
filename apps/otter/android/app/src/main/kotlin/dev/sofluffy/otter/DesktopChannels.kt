package dev.sofluffy.otter

import android.content.Context
import dev.sofluffy.otter.apps.AndroidApps
import dev.sofluffy.otter_display.DisplayHub
import io.flutter.embedding.engine.FlutterEngine

/**
 * What only the desktop's engine has: Android apps in Otter windows,
 * Linux programs' sound, and pictures on the clipboard. They belong to the
 * engine and not to an activity, so they go on while the desktop moves between the phone and a monitor.
 */
class DesktopChannels private constructor(
    context: Context,
    private val engine: FlutterEngine,
) : FlutterEngine.EngineLifecycleListener {
    private val apps = AndroidApps(context, engine)
    private val sound = SoundPipe(engine.dartExecutor.binaryMessenger)
    private val clipboard = PictureClipboard(context, engine.dartExecutor.binaryMessenger)

    override fun onPreEngineRestart() = Unit

    override fun onEngineWillDestroy() {
        if (current === this) current = null
        apps.dispose()
        sound.dispose()
        clipboard.dispose()
    }

    companion object {
        private var current: DesktopChannels? = null

        /** Gives [engine] these channels, if it is the desktop's and has none yet. */
        fun follow(context: Context, engine: FlutterEngine) {
            if (!DisplayHub.isDesktop(engine) || current?.engine === engine) return
            current = DesktopChannels(context.applicationContext, engine)
                .also(engine::addEngineLifecycleListener)
        }
    }
}
