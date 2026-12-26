package com.sanyzrn.nex

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NexDisplayRefreshRateTest {
    private val nothingModes = listOf(
        NexDisplayModeCandidate(modeId = 1, width = 1080, height = 2400, refreshRate = 60.0f),
        NexDisplayModeCandidate(modeId = 2, width = 1080, height = 2400, refreshRate = 120.0f),
        NexDisplayModeCandidate(modeId = 3, width = 1080, height = 2400, refreshRate = 90.0f),
    )

    @Test
    fun selectsHighestSameResolutionModeOnMultiModeDisplay() {
        val decision = selectDisplayRefreshRate(
            activeMode = nothingModes[0],
            supportedModes = nothingModes,
            powerSaveMode = false,
            peakRefreshRateSetting = null,
        )
        assertEquals(2, decision.preferredDisplayModeId)
        assertEquals(120.0f, decision.preferredRefreshRate, 0.01f)
        assertFalse(decision.powerSavingsBalanced)
    }

    @Test
    fun respectsUserPeakRefreshRateCap() {
        val capped90 = selectDisplayRefreshRate(
            activeMode = nothingModes[0],
            supportedModes = nothingModes,
            powerSaveMode = false,
            peakRefreshRateSetting = 90.0f,
        )
        assertEquals(3, capped90.preferredDisplayModeId)
        assertEquals(90.0f, capped90.preferredRefreshRate, 0.01f)
        assertFalse(capped90.powerSavingsBalanced)

        val capped60 = selectDisplayRefreshRate(
            activeMode = nothingModes[1],
            supportedModes = nothingModes,
            powerSaveMode = false,
            peakRefreshRateSetting = 60.0f,
        )
        assertEquals(NexRefreshRateDecision.SYSTEM_DEFAULT, capped60)
    }

    @Test
    fun ignoresNonPositiveOrInfinitePeakSetting() {
        for (setting in listOf(0f, -1f, 1f, Float.POSITIVE_INFINITY, Float.NaN)) {
            val decision = selectDisplayRefreshRate(
                activeMode = nothingModes[0],
                supportedModes = nothingModes,
                powerSaveMode = false,
                peakRefreshRateSetting = setting,
            )
            assertEquals(2, decision.preferredDisplayModeId)
            assertFalse(decision.powerSavingsBalanced)
        }
    }

    @Test
    fun respectsBatterySaverByRestoringDefaults() {
        val decision = selectDisplayRefreshRate(
            activeMode = nothingModes[1],
            supportedModes = nothingModes,
            powerSaveMode = true,
            peakRefreshRateSetting = 120.0f,
        )
        assertEquals(0, decision.preferredDisplayModeId)
        assertEquals(0f, decision.preferredRefreshRate, 0.01f)
        assertTrue(decision.powerSavingsBalanced)
    }

    @Test
    fun neverChangesPhysicalResolution() {
        val active = NexDisplayModeCandidate(modeId = 1, width = 1440, height = 3120, refreshRate = 60.0f)
        val modes = listOf(
            active,
            NexDisplayModeCandidate(modeId = 2, width = 1080, height = 2340, refreshRate = 120.0f),
        )
        val decision = selectDisplayRefreshRate(
            activeMode = active,
            supportedModes = modes,
            powerSaveMode = false,
            peakRefreshRateSetting = null,
        )
        assertEquals(NexRefreshRateDecision.SYSTEM_DEFAULT, decision)
    }

    @Test
    fun singleMode120HzDisplayLeavesModeIdUnsetButDisablesArrCap() {
        val active = NexDisplayModeCandidate(modeId = 1, width = 1080, height = 2340, refreshRate = 120.0f)
        val decision = selectDisplayRefreshRate(
            activeMode = active,
            supportedModes = listOf(active),
            powerSaveMode = false,
            peakRefreshRateSetting = null,
        )
        assertEquals(0, decision.preferredDisplayModeId)
        assertEquals(0f, decision.preferredRefreshRate, 0.01f)
        assertFalse(decision.powerSavingsBalanced)
    }

    @Test
    fun panel60HzOnlyStaysAtSystemDefault() {
        val active = NexDisplayModeCandidate(modeId = 1, width = 1080, height = 2400, refreshRate = 60.0f)
        val decision = selectDisplayRefreshRate(
            activeMode = active,
            supportedModes = listOf(active),
            powerSaveMode = false,
            peakRefreshRateSetting = null,
        )
        assertEquals(NexRefreshRateDecision.SYSTEM_DEFAULT, decision)
    }
}
