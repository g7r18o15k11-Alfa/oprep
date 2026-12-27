package com.alfaacademy.oprep

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.MediaScannerConnection
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Process
import android.provider.MediaStore
import android.util.DisplayMetrics
import android.view.Surface
import android.view.WindowManager
import java.io.File
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * v0.3.4 स्क्रीन-रिकॉर्डिंग (खेल + "वीडियो बनाएँ")। सिर्फ़ छात्र के "रिकॉर्ड करें" और Android की अनुमति-खिड़की में
 * "शुरू करें" के बाद। foreground service type mediaProjection (कोई नया type नहीं: रिकॉर्डिंग सिर्फ़ तब चलती है जब OPrep
 * स्क्रीन पर हो — पीछे जाते ही रुकती है, इसलिए माइक हमेशा "सामने वाले ऐप" का है)।
 *
 * pipeline (MediaRecorder की जगह, ताकि खेल की आवाज़ + माइक मिलें और रोकें/फिर शुरू हो सके):
 *  • वीडियो: VirtualDisplay → H.264 MediaCodec (surface input), आकार-क्रम 720→540→480 (promo 1080 से)।
 *  • ऑडियो: Android 10+ पर अपने ही ऐप की आवाज़ (AudioPlaybackCapture: USAGE_GAME/MEDIA/UNKNOWN, सिर्फ़ अपना UID)
 *    + माइक (AudioRecord) → दीवार-घड़ी वाला mixer (RecMath) → AAC MediaCodec। Android 8–9 पर सिर्फ़ माइक।
 *  • MediaMuxer (MP4)। रोकें = VirtualDisplay का surface हटता है, उस समय के frames/audio छूटते हैं, आगे के PTS से
 *    रुका समय घटता है, फिर शुरू पर नया key-frame।
 * फ़ाइल पहले ऐप के cache में, फिर गैलरी (Movies/OPrep) में — ऐप कभी upload नहीं करता। चेहरे का गोला, पट्टियाँ, intro/outro
 * Flutter UI में बनते हैं, इसलिए वीडियो में अपने-आप आते हैं।
 */
class RecordService : Service() {
    companion object {
        const val EXTRA_CODE = "code"
        const val EXTRA_DATA = "data"
        const val EXTRA_MIC = "mic"
        const val EXTRA_GAME = "game"
        const val EXTRA_MAX = "maxSec"
        const val EXTRA_PROMO = "promo"
        const val EXTRA_LONG = "long"
        private const val CHANNEL = "oprep_record"
        private const val NOTE_ID = 7301
        private const val RATE = 44100
        private const val CHUNK = 1024
        private const val BATCH = CHUNK * 4 // पीछे छूटने पर एक बार में इतना

        var onStarted: ((Boolean, String?, Map<String, Any?>) -> Unit)? = null
        var onStopped: ((Map<String, Any?>) -> Unit)? = null
        @Volatile var running = false
        var instance: RecordService? = null

        /** लंबा वीडियो सहेजते समय: 0..100 */
        var onProgress: ((Int) -> Unit)? = null

        fun nowUs(): Long = System.nanoTime() / 1000L

        /** लंबी रिकॉर्डिंग की कच्ची फ़ाइलें (फ़ोन की सामान्य जगह; Android इसे cache जैसा नहीं मिटाता, बैकअप में नहीं जाता) */
        fun longRoot(c: Context) = File(c.noBackupFilesDir, "rec_long")

        /** पिछली बार ऐप बीच में बंद हुआ था? बची रिकॉर्डिंग से MP4 बनाकर गैलरी में (अलग thread से बुलाएँ) */
        @Volatile private var recovering = false
        fun recoverLong(c: Context): Map<String, Any?>? {
            if (running || recovering) return null
            val dirs = longRoot(c).listFiles { f -> f.isDirectory }?.sortedBy { it.name } ?: return null
            recovering = true
            try {
                var last: Map<String, Any?>? = null
                for (d in dirs) {
                    if (running) return last
                    val r = LongExport.run(c, d) {}
                    if (r != null) last = r
                }
                return last
            } finally {
                recovering = false
            }
        }
    }

    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var venc: MediaCodec? = null
    private var vsurface: Surface? = null
    private var aenc: MediaCodec? = null
    private var micRec: AudioRecord? = null
    private var gameRec: AudioRecord? = null
    private var mux: RecSink? = null
    private var rawDir: File? = null
    private var long = false
    private var spaceAt = 0L
    private var file: File? = null
    private var startUs = 0L
    private var maxSec = 180
    private var vw = 0
    private var vh = 0
    private val clock = PauseClock()
    private val lock = Object()
    @Volatile private var stopFlag = false
    @Volatile private var audioLostMs = 0L
    @Volatile private var stopping = false
    private var videoThread: Thread? = null
    private var audioThread: Thread? = null
    private val main = MainQueue.asyncHandler() // main की क़तार पर रोक लगी हो तब भी रुकना और सहेजना चले
    private var audioKind = "none"

