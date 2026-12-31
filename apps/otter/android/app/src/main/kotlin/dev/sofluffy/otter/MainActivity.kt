package dev.sofluffy.otter

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.os.storage.StorageManager
import android.provider.Settings
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import android.app.Activity
import android.app.ActivityOptions
import android.os.Bundle
import android.view.Display
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsAnimation
import android.window.OnBackInvokedDispatcher
import dev.sofluffy.otter_display.DisplayHub
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Otter on the phone: the desktop, or the touchpad while the desktop is on a
 * monitor. The desktop's engine outlives this activity then, so [DisplayHub]
 * keeps both and ends them.
 */
class MainActivity : FlutterActivity() {
    private var channels: OtterChannels? = null

    /** The desktop's engine went to another activity. */
    private var evicted = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Opened from a monitor's own taskbar, or while a new monitor has the
        // focus: the phone is the touchpad, so Otter belongs on the phone. The
        // monitor gets its desktop from there. Finishing before onStart keeps
        // this copy's Dart from ever running.
        if (displayId() != Display.DEFAULT_DISPLAY) moveToPhone()
        stayOnBack()
        followKeyboard()
        hearKeyboard()
    }

    /**
     * Flutter keeps the room the keyboard takes when its animation starts, and
     * applies that at the end. Back in Otter from another app, Android runs
     * one that changes nothing, and Flutter would make room for a keyboard
     * that is gone. So after each one, Android says how things really are.
     */
    private fun followKeyboard() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        val content = findViewById<View>(android.R.id.content)
        content.setWindowInsetsAnimationCallback(
            object : WindowInsetsAnimation.Callback(DISPATCH_MODE_CONTINUE_ON_SUBTREE) {
                override fun onProgress(
                    insets: WindowInsets,
                    running: List<WindowInsetsAnimation>,
                ): WindowInsets = insets

                // Flutter's view is told of the end right after this one, and
                // the insets come with the next frame.
                override fun onEnd(animation: WindowInsetsAnimation) = content.requestApplyInsets()
            },
        )
    }

    /**
     * Back on the bare desktop leaves Otter in the background, as Home does.
     * Ending it would take open windows, unsaved notes and running programs
     * along. Android itself only spares an app that was opened from the home
     * screen.
     *
     * Flutter puts its own callback above this one while it has something to
     * go back from.
     */
    private fun stayOnBack() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        onBackInvokedDispatcher.registerOnBackInvokedCallback(
            OnBackInvokedDispatcher.PRIORITY_DEFAULT,
        ) { moveTaskToBack(true) }
    }

    // The same before Android 13, where Flutter asks here.
    override fun popSystemNavigator(): Boolean = moveTaskToBack(true)

    // Android may open one more copy on a monitor, which moves to the phone.
    // It must not take the desktop along, so it has an engine of its own.
    override fun provideFlutterEngine(context: Context): FlutterEngine? =
        if (displayId() != Display.DEFAULT_DISPLAY) null else DisplayHub.phoneEngine(this, ::makeEngine)

    private fun makeEngine() = FlutterEngine(applicationContext, flutterEngineFlags.toTypedArray())

    override fun detachFromFlutterEngine() {
        evicted = true
        super.detachFromFlutterEngine()
        DisplayHub.evicted(this)
    }

    override fun shouldDispatchAppLifecycleState(): Boolean =
        !evicted && !DisplayHub.outlives(this, flutterEngine)

    override fun onDestroy() {
        super.onDestroy()
        DisplayHub.phoneGone(this)
    }

    private fun displayId(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display?.displayId ?: Display.DEFAULT_DISPLAY
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.displayId
        }

    private fun moveToPhone() {
        val again = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK)
        val options = ActivityOptions.makeBasic().setLaunchDisplayId(Display.DEFAULT_DISPLAY)
        try {
            startActivity(again, options.toBundle())
            finishAndRemoveTask()
        } catch (_: RuntimeException) {
            // The system wouldn't move it: stay where it opened.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Set before Dart can ask for a monitor.
        DisplayHub.monitorActivity = MonitorActivity::class.java
        channels = OtterChannels(this).also { it.attach(flutterEngine) }
        DesktopChannels.follow(this, flutterEngine)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channels?.leave()
        channels = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Flutter's activity hands results through here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        channels?.onActivityResult(requestCode, resultCode, data)
    }
}

