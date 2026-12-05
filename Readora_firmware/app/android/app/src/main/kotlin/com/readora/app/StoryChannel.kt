package com.readora.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

internal class StoryChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "readora/story")
    private val executor = Executors.newSingleThreadExecutor()
    private var picker: Pair<ByteArray, MethodChannel.Result>? = null

    init {
        channel.setMethodCallHandler { call, result ->
            val png = call.argument<ByteArray>("png")
            if (png == null || png.isEmpty() || png.size > 12 * 1024 * 1024) {
                result.error("story_invalid", null, null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "save" -> save(png, result)
                "instagram" -> openInstagram(png, call.argument<String>("appId"), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun save(png: ByteArray, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 29) {
            if (picker != null) {
                result.error("story_busy", null, null)
                return
            }
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/png"
                putExtra(Intent.EXTRA_TITLE, name())
            }
            picker = png to result
            try {
                @Suppress("DEPRECATION")
                activity.startActivityForResult(intent, REQUEST_STORY_FILE)
            } catch (_: ActivityNotFoundException) {
                picker = null
                result.error("story_save", null, null)
            }
            return
        }
        write(result) {
            val resolver = activity.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, name())
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Readora")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
            val uri = checkNotNull(resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values))
            try {
                checkNotNull(resolver.openOutputStream(uri)).use { it.write(png) }
                val complete = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
                check(resolver.update(uri, complete, null, null) == 1)
            } catch (error: Exception) {
                resolver.delete(uri, null, null)
                throw error
            }
            "gallery"
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_STORY_FILE) return false
        val (png, result) = picker ?: return true
        picker = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
        } else {
            write(result) {
                checkNotNull(activity.contentResolver.openOutputStream(uri)).use { it.write(png) }
                "file"
            }
        }
        return true
    }

    private fun openInstagram(png: ByteArray, appId: String?, result: MethodChannel.Result) {
        executor.execute {
            try {
                val directory = File(activity.cacheDir, "stories").apply { mkdirs() }
                directory.listFiles()?.filter { System.currentTimeMillis() - it.lastModified() > 86_400_000 }
                    ?.forEach { it.delete() }
                val image = File(directory, name()).apply { writeBytes(png) }
                val uri = FileProvider.getUriForFile(activity, activity.packageName + ".stories", image)
                activity.runOnUiThread {
                    val sharedImage = ClipData.newRawUri("Readora", uri)
                    if (appId != null && appId.matches(Regex("[0-9]+"))) {
                        val story = Intent("com.instagram.share.ADD_TO_STORY").apply {
                            setPackage(INSTAGRAM_PACKAGE)
                            setDataAndType(uri, "image/png")
                            clipData = sharedImage
                            putExtra("source_application", appId)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        if (tryStart(story)) {
                            result.success(true)
                            return@runOnUiThread
                        }
                    }
                    val share = Intent(Intent.ACTION_SEND).apply {
                        setPackage(INSTAGRAM_PACKAGE)
                        type = "image/png"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = sharedImage
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    if (tryStart(share)) {
                        result.success(true)
                        return@runOnUiThread
                    }
                    image.delete()
                    val launcher = activity.packageManager.getLaunchIntentForPackage(INSTAGRAM_PACKAGE)
                    result.success(launcher != null && tryStart(launcher))
                }
            } catch (_: Exception) {
                activity.runOnUiThread { result.success(false) }
            }
        }
    }

    private fun tryStart(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    private fun write(result: MethodChannel.Result, operation: () -> String) {
        executor.execute {
            try {
                val target = operation()
                activity.runOnUiThread { result.success(target) }
            } catch (_: Exception) {
                activity.runOnUiThread { result.error("story_save", null, null) }
            }
        }
    }

    private fun name() = "Readora-${System.currentTimeMillis()}.png"

    fun close() {
        channel.setMethodCallHandler(null)
        picker?.second?.success(null)
        picker = null
        executor.shutdown()
    }

    companion object {
        private const val INSTAGRAM_PACKAGE = "com.instagram.android"
        private const val REQUEST_STORY_FILE = 4921
    }
}