    private val callback = object : MediaProjection.Callback() {
        override fun onStop() { main.post { finish("system") } }
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (!running || stopping) return
            if (!long && activeUs() >= maxSec * 1_000_000L) { finish("max"); return }
            if (long && System.currentTimeMillis() - spaceAt > 4000) {
                spaceAt = System.currentTimeMillis()
                if (longMustStop(filesDir.usableSpace, (mux as? RawSink)?.bytes ?: 0L)) { finish("space"); return }
            }
            main.postDelayed(this, 250)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || running) return START_NOT_STICKY
        instance = this
        try {
            startAsForeground()
        } catch (e: Exception) {
            onStarted?.invoke(false, "fgs:" + e.javaClass.simpleName, emptyMap())
            stopSelf()
            return START_NOT_STICKY
        }
        val code = intent.getIntExtra(EXTRA_CODE, Activity.RESULT_CANCELED)
        @Suppress("DEPRECATION")
        val data: Intent? = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(EXTRA_DATA, Intent::class.java) else intent.getParcelableExtra(EXTRA_DATA)
        val mic = intent.getBooleanExtra(EXTRA_MIC, false)
        val game = intent.getBooleanExtra(EXTRA_GAME, false)
        val promo = intent.getBooleanExtra(EXTRA_PROMO, false)
        maxSec = intent.getIntExtra(EXTRA_MAX, 180).coerceIn(5, 600)
        long = intent.getBooleanExtra(EXTRA_LONG, false)
        try {
            begin(code, data, mic, game, promo)
            running = true
            main.postDelayed(ticker, 250)
            onStarted?.invoke(true, null, mapOf("audio" to audioKind, "w" to vw, "h" to vh))
        } catch (e: Exception) {
            stopFlag = true
            releaseAll()
            file?.delete()
            rawDir?.deleteRecursively()
            onStarted?.invoke(false, "start:" + e.javaClass.simpleName, emptyMap())
            stopSelfSafely()
        }
        return START_NOT_STICKY
    }

    private fun startAsForeground() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "रिकॉर्डिंग / Recording", NotificationManager.IMPORTANCE_LOW))
        }
        val open = PendingIntent.getActivity(this, 1, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        val n = b.setSmallIcon(R.drawable.ic_stat_oprep)
            .setContentTitle("OPrep: वीडियो रिकॉर्ड हो रहा है")
            .setContentText("रोकने के लिए ऐप में \"बंद करें\" दबाएँ। वीडियो सिर्फ़ आपके फ़ोन में रहेगा।")
            .setOngoing(true).setContentIntent(open).build()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTE_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTE_ID, n)
        }
    }

    private fun granted(p: String) = checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED

    private fun begin(code: Int, data: Intent?, mic: Boolean, game: Boolean, promo: Boolean) {
        if (data == null) throw IllegalStateException("no consent")
        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val p = mpm.getMediaProjection(code, data) ?: throw IllegalStateException("no projection")
        projection = p
        p.registerCallback(callback, main) // Android 14+: createVirtualDisplay से पहले ज़रूरी

        val metrics = DisplayMetrics()
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        @Suppress("DEPRECATION")
        wm.defaultDisplay.getRealMetrics(metrics)
        val dir = File(cacheDir, "rec").apply { mkdirs() }
        dir.listFiles()?.forEach { it.delete() }
        val name = "OPrep_" + SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
        val f = File(dir, "$name.mp4")
        if (long) rawDir = File(longRoot(this), name).apply { mkdirs() } else file = f

        // ---- ऑडियो स्रोत (वीडियो से पहले तय — muxer को पता हो कि audio track आएगा या नहीं)
        val canRecord = granted(android.Manifest.permission.RECORD_AUDIO)
        if (game && canRecord && Build.VERSION.SDK_INT >= 29) gameRec = makeGameRecord(p)
        if (mic && canRecord) micRec = makeMicRecord()
        audioKind = when {
            gameRec != null && micRec != null -> "both"
            gameRec != null -> "game"
            micRec != null -> "mic"
            else -> "none"
        }
        if (audioKind != "none") {
            try {
                aenc = makeAudioEncoder()
            } catch (e: Exception) {
                releaseRecords()
                audioKind = "none"
            }
        }
        val m: RecSink = rawDir?.let { RawSink(it) } ?: Mux(f.absolutePath, wantAudio = aenc != null)
        mux = m

        // ---- वीडियो: आकार-क्रम (कुछ encoder लंबी स्क्रीन/1080 न लें)
        var last: Exception? = null
        for (sz in sizeLadder(metrics.widthPixels, metrics.heightPixels, promo && !long)) {
            val w = sz[0]; val h = sz[1]
            try {
                val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
                try {
                    val fmt = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h).apply {
                        setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                        setInteger(MediaFormat.KEY_BIT_RATE, if (long) LONG_VIDEO_BPS else bitrateFor(w))
                        setInteger(MediaFormat.KEY_FRAME_RATE, 30)
                        setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, if (long) 2 else 1)
                        // स्थिर स्क्रीन पर भी कम-से-कम ~10 fps में frame दोहराएँ (player अटके नहीं)
                        setLong(MediaFormat.KEY_REPEAT_PREVIOUS_FRAME_AFTER, 100_000L)
                    }
                    enc.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                    val surf = enc.createInputSurface()
                    enc.start()
                    val d = display
                    if (d == null) {
                        display = p.createVirtualDisplay("OPrep-rec", w, h, metrics.densityDpi, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, surf, null, null)
                    } else {
                        d.resize(w, h, metrics.densityDpi)
                        d.surface = surf
                    }
                    venc = enc
                    vsurface = surf
                    vw = w; vh = h
                    last = null
                    break
                } catch (e: Exception) {
                    try { enc.stop() } catch (_: Exception) {}
                    try { enc.release() } catch (_: Exception) {}
                    display?.surface = null
                    throw e
                }
            } catch (e: Exception) {
                last = e
            }
        }
        if (last != null || venc == null) throw last ?: IllegalStateException("no encoder")
        startUs = nowUs()
        m.baseUs = startUs
        stopFlag = false
        audioLostMs = 0
        videoThread = Thread({ videoLoop() }, "oprep-rec-video").apply { start() }
        if (aenc != null) {
            try { micRec?.startRecording() } catch (_: Exception) { micRec?.release(); micRec = null }
            try { gameRec?.startRecording() } catch (_: Exception) { gameRec?.release(); gameRec = null }
            audioThread = Thread({ audioLoop() }, "oprep-rec-audio").apply { start() }
        }
    }

    private fun bufBytes(): Int = maxOf(AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT), RATE) // आधा सेकंड: फ़ोन पल भर अटके तो भी आवाज़ न कटे

    private fun makeMicRecord(): AudioRecord? = try {
        val r = AudioRecord(MediaRecorder.AudioSource.MIC, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, bufBytes())
        if (r.state == AudioRecord.STATE_INITIALIZED) r else { r.release(); null }
    } catch (_: Exception) { null }

    private fun makeGameRecord(p: MediaProjection): AudioRecord? {
        if (Build.VERSION.SDK_INT < 29) return null
        return try {
            val cfg = AudioPlaybackCaptureConfiguration.Builder(p)
                .addMatchingUsage(AudioAttributes.USAGE_GAME)
                .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                .addMatchingUid(Process.myUid())
                .build()
            val r = AudioRecord.Builder()
                .setAudioFormat(AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(RATE).setChannelMask(AudioFormat.CHANNEL_IN_MONO).build())
                .setBufferSizeInBytes(bufBytes())
                .setAudioPlaybackCaptureConfig(cfg)
                .build()
            if (r.state == AudioRecord.STATE_INITIALIZED) r else { r.release(); null }
        } catch (_: Exception) { null }
    }

    private fun makeAudioEncoder(): MediaCodec {
        val fmt = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, RATE, 1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, 96_000)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, BATCH * 2)
        }
        val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        try {
            enc.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            enc.start()
        } catch (e: Exception) {
            try { enc.release() } catch (_: Exception) {}
            throw e
        }
        return enc
    }

    private fun pausedUs(now: Long): Long = synchronized(lock) { clock.pausedUntil(now) }

    /** सक्रिय (बिना रुके) समय */
    fun activeUs(): Long = if (startUs == 0L) 0 else (nowUs() - startUs - pausedUs(nowUs())).coerceAtLeast(0)

    // ------------------------------------------------------------------ वीडियो
    private fun videoLoop() {
        val enc = venc ?: return
        val info = MediaCodec.BufferInfo()
        try {
            var memAt = 0L
            var low = false
            val queue = MainQueue()
            var queueAt = 0L
            while (true) {
                val t = System.currentTimeMillis()
                if (t - queueAt > 1000) {
                    queueAt = t
                    if (isPaused || stopping) queue.rest() else if (!queue.check()) finish("memory") // क़तार चल नहीं रही: आगे याद भरेगी, अभी सहेजें
                }
                if (t - memAt > 3000) {
                    memAt = t
                    // याद भरने से ऐप गिरे, उससे पहले यहाँ तक का वीडियो सहेज लें (main धीमा हो तब भी, इसलिए यहीं से)
                    val rt = Runtime.getRuntime()
                    val full = memoryLow(rt.totalMemory() - rt.freeMemory(), rt.maxMemory())
                    if (full && !stopping) { if (low) finish("memory") else rt.gc() } // पहली बार केवल कचरा हटाएँ
                    low = full
                }
                val idx = enc.dequeueOutputBuffer(info, 10_000)
                if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    mux?.addTrack(true, enc.outputFormat)
                } else if (idx >= 0) {
                    val buf = enc.getOutputBuffer(idx)
                    val config = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (buf != null && info.size > 0 && !config) {
                        val mapped = synchronized(lock) { clock.mapVideo(info.presentationTimeUs) }
                        if (mapped != null) mux?.write(true, buf, info, mapped)
                    }
                    enc.releaseOutputBuffer(idx, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                } else if (stopFlag && idx == MediaCodec.INFO_TRY_AGAIN_LATER && eosSentAt > 0 && System.currentTimeMillis() - eosSentAt > 1500) {
                    break // कुछ encoder EOS नहीं लौटाते — ज़्यादा इंतज़ार नहीं
                }
            }
        } catch (e: Exception) {
            if (!stopFlag) main.post { finish("error") }
        }
    }

    @Volatile private var eosSentAt = 0L

    // ------------------------------------------------------------------ ऑडियो
    private fun audioLoop() {
        val enc = aenc ?: return
        val mic = micRec
        val game = gameRec
        val pacer = AudioPacer(RATE, startUs)
        val micFifo = SyncFifo(RATE)
        val gameFifo = SyncFifo(RATE)
        val tmp = ShortArray(BATCH * 2)
        val a = ShortArray(BATCH)
        val b = ShortArray(BATCH)
        val out = ShortArray(BATCH)
        val bytes = ByteBuffer.allocate(BATCH * 2).order(ByteOrder.LITTLE_ENDIAN)
        val info = MediaCodec.BufferInfo()
        // माइक की आवाज़ ऊपर रहे; खेल की आवाज़ थोड़ी नीचे (दोनों हों तो)
        val gGame = if (mic != null) 0.7f else 1.0f
        val gMic = 1.0f
        try {
            while (!stopFlag) {
                val now = nowUs()
                val paused = synchronized(lock) { clock.paused }
                if (mic != null) {
                    val n = mic.read(tmp, 0, tmp.size, AudioRecord.READ_NON_BLOCKING)
                    if (n > 0 && !paused) micFifo.push(tmp, n)
                }
                if (game != null) {
                    val n = game.read(tmp, 0, tmp.size, AudioRecord.READ_NON_BLOCKING)
                    if (n > 0 && !paused) gameFifo.push(tmp, n)
                }
                if (paused) {
                    micFifo.clear(); gameFifo.clear()
                    drainAudio(enc, info, false)
                    Thread.sleep(10)
                    continue
                }
                pacer.catchUp(now, pausedUs(now))
                val due = pacer.due(now, pausedUs(now), CHUNK, BATCH)
                if (due < CHUNK / 4) {
                    drainAudio(enc, info, false)
                    Thread.sleep(6)
                    continue
                }
                if (mic != null) micFifo.pop(b, due)
                if (game != null) gameFifo.pop(a, due)
                Mixer.mix(if (game != null) a else null, gGame, if (mic != null) b else null, gMic, out, due)
                val pts = pacer.advance(due)
                pacer.lost += due - queueAudio(enc, info, out, due, pts, bytes, false)
                audioLostMs = pacer.lostMs
                drainAudio(enc, info, false)
            }
            queueAudio(enc, info, out, 0, pacer.advance(0), bytes, true)
            drainAudio(enc, info, true)
        } catch (e: Exception) {
            if (!stopFlag) main.post { finish("error") }
        }
    }

    /** encoder ने इसमें से कितने frames लिए */
    private fun queueAudio(enc: MediaCodec, info: MediaCodec.BufferInfo, pcm: ShortArray, n: Int, pts: Long, bytes: ByteBuffer, eos: Boolean): Int {
        val deadline = System.currentTimeMillis() + 1000
        var off = 0
        while (System.currentTimeMillis() < deadline) {
            val idx = enc.dequeueInputBuffer(5_000)
            if (idx < 0) { drainAudio(enc, info, false); continue } // बनी आवाज़ न उठाएँ तो encoder नई नहीं लेता
            val ib = enc.getInputBuffer(idx) ?: return off
            ib.clear()
            val m = minOf(n - off, ib.remaining() / 2) // encoder का डिब्बा छोटा हो तो बाकी अगले में
            bytes.clear()
            for (i in off until off + m) bytes.putShort(pcm[i])
            bytes.flip()
            ib.put(bytes)
            enc.queueInputBuffer(idx, 0, m * 2, pts + off * 1_000_000L / RATE, if (eos) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
            off += m
            if (off >= n) return off
        }
        return off
    }

    private fun drainAudio(enc: MediaCodec, info: MediaCodec.BufferInfo, untilEos: Boolean) {
        val deadline = System.currentTimeMillis() + 1500
        while (true) {
            val idx = enc.dequeueOutputBuffer(info, if (untilEos) 10_000 else 0)
            if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                mux?.addTrack(false, enc.outputFormat)
            } else if (idx >= 0) {
                val buf = enc.getOutputBuffer(idx)
                val config = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                if (buf != null && info.size > 0 && !config) mux?.write(false, buf, info, info.presentationTimeUs)
                enc.releaseOutputBuffer(idx, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            } else if (!untilEos || System.currentTimeMillis() > deadline) {
                return
            }
        }
    }

    // ------------------------------------------------------------------ रोकें / फिर शुरू
    fun pause(): Boolean {
        if (!running || stopping) return false
        val ok = synchronized(lock) { clock.pause(nowUs()) }
        if (ok) try { display?.surface = null } catch (_: Exception) {}
        return ok
    }

    fun resume(): Boolean {
        if (!running || stopping) return false
        val d = synchronized(lock) { clock.resume(nowUs()) }
        if (d < 0) return false
        try {
            display?.surface = vsurface
            venc?.setParameters(Bundle().apply { putInt(MediaCodec.PARAMETER_KEY_REQUEST_SYNC_FRAME, 0) })
        } catch (_: Exception) {}
        return true
    }

    val isPaused: Boolean get() = synchronized(lock) { clock.paused }

    // ------------------------------------------------------------------ बंद
    /** रोकें → फ़ाइल पूरी करें → गैलरी में सहेजें → MainActivity को नतीजा (भारी काम अलग thread में) */
    fun finish(reason: String) {
        synchronized(lock) {
            if (stopping) return
            stopping = true
        }
        main.removeCallbacks(ticker)
        val secs = (activeUs() / 1_000_000L).toInt()
        Thread({
            val result = HashMap<String, Any?>()
            result["reason"] = reason
            result["seconds"] = secs
            result["audio"] = audioKind
            result["audioLostMs"] = audioLostMs
            android.util.Log.i("OPrepRec", "audio lost $audioLostMs ms of $secs s")
            var ok = true
            try {
                stopFlag = true
                try { venc?.signalEndOfInputStream(); eosSentAt = System.currentTimeMillis() } catch (_: Exception) {}
                try { videoThread?.join(2500) } catch (_: Exception) {}
                try { audioThread?.join(2500) } catch (_: Exception) {}
                ok = mux?.finish() == true
            } catch (_: Exception) {
                ok = false
            }
            releaseAll()
            val f = file
            val raw = rawDir
            if (raw != null) {
                val r = if (ok) try { LongExport.run(this, raw) { p -> main.post { onProgress?.invoke(p) } } } catch (_: Exception) { null } else null
                if (r == null) { result["ok"] = false; result["error"] = if (raw.exists()) "later" else "empty" } else result.putAll(r)
                result["seconds"] = secs
            } else if (!ok || f == null || !f.exists() || f.length() < 1024) {
                f?.delete()
                result["ok"] = false
                result["error"] = "empty"
            } else {
                result["ok"] = true
                result["path"] = f.absolutePath
                try {
                    result["gallery"] = saveToGallery(f)
                } catch (e: Exception) {
                    result["gallery"] = null
                    result["galleryError"] = e.javaClass.simpleName
                }
            }
            main.postAtFrontOfQueue { // क़तार में हज़ारों संदेश हों तब भी नतीजा पहुँचे
                running = false
                onStopped?.invoke(result)
                stopSelfSafely()
            }
        }, "oprep-rec-finish").start()
    }

    private fun releaseRecords() {
        try { micRec?.stop() } catch (_: Exception) {}
        try { micRec?.release() } catch (_: Exception) {}
        micRec = null
        try { gameRec?.stop() } catch (_: Exception) {}
        try { gameRec?.release() } catch (_: Exception) {}
        gameRec = null
    }

    private fun releaseAll() {
        releaseRecords()
        try { venc?.stop() } catch (_: Exception) {}
        try { venc?.release() } catch (_: Exception) {}
        venc = null
        try { aenc?.stop() } catch (_: Exception) {}
        try { aenc?.release() } catch (_: Exception) {}
        aenc = null
        try { display?.release() } catch (_: Exception) {}
        display = null
        try { vsurface?.release() } catch (_: Exception) {}
        vsurface = null
        try { projection?.unregisterCallback(callback) } catch (_: Exception) {}
        try { projection?.stop() } catch (_: Exception) {}
        projection = null
        mux?.release()
    }

    private fun stopSelfSafely() {
        try {
            if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        } catch (_: Exception) {}
        instance = null
        stopSelf()
    }

    /** Movies/OPrep। Android 10+: MediaStore (कोई अनुमति नहीं)। Android 9 या पुराना: WRITE_EXTERNAL_STORAGE (maxSdk 28)। */
    private fun saveToGallery(f: File): String? {
        val name = f.name
        if (Build.VERSION.SDK_INT >= 29) {
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, name)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/OPrep")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), values) ?: return null
            contentResolver.openOutputStream(uri)?.use { out -> FileInputStream(f).use { it.copyTo(out) } }
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return uri.toString()
        }
        if (!granted(android.Manifest.permission.WRITE_EXTERNAL_STORAGE)) return null
        @Suppress("DEPRECATION")
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), "OPrep").apply { mkdirs() }
        val out = File(dir, name)
        f.copyTo(out, overwrite = true)
        // scan का content:// पता (शेयर/गैलरी के लिए) — अधिकतम 3 s इंतज़ार (यह finish वाले thread में चलता है)
        val latch = java.util.concurrent.CountDownLatch(1)
        var got: String? = null
        MediaScannerConnection.scanFile(this, arrayOf(out.absolutePath), arrayOf("video/mp4")) { _, uri ->
            got = uri?.toString()
            latch.countDown()
        }
        try { latch.await(3, java.util.concurrent.TimeUnit.SECONDS) } catch (_: Exception) {}
        return got ?: out.absolutePath
    }

    /** ऐप हाल के ऐप्स की सूची से हटाया: पीछे कोई रिकॉर्डिंग (और "चल रहा है" की सूचना) न बची रहे */
    override fun onTaskRemoved(rootIntent: Intent?) {
        if (running && !stopping) finish("destroy")
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        // लंबी रिकॉर्डिंग की फ़ाइल यहाँ न भी बने, कच्चा लेखा बचा है: अगली बार ऐप खुलते ही बन जाएगी
        if (running && !stopping) finish("destroy")
        super.onDestroy()
    }
}

