package dev.sofluffy.otter

import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import java.io.FileDescriptor

/**
 * Waits for one end of a pipe, for as long as it takes: another thread can
 * [stop] the wait, so the one that waits never has to look by itself and
 * wake the phone for it.
 */
class PipeWait(pipe: FileDescriptor, events: Int) {
    private val stopping = Os.pipe()
    private val waiting = arrayOf(
        StructPollfd().apply {
            fd = pipe
            this.events = events.toShort()
        },
        StructPollfd().apply {
            fd = stopping[0]
            this.events = OsConstants.POLLIN.toShort()
        },
    )
    private var closed = false

    @Volatile
    var stopped = false
        private set

    /** Whether the pipe is ready: false after [timeout] ms, or once stopped. */
    fun ready(timeout: Int): Boolean =
        Os.poll(waiting, timeout) > 0 && !stopped && waiting[0].revents.toInt() != 0

    /** Ends the wait, from any thread. */
    @Synchronized
    fun stop() {
        if (stopped) return
        stopped = true
        if (!closed) Os.write(stopping[1], ByteArray(1), 0, 1)
    }

    /** For the thread that waited, when it is done. */
    @Synchronized
    fun close() {
        closed = true
        stopping.forEach(Os::close)
    }

    companion object {
        /** No end to the wait but [stop]. */
        const val FOREVER = -1
    }
}
