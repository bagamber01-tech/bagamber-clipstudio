package com.bagamber.clipstudio

import java.io.BufferedReader
import java.io.InputStreamReader
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

/** Executes native binaries via parameterized ProcessBuilder (shell: false) with job tracking. */
class SafeProcessRunner {
    private val active = ConcurrentHashMap<String, Process>()

    fun run(
        jobId: String,
        executable: String,
        args: List<String>,
        env: Map<String, String>,
        timeoutSec: Long,
        onLine: (String) -> Unit,
    ): Map<String, Any?> {
        val command = ArrayList<String>(args.size + 1).apply {
            add(executable)
            addAll(args)
        }
        return try {
            val pb = ProcessBuilder(command).redirectErrorStream(true)
            pb.environment().putAll(env)
            val proc = pb.start()
            active[jobId] = proc
            val outBuf = StringBuilder()
            val readerThread = Thread {
                BufferedReader(InputStreamReader(proc.inputStream)).use { reader ->
                    var line: String?
                    while (reader.readLine().also { line = it } != null) {
                        val current = line ?: continue
                        if (outBuf.length < 32_768) {
                            outBuf.append(current).append('\n')
                        }
                        onLine(current)
                    }
                }
            }.apply { start() }

            val finished = proc.waitFor(timeoutSec.coerceAtLeast(1), TimeUnit.SECONDS)
            if (!finished) {
                forceKill(proc)
                readerThread.join(1_000)
                return mapOf("exitCode" to -2, "timedOut" to true, "output" to outBuf.toString())
            }
            readerThread.join(2_000)
            mapOf("exitCode" to proc.exitValue(), "timedOut" to false, "output" to outBuf.toString())
        } catch (err: Throwable) {
            mapOf(
                "exitCode" to -1,
                "timedOut" to false,
                "error" to (err.message ?: err.javaClass.simpleName),
            )
        } finally {
            active.remove(jobId)
        }
    }

    fun cancel(jobId: String): Boolean {
        val proc = active.remove(jobId) ?: return false
        forceKill(proc)
        return true
    }

    fun cancelAll() {
        val keys = active.keys().toList()
        for (k in keys) {
            active.remove(k)?.let { forceKill(it) }
        }
    }

    private fun forceKill(proc: Process) {
        try {
            proc.destroy()
            if (!proc.waitFor(500, TimeUnit.MILLISECONDS)) {
                proc.destroyForcibly()
            }
        } catch (_: Throwable) {
            runCatching { proc.destroyForcibly() }
        }
    }
}