/** रिकॉर्डिंग का लिखने वाला: छोटी = सीधे MP4 ([Mux]), लंबी = कच्चा लेखा ([RawSink]) */
interface RecSink {
    var baseUs: Long
    fun addTrack(video: Boolean, fmt: MediaFormat)
    fun write(video: Boolean, buf: ByteBuffer, info: MediaCodec.BufferInfo, rawPts: Long)
    fun finish(): Boolean
    fun release()
}

/** लंबी रिकॉर्डिंग: samples सीधे फ़ोन की फ़ाइल में ([RawLogWriter]); MP4 अंत में ([LongExport]) */
class RawSink(dir: File) : RecSink {
    private val w = RawLogWriter(dir)
    override var baseUs = 0L
    private var video = false
    private var tmp = ByteArray(256 * 1024)
    val bytes: Long get() = w.total

    @Synchronized override fun addTrack(video: Boolean, fmt: MediaFormat) {
        val keys = if (video) listOf(MediaFormat.KEY_WIDTH, MediaFormat.KEY_HEIGHT) else listOf(MediaFormat.KEY_SAMPLE_RATE, MediaFormat.KEY_CHANNEL_COUNT)
        val csd = ArrayList<ByteArray>()
        for (k in listOf("csd-0", "csd-1")) fmt.getByteBuffer(k)?.duplicate()?.let { b -> b.rewind(); csd.add(ByteArray(b.remaining()).also { a -> b.get(a) }) }
        w.format(video, RawFormat(fmt.getString(MediaFormat.KEY_MIME) ?: "", keys.filter { fmt.containsKey(it) }.associateWith { fmt.getInteger(it) }, csd))
    }

