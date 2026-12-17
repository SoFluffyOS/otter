package dev.sofluffy.otter_display

import android.view.Display
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class MonitorRulesTest {
    @Test
    fun thePhonesOwnScreenIsNoMonitor() {
        assertFalse(MonitorRules.isMonitor(Display.DEFAULT_DISPLAY, true, Display.STATE_ON, 0))
    }

    @Test
    fun anotherAppsPrivateDisplayIsNoMonitor() {
        assertFalse(MonitorRules.isMonitor(3, true, Display.STATE_ON, Display.FLAG_PRIVATE))
    }

    @Test
    fun anAttachedScreenThatIsOnIsAMonitor() {
        assertTrue(MonitorRules.isMonitor(2, true, Display.STATE_ON, Display.FLAG_PRESENTATION))
        assertFalse(MonitorRules.isMonitor(2, true, Display.STATE_OFF, 0))
        assertFalse(MonitorRules.isMonitor(2, false, Display.STATE_ON, 0))
    }

    @Test
    fun openingSaysWhyItCannot() {
        assertEquals(OpenOutcome.GONE, MonitorRules.outcomeBefore(false, true, null, 2))
        assertEquals(OpenOutcome.NOT_ALLOWED, MonitorRules.outcomeBefore(true, false, null, 2))
        assertEquals(OpenOutcome.ALREADY_OPEN, MonitorRules.outcomeBefore(true, true, 2, 2))
        assertNull(MonitorRules.outcomeBefore(true, true, 4, 2))
    }

    @Test
    fun aNewMonitorSettlesBeforeOtterOpensOnIt() {
        assertEquals(0L, MonitorRules.settleDelay(null, now = 5_000))
        assertEquals(800L, MonitorRules.settleDelay(5_000, now = 5_000))
        assertEquals(300L, MonitorRules.settleDelay(5_000, now = 5_500))
        assertEquals(0L, MonitorRules.settleDelay(5_000, now = 9_000))
    }
}
