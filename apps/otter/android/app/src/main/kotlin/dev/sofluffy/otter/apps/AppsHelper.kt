package dev.sofluffy.otter.apps

import android.annotation.SuppressLint
import android.app.ActivityManager
import android.content.AttributionSource
import android.content.ComponentName
import android.content.Context
import android.content.ContextWrapper
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.os.Binder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.system.Os
import android.system.OsConstants
import android.util.Log
import android.view.Display
import android.view.InputEvent
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.Surface
import dev.sofluffy.otter_display.MonitorRules
import kotlin.system.exitProcess

/**
 * Runs beside Otter with the rights of `adb shell`, which an app doesn't
 * have: it gives each Android app a display of its own, whose picture goes
 * to an Otter window, and passes touches and keys on to it.
 *
 * The person starts it with the command in Settings → Android apps, and it
 * hands Otter a line to itself. Or Shizuku runs [AppsService], which is that
 * line. Either listens to nobody but Otter, and ends with it.
 */
@SuppressLint("PrivateApi", "DiscouragedPrivateApi", "BlockedPrivateApi")
object AppsHelper {
    private const val TAG = "OtterApps"

    @JvmStatic
    fun main(args: Array<String>) {
        val target = args.firstOrNull()
        if (target == null) {
            System.err.println("Which Otter? Give its package name.")
            exitProcess(1)
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            System.err.println("Android apps in windows need Android 13 or later.")
            exitProcess(1)
        }
        @Suppress("DEPRECATION")
        Looper.prepareMainLooper()
        try {
            val context = ShellContext(systemContext())
            val uid = context.packageManager.getApplicationInfo(target, 0).uid
            hand(target, Line(context, uid))
        } catch (error: Exception) {
            System.err.println("Otter didn't answer: ${error.cause ?: error}")
            exitProcess(1)
        }
        println("Android apps are on in Otter. You can unplug the phone.")
        leaveTerminal()
        Looper.loop()
    }

    /** Lets the command on the computer end while the helper goes on. */
    private fun leaveTerminal() {
        System.out.flush()
        val nowhere = Os.open("/dev/null", OsConstants.O_RDWR, 0)
        for (stream in 0..2) Os.dup2(nowhere, stream)
        Os.close(nowhere)
    }

    private fun systemContext(): Context {
        val threads = Class.forName("android.app.ActivityThread")
        val thread = threads.getMethod("systemMain").invoke(null)
        return threads.getMethod("getSystemContext").invoke(thread) as Context
    }

    /** Gives [helper] to Otter's AppsProvider, which starts Otter if need be. */
    private fun hand(target: String, helper: IBinder) {
        val activity = ActivityManager::class.java.getMethod("getService").invoke(null)!!
        val authority = "$target.apps"
        val holder = activity.javaClass
            .getMethod(
                "getContentProviderExternal",
                String::class.java, Int::class.java, IBinder::class.java, String::class.java,
            )
            .invoke(activity, authority, 0, Binder(), TAG)
            ?: throw IllegalStateException("no provider $authority")
        val provider = holder.javaClass.getField("provider").get(holder)
            ?: throw IllegalStateException("no provider $authority")
        val extras = Bundle().apply { putBinder(AppsProvider.HELPER, helper) }
        Class.forName("android.content.IContentProvider")
            .getMethod(
                "call",
                AttributionSource::class.java, String::class.java,
                String::class.java, String::class.java, Bundle::class.java,
            )
            .invoke(provider, shell, authority, AppsProvider.ATTACH, null, extras)
            ?: throw IllegalStateException("not accepted")
    }

    private val shell: AttributionSource
        get() = AttributionSource.Builder(Process.myUid()).setPackageName(SHELL).build()

    private const val SHELL = "com.android.shell"

    /** The system's context under the shell's name, which is who asks. */
    internal class ShellContext(base: Context) : ContextWrapper(base) {
        override fun getPackageName() = SHELL
        override fun getOpPackageName() = SHELL
        override fun getAttributionSource() = shell
        override fun getApplicationContext() = this
    }

    private class Shown(val display: VirtualDisplay) {
        /** Whether the app was seen there: until then it's still starting. */
        var seen = false
    }

    internal open class Line(context: Context, private val otter: Int) : IAppsHelper.Stub() {
        private val displays = DisplayManager::class.java
            .getDeclaredConstructor(Context::class.java)
            .apply { isAccessible = true }
            .newInstance(context)
        private val shown = HashMap<Int, Shown>()
        private val main = Handler(Looper.getMainLooper())
        private var events: IAppsEvents? = null

        private val input = Class.forName("android.hardware.input.InputManagerGlobal")
            .getMethod("getInstance").invoke(null)!!
        private val inject = input.javaClass
            .getMethod("injectInputEvent", InputEvent::class.java, Int::class.java)
        private val setDisplay = InputEvent::class.java
            .getMethod("setDisplayId", Int::class.java)

        override fun attach(events: IAppsEvents) {
            onlyOtter()
            events.asBinder().linkToDeath({ exitProcess(0) }, 0)
            synchronized(shown) { this.events = events }
            main.removeCallbacksAndMessages(null)
            main.post(::look)
        }

        override fun open(activity: String, surface: Surface, width: Int, height: Int, density: Int): Int {
            onlyOtter()
            val component = ComponentName.unflattenFromString(activity) ?: return -1
            return asShell {
                val display = displays.createVirtualDisplay(
                    MonitorRules.APP_DISPLAY, width, height, density, surface, FLAGS,
                ) ?: return@asShell -1
                val id = display.display.displayId
                synchronized(shown) { shown[id] = Shown(display) }
                keyboardInWindow(id)
                if (!start(component, id)) {
                    close(id)
                    return@asShell -1
                }
                id
            }
        }