    @Synchronized override fun write(video: Boolean, buf: ByteBuffer, info: MediaCodec.BufferInfo, rawPts: Long) {
        if (tmp.size < info.size) tmp = ByteArray(info.size + info.size / 2)
        buf.position(info.offset)
        buf.limit(info.offset + info.size)
        buf.get(tmp, 0, info.size)
        val key = info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME
        w.sample(video, (rawPts - baseUs).coerceAtLeast(0), key, tmp, info.size)
        if (video) { this.video = true; if (key != 0) w.flush() }
    }

    override fun finish(): Boolean { w.close(); return video }
    override fun release() = w.close()
}

/** कच्चा लेखा → MP4 सीधे गैलरी (Movies/OPrep) में; पूरा बनने के बाद ही कच्चा लेखा हटता है */
object LongExport {
    /** एक MP4 में इससे ज़्यादा नहीं: Android का muxer 4 GB के बाद चुपचाप लिखना छोड़ देता है (लगभग 4 घंटे)। आगे का हिस्सा "_2" में */
    private const val SPLIT_BYTES = 3_600_000_000L

    /** गैलरी में बनती एक फ़ाइल */
    private class Out(private val c: Context, name: String, v: RawFormat, a: RawFormat?) {
        private var uri: android.net.Uri? = null
        private var file: File? = null
        private var pfd: android.os.ParcelFileDescriptor? = null
        private var mux: MediaMuxer? = null
        private var vt = -1
        private var at = -1
        private var lastV = -1L
        private var lastA = -1L
        private val info = MediaCodec.BufferInfo()
        val hasVideo: Boolean get() = lastV >= 0
        val endUs: Long get() = maxOf(lastV, lastA)

