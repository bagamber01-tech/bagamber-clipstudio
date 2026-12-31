package com.bagamber.clipstudio

import java.io.File
import java.util.concurrent.TimeUnit

/** Probes actual runtime FFmpeg codecs/filters required by Bagamber ClipStudio. */
class EngineCapabilityProbe(private val bootstrap: EngineBootstrap) {
    fun probe(): Map<String, Any?> {
        val ffmpeg = bootstrap.ffmpegExecutable()
        if (!ffmpeg.exists()) {
            return mapOf(
                "ok" to false,
                "error" to "Bundled FFmpeg binary not found.",
            )
        }
        val ldLib = File(bootstrap.contextFilesLibDir(), "lib")
        val env = buildEnv(ldLib)
        val encodersOut = runQuick(ffmpeg, listOf("-hide_banner", "-encoders"), env)
        val filtersOut = runQuick(ffmpeg, listOf("-hide_banner", "-filters"), env)
        val hasLibx264 = encodersOut.contains("libx264")
        val hasAac = encodersOut.contains(" aac ")
        val hasMp3 = encodersOut.contains("libmp3lame")
        val hasAss = filtersOut.contains(" ass ")
        val hasSubtitles = filtersOut.contains(" subtitles ")
        val hasOverlay = filtersOut.contains(" overlay ")
        val hasAmix = filtersOut.contains(" amix ")
        val hasLoudnorm = filtersOut.contains(" loudnorm ")
        val libDir = File(bootstrap.nativeDir(), "libffmpeg.zip.so").exists()
        return mapOf(
            "ok" to (hasLibx264 && hasAss && hasOverlay && hasAac),
            "ffmpegArchivePresent" to libDir,
            "libx264" to hasLibx264,
            "aac" to hasAac,
            "libmp3lame" to hasMp3,
            "ass" to hasAss,
            "subtitles" to hasSubtitles,
            "overlay" to hasOverlay,
            "amix" to hasAmix,
            "loudnorm" to hasLoudnorm,
        )
    }

    private fun buildEnv(extraLib: File): Map<String, String> {
        val map = mutableMapOf<String, String>()
        if (extraLib.exists()) {
            map["LD_LIBRARY_PATH"] = extraLib.absolutePath
        }
        map["FONTCONFIG_FILE"] = bootstrap.fontconfigFile().absolutePath
        return map
    }

    private fun runQuick(bin: File, args: List<String>, env: Map<String, String>): String {
        return try {
            val pb = ProcessBuilder(listOf(bin.absolutePath) + args)
            pb.redirectErrorStream(true)
            pb.environment().putAll(env)
            val proc = pb.start()
            val out = proc.inputStream.bufferedReader().readText()
            if (!proc.waitFor(10, TimeUnit.SECONDS)) {
                proc.destroyForcibly()
                return ""
            }
            out
        } catch (_: Throwable) {
            ""
        }
    }

    private fun EngineBootstrap.contextFilesLibDir(): File {
        val base = fontconfigFile().parentFile?.parentFile ?: return File("/nonexistent")
        return File(base, "no_backup/youtubedl-android/packages/ffmpeg/usr")
    }
}
