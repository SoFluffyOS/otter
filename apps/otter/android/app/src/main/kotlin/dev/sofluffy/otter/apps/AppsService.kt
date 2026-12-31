package dev.sofluffy.otter.apps

import android.content.Context

/**
 * [AppsHelper] as Shizuku starts it: Shizuku makes one from Otter's own
 * [context], in a process with the rights it has itself, those of `adb shell`
 * or of root, and hands it to Otter.
 */
internal class AppsService(context: Context) :
    AppsHelper.Line(AppsHelper.ShellContext(context), context.applicationInfo.uid)
