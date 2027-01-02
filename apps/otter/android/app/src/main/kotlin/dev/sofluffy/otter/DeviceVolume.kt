package dev.sofluffy.otter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaRouter2
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * How loud music, videos and games play on the phone, or on what is plugged
 * into it, and where. The desktop shows it and changes it, and hears of
 * changes made with the phone's buttons.
 */
class DeviceVolume(private val context: Context, messenger: BinaryMessenger) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/volume")

    private val changes = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = tell()
    }

    private val devices = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(added: Array<AudioDeviceInfo>) = tell()

        override fun onAudioDevicesRemoved(removed: Array<AudioDeviceInfo>) = tell()
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> result.success(read())
                "set" -> {
                    change { audio.setStreamVolume(STREAM, call.arguments as Int, 0) }
                    result.success(read())
                }
                "mute" -> {
                    mute(call.arguments == true)
                    result.success(read())
                }
                "choose" -> result.success(choose())
                else -> result.notImplemented()
            }
        }
        // Sent by the system for the buttons, for other apps, and when
        // headphones or a monitor, which have a volume of their own, come
        // and go.
        val news = IntentFilter().apply {
            addAction("android.media.VOLUME_CHANGED_ACTION")
            addAction("android.media.STREAM_MUTE_CHANGED_ACTION")
            addAction("android.media.STREAM_DEVICES_CHANGED_ACTION")
        }
        ContextCompat.registerReceiver(context, changes, news, ContextCompat.RECEIVER_NOT_EXPORTED)
        audio.registerAudioDeviceCallback(devices, Handler(Looper.getMainLooper()))
    }

    private fun tell() = channel.invokeMethod("changed", read())

    /** Null on a device whose volume is fixed, as with some TVs. */
    private fun read(): Map<String, Any>? {
        if (audio.isVolumeFixed) return null
        return mapOf(
            "level" to audio.getStreamVolume(STREAM),
            "most" to audio.getStreamMaxVolume(STREAM),
            "muted" to audio.isStreamMute(STREAM),
            "choice" to hasChoice(),
        )
    }

    /** Whether Android has a list to open, and more in it than the phone itself. */
    private fun hasChoice() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
        audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any { it.type !in PHONE }

    /** Opens Android's list of speakers and headphones, always on the phone. */
    private fun choose(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return false
        val shown = MediaRouter2.getInstance(context).showSystemOutputSwitcher()
        if (shown) DesktopChannels.listOpened()
        return shown
    }

    private fun mute(on: Boolean) = change {
        audio.adjustStreamVolume(STREAM, if (on) AudioManager.ADJUST_MUTE else AudioManager.ADJUST_UNMUTE, 0)
        // It was turned all the way down before, and not muted.
        if (!on && audio.getStreamVolume(STREAM) == 0) {
            audio.setStreamVolume(STREAM, (audio.getStreamMaxVolume(STREAM) / 4).coerceAtLeast(1), 0)
        }
    }

    private fun change(act: () -> Unit) {
        try {
            act()
        } catch (_: SecurityException) {
            // Do Not Disturb keeps it as it is.
        }
    }

    fun dispose() {
        context.unregisterReceiver(changes)
        audio.unregisterAudioDeviceCallback(devices)
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val STREAM = AudioManager.STREAM_MUSIC

        /** What every phone has, and can't be chosen over another. */
        val PHONE = setOf(
            AudioDeviceInfo.TYPE_BUILTIN_EARPIECE,
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER,
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER_SAFE,
            AudioDeviceInfo.TYPE_TELEPHONY,
            AudioDeviceInfo.TYPE_REMOTE_SUBMIX,
            AudioDeviceInfo.TYPE_FM,
        )
    }
}
