package dev.sofluffy.otter.apps

import android.os.Handler
import android.os.Looper
import android.os.RemoteException
import android.util.Log

/** Otter's line to [AppsHelper], while one runs. Used on the main thread. */
object AppsLink {
    private val main = Handler(Looper.getMainLooper())

    var helper: IAppsHelper? = null
        private set

    /** Told when the helper comes or goes. */
    var onChanged: (() -> Unit)? = null

    /** Told when the app on a display closed by itself. */
    var onEnded: ((Int) -> Unit)? = null

    /** Told when the app on a display wants another orientation. */
    var onWants: ((Int, Int) -> Unit)? = null

    private val events = object : IAppsEvents.Stub() {
        override fun ended(display: Int) {
            main.post { onEnded?.invoke(display) }
        }

        override fun wants(display: Int, orientation: Int) {
            main.post { onWants?.invoke(display, orientation) }
        }
    }

    fun attach(next: IAppsHelper) {
        next.attach(events)
        next.asBinder().linkToDeath({
            main.post {
                if (helper !== next) return@post
                helper = null
                onChanged?.invoke()
            }
        }, 0)
        main.post {
            helper = next
            onChanged?.invoke()
        }
    }

    /** Asks the helper for something, or gives null when it's gone or can't. */
    fun <T> ask(what: IAppsHelper.() -> T): T? = try {
        helper?.what()
    } catch (_: RemoteException) {
        null
    } catch (error: RuntimeException) {
        // What it throws comes out here, and may not take Otter with it.
        Log.w("Otter", "apps helper: ${error.javaClass.simpleName}")
        null
    }
}
