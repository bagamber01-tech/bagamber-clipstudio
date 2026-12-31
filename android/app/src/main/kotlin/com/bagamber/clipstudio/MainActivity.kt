package com.bagamber.clipstudio

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/** Thin Flutter host wiring platform channels for engine, safe process exec, faces, and service. */
class MainActivity : FlutterActivity() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private lateinit var bootstrap: EngineBootstrap
    private lateinit var probe: EngineCapabilityProbe
    private lateinit var runner: SafeProcessRunner
    private lateinit var faceBridge: FaceDetectorBridge
    private lateinit var publisher: MediaStorePublisher
    private var logSink: EventChannel.EventSink? = null
    private var pendingSharedText: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureSharedIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureSharedIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bootstrap = EngineBootstrap(applicationContext)
        probe = EngineCapabilityProbe(bootstrap)
        runner = SafeProcessRunner()
        faceBridge = FaceDetectorBridge()
        publisher = MediaStorePublisher(applicationContext)

        DownloadForegroundService.onStopAllRequested = {
            runner.cancelAll()
            emitEvent(mapOf("type" to "stopAll"))
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(::handleCall)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    logSink = events
                }

                override fun onCancel(arguments: Any?) {
                    logSink = null
                }
            })
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initEngine" -> runAsync(result) { bootstrap.ensureInitialized() }
            "probeCapabilities" -> runAsync(result) { probe.probe() }
            "updateYtDlp" -> runAsync(result) { bootstrap.updateYtDlp() }
            "consumeSharedText" -> {
                val value = pendingSharedText
                pendingSharedText = null
                result.success(value)
            }
            "runYtDlp" -> handleRunYtDlp(call, result)
            "cancelYtDlp" -> {
                val jobId = call.argument<String>("jobId") ?: ""
                result.success(bootstrap.cancelYtDlp(jobId))
            }
            "runProcess" -> handleRunProcess(call, result)
            "cancelProcess" -> {
                val jobId = call.argument<String>("jobId") ?: ""
                val killed = runner.cancel(jobId) || bootstrap.cancelYtDlp(jobId)
                result.success(killed)
            }
            "cancelAllProcesses" -> {
                runner.cancelAll()
                result.success(true)
            }
            "sampleFaces" -> handleSampleFaces(call, result)
            "publishMedia" -> handlePublish(call, result)
            "openFile" -> handleOpenFile(call, result)
            "updateForegroundService" -> handleServiceUpdate(call, result)
            else -> result.notImplemented()
        }
    }

    private fun handleRunYtDlp(call: MethodCall, result: MethodChannel.Result) {
        val jobId = call.argument<String>("jobId") ?: ""
        val args = call.argument<List<String>>("args") ?: emptyList()
        runAsync(result) {
            bootstrap.executeYtDlp(jobId, args) { line, progress, etaSec ->
                emitEvent(
                    mapOf(
                        "type" to "line",
                        "jobId" to jobId,
                        "line" to line,
                        "progress" to progress,
                        "etaSec" to etaSec,
                    ),
                )
            }
        }
    }

    private fun handleRunProcess(call: MethodCall, result: MethodChannel.Result) {
        val jobId = call.argument<String>("jobId") ?: ""
        val exe = call.argument<String>("executable") ?: ""
        val args = call.argument<List<String>>("args") ?: emptyList()
        val env = call.argument<Map<String, String>>("env") ?: emptyMap()
        val timeoutSec = (call.argument<Number>("timeoutSec") ?: 300).toLong()
        runAsync(result) {
            runner.run(jobId, exe, args, env, timeoutSec) { line ->
                emitEvent(mapOf("type" to "line", "jobId" to jobId, "line" to line))
            }
        }
    }

    private fun handleSampleFaces(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("videoPath") ?: ""
        val start = (call.argument<Number>("startSec") ?: 0.0).toDouble()
        val end = (call.argument<Number>("endSec") ?: 30.0).toDouble()
        val count = (call.argument<Number>("sampleCount") ?: 10).toInt()
        runAsync(result) { faceBridge.sampleFaces(path, start, end, count) }
    }

    private fun handlePublish(call: MethodCall, result: MethodChannel.Result) {
        val src = call.argument<String>("sourcePath") ?: ""
        val name = call.argument<String>("displayName") ?: "clip.mp4"
        val mime = call.argument<String>("mimeType") ?: "video/mp4"
        val sub = call.argument<String>("subfolder") ?: "BagamberClipStudio"
        runAsync(result) { publisher.publish(src, name, mime, sub) }
    }

    private fun handleOpenFile(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path") ?: ""
        val mime = call.argument<String>("mimeType") ?: "*/*"
        try {
            val uri = if (path.startsWith("content://")) {
                Uri.parse(path)
            } else {
                FileProvider.getUriForFile(this, "$packageName.fileprovider", File(path))
            }
            val viewIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(viewIntent)
            result.success(true)
        } catch (_: Throwable) {
            result.success(false)
        }
    }

    private fun handleServiceUpdate(call: MethodCall, result: MethodChannel.Result) {
        val active = (call.argument<Number>("active") ?: 0).toInt()
        val title = call.argument<String>("title") ?: "Bagamber ClipStudio"
        val text = call.argument<String>("text") ?: ""
        val pct = (call.argument<Number>("pct") ?: -1).toInt()
        val intent = Intent(applicationContext, DownloadForegroundService::class.java).apply {
            action = if (active > 0) DownloadForegroundService.ACTION_UPDATE else DownloadForegroundService.ACTION_STOP_IDLE
            putExtra(DownloadForegroundService.EXTRA_ACTIVE, active)
            putExtra(DownloadForegroundService.EXTRA_TITLE, title)
            putExtra(DownloadForegroundService.EXTRA_TEXT, text)
            putExtra(DownloadForegroundService.EXTRA_PCT, pct)
        }
        try {
            if (active > 0 && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ContextCompat.startForegroundService(applicationContext, intent)
            } else {
                startService(intent)
            }
            result.success(true)
        } catch (_: Throwable) {
            result.success(false)
        }
    }

    private fun captureSharedIntent(intent: Intent?) {
        if (intent?.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val shared = intent.getStringExtra(Intent.EXTRA_TEXT)
            if (!shared.isNullOrBlank()) {
                pendingSharedText = shared
                emitEvent(mapOf("type" to "sharedText", "text" to shared))
            }
        }
    }

    private fun emitEvent(payload: Map<String, Any?>) = runOnUiThread { logSink?.success(payload) }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
        scope.launch {
            val output = try {
                block()
            } catch (err: Throwable) {
                withContext(Dispatchers.Main) {
                    result.error("NATIVE_ERROR", err.message ?: err.javaClass.simpleName, null)
                }
                return@launch
            }
            withContext(Dispatchers.Main) { result.success(output) }
        }
    }

    override fun onDestroy() {
        runner.cancelAll()
        DownloadForegroundService.onStopAllRequested = null
        scope.cancel()
        super.onDestroy()
    }

    companion object {
        const val METHOD_CHANNEL = "com.bagamber.clipstudio/engine"
        const val EVENT_CHANNEL = "com.bagamber.clipstudio/events"
    }
}
