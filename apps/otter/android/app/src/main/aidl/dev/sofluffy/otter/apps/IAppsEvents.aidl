package dev.sofluffy.otter.apps;

/** What AppsHelper tells Otter. */
oneway interface IAppsEvents {
    /** The app on this display closed by itself. */
    void ended(int display);

    /**
     * The app on this display wants another shape: one of ActivityInfo's
     * SCREEN_ORIENTATION_*.
     */
    void wants(int display, int orientation);
}
