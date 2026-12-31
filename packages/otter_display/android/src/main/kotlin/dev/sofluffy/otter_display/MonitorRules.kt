package dev.sofluffy.otter_display

import android.view.Display

/**
 * The rules for which screens count as monitors, kept apart from Android
 * classes so they can be tested on the JVM.
 */
object MonitorRules {
    /**
     * Whether a display is a monitor Otter may offer: not the phone's own
     * screen, still valid, switched on, and not a display made for one app:
     * a private one of another app's, or the one behind an Android app in an
     * Otter window.
     */
    fun isMonitor(id: Int, valid: Boolean, state: Int, flags: Int, name: String): Boolean {
        if (id == Display.DEFAULT_DISPLAY || !valid) return false
        if (flags and Display.FLAG_PRIVATE != 0 || name == APP_DISPLAY) return false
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

    /**
     * How long to wait before opening on a monitor that appeared at [addedAt]
     * (null when it was there before Otter looked). Android sets a new
     * monitor up for its own desktop, status bar and taskbar, a moment after
     * it appears; opening sooner starts Otter's window at the wrong size.
     */
    fun settleDelay(addedAt: Long?, now: Long, settle: Long = SETTLE_MILLIS): Long {
        if (addedAt == null) return 0
        return (settle - (now - addedAt)).coerceIn(0, settle)
    }

    /** What the displays behind Android apps in Otter windows are called. */
    const val APP_DISPLAY = "otter-app"

    const val SETTLE_MILLIS = 800L
}
