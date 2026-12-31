package dev.sofluffy.otter

import android.content.ClipboardManager
import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * When the clipboard last changed, so a picture a Linux program copied isn't
 * pasted in place of something newer. Only the time is asked for: what was
 * copied stays unread.
 */
class ClipboardStamp(context: Context, messenger: BinaryMessenger) {
    private val clipboard = context.getSystemService(ClipboardManager::class.java)
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/clipboard")

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "stamp" -> result.success(clipboard.primaryClipDescription?.timestamp)
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
