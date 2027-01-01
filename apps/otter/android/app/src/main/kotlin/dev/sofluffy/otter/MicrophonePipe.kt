package dev.sofluffy.otter

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.FileDescriptor
import kotlin.concurrent.thread

/**
 * Feeds what the microphone hears to Debian's PulseAudio through a pipe: one
 * channel in 16 bits.
 *
 * PulseAudio reads the pipe only while a program records. So the pipe is kept
 * full of silence, and the microphone is open only from when that is read
 * until nothing is any more.
 */
class MicrophonePipe(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/microphone")
    private val main = Handler(Looper.getMainLooper())
    private var feeding: Feeder? = null

    /** What the notification says while a program records. */
    private var title = ""
    private var category = ""

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    close()
                    title = call.argument<String>("title").orEmpty()
                    category = call.argument<String>("channel").orEmpty()
                    try {
                        feeding = Feeder(
                            pipe(call.argument<String>("path")!!),
                            call.argument<Int>("rate")!!,
                        )
                        result.success(null)
                    } catch (error: ErrnoException) {
                        result.error("pipe", error.message, null)
                    }
                }
                "close" -> {
                    close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        close()
    }

    private fun close() {
        feeding?.stopped = true
        feeding = null
        MicrophoneService.hide(context)
    }

    private fun pipe(path: String): FileDescriptor {
        // Open for reading as well, so writing doesn't fail when PulseAudio
        // ends, and what nobody read can be taken out again.
        val pipe = Os.open(path, OsConstants.O_RDWR or OsConstants.O_NONBLOCK, 0)
        // As Linux makes it, a pipe holds most of a second.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                Os.fcntlInt(pipe, F_SETPIPE_SZ, 8192)
            } catch (_: ErrnoException) {
                // It starts a little late, then.
            }
        }
        return pipe
    }

    private fun allowed() =
        context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private inner class Feeder(private val pipe: FileDescriptor, private val rate: Int) {
        @Volatile
        var stopped = false

        /** A fiftieth of a second. A pipe takes all of so little, or nothing. */
        private val chunk = ByteArray(rate / 50 * 2)
        private val silence = ByteArray(chunk.size)

        init {
            thread(name = "otter-microphone", priority = Thread.MAX_PRIORITY) {
                try {
                    feed()
                } catch (error: ErrnoException) {
                    Log.w("Otter", "The microphone stopped: ${error.message}")
                } finally {
                    Os.close(pipe)
                }
            }
        }

        private fun feed() {
            val room = arrayOf(
                StructPollfd().apply {
                    fd = pipe
                    events = OsConstants.POLLOUT.toShort()
                },
            )
            var microphone: AudioRecord? = null
            var listening = false
            var quiet = 0
            var silent = 0
            try {
                rest()
                while (!stopped) {
                    if (Os.poll(room, POLL) == 0) {
                        quiet += POLL
                        if (listening && quiet >= REST) {
                            microphone?.release()
                            microphone = null
                            listening = false
                            tell(listening = false, allowed = true)
                            rest()
                        }
                        continue
                    }
                    quiet = 0
                    if (!listening) {
                        listening = true
                        silent = 0
                        tell(listening = true, allowed = allowed())
                    }
                    // The person may be answering Android's question: looks
                    // again every half a second.
                    if (microphone == null && silent++ % 25 == 0) {
                        microphone = microphone()
                        if (microphone != null) tell(listening = true, allowed = true)
                    }
                    val heard = microphone?.read(chunk, 0, chunk.size)
                    if (heard == null) {
                        Thread.sleep(20)
                        write(silence, silence.size)
                    } else if (heard > 0) {
                        write(chunk, heard)
                    } else {
                        // Such as after a headset went. A new one finds its
                        // way.
                        microphone?.release()
                        microphone = null
                        silent = 1
                    }
                }
            } finally {
                microphone?.release()
            }
        }

        /** Fills the pipe with silence, in place of what nobody read. */
        private fun rest() {
            try {
                while (Os.read(pipe, chunk, 0, chunk.size) > 0) Unit
            } catch (error: ErrnoException) {
                if (error.errno != OsConstants.EAGAIN) throw error
            }
            while (write(silence, silence.size)) Unit
        }

        private fun write(bytes: ByteArray, length: Int): Boolean = try {
            Os.write(pipe, bytes, 0, length)
            true
        } catch (error: ErrnoException) {
            if (error.errno != OsConstants.EAGAIN) throw error
            false
        }

        private fun microphone(): AudioRecord? {
            if (!allowed()) return null
            val least = AudioRecord.getMinBufferSize(
                rate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            val microphone = try {
                AudioRecord(
                    MediaRecorder.AudioSource.MIC,
                    rate,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    maxOf(least, chunk.size * 4),
                )
            } catch (_: IllegalArgumentException) {
                // No microphone takes this rate.
                return null
            } catch (_: SecurityException) {
                // Just taken away.
                return null
            }
            if (microphone.state == AudioRecord.STATE_INITIALIZED) {
                try {
                    microphone.startRecording()
                    return microphone
                } catch (_: IllegalStateException) {
                    // Another app has it to itself.
                }
            }
            microphone.release()
            return null
        }

        private fun tell(listening: Boolean, allowed: Boolean) = main.post {
            if (stopped) return@post
            // Android silences an app that goes to the background, unless it
            // has a notification that says what for.
            if (listening && allowed) {
                MicrophoneService.show(context, category, title)
            } else {
                MicrophoneService.hide(context)
            }
            channel.invokeMethod("listening", mapOf("on" to listening, "allowed" to allowed))
        }
    }

    private companion object {
        /** Linux' own number for it, which Android's `OsConstants` lacks. */
        const val F_SETPIPE_SZ = 1031

        /** How long to wait for a reader at a time, in milliseconds. */
        const val POLL = 200

        /** How long without one until the microphone closes. */
        const val REST = 600
    }
}
