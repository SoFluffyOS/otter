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
import android.os.SystemClock
import android.util.DisplayMetrics
import android.view.Display
import android.view.WindowInsets
import android.view.WindowManager
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import java.lang.ref.WeakReference

/**
 * The one place in the process that knows about monitors: which are
 * attached, which one shows Otter, and which engine is whose. Each engine's
 * [OtterDisplayPlugin] talks to it; it talks back to all of them.
 *
 * There is one desktop, with everything that runs in it, in one engine. It
 * goes to the monitor and back: its engine leaves one activity for the
 * other, so programs and their windows never notice. While it is away, the
 * phone's activity shows the touchpad, from a small engine of its own.
 */
object DisplayHub {
    /** The Dart function the touchpad's engine starts in. */
    const val TOUCHPAD_ENTRYPOINT = "touchpadMain"

    /**
     * The activity that shows the desktop on a monitor. The app sets it, so
     * the activity can wire the app's own channels into the engine.
     */
    var monitorActivity: Class<out Activity>? = null

    private val plugins = mutableSetOf<OtterDisplayPlugin>()
    private val main = Handler(Looper.getMainLooper())
    private var context: Context? = null
    private var group: FlutterEngineGroup? = null
    private var listening = false

    /** The desktop's engine, wherever it shows. */
    private var desktop: FlutterEngine? = null

    /** The phone's engine while the desktop is on a monitor. */
    private var touchpad: FlutterEngine? = null

    private var phone: WeakReference<Activity>? = null
    private var monitor: WeakReference<Activity>? = null

    /** The monitor the desktop shows on, or is about to. */
    var openOn: Int? = null
        private set

    /** When each monitor plugged in since Otter started appeared. */
    private val addedAt = mutableMapOf<Int, Long>()

    /**
     * The displays that were on since they appeared. A monitor goes dark with
     * the phone, and is still attached then.
     */
    private val lit = mutableSetOf<Int>()

