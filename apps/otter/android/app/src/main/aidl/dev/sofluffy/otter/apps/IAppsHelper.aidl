package dev.sofluffy.otter.apps;

import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.Surface;
import dev.sofluffy.otter.apps.IAppsEvents;

/** What Otter asks of AppsHelper: one display for each app window. */
interface IAppsHelper {
    /** Must come first. The helper ends when Otter does. */
    void attach(IAppsEvents events);

    /** Starts an activity on a display of its own, drawn to surface. Returns the display, or -1. */
    int open(String activity, in Surface surface, int width, int height, int density);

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
