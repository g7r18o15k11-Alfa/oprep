package com.alfaacademy.oprep

import java.io.File
import java.io.RandomAccessFile
import org.junit.Assert.*
import org.junit.Test

/** लंबी रिकॉर्डिंग का कच्चा लेखा: लिखा = पढ़ा, भाग बदलना, बीच में कटी फ़ाइल, जगह का हिसाब */
class RawLogTest {
    private fun tmp(): File = File.createTempFile("raw", "").also { it.delete(); it.mkdirs() }

    private fun fill(d: File, n: Int, part: Long): Long {
        val w = RawLogWriter(d, part)
        w.format(true, RawFormat("video/avc", mapOf("width" to 720, "height" to 1600), listOf(byteArrayOf(1, 2), byteArrayOf(3))))
        w.format(false, RawFormat("audio/mp4a-latm", mapOf("sample-rate" to 44100, "channel-count" to 1), listOf(byteArrayOf(9))))
        for (i in 0 until n) w.sample(i % 3 != 0, i * 1000L, if (i % 30 == 0) 1 else 0, ByteArray(200) { (i + it).toByte() }, 100 + i % 100)
        w.close()
        return w.total
    }

    @Test fun `लिखा वही पढ़ा, कई भागों में भी`() {
        val d = tmp()
        fill(d, 1000, 20_000)
        val r = RawLogReader(d)
        assertTrue(r.parts().size > 3)
        val (v, a) = r.formats()
        assertEquals(720, v!!.ints["width"]); assertEquals(2, v.csd.size)
        assertEquals("audio/mp4a-latm", a!!.mime)
        var i = 0
        r.samples { video, pts, _, data, n ->
            assertEquals(i % 3 != 0, video); assertEquals(i * 1000L, pts); assertEquals(100 + i % 100, n)
            assertEquals(i.toByte(), data[0]); assertEquals((i + n - 1).toByte(), data[n - 1])
            i++; true
        }
        assertEquals(1000, i)
        d.deleteRecursively()
    }

    @Test fun `ऐप बीच में बंद हुआ - आख़िरी अधूरा टुकड़ा छूटे, बाकी सब मिले`() {
        val d = tmp()
        fill(d, 50, 1_000_000)
        val f = RawLogReader(d).parts().single()
        RandomAccessFile(f, "rw").use { it.setLength(f.length() - 7) }
        var n = 0
        RawLogReader(d).samples { _, _, _, _, _ -> n++; true }
        assertEquals(49, n)
        d.deleteRecursively()
    }

    @Test fun `जगह का हिसाब`() {
        assertEquals(0, longMinutes(200L * 1024 * 1024))
        assertTrue(longMinutes(4L * 1024 * 1024 * 1024) >= 60)
        assertFalse(longMustStop(2L * 1024 * 1024 * 1024, 900L * 1024 * 1024))
        assertTrue(longMustStop(1000L * 1024 * 1024, 900L * 1024 * 1024))
    }

    @Test fun `बंद होने के बाद आया sample नई फ़ाइल न खोले`() {
        val d = tmp()
        val w = RawLogWriter(d)
        w.sample(true, 0, 1, ByteArray(10), 10)
        w.flush(0)
        w.close()
        w.sample(true, 1, 0, ByteArray(10), 10)
        w.flush(0)
        assertEquals(1, RawLogReader(d).parts().size)
        d.deleteRecursively()
    }

    /** 60 मिनट, माइक की घड़ी [ppm] तेज़/धीमी, [burstUs] के टुकड़ों में → (सबसे ज़्यादा देरी ms, आवाज़ में टूट) */
    private fun hour(ppm: Int, burstUs: Long): Pair<Int, Int> {
        val rate = 44100
        val pacer = AudioPacer(rate, 0)
        val f = SyncFifo(rate)
        val src = ShortArray(4096) { 1 }
        val out = ShortArray(1024)
        val real = rate * (1 + ppm / 1e6)
        var pushed = 0L
        var worst = 0
        var gaps = 0
        var silent = true
        var t = 0L
        while (t < 3_600_000_000L) {
            val avail = ((t / burstUs) * burstUs / 1e6 * real).toLong()
            while (pushed < avail) { val n = minOf(4096L, avail - pushed).toInt(); f.push(src, n); pushed += n }
            val due = pacer.due(t, 0, 1024)
            if (due >= 256) {
                f.pop(out, due)
                pacer.advance(due)
                val z = out[0] == 0.toShort()
                if (z && !silent) gaps++
                silent = z
                if (t > 5_000_000) worst = maxOf(worst, f.size * 1000 / rate)
            }
            t += 6000
        }
        return Pair(worst, gaps)
    }

    @Test fun `घंटे भर की रिकॉर्डिंग में आवाज़ पीछे न छूटे, टिक-टिक न हो`() {
        for (ppm in listOf(-200, -100, 0, 100, 200)) for (burst in listOf(20_000L, 60_000L)) {
            val (late, gaps) = hour(ppm, burst)
            assertTrue("ppm=$ppm burst=$burst देरी=$late ms", late <= 160)
            assertTrue("ppm=$ppm burst=$burst टूट=$gaps", gaps <= 150)
        }
    }

    @Test fun splitCutsSoundAndPictureAtTheSameMoment() {
        // आवाज़ लेखे में चित्र से 6 सेकंड आगे (emulator पर यही दिखा)
        val parts = arrayListOf(ArrayList<Pair<Boolean, Long>>())
        val sp = PartSplitter(50_000, 1, { parts.add(ArrayList()) }) { v, pts, _, _, _ -> parts.last().add(Pair(v, pts)) }
        val d = ByteArray(1000)
        for (ms in 0L until 186_000 step 20) {
            sp.add(false, ms * 1000, 1, d, 20)
            val v = ms - 6000
            if (v >= 0 && v % 500 == 0L) sp.add(true, v * 1000, if (v % 2000 == 0L) 1 else 0, d, 1000)
        }
        sp.end()
        assertTrue(parts.size >= 3)
        assertEquals(186_000 / 20, parts.sumOf { p -> p.count { !it.first } }) // आवाज़ का कोई टुकड़ा न खोए
        for ((i, p) in parts.withIndex()) {
            assertEquals(0L, p.first { it.first }.second)
            assertEquals(0L, p.first { !it.first }.second)
            val gap = p.last { !it.first }.second - p.last { it.first }.second
            if (i < parts.size - 1) assertTrue("भाग $i: $gap", gap in 0..500_000)
        }
    }

    @Test fun `key-frame न आए तब भी समय पर लिखे - अचानक बंद होने पर सब मिले`() {
        val d = tmp()
        val w = RawLogWriter(d, flushMs = 0)
        for (i in 0 until 40) w.sample(false, i * 1000L, 1, ByteArray(100), 100)
        var n = 0 // close नहीं हुआ, जैसे ऐप मार दिया गया
        RawLogReader(d).samples { _, _, _, _, _ -> n++; true }
        assertEquals(40, n)
        w.close()
        d.deleteRecursively()
    }
}
