package com.alfaacademy.physical

import android.content.Context
import android.media.AudioManager
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.SystemClock

/**
 * दौड़ के आख़िरी हिस्से में Volume बटन दो बार = फ़िनिश, स्क्रीन बंद हो तब भी।
 * एक बार दबाने पर आवाज़ पहले की तरह ही घटती-बढ़ती है।
 */
class FinishKeys(context: Context, private val onFinish: () -> Unit) {
    private val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val session = MediaSession(context, "alfa_pet_finish")
    private var last = 0L

    init {
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        session.setPlaybackToRemote(object : VolumeProvider(VOLUME_CONTROL_RELATIVE, max, am.getStreamVolume(AudioManager.STREAM_MUSIC)) {
            override fun onAdjustVolume(direction: Int) {
                if (direction != 0) press(direction) // 0 = बटन छोड़ा
            }
        })
        session.setPlaybackState(PlaybackState.Builder().setState(PlaybackState.STATE_PLAYING, 0, 1f).build())
        session.isActive = true
    }

    /** दूसरी बार डेढ़ सेकंड के अंदर। दबाए रखने पर जो दोहराव आते हैं (100 मि.से. से कम पर) वे भी दूसरा दबाव हैं: लंबा दबाना भी चले। */
    fun press(direction: Int) {
        val now = SystemClock.elapsedRealtime()
        if (now - last < 1500) {
            last = 0
            onFinish()
            return
        }
        last = now
        am.adjustStreamVolume(AudioManager.STREAM_MUSIC, if (direction > 0) AudioManager.ADJUST_RAISE else AudioManager.ADJUST_LOWER, 0)
    }

    fun release() {
        session.isActive = false
        session.release()
    }
}
