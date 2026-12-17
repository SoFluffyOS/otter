package dev.sofluffy.otter_display

import android.view.Display

/**
 * The rules for which screens count as monitors, kept apart from Android
 * classes so they can be tested on the JVM.
 */
object MonitorRules {
    /**
     * Whether a display is a monitor Otter may offer: not the phone's own
     * screen, still valid, switched on, and not a private display another
     * app made for itself.
     */
    fun isMonitor(id: Int, valid: Boolean, state: Int, flags: Int): Boolean {
        if (id == Display.DEFAULT_DISPLAY || !valid) return false
        if (flags and Display.FLAG_PRIVATE != 0) return false
        return state != Display.STATE_OFF
    }

    /**
     * What opening on a display comes to, before trying: gone when it is no
     * longer a monitor, refused when the system says no, already open when
     * the desktop shows there now.
     */
    fun outcomeBefore(isMonitor: Boolean, allowed: Boolean, openOn: Int?, id: Int): OpenOutcome? {
        if (!isMonitor) return OpenOutcome.GONE
        if (!allowed) return OpenOutcome.NOT_ALLOWED
        if (openOn == id) return OpenOutcome.ALREADY_OPEN
        return null
    }
}
