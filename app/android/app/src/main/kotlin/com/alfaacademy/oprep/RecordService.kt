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
import android.os.Looper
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
        private const val CHANNEL = "oprep_record"
        private const val NOTE_ID = 7301
        private const val RATE = 44100
        private const val CHUNK = 1024

        var onStarted: ((Boolean, String?, Map<String, Any?>) -> Unit)? = null
        var onStopped: ((Map<String, Any?>) -> Unit)? = null
        @Volatile var running = false
        var instance: RecordService? = null

        fun nowUs(): Long = System.nanoTime() / 1000L
    }

    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var venc: MediaCodec? = null
    private var vsurface: Surface? = null
    private var aenc: MediaCodec? = null
    private var micRec: AudioRecord? = null
    private var gameRec: AudioRecord? = null
    private var mux: Mux? = null
    private var file: File? = null
    private var startUs = 0L
    private var maxSec = 180
    private var vw = 0
    private var vh = 0
    private val clock = PauseClock()
    private val lock = Object()
    @Volatile private var stopFlag = false
    @Volatile private var stopping = false
    private var videoThread: Thread? = null
    private var audioThread: Thread? = null
    private val main = Handler(Looper.getMainLooper())
    private var audioKind = "none"

    private val callback = object : MediaProjection.Callback() {
        override fun onStop() { main.post { finish("system") } }
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (!running || stopping) return
            if (activeUs() >= maxSec * 1_000_000L) { finish("max"); return }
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
        try {
            begin(code, data, mic, game, promo)
            running = true
            main.postDelayed(ticker, 250)
            onStarted?.invoke(true, null, mapOf("audio" to audioKind, "w" to vw, "h" to vh))
        } catch (e: Exception) {
            stopFlag = true
            releaseAll()
            file?.delete()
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
        val f = File(dir, "OPrep_" + SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date()) + ".mp4")
        file = f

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
        val m = Mux(f.absolutePath, wantAudio = aenc != null)
        mux = m

        // ---- वीडियो: आकार-क्रम (कुछ encoder लंबी स्क्रीन/1080 न लें)
        var last: Exception? = null
        for (sz in sizeLadder(metrics.widthPixels, metrics.heightPixels, promo)) {
            val w = sz[0]; val h = sz[1]
            try {
                val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
                try {
                    val fmt = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h).apply {
                        setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                        setInteger(MediaFormat.KEY_BIT_RATE, bitrateFor(w))
                        setInteger(MediaFormat.KEY_FRAME_RATE, 30)
                        setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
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
        videoThread = Thread({ videoLoop() }, "oprep-rec-video").apply { start() }
        if (aenc != null) {
            try { micRec?.startRecording() } catch (_: Exception) { micRec?.release(); micRec = null }
            try { gameRec?.startRecording() } catch (_: Exception) { gameRec?.release(); gameRec = null }
            audioThread = Thread({ audioLoop() }, "oprep-rec-audio").apply { start() }
        }
    }

    private fun bufBytes(): Int = maxOf(AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT), CHUNK * 8)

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
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, CHUNK * 2 * 4)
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
            while (true) {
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
        val micFifo = PcmFifo(RATE / 2)
        val gameFifo = PcmFifo(RATE / 2)
        val tmp = ShortArray(CHUNK * 4)
        val a = ShortArray(CHUNK)
        val b = ShortArray(CHUNK)
        val out = ShortArray(CHUNK)
        val bytes = ByteBuffer.allocate(CHUNK * 2).order(ByteOrder.LITTLE_ENDIAN)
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
                val due = pacer.due(now, pausedUs(now), CHUNK)
                if (due < CHUNK / 4) {
                    drainAudio(enc, info, false)
                    Thread.sleep(6)
                    continue
                }
                if (mic != null) micFifo.pop(b, due)
                if (game != null) gameFifo.pop(a, due)
                Mixer.mix(if (game != null) a else null, gGame, if (mic != null) b else null, gMic, out, due)
                val pts = pacer.advance(due)
                queueAudio(enc, out, due, pts, bytes, false)
                drainAudio(enc, info, false)
            }
            queueAudio(enc, out, 0, pacer.advance(0), bytes, true)
            drainAudio(enc, info, true)
        } catch (e: Exception) {
            if (!stopFlag) main.post { finish("error") }
        }
    }

    private fun queueAudio(enc: MediaCodec, pcm: ShortArray, n: Int, pts: Long, bytes: ByteBuffer, eos: Boolean) {
        val deadline = System.currentTimeMillis() + 200
        while (System.currentTimeMillis() < deadline) {
            val idx = enc.dequeueInputBuffer(5_000)
            if (idx < 0) continue
            val ib = enc.getInputBuffer(idx) ?: return
            ib.clear()
            bytes.clear()
            for (i in 0 until n) bytes.putShort(pcm[i])
            bytes.flip()
            ib.put(bytes)
            enc.queueInputBuffer(idx, 0, n * 2, pts, if (eos) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
            return
        }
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
        if (stopping) return
        stopping = true
        main.removeCallbacks(ticker)
        val secs = (activeUs() / 1_000_000L).toInt()
        Thread({
            val result = HashMap<String, Any?>()
            result["reason"] = reason
            result["seconds"] = secs
            result["audio"] = audioKind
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
            if (!ok || f == null || !f.exists() || f.length() < 1024) {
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
            main.post {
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

    override fun onDestroy() {
        if (running && !stopping) finish("destroy")
        super.onDestroy()
    }
}

/**
 * MediaMuxer: दोनों track (या सिर्फ़ वीडियो) मिलने पर शुरू; उससे पहले के samples कतार में (key-frame न छूटे)।
 * हर track का PTS बढ़ता ही रहे (muxer की शर्त)।
 */
class Mux(path: String, private val wantAudio: Boolean) {
    private val muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    private var vTrack = -1
    private var aTrack = -1
    private var started = false
    private var released = false
    private var lastV = -1L
    private var lastA = -1L
    private var samples = 0
    var baseUs = 0L
    private class Pending(val video: Boolean, val data: ByteArray, val pts: Long, val flags: Int)
    private val pending = ArrayList<Pending>()

    @Synchronized fun addTrack(video: Boolean, fmt: MediaFormat) {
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

    @Synchronized fun write(video: Boolean, buf: ByteBuffer, info: MediaCodec.BufferInfo, rawPts: Long) {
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
    @Synchronized fun finish(): Boolean {
        if (released) return false
        val ok = started && samples > 0 && lastV >= 0
        try { if (started) muxer.stop() } catch (_: Exception) { released = true; try { muxer.release() } catch (_: Exception) {}; return false }
        released = true
        try { muxer.release() } catch (_: Exception) {}
        return ok
    }

    @Synchronized fun release() {
        if (released) return
        released = true
        try { if (started) muxer.stop() } catch (_: Exception) {}
        try { muxer.release() } catch (_: Exception) {}
    }
}
