package com.sanyzrn.nex

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class NexDisplayDiagnosticsTest {
    @Test
    fun summarizes60HzChoreographerCadence() {
        val base = 1_000_000_000L
        val step = 16_666_667L
        val timestamps = List(61) { i -> base + i * step }
        val summary = summarizeChoreographerNanos(timestamps)
        assertEquals(61, summary["callbacks"])
        assertEquals(60, summary["intervals"])
        assertEquals(60, summary["bucket60Hz"])
        assertEquals(0, summary["bucket120Hz"])
        assertEquals(0, summary["bucket90Hz"])
        assertEquals(0, summary["bucketSlow"])
        assertEquals(60.0, summary["effectiveHz"] as Double, 0.05)
        assertEquals(16.67, summary["intervalP50Ms"] as Double, 0.05)
    }

    @Test
    fun summarizes120HzAndMixedIntervals() {
        // 8.33ms, 8.33ms, 11.11ms, 16.67ms, 25.0ms
        val deltasNs = listOf(8_333_333L, 8_333_333L, 11_111_111L, 16_666_667L, 25_000_000L)
        val timestamps = mutableListOf(5_000_000_000L)
        for (d in deltasNs) timestamps.add(timestamps.last() + d)
        val summary = summarizeChoreographerNanos(timestamps)
        assertEquals(6, summary["callbacks"])
        assertEquals(5, summary["intervals"])
        assertEquals(2, summary["bucket120Hz"])
        assertEquals(1, summary["bucket90Hz"])
        assertEquals(1, summary["bucket60Hz"])
        assertEquals(1, summary["bucketSlow"])
        assertEquals(8.33, summary["intervalMinMs"] as Double, 0.05)
        assertEquals(11.11, summary["intervalP50Ms"] as Double, 0.05)
        assertEquals(25.0, summary["intervalMaxMs"] as Double, 0.05)
    }

    @Test
    fun handlesSingleOrEmptySamplesGracefully() {
        val empty = summarizeChoreographerNanos(emptyList())
        assertEquals(0, empty["callbacks"])
        assertEquals(0, empty["intervals"])
        assertNull(empty["effectiveHz"])
        assertNull(empty["intervalP50Ms"])

        val one = summarizeChoreographerNanos(listOf(42_000_000L))
        assertEquals(1, one["callbacks"])
        assertEquals(0, one["intervals"])
        assertNull(one["effectiveHz"])
    }
}
