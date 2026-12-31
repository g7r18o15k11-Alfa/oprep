package com.alfaacademy.oprep

/**
 * v0.3.4 रिकॉर्डिंग का शुद्ध हिसाब (कोई Android API नहीं), ताकि JVM unit test हो सके (src/test/.../RecMathTest.kt)।
 * • [PauseClock]: रोकें/फिर शुरू — कुल रुका समय, वीडियो frame का नया PTS (रुके समय वाले frame = null = छोड़ें)।
 * • [AudioPacer]: दीवार-घड़ी के हिसाब से अब तक कितने audio frames बनने चाहिए (रुका समय छोड़कर) — mic/खेल की आवाज़
 *   देर से आए या बिल्कुल न आए, तब भी audio और video साथ रहें (कमी = शांति)।
 * • [PcmFifo]: एक स्रोत के samples की छोटी कतार (ज़्यादा जमा हो = पुराने हटें, ताकि देरी न बढ़े)।
 * • [Mixer]: खेल की आवाज़ + माइक को जोड़ना (soft clip — कभी फटी आवाज़ नहीं)।
 * • [sizeLadder]: वीडियो-आकार का क्रम (16 के गुणज, स्क्रीन का अनुपात)।
 */
class PauseClock {
    private var pausedAtUs = -1L
    private var totalPausedUs = 0L
    /** (रुकने का शुरू, अंत) — वीडियो frames जिनका PTS इनमें पड़े, छोड़े जाते हैं */
    private val windows = ArrayList<LongArray>()

    val paused: Boolean get() = pausedAtUs >= 0
    val totalPaused: Long get() = totalPausedUs

    fun pause(nowUs: Long): Boolean {
        if (pausedAtUs >= 0) return false
        pausedAtUs = nowUs
        return true
    }

    /** लौटाता है: यह रुकावट कितनी लंबी थी (µs); पहले से चल रहा हो तो -1 */
    fun resume(nowUs: Long): Long {
        if (pausedAtUs < 0) return -1
        val d = (nowUs - pausedAtUs).coerceAtLeast(0)
        windows.add(longArrayOf(pausedAtUs, nowUs))
        totalPausedUs += d
        pausedAtUs = -1
        return d
    }

    /** रुका समय अब तक (चल रही रुकावट समेत) */
    fun pausedUntil(nowUs: Long): Long = totalPausedUs + if (pausedAtUs >= 0) (nowUs - pausedAtUs).coerceAtLeast(0) else 0

    /**
     * frame का कच्चा PTS (CLOCK_MONOTONIC µs) → फ़ाइल का PTS। रुकने के समय का frame = null।
     * हर frame से उतना ही रुका समय घटता है जितना उस frame से पहले रुका था।
     */
    fun mapVideo(rawUs: Long): Long? {
        if (pausedAtUs >= 0 && rawUs >= pausedAtUs) return null
        var before = 0L
        for (w in windows) {
            if (rawUs >= w[0] && rawUs < w[1]) return null
            if (rawUs >= w[1]) before += w[1] - w[0]
        }
        return rawUs - before
    }
}

/** दीवार-घड़ी से audio की गति (sample-rate [rate])। समय µs में। */
class AudioPacer(private val rate: Int, private val startUs: Long) {
    var produced = 0L
        private set

    /** कितने frames की आवाज़ छोड़नी पड़ी ([catchUp] या encoder ने समय पर नहीं ली) */
    var lost = 0L

    val lostMs: Long get() = lost * 1000 / rate

    /** अब तक कितने frames बनने चाहिए थे (रुका समय [pausedUs] छोड़कर) */
    fun target(nowUs: Long, pausedUs: Long): Long {
        val active = (nowUs - startUs - pausedUs).coerceAtLeast(0)
        return active * rate / 1_000_000L
    }

    /** अभी कितने बनाएँ (अधिकतम [maxChunk]) */
    fun due(nowUs: Long, pausedUs: Long, maxChunk: Int): Int = (target(nowUs, pausedUs) - produced).coerceIn(0, maxChunk.toLong()).toInt()

    /**
     * समय पर हों तो [chunk]; पीछे हों तो एक बार में [batch] तक। कुछ फ़ोन पर encoder को हर बार देने में ही देर लगती है (Android 11 के
     * emulator पर 23 ms की आवाज़ पर 43 ms), तब छोटे टुकड़ों से आधी आवाज़ छूट जाती थी।
     */
    fun due(nowUs: Long, pausedUs: Long, chunk: Int, batch: Int): Int = due(nowUs, pausedUs, if (target(nowUs, pausedUs) - produced > chunk * 2) batch else chunk)

