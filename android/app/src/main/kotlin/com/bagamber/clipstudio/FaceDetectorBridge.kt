package com.bagamber.clipstudio

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import java.util.concurrent.TimeUnit

/** OOM-safe offline ML Kit face sampler returning normalized horizontal centers per timestamp. */
class FaceDetectorBridge {
    private val options = FaceDetectorOptions.Builder()
        .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
        .setMinFaceSize(0.08f)
        .build()

    fun sampleFaces(
        videoPath: String,
        startSec: Double,
        endSec: Double,
        sampleCount: Int,
    ): List<Map<String, Any>> {
        val retriever = MediaMetadataRetriever()
        val detector = FaceDetection.getClient(options)
        val results = mutableListOf<Map<String, Any>>()
        try {
            retriever.setDataSource(videoPath)
            val safeStart = startSec.coerceAtLeast(0.0)
            val duration = (endSec - safeStart).coerceAtLeast(1.0)
            val count = sampleCount.coerceIn(2, 24)
            for (i in 0 until count) {
                val tSec = safeStart + (duration * i / (count - 1).coerceAtLeast(1))
                val tUs = (tSec * 1_000_000.0).toLong()
                val raw = retriever.getFrameAtTime(tUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                    ?: continue
                val scaled = scaleDown(raw, 480)
                if (scaled !== raw) raw.recycle()
                try {
                    val image = InputImage.fromBitmap(scaled, 0)
                    val faces = Tasks.await(detector.process(image), 5, TimeUnit.SECONDS)
                    if (faces.isNotEmpty()) {
                        val primary = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
                        if (primary != null) {
                            val centerX = (primary.boundingBox.exactCenterX() / scaled.width.toFloat())
                                .coerceIn(0f, 1f)
                            results.add(mapOf("t" to tSec, "cx" to centerX.toDouble(), "conf" to 1.0))
                        }
                    }
                } finally {
                    scaled.recycle()
                }
            }
        } catch (_: Throwable) {
            return results
        } finally {
            runCatching { detector.close() }
            runCatching { retriever.release() }
        }
        return results
    }

    private fun scaleDown(src: Bitmap, maxWidth: Int): Bitmap {
        if (src.width <= maxWidth) return src
        val ratio = maxWidth.toFloat() / src.width.toFloat()
        val h = (src.height * ratio).toInt().coerceAtLeast(1)
        return Bitmap.createScaledBitmap(src, maxWidth, h, true)
    }
}
