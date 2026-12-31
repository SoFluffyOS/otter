package dev.sofluffy.otter_display

import android.app.Activity
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * One per engine: the desktop's and, while it runs, the touchpad's. Each keeps
 * its own channels and leaves the shared state to [DisplayHub], so a second
 * engine never overwrites the first one's callbacks.
 */
class OtterDisplayPlugin : FlutterPlugin, ActivityAware, DisplayHostApi {
    private var flutter: DisplayFlutterApi? = null
    internal var engine: FlutterEngine? = null
        private set
    private var activity: Activity? = null
    private var scope: CoroutineScope? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        @Suppress("DEPRECATION")
        engine = binding.flutterEngine
        flutter = DisplayFlutterApi(binding.binaryMessenger)
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
        DisplayHostApi.setUp(binding.binaryMessenger, this)
        DisplayHub.attach(this, binding.applicationContext)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        DisplayHostApi.setUp(binding.binaryMessenger, null)
        DisplayHub.detach(this)
        scope?.cancel()
        scope = null
        flutter = null
        engine = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun role(): EngineRole = DisplayHub.roleOf(engine)

    override fun displays(): List<MonitorDisplay> = DisplayHub.displays()

    override fun open(displayId: Long): OpenOutcome = DisplayHub.open(displayId.toInt())

    override fun close() = DisplayHub.close()

    override fun openDisplay(): Long = (DisplayHub.openOn ?: -1).toLong()

    override fun send(message: String) = DisplayHub.send(this, message)

    override fun keepScreenOn(on: Boolean) {
        val window = activity?.window ?: return
        if (on) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    internal fun receive(message: String) = call { it.received(message) }

    internal fun sessionChanged(displayId: Int) = call { it.sessionChanged(displayId.toLong()) }

    internal fun displaysChanged(displays: List<MonitorDisplay>) = call { it.displaysChanged(displays) }

    private fun call(block: suspend (DisplayFlutterApi) -> Unit) {
        val api = flutter ?: return
        val scope = scope ?: return
        scope.launch {
            // An engine still starting may not listen yet: that is fine, it
            // asks for the current state when it does.
            runCatching { block(api) }
        }
    }
}
