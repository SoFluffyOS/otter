package dev.sofluffy.otter

import android.app.Activity
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Keeps the screen on while a program plays a video. It's the view that asks,
 * and not the window, which the touchpad asks by; Android listens only while
 * the view shows.
 */
class ScreenOn(activity: Activity, messenger: BinaryMessenger) {
    init {
        val channel = MethodChannel(messenger, "dev.sofluffy.otter/screen")
        channel.setMethodCallHandler { call, result ->
            if (call.method == "keepOn") {
                activity.findViewById<View>(FlutterActivity.FLUTTER_VIEW_ID)?.keepScreenOn = call.arguments == true
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        // The desktop may have come here from another screen during a video.
        channel.invokeMethod("attached", null)
    }
}
