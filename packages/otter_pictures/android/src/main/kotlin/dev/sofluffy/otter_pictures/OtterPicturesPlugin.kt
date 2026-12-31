package dev.sofluffy.otter_pictures

import android.view.Surface
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import io.flutter.view.TextureRegistry.SurfaceProducer

/** Makes the textures that `pictures.c` draws on. */
class OtterPicturesPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var registry: TextureRegistry
    private val textures = mutableMapOf<Long, SurfaceProducer>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        registry = binding.textureRegistry
        channel = MethodChannel(binding.binaryMessenger, "otter_pictures")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        textures.values.forEach { it.release() }
        textures.clear()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "create" -> create(call, result)
            "release" -> {
                textures.remove(call.argument<Number>("id")!!.toLong())?.release()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun create(call: MethodCall, result: MethodChannel.Result) {
        val texture = registry.createSurfaceProducer()
        texture.setSize(call.argument("width")!!, call.argument("height")!!)
        val window = window(texture.surface)
        if (window == 0L) {
            texture.release()
            result.error("surface", "Android has no surface for it", null)
            return
        }
        val id = texture.id()
        textures[id] = texture
        // Android takes the picture's memory back while Otter is out of sight.
        texture.setCallback(object : SurfaceProducer.Callback {
            override fun onSurfaceAvailable() = tell(id, window(texture.surface))

            override fun onSurfaceCleanup() = tell(id, 0)
        })
        result.success(mapOf("id" to id, "window" to window))
    }

    private fun tell(id: Long, window: Long) =
        channel.invokeMethod("surface", mapOf("id" to id, "window" to window))

    /** The surface for native code, which lets go of it. */
    private external fun window(surface: Surface): Long

    private companion object {
        init {
            System.loadLibrary("otter_pictures")
        }
    }
}
