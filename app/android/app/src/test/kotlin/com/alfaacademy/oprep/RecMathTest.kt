package com.alfaacademy.oprep

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** v0.3.4 रिकॉर्डिंग/संगीत के शुद्ध हिसाब की जाँच (JVM; कोई फ़ोन नहीं चाहिए) */
class RecMathTest {
    @Test fun pauseClockDropsAndShifts() {
        val c = PauseClock()
        assertEquals(1_000L, c.mapVideo(1_000))
        assertTrue(c.pause(2_000))
        assertNull(c.mapVideo(2_500)) // रुके समय का frame
        assertEquals(1_500L, c.mapVideo(1_500)) // रुकने से पहले का (देर से निकला) frame बचा
        assertEquals(1_000L, c.resume(3_000))
        assertNull(c.mapVideo(2_999))
        assertEquals(2_000L, c.mapVideo(3_000)) // रुका समय घटा: फ़ाइल में लगातार
        assertTrue(c.pause(5_000)); c.resume(5_500)
        assertEquals(4_500L, c.mapVideo(6_000)) // 1000 + 500 घटा
        assertEquals(1_500L, c.totalPaused)
        assertEquals(-1L, c.resume(9_000)) // दूसरी बार resume = कुछ नहीं
    }

    @Test fun pausedUntilCountsRunningPause() {
        val c = PauseClock()
        c.pause(100); assertEquals(400L, c.pausedUntil(500))
        c.resume(600); assertEquals(500L, c.pausedUntil(10_000))
    }

    @Test fun audioPacerFollowsWallClockMinusPause() {
        val p = AudioPacer(44100, 1_000_000)
        assertEquals(44100L, p.target(2_000_000, 0))
        assertEquals(22050L, p.target(2_000_000, 500_000))
        assertEquals(1024, p.due(2_000_000, 0, 1024))
        assertEquals(1_000_000L, p.advance(1024)) // पहला टुकड़ा शुरू पर
        val pts2 = p.advance(1024)
        assertEquals(1_000_000L + 1024L * 1_000_000L / 44100, pts2)
        assertEquals(0, p.due(1_000_100, 0, 1024)) // अभी कुछ बकाया नहीं
    }

    @Test fun slowEncoderStaysWithinTwoSeconds() {
        val p = AudioPacer(44100, 0)
        var worst = 0L
        for (ms in 0L..600_000L step 43) { // आधी गति का encoder: हर 43 ms में 23 ms की आवाज़
            val now = ms * 1000
            p.catchUp(now, 0)
            val n = p.due(now, 0, 1024)
            worst = maxOf(worst, now - p.advance(n))
        }
        assertTrue("$worst", worst <= 2_050_000)
        assertTrue("${p.lostMs}", p.lostMs in 270_000..285_000) // लगभग आधी आवाज़ छूटी, और गिनी गई
    }

    @Test fun batchKeepsAllSoundWhenEachCallIsSlow() {
        val p = AudioPacer(44100, 0)
        var next = 0L
        var made = 0L
        for (ms in 0L..600_000L step 43) { // हर बार देने में 43 ms, चाहे टुकड़ा कितना भी बड़ा हो
            p.catchUp(ms * 1000, 0)
            val n = p.due(ms * 1000, 0, 1024, 4096)
            assertEquals(made * 1_000_000L / 44100, p.advance(n)) // बीच में कुछ नहीं छूटा
            made += n
            next = ms * 1000
        }
        assertTrue(next - made * 1_000_000L / 44100 < 100_000)
        assertEquals(0L, p.lost)
    }

    @Test fun fifoDropsOldestAndPadsSilence() {
        val f = PcmFifo(4)
        f.push(shortArrayOf(1, 2, 3), 3)
        f.push(shortArrayOf(4, 5, 6), 3) // 6 > 4: 1,2 हटे
        assertEquals(4, f.size)
        val out = ShortArray(6)
        assertEquals(4, f.pop(out, 6))
        assertEquals(listOf<Short>(3, 4, 5, 6, 0, 0), out.toList())
    }

    @Test fun mixerSoftClipsNeverWraps() {
        val a = shortArrayOf(30000, -30000, 1000)
        val b = shortArrayOf(30000, -30000, 1000)
        val out = ShortArray(3)
        Mixer.mix(a, 1f, b, 1f, out, 3)
        assertTrue(out[0] > 30000 && out[0] <= 32767)
        assertTrue(out[1] < -30000 && out[1] >= -32767)
        assertEquals(2000f, out[2].toFloat(), 2f)
        Mixer.mix(null, 0f, b, 1f, out, 3)
        assertEquals(1000f, out[2].toFloat(), 1f)
        assertEquals(0.5f, Mixer.softClip(0.5f), 0f)
        assertTrue(Mixer.softClip(5f) < 1f)
    }

    @Test fun sizeLadderMultiplesOf16AndAspect() {
        val l = sizeLadder(1080, 2400, false)
        assertEquals(720, l[0][0])
        for (s in l) { assertEquals(0, s[0] % 16); assertEquals(0, s[1] % 16) }
        assertEquals(1600, l[0][1])
        val p = sizeLadder(1080, 2400, true)
        assertEquals(1072, p[0][0]) // 1080 → 16 का गुणज
        val small = sizeLadder(720, 1280, true)
        assertEquals(720, small[0][0]) // स्क्रीन से बड़ा नहीं
        assertEquals(8_000_000, bitrateFor(1080)); assertEquals(2_500_000, bitrateFor(480))
    }

    @Test fun layerMixerLoopsSeamlesslyAndRamps() {
        val m = LayerMixer(1000)
        val base = ShortArray(100) { (it * 100).toShort() }
        val drive = ShortArray(100) { 1000 }
        m.master = 1f
        m.load(arrayOf(base, drive), floatArrayOf(1f, 0f))
        val out = ShortArray(1200)
        m.render(out, 250)
        assertEquals(out[0], out[100]) // loop दोहराया
        assertEquals(50, m.pos)
        m.setTargets(floatArrayOf(1f, 1f))
        m.render(out, 10)
        val g = m.gain(1)
        assertTrue(g > 0f && g < 0.1f) // ramp — अचानक नहीं
        m.render(out, 1000)
        assertEquals(1f, m.gain(1), 0f)
        m.duck(200)
        m.render(out, 100)
        assertTrue(m.duckLevel < 0.5f)
        m.render(out, 1000)
        assertEquals(1f, m.duckLevel, 0f)
    }
}