/**
 * Gives Otter the keyboard's keys from the first one on. Without it, Android
 * waits for a key before Flutter's view gets the focus, and that key is lost.
 * Android would also draw a line around the view that has it, which is the
 * whole desktop.
 */
internal fun Activity.hearKeyboard() {
    val view = findViewById<View>(FlutterActivity.FLUTTER_VIEW_ID) ?: return
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) view.defaultFocusHighlightEnabled = false
    view.requestFocus()
}

/**
 * The app's own channels: the battery, the device's storage for Files and
 * where PRoot is for the Terminal's Linux.
 * Both the desktop's engine and the touchpad's get them, from the activity
 * each one shows in.
 */
class OtterChannels(private val activity: Activity) {
    fun attach(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dev.sofluffy.otter/battery")
            .setMethodCallHandler { call, result ->
                if (call.method == "read") result.success(readBattery()) else result.notImplemented()
            }
        MethodChannel(messenger, "dev.sofluffy.otter/backup")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> result.success(Backup.isOn(activity))
                    "write" -> result.success(Backup.turn(activity, call.argument<Boolean>("on") == true))
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "dev.sofluffy.otter/linux")
            .setMethodCallHandler { call, result ->
                if (call.method == "setup") result.success(linuxSetup()) else result.notImplemented()
            }
        MethodChannel(messenger, "dev.sofluffy.otter/installs")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        askToNotify()
                        InstallService.show(
                            activity,
                            channel = call.argument<String>("channel").orEmpty(),
                            title = call.argument<String>("title").orEmpty(),
                            percent = call.argument<Int>("percent"),
                        )
                        result.success(null)
                    }
                    "hide" -> {
                        InstallService.hide(activity)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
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
                    "pickPicture" -> pickPicture(result)
                    else -> result.notImplemented()
                }
            }
    }

    /** The engine goes to another activity: nothing it asked for comes now. */
    fun leave() {
        picking?.success(null)
        picking = null
    }

    // Asked when the first install starts, once while Otter is open. Without
    // it the install goes on all the same, only out of sight.
    private fun askToNotify() {
        if (asked || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        asked = true
        if (activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) return
        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFY_REQUEST)
    }

    private var asked = false

    // PRoot ships in the APK's native libraries: where they were unpacked,
    // and which processor they are for.
    private fun linuxSetup(): Map<String, Any?> = mapOf(
        "nativeLibraryDir" to activity.applicationInfo.nativeLibraryDir,
        "abis" to Build.SUPPORTED_ABIS.toList(),
        "data" to activity.filesDir.absolutePath,
    )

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

    private var picking: MethodChannel.Result? = null

    /** Asks for one picture with the system's photo picker. */
    private fun pickPicture(result: MethodChannel.Result) {
        picking?.success(null)
        picking = result
        val photos = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && MediaStore.getPickImagesMaxLimit() > 0)
        val pick = if (photos) {
            Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*")
        } else {
            Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)
        }
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(pick, PICTURE_REQUEST)
        } catch (_: ActivityNotFoundException) {
            picking = null
            result.error("unavailable", "No app picks pictures", null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICTURE_REQUEST) return
        val result = picking ?: return
        picking = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        val resolver = activity.contentResolver
        val main = Handler(Looper.getMainLooper())
        // A large photo takes a moment to read: off the main thread.
        reader.execute {
            val bytes = try {
                resolver.openInputStream(uri)?.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        out.write(buffer, 0, read)
                        if (out.size() > MAX_PICTURE_BYTES) return@use null
                    }
                    out.toByteArray()
                }
            } catch (_: Exception) {
                null
            }
            main.post {
                if (bytes == null) {
                    result.error("unreadable", "The picture couldn't be read", null)
                } else {
                    result.success(bytes)
                }
            }
        }
    }

    private companion object {
        const val ACCESS_REQUEST = 41
        const val PICTURE_REQUEST = 42
        const val NOTIFY_REQUEST = 43

        /** As large as a wallpaper picture can be. */
        const val MAX_PICTURE_BYTES = 64 * 1024 * 1024

        val reader = Executors.newSingleThreadExecutor()
    }
}