    private val listener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) {
            addedAt[displayId] = SystemClock.uptimeMillis()
            changed()
        }

        override fun onDisplayChanged(displayId: Int) = changed()

        override fun onDisplayRemoved(displayId: Int) {
            addedAt.remove(displayId)
            lit.remove(displayId)
            // Android would move the desktop to the phone's own screen.
            // It never shows there: it closes with its monitor.
            if (displayId == openOn) close()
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
        if (engine != null && engine === touchpad) EngineRole.TOUCHPAD else EngineRole.DESKTOP

    /** Whether [engine] is the one desktop's. */
    fun isDesktop(engine: FlutterEngine): Boolean = engine === desktop

    /** Whether the desktop shows on a monitor. */
    val away: Boolean
        get() = monitor?.get() != null

    /**
     * The phone's activity, or null when it is gone. Android's own pages, such
     * as a permission's, open from it: from the monitor's they would cover the
     * desktop there, where Otter's pointer can't reach them.
     */
    val phoneActivity: Activity?
        get() = phone?.get()?.takeUnless { it.isFinishing || it.isDestroyed }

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
        // Open on another monitor, it goes straight from there to this one.
        return start(context, intent, displayId)
    }

    private fun start(context: Context, intent: Intent, displayId: Int): OpenOutcome {
        val wait = MonitorRules.settleDelay(addedAt[displayId], SystemClock.uptimeMillis())
        if (wait == 0L) return launch(context, intent, displayId)
        // Counts as open meanwhile, so a second request doesn't double up.
        openOn = displayId
        main.postDelayed({
            // Closed or unplugged while it settled.
            if (openOn != displayId) return@postDelayed
            if (launch(context, intent, displayId) != OpenOutcome.OPENED) {
                openOn = monitor?.get()?.displayIdOrNull()
                sessionChanged()
            }
        }, wait)
        return OpenOutcome.OPENED
    }

    private fun launch(context: Context, intent: Intent, displayId: Int): OpenOutcome {
        val options = ActivityOptions.makeBasic().setLaunchDisplayId(displayId)
        // Where the system runs its own desktop on the monitor, the window
        // starts as big as the monitor allows: clear of its status bar and
        // taskbar, so neither covers Otter's dock.
        manager()?.getDisplay(displayId)?.let { display ->
            options.setLaunchBounds(usableBounds(context, display))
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

    private fun usableBounds(context: Context, display: Display): Rect {
        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        display.getRealMetrics(metrics)
        val whole = Rect(0, 0, metrics.widthPixels, metrics.heightPixels)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return whole
        return try {
            // A display's own context still measures the phone; a window
            // context on it measures the monitor.
            val window = context.createDisplayContext(display)
                .createWindowContext(WindowManager.LayoutParams.TYPE_APPLICATION, null)
                .getSystemService(WindowManager::class.java)
                ?.maximumWindowMetrics ?: return whole
            val bars = window.windowInsets.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
            )
            val bounds = Rect(window.bounds)
            bounds.inset(bars.left, bars.top, bars.right, bars.bottom)
            if (bounds.isEmpty) whole else bounds
        } catch (_: RuntimeException) {
            whole
        }
    }

    /** Brings the desktop back from the monitor to the phone. */
    fun close() {
        val showing = monitor?.get()
        val phone = phone?.get()
        if (showing != null && phone == null) {
            // Nowhere to go back to: it ends with its activity.
            showing.finish()
            return
        }
        monitor = null
        openOn = null
        sessionChanged()
        // Started again, the phone's activity takes the desktop's engine,
        // which ends the monitor's: see [evicted].
        if (showing != null) phone?.startAgain()
    }

    /** Gives [message] from [from]'s engine to every other engine. */
    fun send(from: OtterDisplayPlugin, message: String) {
        for (plugin in plugins.toList()) {
            if (plugin !== from) plugin.receive(message)
        }
    }

    /**
     * The engine the phone's [activity] shows: the desktop's, which [make]
     * makes the first time, or the touchpad's while a monitor has that one.
     */
    fun phoneEngine(activity: Activity, make: () -> FlutterEngine): FlutterEngine {
        phone = WeakReference(activity)
        if (monitor?.get() == null) return desktop ?: make().also { desktop = it }
        touchpad?.let { return it }
        val group = group ?: FlutterEngineGroup(activity.applicationContext).also { group = it }
        val entrypoint = DartExecutor.DartEntrypoint(
            FlutterInjector.instance().flutterLoader().findAppBundlePath(),
            TOUCHPAD_ENTRYPOINT,
        )
        return group.createAndRunEngine(activity.applicationContext, entrypoint).also { touchpad = it }
    }

    /**
     * The engine the monitor's [activity] shows: the desktop's. It leaves
     * the activity that has it now, which hears of it in [evicted].
     */
    fun monitorEngine(activity: Activity, make: () -> FlutterEngine): FlutterEngine {
        monitor = WeakReference(activity)
        openOn = activity.displayIdOrNull()
        sessionChanged()
        return desktop ?: make().also { desktop = it }
    }

    /** The desktop's engine left [activity] for another one. */
    fun evicted(activity: Activity) {
        if (activity === phone?.get() && monitor?.get() != null) {
            // It starts again with the touchpad.
            activity.startAgain()
        } else {
            activity.finish()
        }
    }

    /**
     * Whether the desktop goes on without [activity], which shows [engine]
     * and is going away: then the engine must not hear that the app ends.
     */
    fun outlives(activity: Activity, engine: FlutterEngine?): Boolean {
        if (engine == null || engine !== desktop) return false
        return when (activity) {
            monitor?.get() -> phone?.get() != null
            phone?.get() -> activity.isChangingConfigurations
            else -> true
        }
    }

    /** The phone's [activity] went away, perhaps to start again. */
    fun phoneGone(activity: Activity) {
        if (phone?.get() !== activity) return
        val away = monitor?.get() != null
        if (!activity.isChangingConfigurations) {
            phone = null
            endTouchpad()
            if (!away) endDesktop()
        } else if (!away) {
            endTouchpad()
        }
    }

    /** The monitor's [activity] went away. */
    fun monitorGone(activity: Activity) {
        if (monitor?.get() !== activity) return
        monitor = null
        openOn = null
        sessionChanged()
        val phone = phone?.get()
        if (phone == null) endDesktop() else phone.startAgain()
    }

    /**
     * Starts the activity again, lit: its window stays, and would keep the
     * bars that the dark touchpad hid.
     */
    private fun Activity.startAgain() {
        plugins.find { it.activity === this }?.dimScreen(false)
        recreate()
    }

    private fun endDesktop() {
        val engine = desktop
        desktop = null
        engine?.destroy()
    }

    /** Ends the touchpad's engine, once what it was saving is saved. */
    private fun endTouchpad() {
        val engine = touchpad ?: return
        touchpad = null
        main.postDelayed(engine::destroy, SAVING_MILLIS)
    }

    private fun sessionChanged() {
        val id = openOn ?: -1
        for (plugin in plugins.toList()) {
            // The touchpad stays one until its engine ends.
            if (openOn == null && roleOf(plugin.engine) == EngineRole.TOUCHPAD) continue
            plugin.sessionChanged(id)
        }
    }

    private const val SAVING_MILLIS = 1000L

    private fun changed() {
        val list = displays()
        for (plugin in plugins.toList()) plugin.displaysChanged(list)
    }

    private fun manager(): DisplayManager? =
        context?.getSystemService(DisplayManager::class.java)

    private fun isMonitor(display: Display): Boolean {
        val id = display.displayId
        if (display.state != Display.STATE_OFF) lit.add(id)
        return MonitorRules.isMonitor(id, display.isValid, id in lit, display.flags, display.name)
    }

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
