package com.alfaacademy.oprep

import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

/**
 * लंबी रिकॉर्डिंग (27 दिसं 2026) का कच्चा लेखा, कोई Android API नहीं (JVM test: RawLogTest.kt)।
 * encoder से निकले samples सीधे फ़ोन की फ़ाइल में जुड़ते जाते हैं, इसलिए ऐप बीच में बंद भी हो जाए तो उस पल तक का वीडियो
 * बचा रहता है (MP4 अधूरा छूटे तो खुलता ही नहीं)। अंत में, या अगली बार ऐप खुलने पर, इसी से MP4 बनता है।
 * फ़ाइलें: part_0000.raw, part_0001.raw … ([partBytes] का एक भाग)। record: [1 प्रकार] + ढाँचा या sample।
 */
class RawFormat(val mime: String, val ints: Map<String, Int>, val csd: List<ByteArray>)

class RawLogWriter(private val dir: File, private val partBytes: Long = 64L * 1024 * 1024) {
    private var out: DataOutputStream? = null
    private var part = 0
    private var inPart = 0L

    /** अब तक कुल लिखे बाइट */
    @Volatile var total = 0L
        private set

    init { dir.mkdirs() }

    private fun stream(): DataOutputStream {
        val o = out
        if (o != null && inPart < partBytes) return o
        o?.close()
        inPart = 0
        return DataOutputStream(BufferedOutputStream(FileOutputStream(File(dir, String.format(java.util.Locale.US, "part_%04d.raw", part++))), 256 * 1024)).also { out = it }
    }

    private fun count(n: Int) { inPart += n; total += n }

    @Synchronized fun format(video: Boolean, f: RawFormat) {
        val o = stream()
        o.writeByte(if (video) 1 else 2)
        o.writeUTF(f.mime)
        o.writeInt(f.ints.size)
        for ((k, v) in f.ints) { o.writeUTF(k); o.writeInt(v) }
        o.writeInt(f.csd.size)
        for (b in f.csd) { o.writeInt(b.size); o.write(b) }
        o.flush()
        count(64 + f.csd.sumOf { it.size })
    }

    @Synchronized fun sample(video: Boolean, pts: Long, flags: Int, data: ByteArray, n: Int) {
        val o = stream()
        o.writeByte(if (video) 3 else 4)
        o.writeLong(pts)
        o.writeInt(flags)
        o.writeInt(n)
        o.write(data, 0, n)
        count(17 + n)
    }

    /** हर key-frame पर: ऐप अचानक बंद हो तो नुक़सान कुछ सेकंड से ज़्यादा नहीं */
    @Synchronized fun flush() { out?.flush() }

    @Synchronized fun close() {
        try { out?.close() } catch (_: Exception) {}
        out = null
    }
}

class RawLogReader(private val dir: File) {
    fun parts(): List<File> = dir.listFiles { f -> f.name.startsWith("part_") && f.name.endsWith(".raw") }?.sortedBy { it.name } ?: emptyList()
    val bytes: Long get() = parts().sumOf { it.length() }

    /** पहले भाग से दोनों ढाँचे (video, audio); audio न हो तो null */
    fun formats(): Pair<RawFormat?, RawFormat?> {
        var v: RawFormat? = null
        var a: RawFormat? = null
        val first = parts().firstOrNull() ?: return Pair(null, null)
        read(first, onFormat = { video, f -> if (video) { if (v == null) v = f } else if (a == null) a = f; true }, onSample = { _, _, _, _, _ -> v == null || a == null })
        return Pair(v, a)
    }

    /** सब samples क्रम से। आख़िरी अधूरा record चुपचाप छूटता है। [onSample] false = रुको */
    fun samples(onSample: (video: Boolean, pts: Long, flags: Int, data: ByteArray, n: Int) -> Boolean) {
        for (f in parts()) if (!read(f, { _, _ -> true }, onSample)) return
    }

    private var buf = ByteArray(256 * 1024)

    private fun read(f: File, onFormat: (Boolean, RawFormat) -> Boolean, onSample: (Boolean, Long, Int, ByteArray, Int) -> Boolean): Boolean {
        val len = f.length()
        DataInputStream(BufferedInputStream(FileInputStream(f), 256 * 1024)).use { i ->
            try {
                while (true) {
                    when (val t = i.read()) {
                        -1 -> return true
                        1, 2 -> {
                            val mime = i.readUTF()
                            val ints = LinkedHashMap<String, Int>()
                            repeat(i.readInt()) { val k = i.readUTF(); ints[k] = i.readInt() }
                            val csd = ArrayList<ByteArray>()
                            repeat(i.readInt()) { val b = ByteArray(i.readInt()); i.readFully(b); csd.add(b) }
                            if (!onFormat(t == 1, RawFormat(mime, ints, csd))) return false
                        }
                        3, 4 -> {
                            val pts = i.readLong()
                            val flags = i.readInt()
                            val n = i.readInt()
                            if (n < 0 || n > len) return true // कटी/बिगड़ी पंक्ति
                            if (buf.size < n) buf = ByteArray(n + n / 2)
                            i.readFully(buf, 0, n)
                            if (!onSample(t == 3, pts, flags, buf, n)) return false
                        }
                        else -> return true
                    }
                }
            } catch (_: EOFException) {
                return true
            }
        }
        return true
    }
}

/** फ़ोन में बची जगह से कितने मिनट का लंबा वीडियो बन सकता है: कच्चा + बना हुआ MP4 दोनों की जगह, और 300 MB हमेशा ख़ाली */
const val LONG_RESERVE = 300L * 1024 * 1024
const val LONG_VIDEO_BPS = 2_200_000
fun longMinutes(freeBytes: Long): Int = ((freeBytes - LONG_RESERVE).coerceAtLeast(0) / (2L * (LONG_VIDEO_BPS + 96_000) / 8 * 60)).toInt()

/** अब सहेजना ज़रूरी है? (MP4 बनाने की जगह + आरक्षित से कम बची) */
fun longMustStop(freeBytes: Long, written: Long): Boolean = freeBytes < written + written / 50 + LONG_RESERVE
