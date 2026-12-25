package com.sanyzrn.nex

import android.app.Activity
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Choreographer
import android.view.Display
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlin.math.ceil

/**
 * Pure statistics over monotonic [Choreographer.FrameCallback] `frameTimeNanos`
 * timestamps so callback pacing can be tested on the JVM without Android UI.
 */
internal fun summarizeChoreographerNanos(timestampsNanos: List<Long>): Map<String, Any?> {
    val deltasMs = ArrayList<Double>(maxOf(0, timestampsNanos.size - 1))
    for (i in 1 until timestampsNanos.size) {
        val diffNs = timestampsNanos[i] - timestampsNanos[i - 1]
        if (diffNs > 0L) deltasMs.add(diffNs / 1_000_000.0)
    }
    var bucket120 = 0
    var bucket90 = 0
    var bucket60 = 0
    var bucketSlow = 0
    for (ms in deltasMs) {
        when {
            ms < 10.5 -> bucket120++
            ms < 13.5 -> bucket90++
            ms < 20.0 -> bucket60++
            else -> bucketSlow++
        }
    }
    val spanNanos = if (timestampsNanos.size >= 2) {
        timestampsNanos.last() - timestampsNanos.first()
    } else {
        0L
    }
    val sorted = deltasMs.sorted()
    fun percentile(q: Double): Double? {
        if (sorted.isEmpty()) return null
        val index = (ceil(sorted.size * q).toInt().coerceIn(1, sorted.size)) - 1
        return sorted[index]
    }
    return mapOf(
        "callbacks" to timestampsNanos.size,
        "intervals" to deltasMs.size,
        "spanMs" to if (spanNanos > 0L) spanNanos / 1_000_000.0 else null,
        "effectiveHz" to if (spanNanos > 0L && deltasMs.isNotEmpty()) {
            deltasMs.size * 1_000_000_000.0 / spanNanos
        } else {
            null
        },
        "intervalMinMs" to sorted.firstOrNull(),
        "intervalP50Ms" to percentile(0.5),
        "intervalP95Ms" to percentile(0.95),
        "intervalMaxMs" to sorted.lastOrNull(),
        "bucket120Hz" to bucket120,
        "bucket90Hz" to bucket90,
        "bucket60Hz" to bucket60,
        "bucketSlow" to bucketSlow,
    )
}

/**
 * Read-only Android display-mode snapshot and Choreographer frame-callback
 * probe for the hidden Developer Lab. Never mutates display or window settings.
 */
internal class NexDisplayDiagnostics(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val renderModeName: String,
) {
    private val channel = MethodChannel(messenger, "nex/display_diagnostics")
    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeProbe: ActiveProbe? = null

    private class ActiveProbe(
        val callback: Choreographer.FrameCallback,
        val timeoutRunnable: Runnable,
        val result: MethodChannel.Result,
    ) {
        var finished = false
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "displaySnapshot" -> result.success(readDisplaySnapshot())
                "choreographerProbe" -> {
                    val requestedMs = (call.argument<Int>("durationMs") ?: 1500)
                        .coerceIn(300, 5000)
                    startChoreographerProbe(requestedMs, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun currentDisplay(): Display? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display ?: activity.windowManager?.defaultDisplay
        } else {
            activity.windowManager?.defaultDisplay
        }

    private fun readDisplaySnapshot(): Map<String, Any?> {
        val display = currentDisplay()
        val mode = display?.mode
        val attrs = activity.window?.attributes
        val supportedModes = display?.supportedModes?.map { m ->
            mapOf(
                "id" to m.modeId,
                "width" to m.physicalWidth,
                "height" to m.physicalHeight,
                "refreshRate" to m.refreshRate.toDouble(),
            )
        } ?: emptyList()
        val alternativeRates = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && mode != null) {
            mode.alternativeRefreshRates.map { it.toDouble() }
        } else {
            emptyList()
        }
        val touchBoost = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE && attrs != null) {
            attrs.getFrameRateBoostOnTouchEnabled()
        } else {
            null
        }
        val powerSavingsBalanced = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM && attrs != null) {
            attrs.isFrameRatePowerSavingsBalanced()
        } else {
            null
        }
        return mapOf(
            "refreshRate" to display?.refreshRate?.toDouble(),
            "activeModeId" to mode?.modeId,
            "activeModeRefreshRate" to mode?.refreshRate?.toDouble(),
            "activeModeWidth" to mode?.physicalWidth,
            "activeModeHeight" to mode?.physicalHeight,
            "alternativeRefreshRates" to alternativeRates,
            "supportedModes" to supportedModes,
            "windowPreferredDisplayModeId" to attrs?.preferredDisplayModeId,
            "windowPreferredRefreshRate" to attrs?.preferredRefreshRate?.toDouble(),
            "frameRateBoostOnTouch" to touchBoost,
            "frameRatePowerSavingsBalanced" to powerSavingsBalanced,
            "renderMode" to renderModeName,
            "sdkInt" to Build.VERSION.SDK_INT,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
        )
    }

    private fun startChoreographerProbe(durationMs: Int, result: MethodChannel.Result) {
        cancelActiveProbe()
        val choreographer = runCatching { Choreographer.getInstance() }.getOrNull()
        if (choreographer == null) {
            result.success(null)
            return
        }
        val startSnap = readDisplaySnapshot()
        val startElapsedMs = SystemClock.elapsedRealtime()
        val timestamps = ArrayList<Long>(256)
        lateinit var probe: ActiveProbe

        fun finish() {
            if (probe.finished) return
            probe.finished = true
            if (activeProbe === probe) activeProbe = null
            choreographer.removeFrameCallback(probe.callback)
            mainHandler.removeCallbacks(probe.timeoutRunnable)
            val endSnap = readDisplaySnapshot()
            val summary = LinkedHashMap<String, Any?>(summarizeChoreographerNanos(timestamps))
            summary["requestedDurationMs"] = durationMs
            summary["startRefreshRate"] = startSnap["refreshRate"]
            summary["endRefreshRate"] = endSnap["refreshRate"]
            summary["startActiveModeRefreshRate"] = startSnap["activeModeRefreshRate"]
            summary["endActiveModeRefreshRate"] = endSnap["activeModeRefreshRate"]
            runCatching { probe.result.success(summary) }
        }

        val callback = object : Choreographer.FrameCallback {
            override fun doFrame(frameTimeNanos: Long) {
                if (probe.finished) return
                timestamps.add(frameTimeNanos)
                if (SystemClock.elapsedRealtime() - startElapsedMs >= durationMs) {
                    finish()
                } else {
                    choreographer.postFrameCallback(this)
                }
            }
        }
        val timeout = Runnable { finish() }
        probe = ActiveProbe(callback, timeout, result)
        activeProbe = probe
        choreographer.postFrameCallback(callback)
        // Safety cap in case the window stops receiving VSync while backgrounded.
        mainHandler.postDelayed(timeout, durationMs.toLong() + 500L)
    }

    private fun cancelActiveProbe() {
        val probe = activeProbe ?: return
        activeProbe = null
        if (probe.finished) return
        probe.finished = true
        runCatching { Choreographer.getInstance().removeFrameCallback(probe.callback) }
        mainHandler.removeCallbacks(probe.timeoutRunnable)
        runCatching { probe.result.success(null) }
    }

    fun dispose() {
        cancelActiveProbe()
        channel.setMethodCallHandler(null)
    }
}
