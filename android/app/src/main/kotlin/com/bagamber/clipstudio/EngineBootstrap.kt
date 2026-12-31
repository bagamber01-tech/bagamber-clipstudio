package com.bagamber.clipstudio

import android.content.Context
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import java.io.File
import java.util.concurrent.locks.ReentrantReadWriteLock
import kotlin.concurrent.read
import kotlin.concurrent.write

/** Initializes bundled youtubedl-android, FFmpeg, fontconfig, and runs yt-dlp natively. */
class EngineBootstrap(private val context: Context) {
    private val engineLock = ReentrantReadWriteLock()

    @Volatile
    var isReady: Boolean = false
        private set

    @Volatile
    var lastError: String? = null
        private set

    @Volatile
    private var autoUpdateTriggered: Boolean = false

    @Synchronized
    fun ensureInitialized(): Map<String, Any?> {
        if (isReady) return statusMap()
        return try {
            YoutubeDL.getInstance().init(context)
            FFmpeg.getInstance().init(context)
            ensureFontconfig()
            isReady = true
            lastError = null
            triggerBackgroundUpdateIfStale()
            statusMap()
        } catch (err: Throwable) {
            lastError = err.message ?: err.javaClass.simpleName
            statusMap()
        }
    }

    fun executeYtDlp(
        processId: String,
        args: List<String>,
        onLine: (line: String, progress: Double, etaSec: Long) -> Unit,
    ): Map<String, Any?> {
        if (!isReady) ensureInitialized()
        return engineLock.read {
            try {
                val (options, urls) = splitArgs(args)
                if (urls.isEmpty()) {
                    return@read mapOf(
                        "exitCode" to -1,
                        "output" to "",
                        "error" to "No video URL provided.",
                        "timedOut" to false,
                    )
                }
                val request = YoutubeDLRequest(urls)
                for ((opt, arg) in options) {
                    if (arg != null) {
                        request.addOption(opt, arg)
                    } else {
                        request.addOption(opt)
                    }
                }
                // Keep "--" in customCommandList so YoutubeDL.executeImpl()'s auto-appended flags
                // (--no-cache-dir, --js-runtimes, --ffmpeg-location) always appear BEFORE "--".
                request.addCommands(listOf("--"))
                var lastPct = -1
                var lastEmitMs = 0L
                val response = YoutubeDL.getInstance().execute(request, processId) { pct, eta, line ->
                    val progress = if (pct.isFinite() && pct >= 0f) pct.toDouble().coerceIn(0.0, 100.0) else -1.0
                    val isProgressLine = line.contains("[download]") && line.contains("%")
                    val intPct = if (progress >= 0.0) progress.toInt() else -1
                    val now = System.currentTimeMillis()
                    val shouldEmit = !isProgressLine || intPct != lastPct || progress >= 99.9 || (now - lastEmitMs) >= 200L
                    if (shouldEmit && (line.isNotBlank() || progress >= 0.0)) {
                        lastPct = intPct
                        lastEmitMs = now
                        onLine(line, progress, eta)
                    }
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
    }

    fun cancelYtDlp(processId: String): Boolean =
        runCatching { YoutubeDL.getInstance().destroyProcessById(processId) }.getOrDefault(false)

    fun updateYtDlp(): Map<String, Any?> {
        return engineLock.write {
            try {
                val status = YoutubeDL.getInstance().updateYoutubeDL(
                    context,
                    YoutubeDL.UpdateChannel._STABLE,
                )
                mapOf("ok" to true, "status" to (status?.name ?: "DONE"))
            } catch (err: Throwable) {
                mapOf("ok" to false, "error" to (err.message ?: err.javaClass.simpleName))
            }
        }
    }

    private fun triggerBackgroundUpdateIfStale() {
        if (autoUpdateTriggered) return
        val version = runCatching { YoutubeDL.getInstance().version(context) }.getOrNull().orEmpty()
        if (version.startsWith("2026.") || version.startsWith("2027.")) return
        autoUpdateTriggered = true
        Thread {
            runCatching { updateYtDlp() }
        }.apply {
            isDaemon = true
            name = "ytdlp-auto-update"
            start()
        }
    }

    private fun splitArgs(args: List<String>): Pair<List<Pair<String, String?>>, List<String>> {
        val options = mutableListOf<Pair<String, String?>>()
        val urls = mutableListOf<String>()
        var idx = 0
        while (idx < args.size) {
            val token = args[idx]
            if (token == "--") {
                idx += 1
                while (idx < args.size) {
                    urls.add(args[idx])
                    idx += 1
                }
                break
            } else if (token.startsWith("-") && idx + 1 < args.size && !args[idx + 1].startsWith("-")) {
                options.add(token to args[idx + 1])
                idx += 2
            } else {
                options.add(token to null)
                idx += 1
            }
        }
        return options to urls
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
            runCatching {
                YoutubeDL.getInstance().version(context)
                    ?: YoutubeDL.getInstance().versionName(context)
            }.getOrNull()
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
        File(cfgDir, "fonts.conf").writeText(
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
