package com.alfaacademy.oprep

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack

/**
 * v0.3.4 खेल का पृष्ठभूमि-संगीत (निदेशक: "har game ke sath challenging background music")। संगीत Dart में code से
 * बनता है (MusicSynth — कोई फ़ाइल नहीं), यहाँ सिर्फ़ बजता है: AudioTrack (USAGE_GAME — इसलिए खेल की रिकॉर्डिंग में
 * भी आता है), stream mode, परतों का sample-accurate loop (LayerMixer)।
 * फ़ोन silent/vibrate पर हो या कोई दूसरा ऐप पहले से संगीत बजा रहा हो → नहीं बजता (छात्र का अपना गाना नहीं रुकता;
 * audio focus नहीं माँगते)। आवाज़ फ़ोन के media volume से।
 */
class MusicTrack(private val ctx: Context) {
    companion object { const val RATE = 22050 }

    private val styles = HashMap<String, Array<ShortArray>>()
    private val mixer = LayerMixer(RATE)
    private var track: AudioTrack? = null
    private var thread: Thread? = null
    @Volatile private var playing = false
    @Volatile private var paused = false
    private var current: String? = null
    private val lock = Object()

    fun load(id: String, layers: List<ByteArray>) {
        styles[id] = Array(layers.size) { k ->
            val b = layers[k]
            ShortArray(b.size / 2) { i -> ((b[2 * i].toInt() and 0xFF) or (b[2 * i + 1].toInt() shl 8)).toShort() }
        }
    }

    fun has(id: String) = styles.containsKey(id)

    /**
     * दूसरे ऐप का गाना: ऐप सामने आते ही (MainActivity.onResume, हमारी कोई आवाज़ शुरू होने से पहले) देखा हुआ। play के समय
     * isMusicActive नहीं देखते, क्योंकि वह हमारी अपनी घंटी/बोली पर भी true देता है और तब संगीत पूरे राउंड नहीं आता था।
     */
    var otherApp = false

    /** "silent" | "busy" | "missing" | "error" | "ok"; force = छात्र ने ख़ुद बटन दबाया (दूसरे गाने के साथ भी बजे) */
    fun play(id: String, gains: FloatArray, volume: Float, force: Boolean): String {
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (am != null && am.ringerMode != AudioManager.RINGER_MODE_NORMAL) return "silent"
        if (!playing && otherApp && !force && am != null && am.isMusicActive) return "busy"
        val l = styles[id] ?: return "missing"
        synchronized(lock) {
            if (current != id || !mixer.loaded) mixer.load(l, gains)
            mixer.setTargets(gains)
            mixer.master = volume.coerceIn(0f, 1f)
            current = id
        }
        paused = false
        // बजाने वाला धागा रुक चुका हो (फ़ोन ने AudioTrack छीन लिया) तो नया
        if (playing && thread?.isAlive != true) stop().also { current = id }
        if (!playing && !start()) return "error"
        try { track?.play() } catch (_: Exception) { return "error" }
        return if (track?.playState == AudioTrack.PLAYSTATE_PLAYING) "ok" else "error"
    }

    private fun start(): Boolean {
        val min = AudioTrack.getMinBufferSize(RATE, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val t = try {
            AudioTrack.Builder()
                .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                .setAudioFormat(AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(RATE).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                .setBufferSizeInBytes(maxOf(min * 2, 4096))
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        } catch (_: Exception) { return false }
        if (t.state != AudioTrack.STATE_INITIALIZED) { t.release(); return false }
        track = t
        playing = true
        try { t.play() } catch (_: Exception) {}
        thread = Thread({
            val buf = ShortArray(512)
            while (playing) {
                if (paused) { try { Thread.sleep(20) } catch (_: Exception) {}; continue }
                synchronized(lock) { mixer.render(buf, buf.size) }
                val n = try { t.write(buf, 0, buf.size) } catch (_: Exception) { break }
                if (n < 0) break // AudioTrack टूटा: अगला play नया बनाए
            }
        }, "oprep-music").apply { start() }
        return true
    }

    fun setGains(g: FloatArray) = synchronized(lock) { mixer.setTargets(g) }
    fun duck(ms: Int) = synchronized(lock) { mixer.duck(ms) }
    fun volume(v: Float) = synchronized(lock) { mixer.master = v.coerceIn(0f, 1f) }

    fun pause() {
        paused = true
        try { track?.pause() } catch (_: Exception) {}
    }

    fun resume() {
        if (!playing) return
        paused = false
        try { track?.play() } catch (_: Exception) {}
    }

    fun stop() {
        playing = false
        try { thread?.join(300) } catch (_: Exception) {}
        thread = null
        try { track?.pause(); track?.flush(); track?.release() } catch (_: Exception) {}
        track = null
        current = null
    }

    val isPlaying: Boolean get() = playing && !paused
}
