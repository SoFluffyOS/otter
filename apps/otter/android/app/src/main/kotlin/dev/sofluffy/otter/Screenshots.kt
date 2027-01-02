package dev.sofluffy.otter

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Keeps pictures of the desktop where the phone has its own screenshots, so
 * they show in every gallery. Android 10 and later let an app add one there
 * without a permission.
 */
class Screenshots(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/screenshots")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler { call, result ->
            when {
                call.method == "supported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
                call.method == "keep" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> {
                    val name = call.argument<String>("name").orEmpty()
                    val png = call.argument<ByteArray>("png") ?: ByteArray(0)
                    worker.execute {
                        val path = keep(name, png)
                        main.post { result.success(path) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Where the picture is now, or null if it couldn't be written. */
    @RequiresApi(Build.VERSION_CODES.Q)
    private fun keep(name: String, png: ByteArray): String? {
        val pictures = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val about = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_PICTURES}/${Environment.DIRECTORY_SCREENSHOTS}",
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val files = context.contentResolver
        val picture = try {
            files.insert(pictures, about)
        } catch (_: RuntimeException) {
            null
        } ?: return null
        return try {
            (files.openOutputStream(picture) ?: throw IOException()).use { it.write(png) }
            files.update(picture, ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }, null, null)
            files.query(picture, arrayOf(MediaStore.Images.Media.DATA), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
        } catch (_: IOException) {
            drop(picture)
        } catch (_: RuntimeException) {
            // Android's picture store has failures of its own.
            drop(picture)
        }
    }

    private fun drop(picture: Uri): String? {
        try {
            context.contentResolver.delete(picture, null, null)
        } catch (_: RuntimeException) {
            // Android clears what was never finished after a week.
        }
        return null
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }
}
