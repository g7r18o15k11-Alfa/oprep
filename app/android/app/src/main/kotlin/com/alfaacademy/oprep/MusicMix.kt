package com.alfaacademy.oprep

/**
 * v0.3.4 खेल-संगीत का शुद्ध mixer (कोई Android API नहीं — JVM unit test)।
 * परतें (base / drive / peak) बराबर लंबाई के 16-bit loop हैं; हर परत का gain अपने लक्ष्य की ओर धीरे बढ़ता/घटता है
 * (अचानक बदलाव = click नहीं), duck (सही/ग़लत की धुन के नीचे संगीत धीमा) का भी ramp। loop का अंत → शुरू बिना जोड़ के
 * (Dart का MusicSynth wrap-around render करता है, इसलिए sample[n-1] → sample[0] लगातार है)।
 */
class LayerMixer(private val rate: Int) {
    private var layers: Array<ShortArray> = emptyArray()
    private var gains = FloatArray(0)
    private var targets = FloatArray(0)
    var pos = 0
        private set
    private var duckGain = 1f
    private var duckTarget = 1f
    private var duckLeft = 0 // samples
    var master = 0.8f

    /** ~250 ms में पूरा बदलाव */
    private val step: Float get() = 1f / (rate * 0.25f)
    /** duck: ~40 ms में नीचे, ~300 ms में वापस */
    private val duckDown: Float get() = 1f / (rate * 0.04f)
    private val duckUp: Float get() = 1f / (rate * 0.3f)

    val loaded: Boolean get() = layers.isNotEmpty() && layers[0].isNotEmpty()

    fun load(l: Array<ShortArray>, initial: FloatArray? = null) {
        val n = l.minOfOrNull { it.size } ?: 0
        layers = Array(l.size) { if (l[it].size == n) l[it] else l[it].copyOf(n) }
        gains = FloatArray(l.size) { initial?.getOrNull(it) ?: if (it == 0) 1f else 0f }
        targets = gains.copyOf()
        pos = 0
    }

    fun setTargets(t: FloatArray) {
        for (i in targets.indices) targets[i] = (t.getOrNull(i) ?: 0f).coerceIn(0f, 1f)
    }

    fun gain(i: Int): Float = gains.getOrElse(i) { 0f }

    fun duck(ms: Int, level: Float = 0.35f) {
        duckTarget = level.coerceIn(0f, 1f)
        duckLeft = (rate.toLong() * ms / 1000).toInt()
    }

    val duckLevel: Float get() = duckGain

    fun render(out: ShortArray, n: Int) {
        if (!loaded) { for (i in 0 until n) out[i] = 0; return }
        val len = layers[0].size
        val st = step
        for (i in 0 until n) {
            var x = 0f
            for (k in layers.indices) {
                val g = gains[k]
                val t = targets[k]
                if (g != t) gains[k] = if (g < t) minOf(t, g + st) else maxOf(t, g - st)
                if (gains[k] > 0f) x += layers[k][pos] / 32768f * gains[k]
            }
            if (duckLeft > 0) {
                duckLeft--
                if (duckGain > duckTarget) duckGain = maxOf(duckTarget, duckGain - duckDown)
            } else if (duckGain < 1f) {
                duckGain = minOf(1f, duckGain + duckUp)
            }
            x *= duckGain * master
            out[i] = (Mixer.softClip(x) * 32767f).toInt().toShort()
            pos++
            if (pos >= len) pos = 0
        }
    }
}
