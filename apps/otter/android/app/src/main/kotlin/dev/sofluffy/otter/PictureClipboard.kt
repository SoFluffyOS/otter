package dev.sofluffy.otter

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/**
 * Pictures on Android's clipboard, which Flutter's own leaves out, and when
 * the clipboard last changed. What's on it is read only when a program pastes
 * it; until then only its description is.
 */
class PictureClipboard(private val context: Context, messenger: BinaryMessenger) {
    private val clipboard = context.getSystemService(ClipboardManager::class.java)
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/clipboard")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "stamp" -> result.success(clipboard.primaryClipDescription?.timestamp)
                "pictureTypes" -> result.success(pictureTypes())
                "readPicture" -> {
                    val type = call.argument<String>("type")!!
                    val uri = clipboard.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
                    later(result) { uri?.let { read(it, type) } }
                }
                "writePicture" -> {
                    val bytes = call.argument<ByteArray>("bytes")!!
                    val type = call.argument<String>("type")!!
                    later(result) {
                        val uri = keep(bytes, type)
                        clipboard.setPrimaryClip(
                            ClipData.newUri(context.contentResolver, "Otter", uri),
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    /** Runs [work] off the main thread and answers with what it gives, or null if it fails. */
    private fun later(result: MethodChannel.Result, work: () -> Any?) = worker.execute {
        val value = try {
            work().takeIf { it != Unit }
        } catch (error: IOException) {
            failed(error)
        } catch (error: SecurityException) {
            failed(error)
        } catch (error: OutOfMemoryError) {
            failed(error)
        }
        main.post { result.success(value) }
    }

    private fun failed(error: Throwable): Any? {
        Log.w("Otter", "clipboard picture: ${error.javaClass.simpleName}")
        return null
    }

    /**
     * What the picture can be read as: PNG, which every program knows, after
     * its own type. Empty when there's no picture, or text beside it.
     */
    private fun pictureTypes(): List<String> {
        val description = clipboard.primaryClipDescription ?: return emptyList()
        if (description.hasMimeType(ClipDescription.MIMETYPE_TEXT_PLAIN)) return emptyList()
        val own = description.filterMimeTypes("image/*") ?: return emptyList()
        return (own.filter { '*' !in it } + PNG).distinct()
    }

    private fun read(uri: Uri, type: String): ByteArray? {
        val bytes = context.contentResolver.openInputStream(uri)?.use(::readAll) ?: return null
        if (context.contentResolver.getType(uri) == type) return bytes
        if (type != PNG) return null
        val bitmap = decode(bytes) ?: return null
        return ByteArrayOutputStream().also {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
            bitmap.recycle()
        }.toByteArray()
    }

    private fun readAll(input: InputStream): ByteArray {
        val all = ByteArrayOutputStream()
        val part = ByteArray(64 * 1024)
        while (true) {
            val count = input.read(part)
            if (count < 0) return all.toByteArray()
            all.write(part, 0, count)
            if (all.size() > LIMIT) throw IOException("too large")
        }
    }

    /** A photo's own turn, as its camera noted it, is kept where Android can. */
    private fun decode(bytes: ByteArray): Bitmap? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(ByteBuffer.wrap(bytes))) { it, _, _ ->
                it.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }
        } else {
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        }

    /** Keeps the picture where the app that pastes it can read it, in place of the last one. */
    private fun keep(bytes: ByteArray, type: String): Uri {
        val folder = File(context.cacheDir, "copies")
        folder.mkdirs()
        folder.listFiles()?.forEach(File::delete)
        val ending = MimeTypeMap.getSingleton().getExtensionFromMimeType(type) ?: "png"
        val file = File(folder, "${System.currentTimeMillis()}.$ending")
        file.writeBytes(bytes)
        return FileProvider.getUriForFile(context, "${context.packageName}.files", file)
    }

    private companion object {
        const val PNG = "image/png"
        const val LIMIT = 64 shl 20
    }
}