        init {
            try {
                val m: MediaMuxer
                if (Build.VERSION.SDK_INT >= 29) {
                    val u = c.contentResolver.insert(MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), ContentValues().apply {
                        put(MediaStore.Video.Media.DISPLAY_NAME, name)
                        put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                        put(MediaStore.Video.Media.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/OPrep")
                        put(MediaStore.Video.Media.IS_PENDING, 1)
                    }) ?: throw java.io.IOException("insert")
                    uri = u
                    val p = c.contentResolver.openFileDescriptor(u, "rw") ?: throw java.io.IOException("open")
                    pfd = p
                    m = MediaMuxer(p.fileDescriptor, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                } else {
                    @Suppress("DEPRECATION")
                    val pub = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), "OPrep")
                    val ok = c.checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
                    val d = if (ok) pub else File(c.getExternalFilesDir(null) ?: c.filesDir, "rec")
                    d.mkdirs()
                    val f = File(d, name)
                    file = f
                    m = MediaMuxer(f.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                }
                mux = m
                vt = m.addTrack(toFormat(v, true))
                if (a != null) at = m.addTrack(toFormat(a, false))
                m.start()
            } catch (e: Exception) {
                discard()
                throw e
            }
        }

        fun write(video: Boolean, pts0: Long, flags: Int, data: ByteArray, n: Int) {
            val t = if (video) vt else at
            if (t < 0 || (video && lastV < 0 && flags and MediaCodec.BUFFER_FLAG_KEY_FRAME == 0)) return
            val last = if (video) lastV else lastA
            val pts = if (pts0 <= last) last + 1 else pts0
            info.set(0, n, pts, flags)
            mux!!.writeSampleData(t, ByteBuffer.wrap(data, 0, n), info)
            if (video) lastV = pts else lastA = pts
        }

