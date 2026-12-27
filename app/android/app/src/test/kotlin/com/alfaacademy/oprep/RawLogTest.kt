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
}
