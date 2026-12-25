package com.alfaacademy.oprep

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * वन-लाइनर "ऑडियो सुनिए" स्क्रीन बंद होने पर भी चले (निदेशक, 25 दिसं 2026: "बच्चे कान में ब्लूटूथ लगाकर पढ़ सकें")।
 * बोलता फ़ोन का TTS ही है और क्रम Dart चलाता है (screens/oneliners.dart); यह service केवल ऐप को जगाए रखती है, सूचना में
 * [रोकें/चलाएँ · अगला · बंद] देती है, ब्लूटूथ के बटन सुनती है और फ़ोन-कॉल / हेडफ़ोन निकलने पर रुकवाती है।
 * केवल सुनते समय चलती है; पन्ना बंद या "बंद" = service ख़त्म।
 */
class ListenService : Service() {
    companion object {
        private const val CHANNEL = "oprep_listen"
        private const val NOTE_ID = 7311
        private const val CMD = "com.alfaacademy.oprep.LISTEN_CMD"
        private const val MAX_MS = 3L * 60 * 60 * 1000 // भूल से रात भर न चले

        private var ch: MethodChannel? = null
        private var instance: ListenService? = null
        private var title = "OPrep"
        private var text = ""
        private var playing = false
        private var labels: Map<String, String> = emptyMap()

        /** शुरू कह दिया, पर service अभी बनी नहीं: तब stopService करने से Android ऐप गिराता है, इसलिए बनते ही ख़ुद रुके */
        private var starting = false
        private var stopWanted = false

        fun attach(context: Context, messenger: BinaryMessenger) {
            val app = context.applicationContext
            ch = MethodChannel(messenger, "oprep/listen").also { c ->
                c.setMethodCallHandler { call, result ->
                    try {
                        when (call.method) {
                            "start", "update" -> {
                                call.argument<String>("title")?.let { title = it }
                                call.argument<String>("text")?.let { text = it }
                                call.argument<Map<String, String>>("labels")?.let { labels = it }
                                playing = call.argument<Boolean>("playing") ?: true
                                val s = instance
                                stopWanted = false
                                if (s != null) {
                                    s.refresh()
                                } else if (call.method == "start" && !starting) {
                                    val i = Intent(app, ListenService::class.java)
                                    if (Build.VERSION.SDK_INT >= 26) app.startForegroundService(i) else app.startService(i)
                                    starting = true
                                }
                                result.success(true)
                            }
                            "stop" -> {
                                playing = false
                                if (starting) stopWanted = true else app.stopService(Intent(app, ListenService::class.java))
                                result.success(true)
                            }
                            else -> result.notImplemented()
                        }
                    } catch (e: Exception) {
                        starting = false
                        // service शुरू न हो सकी (निर्माता की पाबंदी): स्क्रीन चालू रहते सुनना फिर भी चलता है
                        result.success(false)
                    }
                }
            }
        }

        fun detach(context: Context) {
            ch?.setMethodCallHandler(null)
            ch = null
            try { context.applicationContext.stopService(Intent(context.applicationContext, ListenService::class.java)) } catch (_: Exception) {}
        }

        private fun send(cmd: String) {
            ch?.invokeMethod("cmd", cmd)
        }
    }