    /** encoder [maxLateSec] से ज़्यादा पीछे छूटे तो बीच का हिस्सा छोड़ें: आवाज़ थोड़ी कटे, पर चित्र से पीछे न होती जाए */
    fun catchUp(nowUs: Long, pausedUs: Long, maxLateSec: Int = 2) {
        val t = target(nowUs, pausedUs)
        if (t - produced > maxLateSec.toLong() * rate) { lost += t - produced; produced = t }
    }

    /** [n] frames बने; लौटाता है इस टुकड़े का PTS (फ़ाइल-समय, शुरू = startUs) */
    fun advance(n: Int): Long {
        val pts = startUs + produced * 1_000_000L / rate
        produced += n
        return pts
    }
}

/** एक स्रोत की छोटी कतार (16-bit mono)। [cap] से ज़्यादा = पुराने samples हटते हैं। */
class PcmFifo(private val cap: Int) {
    private val buf = ShortArray(cap)
    private var head = 0
    var size = 0
        private set

    fun push(src: ShortArray, n: Int) {
        var count = n.coerceAtMost(src.size)
        var off = 0
        if (count > cap) { off = count - cap; count = cap }
        val overflow = size + count - cap
        if (overflow > 0) { head = (head + overflow) % cap; size -= overflow }
        var tail = (head + size) % cap
        for (i in 0 until count) {
            buf[tail] = src[off + i]
            tail = if (tail + 1 == cap) 0 else tail + 1
        }
        size += count
    }

    /** [n] samples [dst] में (कम हों तो बाक़ी शून्य); लौटाता है असली कितने मिले */
    fun pop(dst: ShortArray, n: Int): Int {
        val got = n.coerceAtMost(size)
        for (i in 0 until got) {
            dst[i] = buf[head]
            head = if (head + 1 == cap) 0 else head + 1
        }
        for (i in got until n) dst[i] = 0
        size -= got
        return got
    }

    fun clear() { head = 0; size = 0 }
}

object Mixer {
    /** खेल ([a], gain [ga]) + माइक ([b], gain [gb]) → [out]। soft clip: |x| ≤ 1 के पास धीरे मुड़ता है। */
    fun mix(a: ShortArray?, ga: Float, b: ShortArray?, gb: Float, out: ShortArray, n: Int) {
        for (i in 0 until n) {
            var x = 0f
            if (a != null) x += a[i] / 32768f * ga
            if (b != null) x += b[i] / 32768f * gb
            out[i] = (softClip(x) * 32767f).toInt().toShort()
        }
    }

    /** 0.8 तक सीधा, फिर tanh जैसा मोड़ (कभी 1 पार नहीं) */
    fun softClip(x: Float): Float {
        val ax = Math.abs(x)
        if (ax <= 0.8f) return x
        val over = ax - 0.8f
        val y = 0.8f + 0.2f * (over / (over + 0.2f))
        return if (x < 0) -y else y
    }
}

/** वीडियो-आकार का क्रम: चौड़ाई (16 के गुणज), ऊँचाई स्क्रीन के अनुपात में (16 के गुणज) */
fun sizeLadder(screenW: Int, screenH: Int, promo: Boolean): List<IntArray> {
    val widths = if (promo) intArrayOf(1080, 720, 544, 480) else intArrayOf(720, 544, 480)
    val out = ArrayList<IntArray>()
    val sw = if (screenW > 0) screenW else 720
    val sh = if (screenH > 0) screenH else 1280
    for (w0 in widths) {
        val w = (w0 - w0 % 16).coerceAtMost(sw - sw % 16).coerceAtLeast(320)
        var h = (w.toLong() * sh / sw).toInt()
        h -= h % 16
        if (h <= 0) h = w * 16 / 9
        if (out.none { it[0] == w && it[1] == h }) out.add(intArrayOf(w, h))
    }
    return out
}

/** bitrate: 1080 = 8 Mbps, 720 = 4 Mbps, छोटे = 2.5 Mbps */
fun bitrateFor(w: Int): Int = when {
    w >= 1080 -> 8_000_000
    w >= 720 -> 4_000_000
    else -> 2_500_000
}
