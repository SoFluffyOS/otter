package dev.sofluffy.otter

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileDescriptor
import kotlin.concurrent.thread

/**
 * Plays what Debian's PulseAudio writes into a pipe: stereo in 16 bits.
 *
 * PulseAudio writes as fast as the pipe takes it, so playing sets the pace.
 * While nothing plays it writes nothing, and Android's side rests too.
 */
class SoundPipe(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/sound")
    private var playing: Player? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    close()
                    try {
                        playing = Player(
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
        playing?.stopped = true
        playing = null
    }

    private fun pipe(path: String): FileDescriptor {
        File(path).delete()
        Os.mkfifo(path, OsConstants.S_IRUSR or OsConstants.S_IWUSR)
        // Open for writing as well, so it doesn't end when PulseAudio does.
        val pipe = Os.open(path, OsConstants.O_RDWR or OsConstants.O_NONBLOCK, 0)
        // A third of a second fits in a pipe as Linux makes it, and sound
        // would come that much late. The smallest is a fiftieth.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                Os.fcntlInt(pipe, F_SETPIPE_SZ, 4096)
            } catch (_: ErrnoException) {
                // Late, then.
            }
        }
        return pipe
    }

    private class Player(private val pipe: FileDescriptor, private val rate: Int) {
        @Volatile
        var stopped = false

        init {
            thread(name = "otter-sound", priority = Thread.MAX_PRIORITY) {
                try {
                    play()
                } catch (error: ErrnoException) {
                    Log.w("Otter", "Sound stopped: ${error.message}")
                } finally {
                    Os.close(pipe)
                }
            }
        }

        private fun play() {
            val chunk = ByteArray(4096)
            val waiting = arrayOf(
                StructPollfd().apply {
                    fd = pipe
                    events = OsConstants.POLLIN.toShort()
                },
            )
            var track: AudioTrack? = null
            var quiet = 0
            try {
                while (!stopped) {
                    if (Os.poll(waiting, POLL) == 0) {
                        // Let go of the speaker once nothing has come for a
                        // while.
                        quiet += POLL
                        if (quiet >= REST) {
                            track?.release()
                            track = null
                        }
                        continue
                    }
                    quiet = 0
                    val length = Os.read(pipe, chunk, 0, chunk.size)
                    val speaker = track ?: track().also {
                        track = it
                        it.play()
                    }
                    // Waits until there is room.
                    if (speaker.write(chunk, 0, length) < 0) {
                        // Such as after headphones went. A new one finds its
                        // way.
                        speaker.release()
                        track = null
                    }
                }
            } finally {
                track?.release()
            }
        }

        private fun track(): AudioTrack {
            val least = AudioTrack.getMinBufferSize(
                rate,
                AudioFormat.CHANNEL_OUT_STEREO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            return AudioTrack(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_UNKNOWN)
                    .build(),
                AudioFormat.Builder()
                    .setSampleRate(rate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .build(),
                least,
                AudioTrack.MODE_STREAM,
                0,
            )
        }
    }

    private companion object {
        /** Linux' own number for it, which Android's `OsConstants` lacks. */
        const val F_SETPIPE_SZ = 1031

        /** How long to wait for sound at a time, in milliseconds. */
        const val POLL = 200

        /** How long without sound until the speaker rests. */
        const val REST = 1000
    }
}
