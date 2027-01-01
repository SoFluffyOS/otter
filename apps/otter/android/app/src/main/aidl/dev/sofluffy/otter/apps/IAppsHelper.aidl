package dev.sofluffy.otter.apps;

import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.Surface;
import dev.sofluffy.otter.apps.IAppsEvents;

/** What Otter asks of AppsHelper: one display for each app window. */
interface IAppsHelper {
    /** Must come first. The helper ends when Otter does. */
    void attach(IAppsEvents events);

    /**
     * Whether the phone's own screen keeps the focus while an app is in use,
     * as it must while the phone is the keyboard of a monitor. Apps that are
     * open follow.
     */
    void setApart(boolean apart);

    /**
     * Starts an activity on a display of its own, drawn to surface. Returns the display, or -1.
     * With alone it's as setAlone says from the start.
     */
    int open(String activity, in Surface surface, int width, int height, int density, boolean alone);

    /**
     * Whether the phone's own screen keeps the focus while the app on display is in use, as it must
     * for a game whose keys Otter turns into touches.
     */
    void setAlone(int display, boolean alone);

    void resize(int display, in Surface surface, int width, int height, int density);

    /** Where the display is drawn from now on; null while nobody looks. */
    void show(int display, in @nullable Surface surface);

    oneway void touch(int display, in MotionEvent event);

    oneway void key(int display, in KeyEvent event);

    /** Closes the display, and leaves its app open on the phone's own screen. */
    void toPhone(int display);

    /** Closes the display and the app on it. */
    void close(int display);
}
