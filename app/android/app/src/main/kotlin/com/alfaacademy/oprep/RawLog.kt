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

class RawLogWriter(private val dir: File, private val partBytes: Long = 64L * 1024 * 1024, private val flushMs: Long = 2_000) {
    private var out: DataOutputStream? = null
    private var file: FileOutputStream? = null
    private var closed = false
    private var syncedAt = System.nanoTime()
    private var flushedAt = System.nanoTime()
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
        val f = FileOutputStream(File(dir, String.format(java.util.Locale.US, "part_%04d.raw", part++))).also { file = it }
        return DataOutputStream(BufferedOutputStream(f, 256 * 1024)).also { out = it }
    }

    private fun count(n: Int) { inPart += n; total += n }

    @Synchronized fun format(video: Boolean, f: RawFormat) {
        if (closed) return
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
        if (closed) return // बंद होने के बाद आया sample नया भाग न खोले
        val o = stream()
        o.writeByte(if (video) 3 else 4)
        o.writeLong(pts)
        o.writeInt(flags)
        o.writeInt(n)
        o.write(data, 0, n)
        count(17 + n)
        // ठहरी स्क्रीन पर key-frame 20 सेकंड तक नहीं आता; समय से भी लिखें
        if ((System.nanoTime() - flushedAt) / 1_000_000 >= flushMs) flush()
    }

    /**
     * हर key-frame और हर [flushMs] पर: ऐप अचानक बंद हो तो नुक़सान कुछ सेकंड से ज़्यादा नहीं। हर [syncMs] पर chip तक भी पहुँचाएँ:
     * फ़ोन ही बंद हो जाए (बैटरी) तो Android की याद में रुका हिस्सा मिट जाता है।
     */
    @Synchronized fun flush(syncMs: Long = 10_000) {
        out?.flush() ?: return
        val now = System.nanoTime()
        flushedAt = now
        if ((now - syncedAt) / 1_000_000 < syncMs) return
        syncedAt = now
        try { file?.fd?.sync() } catch (_: java.io.IOException) {}
    }

    @Synchronized fun close() {
        closed = true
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

/**
 * बड़ी रिकॉर्डिंग को भागों में बाँटना। वीडियो encoder की कतार के कारण लेखे में आवाज़ चित्र से कुछ सेकंड आगे रहती है;
 * इसलिए आवाज़ तब तक रुकी रहती है जब तक चित्र वहाँ न पहुँचे। भाग हमेशा key-frame पर बदले और दोनों track एक ही पल पर कटें।
 */
class PartSplitter(private val limit: Long, private val keyFlag: Int, private val next: () -> Unit, private val write: (Boolean, Long, Int, ByteArray, Int) -> Unit) {
    private class Held(val pts: Long, val flags: Int, val data: ByteArray)
    private val held = ArrayDeque<Held>()
    private var heldBytes = 0
    private var bytes = 0L
    private var base = 0L

    fun add(video: Boolean, pts: Long, flags: Int, data: ByteArray, n: Int) {
        if (!video) {
            held.addLast(Held(pts, flags, data.copyOf(n)))
            heldBytes += n
            while (heldBytes > MAX_HELD) release(held.first().pts + 1)
            return
        }
        if (flags and keyFlag != 0 && bytes > limit) {
            release(pts)
            next()
            bytes = 0
            base = pts
        }
        release(pts + 1)
        put(true, pts, flags, data, n)
    }

    fun end() = release(Long.MAX_VALUE)

    private fun release(before: Long) {
        while (held.isNotEmpty() && held.first().pts < before) {
            val h = held.removeFirst()
            heldBytes -= h.data.size
            put(false, h.pts, h.flags, h.data, h.data.size)
        }
    }

    private fun put(video: Boolean, pts: Long, flags: Int, data: ByteArray, n: Int) {
        if (pts < base) return
        bytes += n
        write(video, pts - base, flags, data, n)
    }

    private companion object { const val MAX_HELD = 8 * 1024 * 1024 }
}

/** फ़ोन में बची जगह से कितने मिनट का लंबा वीडियो बन सकता है: कच्चा + बना हुआ MP4 दोनों की जगह, और 300 MB हमेशा ख़ाली */
const val LONG_RESERVE = 300L * 1024 * 1024
const val LONG_VIDEO_BPS = 2_200_000
fun longMinutes(freeBytes: Long): Int = ((freeBytes - LONG_RESERVE).coerceAtLeast(0) / (2L * (LONG_VIDEO_BPS + 96_000) / 8 * 60)).toInt()

/** अब सहेजना ज़रूरी है? (MP4 बनाने की जगह + आरक्षित से कम बची) */
fun longMustStop(freeBytes: Long, written: Long): Boolean = freeBytes < written + written / 50 + LONG_RESERVE

/**
 * लंबे वीडियो में आवाज़ को तस्वीर के साथ रखना। माइक की घड़ी फ़ोन की घड़ी से ज़रा तेज़ या धीमी होती है (0.01% भी हो तो घंटे भर में
 * आवाज़ एक तिहाई सेकंड पीछे, या हर सेकंड कई बार बारीक "टिक")।
 * • तेज़: कतार [WINDOW_MS] तक लगातार [HIGH_MS] से ऊपर रहे तो ज़्यादा वाला हिस्सा एक बार में हटे।
 * • धीमी / रुक-रुककर: कतार ख़ाली हो तो [PRIME_MS] जमा होने तक शांति, टुकड़ों में नहीं।
 */
class SyncFifo(private val rate: Int) {
    private val q = PcmFifo(rate / 2)
    private val junk = ShortArray(1024)
    private var primed = false
    private var low = Int.MAX_VALUE
    private var seen = 0

    val size: Int get() = q.size

    fun push(src: ShortArray, n: Int) = q.push(src, n)

    fun pop(dst: ShortArray, n: Int) {
        if (!primed && q.size >= ms(PRIME_MS)) primed = true
        if (primed && q.size < n) primed = false
        if (!primed) {
            for (i in 0 until n) dst[i] = 0
            low = Int.MAX_VALUE
            seen = 0
            return
        }
        q.pop(dst, n)
        low = minOf(low, q.size)
        seen += n
        if (seen < ms(WINDOW_MS)) return
        if (low > ms(HIGH_MS)) {
            var extra = low - ms(PRIME_MS)
            while (extra > 0) { val k = minOf(extra, junk.size); q.pop(junk, k); extra -= k }
        }
        low = Int.MAX_VALUE
        seen = 0
    }

    fun clear() {
        q.clear()
        primed = false
        low = Int.MAX_VALUE
        seen = 0
    }

    private fun ms(v: Int) = rate / 1000 * v

    companion object {
        const val PRIME_MS = 40
        const val HIGH_MS = 100
        const val WINDOW_MS = 2000
    }
}

/** ऐप की याद भरने वाली है? (सामान्य रिकॉर्डिंग में 10% के आसपास रहती है) */
fun memoryLow(used: Long, max: Long): Boolean = used > max * 85 / 100
