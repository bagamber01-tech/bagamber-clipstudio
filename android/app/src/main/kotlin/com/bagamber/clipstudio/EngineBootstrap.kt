package com.bagamber.clipstudio

import android.content.Context
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import java.io.File

/** Initializes bundled youtubedl-android, FFmpeg, fontconfig, and runs yt-dlp natively. */
class EngineBootstrap(private val context: Context) {
    @Volatile
    var isReady: Boolean = false
        private set

    @Volatile
    var lastError: String? = null
        private set

    @Synchronized
    fun ensureInitialized(): Map<String, Any?> {
        if (isReady) return statusMap()
        return try {
            YoutubeDL.getInstance().init(context)
            FFmpeg.getInstance().init(context)
            ensureFontconfig()
            isReady = true
            lastError = null
            statusMap()
        } catch (err: Throwable) {
            lastError = err.message ?: err.javaClass.simpleName
            statusMap()
        }
    }

    fun executeYtDlp(
        processId: String,
        args: List<String>,
        onLine: (String) -> Unit,
    ): Map<String, Any?> {
        if (!isReady) ensureInitialized()
        return try {
            val request = YoutubeDLRequest(emptyList())
            val safeArgs = args.toMutableList()
            var idx = 0
            while (idx < safeArgs.size) {
                val token = safeArgs[idx]
                if (token == "--") {
                    if (idx + 1 < safeArgs.size) {
                        request.addOption("--", safeArgs[idx + 1])
                    }
                    idx += 2
                } else if (token.startsWith("-") && idx + 1 < safeArgs.size && !safeArgs[idx + 1].startsWith("-")) {
                    request.addOption(token, safeArgs[idx + 1])
                    idx += 2
                } else {
                    request.addOption(token)
                    idx += 1
                }
            }
            val response = YoutubeDL.getInstance().execute(request, processId) { _, _, line ->
                if (line.isNotBlank()) onLine(line)
            }
            mapOf(
                "exitCode" to response.exitCode,
                "output" to (response.out + "\n" + response.err).take(32_768),
                "timedOut" to false,
            )
        } catch (err: Throwable) {
            mapOf(
                "exitCode" to -1,
                "output" to "",
                "error" to (err.message ?: err.javaClass.simpleName),
                "timedOut" to false,
            )
        }
    }

    fun cancelYtDlp(processId: String): Boolean =
        runCatching { YoutubeDL.getInstance().destroyProcessById(processId) }.getOrDefault(false)

    fun updateYtDlp(): Map<String, Any?> {
        return try {
            val status = YoutubeDL.getInstance().updateYoutubeDL(context, YoutubeDL.UpdateChannel._STABLE)
            mapOf("ok" to true, "status" to (status?.name ?: "DONE"))
        } catch (err: Throwable) {
            mapOf("ok" to false, "error" to (err.message ?: err.javaClass.simpleName))
        }
    }

    fun nativeDir(): File = File(context.applicationInfo.nativeLibraryDir)
    fun ffmpegExecutable(): File = File(nativeDir(), "libffmpeg.so")
    fun ffprobeExecutable(): File = File(nativeDir(), "libffprobe.so")
    fun qjsExecutable(): File = File(nativeDir(), "libqjs.so")
    fun fontconfigFile(): File = File(context.filesDir, "fontconfig/fonts.conf")
    fun fontsDir(): File = File(context.filesDir, "fonts")
    fun ffmpegLibDir(): File = File(context.noBackupFilesDir, "youtubedl-android/packages/ffmpeg/usr/lib")

    fun statusMap(): Map<String, Any?> {
        val version = if (isReady) {
            runCatching { YoutubeDL.getInstance().version(context) }.getOrNull()
        } else {
            null
        }
        return mapOf(
            "ready" to isReady,
            "error" to lastError,
            "ytDlpVersion" to version,
            "ffmpegExecutable" to ffmpegExecutable().absolutePath,
            "ffprobeExecutable" to ffprobeExecutable().absolutePath,
            "ffmpegLibDir" to ffmpegLibDir().absolutePath,
            "ffmpegExists" to ffmpegExecutable().exists(),
            "ffprobeExists" to ffprobeExecutable().exists(),
            "qjsExists" to qjsExecutable().exists(),
            "qjsExecutable" to qjsExecutable().absolutePath,
            "fontsDir" to fontsDir().absolutePath,
            "fontconfigPath" to fontconfigFile().absolutePath,
        )
    }

    private fun ensureFontconfig() {
        val fDir = fontsDir().apply { mkdirs() }
        val cfgDir = File(context.filesDir, "fontconfig").apply { mkdirs() }
        val cacheDir = File(context.cacheDir, "fontconfig_cache").apply { mkdirs() }
        val cfgFile = File(cfgDir, "fonts.conf")
        cfgFile.writeText(
            """
            <?xml version="1.0"?>
            <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
            <fontconfig>
              <dir>${fDir.absolutePath}</dir>
              <cachedir>${cacheDir.absolutePath}</cachedir>
              <config></config>
            </fontconfig>
            """.trimIndent(),
        )
    }
}