        /** पूरी करके गैलरी में दिखाएँ → (पता, फ़ाइल) */
        fun done(): Pair<String?, String?> {
            val m = mux!!
            m.stop()
            m.release()
            mux = null
            pfd?.close()
            pfd = null
            var gallery: String? = null
            val u = uri
            val f = file
            if (u != null) {
                c.contentResolver.update(u, ContentValues().apply { put(MediaStore.Video.Media.IS_PENDING, 0) }, null, null)
                gallery = u.toString()
            } else if (f != null) {
                val latch = java.util.concurrent.CountDownLatch(1)
                MediaScannerConnection.scanFile(c, arrayOf(f.absolutePath), arrayOf("video/mp4")) { _, x -> gallery = x?.toString(); latch.countDown() }
                try { latch.await(3, java.util.concurrent.TimeUnit.SECONDS) } catch (_: Exception) {}
            }
            return Pair(gallery, f?.absolutePath ?: gallery)
        }

        fun discard() {
            try { mux?.release() } catch (_: Exception) {}
            mux = null
            try { pfd?.close() } catch (_: Exception) {}
            pfd = null
            try { uri?.let { c.contentResolver.delete(it, null, null) } } catch (_: Exception) {}
            file?.delete()
        }
    }

    fun run(c: Context, dir: File, progress: (Int) -> Unit): Map<String, Any?>? {
        val r = RawLogReader(dir)
        val (v, a) = r.formats()
        val total = r.bytes
        if (v == null || total < 4096) { dir.deleteRecursively(); return null }
        val outs = ArrayList<Out>()
        try {
            var done = 0L
            var shown = -1
            outs.add(Out(c, dir.name + ".mp4", v, a))
            val split = PartSplitter(SPLIT_BYTES, MediaCodec.BUFFER_FLAG_KEY_FRAME,
                next = { outs.add(Out(c, dir.name + "_" + (outs.size + 1) + ".mp4", v, a)) },
                write = { video, pts, flags, data, n -> outs.last().write(video, pts, flags, data, n) })
            r.samples { video, pts, flags, data, n ->
                done += n
                val p = (done * 100 / total).toInt().coerceIn(0, 99)
                if (p != shown) { shown = p; progress(p) }
                split.add(video, pts, flags, data, n)
                true
            }
            split.end()
            if (!outs[0].hasVideo) throw IllegalStateException("no video")
            val us = outs.sumOf { it.endUs.coerceAtLeast(0) }
            val at = outs.map { it.done() }
            dir.deleteRecursively()
            progress(100)
            return mapOf("ok" to true, "path" to at[0].second, "gallery" to at[0].first, "seconds" to (us / 1_000_000L).toInt())
        } catch (e: Exception) {
            // कच्चा लेखा रहने दें: अगली बार फिर कोशिश होगी; आधी बनी फ़ाइल गैलरी में न दिखे
            outs.forEach { it.discard() }
            // जगह होते हुए भी तीन बार न बने = फ़ाइल बिगड़ी हुई; तब हटाएँ, वरना हर बार जगह घेरे रहेगी
            if (c.filesDir.usableSpace > total + LONG_RESERVE) {
                val f = File(dir, "tries")
                val n = (try { f.readText().toInt() } catch (_: Exception) { 0 }) + 1
                if (n >= 3) dir.deleteRecursively() else try { f.writeText("$n") } catch (_: Exception) {}
            }
            return null
        }
    }

