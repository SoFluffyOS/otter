package dev.sofluffy.otter_display

import android.app.Activity
import android.app.ActivityManager
import android.app.ActivityOptions
import android.content.Context
import android.content.Intent
import android.graphics.Rect
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.DisplayMetrics
import android.view.Display
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import java.lang.ref.WeakReference

/**
 * The one place in the process that knows about monitors: which are
 * attached, which one shows the second desktop, and which engine is whose.
 * Each engine's [OtterDisplayPlugin] talks to it; it talks back to all of
 * them.
 */
object DisplayHub {
    /** The Dart function the monitor's engine starts in. */
    const val MONITOR_ENTRYPOINT = "monitorMain"

    /**
     * The activity that shows the second desktop. The app sets it, so the
     * activity can wire the app's own channels into the monitor's engine.
     */
    var monitorActivity: Class<out Activity>? = null

    private val plugins = mutableSetOf<OtterDisplayPlugin>()
    private val main = Handler(Looper.getMainLooper())
    private var context: Context? = null
    private var group: FlutterEngineGroup? = null
    private var listening = false

    /** The monitor's engine while the second desktop runs. */
    var monitorEngine: FlutterEngine? = null
        private set

    private var monitor: WeakReference<Activity>? = null

    /** A monitor to open on once the desktop showing now has gone. */
    private var pending: Int? = null

    /** The display the second desktop shows on, while it runs. */
    var openOn: Int? = null
        private set

    private val listener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) = changed()

        override fun onDisplayChanged(displayId: Int) = changed()

        override fun onDisplayRemoved(displayId: Int) {
            // Android would move the desktop to the phone's own screen.
            // It never shows there: it closes with its monitor.
            if (displayId == openOn) {
                pending = null
                close()
            }
            changed()
        }
    }

    fun attach(plugin: OtterDisplayPlugin, context: Context) {
        this.context = context.applicationContext
        plugins.add(plugin)
        if (listening) return
        manager()?.registerDisplayListener(listener, main)
        listening = true
    }

    fun detach(plugin: OtterDisplayPlugin) {
        plugins.remove(plugin)
        if (plugins.isNotEmpty() || !listening) return
        manager()?.unregisterDisplayListener(listener)
        listening = false
    }

    fun roleOf(engine: FlutterEngine?): EngineRole =
        if (engine != null && engine === monitorEngine) EngineRole.MONITOR else EngineRole.PHONE

    fun displays(): List<MonitorDisplay> {
        val manager = manager() ?: return emptyList()
        return manager.displays.filter(::isMonitor).map(::describe)
    }

    fun open(displayId: Int): OpenOutcome {
        val context = context ?: return OpenOutcome.GONE
        val activity = monitorActivity ?: return OpenOutcome.NOT_ALLOWED
        val display = manager()?.getDisplay(displayId)
        val intent = Intent(context, activity)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK)
        val allowed = display != null && allowed(context, displayId, intent)
        MonitorRules.outcomeBefore(display != null && isMonitor(display), allowed, openOn, displayId)
            ?.let { return it }
        // One desktop at a time: it moves rather than doubling up. The old
        // one goes first, engine and all, then the new one starts.
        if (monitor?.get() != null) {
            pending = displayId
            close()
            return OpenOutcome.OPENED
        }
        return start(context, intent, displayId)
    }

    private fun start(context: Context, intent: Intent, displayId: Int): OpenOutcome {
        val options = ActivityOptions.makeBasic().setLaunchDisplayId(displayId)
        // Where the system runs its own desktop on the monitor, the window
        // starts as big as the monitor.
        manager()?.getDisplay(displayId)?.let { display ->
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            display.getRealMetrics(metrics)
            options.setLaunchBounds(Rect(0, 0, metrics.widthPixels, metrics.heightPixels))
        }
        return try {
            context.startActivity(intent, options.toBundle())
            openOn = displayId
            OpenOutcome.OPENED
        } catch (_: SecurityException) {
            OpenOutcome.NOT_ALLOWED
        } catch (_: IllegalArgumentException) {
            OpenOutcome.GONE
        }
    }

    /**
     * Closes the second desktop. Its engine goes once its activity is gone,
     * never while the activity still draws with it.
     */
    fun close() {
        val activity = monitor?.get()
        if (activity == null) {
            ended()
            return
        }
        activity.finish()
    }

    /** Gives [message] from [from]'s engine to every other engine. */
    fun send(from: OtterDisplayPlugin, message: String) {
        for (plugin in plugins.toList()) {
            if (plugin !== from) plugin.receive(message)
        }
    }

    /**
     * The monitor's engine, made on first use and started in
     * [MONITOR_ENTRYPOINT]. The monitor activity asks for it.
     */
    fun engineFor(activity: Activity): FlutterEngine {
        monitor = WeakReference(activity)
        openOn = activity.displayIdOrNull()
        monitorEngine?.let { return it }
        val group = group ?: FlutterEngineGroup(activity.applicationContext).also { group = it }
        val entrypoint = DartExecutor.DartEntrypoint(
            FlutterInjector.instance().flutterLoader().findAppBundlePath(),
            MONITOR_ENTRYPOINT,
        )
        val engine = group.createAndRunEngine(activity, entrypoint)
        monitorEngine = engine
        sessionChanged()
        return engine
    }

    /** The monitor activity went away. */
    fun monitorGone(activity: Activity) {
        if (monitor?.get() != null && monitor?.get() !== activity) return
        monitor = null
        ended()
    }

    private fun ended() {
        val engine = monitorEngine
        monitorEngine = null
        openOn = null
        engine?.destroy()
        sessionChanged()
        val next = pending ?: return
        pending = null
        val context = context ?: return
        val activity = monitorActivity ?: return
        val intent = Intent(context, activity)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK)
        start(context, intent, next)
    }

    private fun sessionChanged() {
        val id = openOn ?: -1
        for (plugin in plugins.toList()) plugin.sessionChanged(id)
    }

    private fun changed() {
        val list = displays()
        for (plugin in plugins.toList()) plugin.displaysChanged(list)
    }

    private fun manager(): DisplayManager? =
        context?.getSystemService(DisplayManager::class.java)

    private fun isMonitor(display: Display): Boolean =
        MonitorRules.isMonitor(display.displayId, display.isValid, display.state, display.flags)

    private fun allowed(context: Context, displayId: Int, intent: Intent): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        val activities = context.getSystemService(ActivityManager::class.java) ?: return false
        return activities.isActivityStartAllowedOnDisplay(context, displayId, intent)
    }

    private fun describe(display: Display): MonitorDisplay {
        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        display.getRealMetrics(metrics)
        val context = context
        val probe = context?.let {
            Intent(it, monitorActivity ?: it.javaClass)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val canOpen = context != null && probe != null && monitorActivity != null &&
            allowed(context, display.displayId, probe)
        return MonitorDisplay(
            id = display.displayId.toLong(),
            name = display.name,
            width = metrics.widthPixels.toLong(),
            height = metrics.heightPixels.toLong(),
            densityDpi = metrics.densityDpi.toLong(),
            refreshRate = display.refreshRate.toDouble(),
            canOpen = canOpen,
        )
    }
}

/** The display [this] activity shows on, if it knows. */
fun Activity.displayIdOrNull(): Int? {
    val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        display
    } else {
        @Suppress("DEPRECATION")
        windowManager.defaultDisplay
    }
    return display?.displayId
}
