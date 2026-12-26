package com.sanyzrn.nex

import android.app.Activity
import android.content.Context
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.Display
import kotlin.math.abs

/** Pure description of one Android [Display.Mode] for JVM-testable selection. */
internal data class NexDisplayModeCandidate(
    val modeId: Int,
    val width: Int,
    val height: Int,
    val refreshRate: Float,
)

/** Window refresh-rate attributes chosen for the current display and policy. */
internal data class NexRefreshRateDecision(
    val preferredDisplayModeId: Int,
    val preferredRefreshRate: Float,
    val powerSavingsBalanced: Boolean,
) {
    companion object {
        val SYSTEM_DEFAULT = NexRefreshRateDecision(
            preferredDisplayModeId = 0,
            preferredRefreshRate = 0f,
            powerSavingsBalanced = true,
        )
    }
}

/**
 * Selects the highest eligible same-resolution display mode for Nex while
 * respecting Android Battery Saver and the user's system peak refresh-rate cap.
 *
 * Multi-mode displays (e.g. 60/90/120 Hz at the same physical resolution) often
 * default Flutter's `SurfaceView` window to mode #1 (60 Hz) unless the window
 * explicitly declares a preferred mode ID. On Android 15+ (API 35),
 * `isFrameRatePowerSavingsBalanced` defaults to `true` and can also cap
 * non-View surfaces to 60 Hz even during touch and animation.
 */
internal fun selectDisplayRefreshRate(
    activeMode: NexDisplayModeCandidate?,
    supportedModes: List<NexDisplayModeCandidate>,
    powerSaveMode: Boolean,
    peakRefreshRateSetting: Float?,
): NexRefreshRateDecision {
    if (powerSaveMode || activeMode == null) {
        return NexRefreshRateDecision.SYSTEM_DEFAULT
    }

    // Ignore unset, non-finite, or sentinel values below real panel rates.
    val peakCap = peakRefreshRateSetting?.takeIf { it.isFinite() && it >= 30f }

    val sameResolution = supportedModes.filter { mode ->
        mode.width == activeMode.width &&
            mode.height == activeMode.height &&
            mode.refreshRate.isFinite() &&
            mode.refreshRate > 0f
    }
    if (sameResolution.isEmpty()) {
        return NexRefreshRateDecision.SYSTEM_DEFAULT
    }

    val eligible = if (peakCap != null) {
        sameResolution.filter { it.refreshRate <= peakCap + 0.5f }
    } else {
        sameResolution
    }
    if (eligible.isEmpty()) {
        return NexRefreshRateDecision.SYSTEM_DEFAULT
    }

    val maxRate = eligible.maxOf { it.refreshRate }
    if (maxRate <= 60.5f) {
        return NexRefreshRateDecision.SYSTEM_DEFAULT
    }

    val topMatches = eligible.filter { abs(it.refreshRate - maxRate) <= 0.5f }
    val best = topMatches.firstOrNull { it.modeId == activeMode.modeId }
        ?: topMatches.minBy { it.modeId }

    // Single-mode adaptive panels (e.g. LTPO 120 Hz with 60 Hz alternative
    // rate) already expose their high mode by default; leave modeId unset so
    // the panel can still idle down, while opting out of Android 15's 60 Hz
    // ARR cap for SurfaceView windows.
    if (sameResolution.size <= 1) {
        return NexRefreshRateDecision(
            preferredDisplayModeId = 0,
            preferredRefreshRate = 0f,
            powerSavingsBalanced = false,
        )
    }

    return NexRefreshRateDecision(
        preferredDisplayModeId = best.modeId,
        preferredRefreshRate = best.refreshRate,
        powerSavingsBalanced = false,
    )
}

/**
 * Applies [selectDisplayRefreshRate] to an Activity window. Safe on every API
 * level from 24 through 37, and a no-op when attributes already match.
 */
internal object NexDisplayRefreshRate {
    @Suppress("DEPRECATION")
    private fun currentDisplay(activity: Activity): Display? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display ?: activity.windowManager?.defaultDisplay
        } else {
            activity.windowManager?.defaultDisplay
        }

    fun apply(activity: Activity) {
        runCatching {
            val window = activity.window ?: return
            val attrs = window.attributes ?: return
            val display = currentDisplay(activity)
            val active = display?.mode?.let { mode ->
                NexDisplayModeCandidate(
                    modeId = mode.modeId,
                    width = mode.physicalWidth,
                    height = mode.physicalHeight,
                    refreshRate = mode.refreshRate,
                )
            }
            val supported = display?.supportedModes?.map { mode ->
                NexDisplayModeCandidate(
                    modeId = mode.modeId,
                    width = mode.physicalWidth,
                    height = mode.physicalHeight,
                    refreshRate = mode.refreshRate,
                )
            } ?: emptyList()

            val powerManager = activity.getSystemService(Context.POWER_SERVICE) as? PowerManager
            val powerSaveMode = powerManager?.isPowerSaveMode == true
            val peakSetting = runCatching {
                Settings.System.getFloat(activity.contentResolver, "peak_refresh_rate")
            }.getOrNull()

            val decision = selectDisplayRefreshRate(
                activeMode = active,
                supportedModes = supported,
                powerSaveMode = powerSaveMode,
                peakRefreshRateSetting = peakSetting,
            )

            val modeChanged = attrs.preferredDisplayModeId != decision.preferredDisplayModeId
            val rateChanged = abs(attrs.preferredRefreshRate - decision.preferredRefreshRate) > 0.01f
            val arrChanged = Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM &&
                attrs.isFrameRatePowerSavingsBalanced != decision.powerSavingsBalanced

            if (!modeChanged && !rateChanged && !arrChanged) return

            attrs.preferredDisplayModeId = decision.preferredDisplayModeId
            attrs.preferredRefreshRate = decision.preferredRefreshRate
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                attrs.setFrameRatePowerSavingsBalanced(decision.powerSavingsBalanced)
            }
            window.attributes = attrs
        }
    }
}