    private fun toFormat(f: RawFormat, video: Boolean): MediaFormat {
        val m = if (video) MediaFormat.createVideoFormat(f.mime, f.ints[MediaFormat.KEY_WIDTH] ?: 720, f.ints[MediaFormat.KEY_HEIGHT] ?: 1280)
        else MediaFormat.createAudioFormat(f.mime, f.ints[MediaFormat.KEY_SAMPLE_RATE] ?: 44100, f.ints[MediaFormat.KEY_CHANNEL_COUNT] ?: 1)
        f.csd.forEachIndexed { i, b -> m.setByteBuffer("csd-$i", ByteBuffer.wrap(b)) }
        return m
    }
}

/**
 * MediaMuxer: दोनों track (या सिर्फ़ वीडियो) मिलने पर शुरू; उससे पहले के samples कतार में (key-frame न छूटे)।
 * हर track का PTS बढ़ता ही रहे (muxer की शर्त)।
 */
class Mux(path: String, private val wantAudio: Boolean) : RecSink {
    private val muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    private var vTrack = -1
    private var aTrack = -1
    private var started = false
    private var released = false
    private var lastV = -1L
    private var lastA = -1L
    private var samples = 0
    override var baseUs = 0L
    private class Pending(val video: Boolean, val data: ByteArray, val pts: Long, val flags: Int)
    private val pending = ArrayList<Pending>()

