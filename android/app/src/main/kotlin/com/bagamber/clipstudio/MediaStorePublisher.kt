package com.bagamber.clipstudio

import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.io.FileInputStream

/** Publishes finished downloads/clips to Scoped Storage MediaStore (API 29+) or Downloads folder. */
class MediaStorePublisher(private val context: Context) {
    fun publish(
        sourcePath: String,
        displayName: String,
        mimeType: String,
        subfolder: String,
    ): Map<String, Any?> {
        val src = File(sourcePath)
        if (!src.exists() || !src.isFile) {
            return mapOf("ok" to false, "error" to "Source file missing.")
        }
        val safeSub = subfolder.replace("..", "").trim('/', '\\').ifBlank { "BagamberClipStudio" }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            publishScoped(src, displayName, mimeType, safeSub)
        } else {
            publishLegacy(src, displayName, safeSub)
        }
    }

    private fun publishScoped(
        src: File,
        displayName: String,
        mimeType: String,
        safeSub: String,
    ): Map<String, Any?> {
        val resolver = context.contentResolver
        val isVideo = mimeType.startsWith("video/")
        val isAudio = mimeType.startsWith("audio/")
        val collection = when {
            isVideo -> MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            isAudio -> MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            else -> MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        }
        val relBase = when {
            isVideo -> "${Environment.DIRECTORY_MOVIES}/$safeSub"
            isAudio -> "${Environment.DIRECTORY_MUSIC}/$safeSub"
            else -> "${Environment.DIRECTORY_DOWNLOADS}/$safeSub"
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, relBase)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(collection, values)
            ?: return mapOf("ok" to false, "error" to "MediaStore insert failed.")
        return try {
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(src).use { input -> input.copyTo(out) }
            } ?: return mapOf("ok" to false, "error" to "Unable to open MediaStore stream.")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            mapOf("ok" to true, "uri" to uri.toString(), "relativePath" to "$relBase/$displayName")
        } catch (err: Throwable) {
            runCatching { resolver.delete(uri, null, null) }
            mapOf("ok" to false, "error" to (err.message ?: err.javaClass.simpleName))
        }
    }

    @Suppress("DEPRECATION")
    private fun publishLegacy(src: File, displayName: String, safeSub: String): Map<String, Any?> {
        return try {
            val base = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            val targetDir = File(base, safeSub).apply { mkdirs() }
            val dst = File(targetDir, displayName)
            src.copyTo(dst, overwrite = true)
            mapOf("ok" to true, "uri" to dst.toURI().toString(), "relativePath" to dst.absolutePath)
        } catch (err: Throwable) {
            mapOf("ok" to false, "error" to (err.message ?: err.javaClass.simpleName))
        }
    }
}
