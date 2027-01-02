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
import android.os.PersistableBundle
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
 * What Flutter's own clipboard leaves out of Android's: pictures, when it last
 * changed, and whether a text is a secret. What another app copied is read only
 * when a program pastes it, or the person asks what was copied; until then only
 * its description is.
 */
class PictureClipboard(private val context: Context, messenger: BinaryMessenger) {
    private val clipboard = context.getSystemService(ClipboardManager::class.java)
    private val channel = MethodChannel(messenger, "dev.sofluffy.otter/clipboard")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val changed = ClipboardManager.OnPrimaryClipChangedListener {
        channel.invokeMethod("changed", null)
    }

    init {
        clipboard.addPrimaryClipChangedListener(changed)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "stamp" -> result.success(clipboard.primaryClipDescription?.timestamp)
                "copied" -> result.success(copied(any = call.argument<Boolean>("any")!!))
                "writeSecret" -> {
                    writeSecret(call.argument<String>("text")!!)
                    result.success(null)
                }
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
        clipboard.removePrimaryClipChangedListener(changed)
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    /**
     * The text on the clipboard with when it was copied, unless it's a secret.
     * Android tells the person when an app reads what another copied, so that is
     * read only for [any]; without, only what Flutter's own clipboard wrote is.
     */
    private fun copied(any: Boolean): Map<String, Any>? {
        val description = clipboard.primaryClipDescription ?: return null
        if (description.extras?.getBoolean(SENSITIVE) == true) return null
        if (!any && description.label != FLUTTER_LABEL) return null
        if (!description.hasMimeType("text/*")) return null
        val clip = try {
            clipboard.primaryClip
        } catch (error: SecurityException) {
            failed(error)
            null
        }
        val text = clip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.text ?: return null
        return mapOf("stamp" to clip.description.timestamp, "text" to text.toString())
    }

    /** Copies [text] so that Android, keyboards and Otter don't show or keep it. */
    private fun writeSecret(text: String) {
        val clip = ClipData.newPlainText(FLUTTER_LABEL, text)
        clip.description.extras = PersistableBundle().apply { putBoolean(SENSITIVE, true) }
        clipboard.setPrimaryClip(clip)
    }

    /** Runs [work] off the main thread and answers with what it gives, or null if it fails. */
    private fun later(result: MethodChannel.Result, work: () -> Any?) = worker.execute {
        val value = try {
            work().takeIf { it != Unit }
        } catch (error: IOException) {
            failed(error)
        } catch (error: RuntimeException) {
            // Also one thrown by the app the picture is from.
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

        /** `ClipDescription.EXTRA_IS_SENSITIVE`, which older versions of Android don't name. */
        const val SENSITIVE = "android.content.extra.IS_SENSITIVE"

        /** What Flutter's own clipboard calls every text it writes. */
        const val FLUTTER_LABEL = "text label?"
        const val LIMIT = 64 shl 20
    }
}