    private var session: MediaSession? = null
    private var wake: PowerManager.WakeLock? = null
    private var focus: AudioFocusRequest? = null
    private var heldByCall = false
    private val am by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }

    private val onFocus = AudioManager.OnAudioFocusChangeListener { f ->
        when (f) {
            AudioManager.AUDIOFOCUS_LOSS -> { heldByCall = false; if (playing) send("pause") }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> if (playing) { heldByCall = true; send("pause") }
            AudioManager.AUDIOFOCUS_GAIN -> if (heldByCall) { heldByCall = false; send("play") }
        }
    }

    /** सूचना के बटन + हेडफ़ोन/ब्लूटूथ हटना (फ़ोन के स्पीकर पर अचानक न बजे) */
    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            when (i.action) {
                CMD -> { heldByCall = false; send(i.getStringExtra("c") ?: return) }
                AudioManager.ACTION_AUDIO_BECOMING_NOISY -> if (playing) send("pause")
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        val f = IntentFilter(CMD).apply { addAction(AudioManager.ACTION_AUDIO_BECOMING_NOISY) }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(receiver, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(receiver, f)
        session = MediaSession(this, "OPrepListen").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() = send("play")
                override fun onPause() = send("pause")
                override fun onSkipToNext() = send("next")
                override fun onStop() = send("stop")
            })
            isActive = true
        }
        val attrs = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
        if (Build.VERSION.SDK_INT >= 26) {
            focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN).setAudioAttributes(attrs).setOnAudioFocusChangeListener(onFocus).build()
        }
        wake = (getSystemService(Context.POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "oprep:listen").apply { setReferenceCounted(false) }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val n = note()
        if (Build.VERSION.SDK_INT >= 29) startForeground(NOTE_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK) else startForeground(NOTE_ID, n)
        starting = false
        if (stopWanted) {
            stopWanted = false
            stopSelf()
            return START_NOT_STICKY
        }
        refresh()
        return START_NOT_STICKY
    }

    private fun refresh() {
        session?.setMetadata(
            MediaMetadata.Builder().putString(MediaMetadata.METADATA_KEY_TITLE, title).putString(MediaMetadata.METADATA_KEY_ARTIST, text).build())
        session?.setPlaybackState(
            PlaybackState.Builder()
                .setActions(PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_STOP)
                .setState(if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED, PlaybackState.PLAYBACK_POSITION_UNKNOWN, 1f)
                .build())
        if (playing) {
            wake?.acquire(MAX_MS)
            requestFocus()
        } else if (wake?.isHeld == true) {
            wake?.release()
        }
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(NOTE_ID, note())
    }

    @Suppress("DEPRECATION")
    private fun requestFocus() {
        val r = focus
        if (Build.VERSION.SDK_INT >= 26 && r != null) am.requestAudioFocus(r) else am.requestAudioFocus(onFocus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
    }

    private fun action(cmd: String, icon: Int, label: String): Notification.Action {
        val pi = PendingIntent.getBroadcast(this, cmd.hashCode(), Intent(CMD).setPackage(packageName).putExtra("c", cmd),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        return Notification.Action.Builder(Icon.createWithResource(this, icon), label, pi).build()
    }

    private fun note(): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "वन-लाइनर सुनना / Listening", NotificationManager.IMPORTANCE_LOW))
        }
        val open = PendingIntent.getActivity(this, NOTE_ID, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        return b.setSmallIcon(R.drawable.ic_stat_oprep).setContentTitle(title).setContentText(text).setContentIntent(open)
            .setOngoing(playing).setShowWhen(false).setOnlyAlertOnce(true).setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(
                if (playing) action("pause", android.R.drawable.ic_media_pause, labels["pause"] ?: "Pause")
                else action("play", android.R.drawable.ic_media_play, labels["play"] ?: "Play"))
            .addAction(action("next", android.R.drawable.ic_media_next, labels["next"] ?: "Next"))
            .addAction(action("stop", android.R.drawable.ic_menu_close_clear_cancel, labels["stop"] ?: "Stop"))
            .setStyle(Notification.MediaStyle().setMediaSession(session?.sessionToken).setShowActionsInCompactView(0, 1, 2))
            .build()
    }

    /** ऐप को "हाल के ऐप" से हटाया → आवाज़ भी बंद */
    override fun onTaskRemoved(rootIntent: Intent?) {
        send("stop")
        stopSelf()
    }

    @Suppress("DEPRECATION")
    override fun onDestroy() {
        instance = null
        starting = false
        try { unregisterReceiver(receiver) } catch (_: Exception) {}
        if (wake?.isHeld == true) wake?.release()
        val r = focus
        if (Build.VERSION.SDK_INT >= 26 && r != null) am.abandonAudioFocusRequest(r) else am.abandonAudioFocus(onFocus)
        session?.isActive = false
        session?.release()
        stopForeground(true)
        super.onDestroy()
    }
}
