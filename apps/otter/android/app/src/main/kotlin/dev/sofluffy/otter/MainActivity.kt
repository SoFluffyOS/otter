package dev.sofluffy.otter

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.storage.StorageManager
import android.provider.Settings
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import android.app.Activity
import dev.sofluffy.otter_display.DisplayHub
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Set before Dart can ask for a monitor.
        DisplayHub.monitorActivity = MonitorActivity::class.java
        OtterChannels(this).attach(flutterEngine)
    }
}

/**
 * The app's own channels: the battery and the device's storage for Files.
 * Both the phone's engine and the monitor's get them.
 */
class OtterChannels(private val activity: Activity) {
    fun attach(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dev.sofluffy.otter/battery")
            .setMethodCallHandler { call, result ->
                if (call.method == "read") result.success(readBattery()) else result.notImplemented()
            }
        MethodChannel(messenger, "dev.sofluffy.otter/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "storage" -> result.success(readStorage())
                    "requestAccess" -> {
                        requestAccess()
                        result.success(null)
                    }
                    "open" -> result.success(openFile(call.argument<String>("path")))
                    else -> result.notImplemented()
                }
            }
    }

    // The sticky battery broadcast needs no permission and no receiver.
    private fun readBattery(): Map<String, Any>? {
        val intent = activity.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return null
        if (!intent.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true)) return null
        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        if (level < 0 || scale <= 0) return null
        val power = when (intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)) {
            0 -> "battery"
            BatteryManager.BATTERY_PLUGGED_USB -> "usb"
            BatteryManager.BATTERY_PLUGGED_WIRELESS -> "wireless"
            else -> "charger"
        }
        return mapOf("level" to level * 100 / scale, "power" to power)
    }

    private fun hasAccess(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
                PackageManager.PERMISSION_GRANTED
        }

    private fun readStorage(): Map<String, Any?> {
        // Otter's media folder sits on the phone's own volume, so trashing an
        // item there is a rename rather than a copy.
        @Suppress("DEPRECATION")
        val media = activity.externalMediaDirs.firstOrNull()
        val storage = activity.getSystemService(StorageManager::class.java)
        val volumes = activity.getExternalFilesDirs(null).drop(1).filterNotNull().mapNotNull { dir ->
            if (Environment.getExternalStorageState(dir) != Environment.MEDIA_MOUNTED) return@mapNotNull null
            val root = dir.absolutePath.substringBefore("/Android/data/", "")
            if (root.isEmpty()) return@mapNotNull null
            val volume = storage?.getStorageVolume(dir)
            mapOf(
                "id" to (volume?.uuid ?: File(root).name),
                "label" to (volume?.getDescription(activity) ?: File(root).name),
                "path" to root,
            )
        }
        @Suppress("DEPRECATION")
        val phone = Environment.getExternalStorageDirectory().absolutePath
        return mapOf(
            "app" to activity.filesDir.absolutePath,
            "phone" to phone,
            "phoneTrash" to media?.let { File(it, "Trash").absolutePath },
            "granted" to hasAccess(),
            "volumes" to volumes,
        )
    }

    private fun requestAccess() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            activity.requestPermissions(
                arrayOf(
                    Manifest.permission.READ_EXTERNAL_STORAGE,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ),
                ACCESS_REQUEST,
            )
            return
        }
        val app = Intent(
            Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
            Uri.fromParts("package", activity.packageName, null),
        )
        try {
            activity.startActivity(app)
        } catch (_: ActivityNotFoundException) {
            // Some builds only offer the list of all apps.
            activity.startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
        }
    }

    private fun openFile(path: String?): Boolean {
        val file = File(path ?: return false)
        if (!file.isFile) return false
        val type = MimeTypeMap.getSingleton()
            .getMimeTypeFromExtension(file.extension.lowercase()) ?: "*/*"
        val uri = try {
            FileProvider.getUriForFile(activity, "${activity.packageName}.files", file)
        } catch (_: IllegalArgumentException) {
            return false
        }
        val view = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, type)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            activity.startActivity(Intent.createChooser(view, null))
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private companion object {
        const val ACCESS_REQUEST = 41
    }
}