        override fun resize(display: Int, surface: Surface, width: Int, height: Int, density: Int) {
            onlyOtter()
            val shown = at(display) ?: return
            asShell {
                shown.display.resize(width, height, density)
                shown.display.surface = surface
            }
        }

        override fun show(display: Int, surface: Surface?) {
            onlyOtter()
            val shown = at(display) ?: return
            asShell { shown.display.surface = surface }
        }

        override fun touch(display: Int, event: MotionEvent) = pass(display, event)

        override fun key(display: Int, event: KeyEvent) = pass(display, event)

        private fun pass(display: Int, event: InputEvent) {
            onlyOtter()
            // Only to Otter's own displays, never to the phone's screen.
            if (at(display) == null) return
            asShell {
                setDisplay.invoke(event, display)
                inject.invoke(input, event, 0)
            }
        }

        override fun toPhone(display: Int) {
            onlyOtter()
            if (at(display) == null) return
            asShell {
                for (task in tasksOn(display)) {
                    run("am", "display", "move-stack", "$task", "${Display.DEFAULT_DISPLAY}")
                }
            }
            close(display)
        }

        override fun close(display: Int) {
            onlyOtter()
            val gone = synchronized(shown) { shown.remove(display) } ?: return
            asShell { gone.display.release() }
        }

        private fun at(display: Int) = synchronized(shown) { shown[display] }

        private fun onlyOtter() {
            val caller = getCallingUid()
            if (caller != otter && caller != Process.myUid()) throw SecurityException("Not Otter")
        }

        /** With the helper's own rights rather than those of Otter, who called. */
        private inline fun <T> asShell(what: () -> T): T {
            val caller = clearCallingIdentity()
            try {
                return what()
            } finally {
                restoreCallingIdentity(caller)
            }
        }

        private fun start(component: ComponentName, display: Int): Boolean {
            val said = run(
                "cmd", "activity", "start-activity",
                "--display", "$display",
                "-a", "android.intent.action.MAIN",
                "-c", "android.intent.category.LAUNCHER",
                "-n", component.flattenToString(),
            )
            return said != null && "Error" !in said
        }

        /** What a command of Android's says, or null when it fails. */
        private fun run(vararg command: String): String? {
            val process = ProcessBuilder("/system/bin/${command.first()}", *command.drop(1).toTypedArray())
                .redirectErrorStream(true)
                .start()
            val said = process.inputStream.bufferedReader().readText()
            return if (process.waitFor() == 0) said else null
        }

        /**
         * The on-screen keyboard shows inside the app's window. On the
         * phone's screen, Otter's window would decide about it, and hide it.
         */
        private fun keyboardInWindow(display: Int) {
            try {
                val service = Class.forName("android.os.ServiceManager")
                    .getMethod("getService", String::class.java).invoke(null, "window")
                val windows = Class.forName("android.view.IWindowManager\$Stub")
                    .getMethod("asInterface", IBinder::class.java).invoke(null, service)!!
                windows.javaClass
                    .getMethod("setDisplayImePolicy", Int::class.java, Int::class.java)
                    .invoke(windows, display, LOCAL)
            } catch (error: ReflectiveOperationException) {
                Log.w(TAG, "The keyboard stays where Android puts it", error)
            }
        }

        /** Tells Otter about apps that closed by themselves. */
        private fun look() {
            val open = synchronized(shown) { shown.keys.toList() }
            if (open.isNotEmpty()) {
                val busy = tasks().map { it.second }
                for (id in open) {
                    val shown = at(id) ?: continue
                    if (id in busy) {
                        shown.seen = true
                    } else if (shown.seen) {
                        close(id)
                        synchronized(this.shown) { events }?.ended(id)
                    }
                }
            }
            main.postDelayed(::look, LOOK)
        }

        private fun tasksOn(display: Int) = tasks().filter { it.second == display }.map { it.first }

        /** Every open task and the display it is on. */
        private fun tasks(): List<Pair<Int, Int>> {
            val tasks = Class.forName("android.app.ActivityTaskManager")
            val manager = tasks.getMethod("getInstance").invoke(null)
            val running = tasks.getMethod("getTasks", Int::class.java)
                .invoke(manager, 100) as List<*>
            return running.filterNotNull().map {
                it.javaClass.getField("taskId").getInt(it) to it.javaClass.getField("displayId").getInt(it)
            }
        }
    }

    private const val LOOK = 700L

    /** WindowManager's hidden DISPLAY_IME_POLICY_LOCAL. */
    private const val LOCAL = 0

    // Touching the app gives it the phone's focus, and with it the keyboard:
    // Android's on-screen keyboard only serves the display that has it.
    //
    // DisplayManager's hidden VIRTUAL_DISPLAY_FLAG_*, by name. It's
    // public because System UI brings the keyboard, and can't reach a private
    // one.
    private const val PUBLIC = 1 shl 0
    private const val OWN_CONTENT_ONLY = 1 shl 3
    private const val SUPPORTS_TOUCH = 1 shl 6
    private const val DESTROY_CONTENT_ON_REMOVAL = 1 shl 8
    private const val TRUSTED = 1 shl 10
    private const val TOUCH_FEEDBACK_DISABLED = 1 shl 13
    private const val FLAGS = PUBLIC or OWN_CONTENT_ONLY or SUPPORTS_TOUCH or
        DESTROY_CONTENT_ON_REMOVAL or TRUSTED or TOUCH_FEEDBACK_DISABLED
}
