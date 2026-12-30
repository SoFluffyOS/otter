package dev.sofluffy.otter.apps;

/** What AppsHelper tells Otter. */
oneway interface IAppsEvents {
    /** The app on this display closed by itself. */
    void ended(int display);
}