    @Synchronized override fun addTrack(video: Boolean, fmt: MediaFormat) {
        if (started || released) return
        if (video && vTrack < 0) vTrack = muxer.addTrack(fmt)
        if (!video && aTrack < 0) aTrack = muxer.addTrack(fmt)
        if (vTrack >= 0 && (!wantAudio || aTrack >= 0)) {
            muxer.start()
            started = true
            for (p in pending) writeNow(p.video, ByteBuffer.wrap(p.data), p.data.size, p.pts, p.flags)
            pending.clear()
        }
    }

    @Synchronized override fun write(video: Boolean, buf: ByteBuffer, info: MediaCodec.BufferInfo, rawPts: Long) {
        if (released) return
        val pts = (rawPts - baseUs).coerceAtLeast(0)
        if (!started) {
            if (pending.size > 300) return
            val b = ByteArray(info.size)
            buf.position(info.offset)
            buf.limit(info.offset + info.size)
            buf.get(b)
            pending.add(Pending(video, b, pts, info.flags))
            return
        }
        buf.position(info.offset)
        buf.limit(info.offset + info.size)
        writeNow(video, buf, info.size, pts, info.flags)
    }

    private fun writeNow(video: Boolean, buf: ByteBuffer, size: Int, pts0: Long, flags: Int) {
        val track = if (video) vTrack else aTrack
        if (track < 0) return
        var pts = pts0
        val last = if (video) lastV else lastA
        if (pts <= last) pts = last + 1
        if (video) lastV = pts else lastA = pts
        val info = MediaCodec.BufferInfo()
        info.set(buf.position(), size, pts, flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv())
        muxer.writeSampleData(track, buf, info)
        samples++
    }

    /** true = फ़ाइल ठीक बनी */
    @Synchronized override fun finish(): Boolean {
        if (released) return false
        val ok = started && samples > 0 && lastV >= 0
        try { if (started) muxer.stop() } catch (_: Exception) { released = true; try { muxer.release() } catch (_: Exception) {}; return false }
        released = true
        try { muxer.release() } catch (_: Exception) {}
        return ok
    }

    @Synchronized override fun release() {
        if (released) return
        released = true
        try { if (started) muxer.stop() } catch (_: Exception) {}
        try { muxer.release() } catch (_: Exception) {}
    }
}
