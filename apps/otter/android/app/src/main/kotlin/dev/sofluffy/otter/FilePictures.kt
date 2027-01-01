package dev.sofluffy.otter

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.pdf.PdfRenderer
import android.media.MediaMetadataRetriever
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Pictures of what is in a file, for Files: a video's frame, a song's cover, a
 * PDF's first page, an app's icon, and photos in formats only Android reads.
 */
object FilePictures {
    private const val LARGEST = 2048

    private val work = Executors.newFixedThreadPool(2)
    private val main = Handler(Looper.getMainLooper())

    /** Answers with a picture about [side] pixels across its shorter side, or null. */
    fun make(context: Context, path: String, side: Int, result: MethodChannel.Result) {
        val app = context.applicationContext
        work.execute {
            val bytes = try {
                picture(app, File(path), side.coerceIn(16, LARGEST))?.let(::encode)
            } catch (_: Exception) {
                // Broken, locked, or not what its name says.
                null
            } catch (_: OutOfMemoryError) {
                null
            }
            main.post { result.success(bytes) }
        }
    }

    private fun picture(context: Context, file: File, side: Int): Bitmap? =
        when (file.extension.lowercase()) {
            "apk" -> icon(context, file, side)
            "pdf" -> page(file, side)
            "heic", "heif" -> photo(file, side)
            else -> media(file, side)
        }

    private fun icon(context: Context, file: File, side: Int): Bitmap? {
        val packages = context.packageManager
        @Suppress("DEPRECATION")
        val app = packages.getPackageArchiveInfo(file.path, 0)?.applicationInfo ?: return null
        // Its icon is in the file, which Android doesn't say by itself.
        app.sourceDir = file.path
        app.publicSourceDir = file.path
        if (app.icon == 0) return null
        val icon = app.loadIcon(packages)
        val bitmap = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
        icon.setBounds(0, 0, side, side)
        icon.draw(Canvas(bitmap))
        return bitmap
    }

    private fun page(file: File, side: Int): Bitmap? =
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { opened ->
            PdfRenderer(opened).use { document ->
                if (document.pageCount == 0) return null
                document.openPage(0).use { page ->
                    val (width, height) = sized(page.width, page.height, side, enlarge = true)
                    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                    // Pages are see-through where nothing is printed.
                    bitmap.eraseColor(Color.WHITE)
                    page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    bitmap
                }
            }
        }

    private fun photo(file: File, side: Int): Bitmap? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return null
        return ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
            val (width, height) = sized(info.size.width, info.size.height, side)
            decoder.setTargetSize(width, height)
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
    }

    /** The cover in a song or a video, or else a frame from the middle: many videos begin black. */
    private fun media(file: File, side: Int): Bitmap? {
        val media = MediaMetadataRetriever()
        try {
            media.setDataSource(file.path)
            media.embeddedPicture?.let { cover(it, side) }?.let { return it }
            fun number(key: Int) = media.extractMetadata(key)?.toLongOrNull() ?: 0
            if (media.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_VIDEO) == null) return null
            val middle = number(MediaMetadataRetriever.METADATA_KEY_DURATION) * 1000 / 2
            val option = MediaMetadataRetriever.OPTION_CLOSEST_SYNC
            val frame = media.getFrameAtTime(middle, option) ?: media.frameAtTime ?: return null
            val (width, height) = sized(frame.width, frame.height, side)
            return Bitmap.createScaledBitmap(frame, width, height, true)
        } finally {
            media.release()
        }
    }

    private fun cover(bytes: ByteArray, side: Int): Bitmap? {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        var sample = 1
        while (min(options.outWidth, options.outHeight) / (sample * 2) >= side) sample *= 2
        return BitmapFactory.decodeByteArray(
            bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample },
        )
    }

    /** The size with [side] across the shorter side, never so long that it takes much memory. */
    private fun sized(width: Int, height: Int, side: Int, enlarge: Boolean = false): Pair<Int, Int> {
        var scale = side.toDouble() / min(width, height)
        if (!enlarge) scale = min(scale, 1.0)
        scale = min(scale, LARGEST.toDouble() / max(width, height))
        return Pair(
            (width * scale).roundToInt().coerceAtLeast(1),
            (height * scale).roundToInt().coerceAtLeast(1),
        )
    }

    private fun encode(bitmap: Bitmap): ByteArray {
        val out = ByteArrayOutputStream()
        val format = if (bitmap.hasAlpha()) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
        bitmap.compress(format, 85, out)
        return out.toByteArray()
    }
}
