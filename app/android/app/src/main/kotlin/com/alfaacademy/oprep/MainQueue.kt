package com.alfaacademy.oprep

import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Message
import android.os.MessageQueue
import android.os.SystemClock
import android.util.Log
import android.view.Choreographer

/**
 * क़तार अटकी है या केवल धीमी है, इसका फ़ैसला (कोई Android API नहीं, JVM test: MainQueueTest.kt)।
 * हर दौर में दो धड़कनें जाती हैं: साधारण और "async"। रोक (sync barrier) साधारण संदेश रोकती है, async को जाने देती है। इसलिए
 * async पहुँचे और साधारण [stuckMs] तक न पहुँचे = रोक छूट गई, हटाई जा सकती है। साधारण [deadMs] तक भी न पहुँचे = क़तार में संदेश
 * निकलने से तेज़ जमा हो रहे हैं; वह ख़ुद नहीं सुधरती।
 */
class QueueWatch(private val stuckMs: Long = 6_000, private val deadMs: Long = 20_000, private val everyMs: Long = 2_000) {
    private var round = 0
    private var sentAt = Long.MIN_VALUE
    private var syncOk = true
    private var asyncAt = Long.MIN_VALUE

    /** नया दौर भेजना हो तो उसका नंबर, वरना 0 */
    @Synchronized fun next(now: Long): Int {
        if (sentAt != Long.MIN_VALUE && (!syncOk || now - sentAt < everyMs)) return 0
        sentAt = now
        syncOk = false
        asyncAt = Long.MIN_VALUE
        return ++round
    }

    @Synchronized fun served(r: Int, async: Boolean, now: Long) {
        if (r != round) return
        if (async) asyncAt = now else syncOk = true
    }

    /** अटकने के शक में जाँचने वाली नई async धड़कन इसी दौर की है */
    @Synchronized fun probe(now: Long): Int = if (!syncOk && now - sentAt >= stuckMs / 2) round else 0

    /** async धड़कन इस दौर के आधे समय के बाद भी पहुँची, साधारण अब तक नहीं */
    @Synchronized fun stuck(now: Long): Boolean = !syncOk && now - sentAt >= stuckMs && asyncAt != Long.MIN_VALUE && asyncAt - sentAt >= stuckMs / 2

    @Synchronized fun dead(now: Long): Boolean = !syncOk && now - sentAt >= deadMs

    @Synchronized fun reset() {
        round++
        sentAt = Long.MIN_VALUE
        syncOk = true
        asyncAt = Long.MIN_VALUE
    }
}

/**
 * main thread की संदेश-क़तार का पहरा, रिकॉर्डिंग के दौरान (27 दिसं 2026)।
 * 60 मिनट की एक परख में main के Java संदेश पहुँचने बंद हो गए थे: Flutter चलता दिखा, पर ऐप के पीछे जाने की ख़बर, आवाज़ और सहेजने
 * का नतीजा नहीं पहुँचा, और 35 मिनट में ऐप की पूरी याद भर गई। [check] छूटी रोक हटाता है; क़तार फिर भी न चले तो false, तब सहेज लें।
 */
class MainQueue {
    companion object {
        private const val TAG = "OPrepRec"

        /** रोक लगी हो तब भी चलने वाला handler: रिकॉर्डिंग का अपना काम इसी से। Android 9 से पहले साधारण handler, तब पहरा भी चुप */
        fun asyncHandler(): Handler = Looper.getMainLooper().let { if (Build.VERSION.SDK_INT >= 28) Handler.createAsync(it) else Handler(it) }
    }

    private val plain = Handler(Looper.getMainLooper())
    private val fast = asyncHandler()
    private val watch = QueueWatch()
    private var tries = 0
    @Volatile private var frameAt = 0L

    private fun now() = SystemClock.uptimeMillis()

    /** किसी भी thread से, हर ~1 सेकंड। false = क़तार चल नहीं रही */
    fun check(): Boolean {
        val t = now()
        val r = watch.next(t)
        if (r > 0) {
            plain.post { watch.served(r, false, now()) }
            beat(r)
            return true
        }
        val p = watch.probe(t)
        if (p > 0) beat(p)
        if (watch.dead(t)) return false
        if (!watch.stuck(t)) return true
        if (tries >= 3) return false
        tries++
        fast.post { free() }
        watch.reset()
        return true
    }

    private fun beat(r: Int) = fast.post {
        watch.served(r, true, now())
        Choreographer.getInstance().postFrameCallback { frameAt = now() }
    }

    /** ऐप पीछे है या रिकॉर्डिंग रुकी है: तब नाप नहीं */
    fun rest() = watch.reset()

    /** main thread पर। सबसे आगे की पुरानी रोक हटाना; Android में इसका सार्वजनिक रास्ता नहीं, इसलिए न मिले तो चुपचाप छोड़ें */
    private fun free() {
        val age = now() - frameAt
        try {
            val q = Looper.myQueue()
            val f = MessageQueue::class.java.getDeclaredField("mMessages").apply { isAccessible = true }
            val head = synchronized(q) { (f.get(q) as? Message)?.let { if (it.target == null) Pair(it.arg1, now() - it.`when`) else null } }
            if (head == null || head.second < 3_000) {
                Log.w(TAG, "main queue slow, no old barrier (frame $age ms ago)")
                return
            }
            MessageQueue::class.java.getDeclaredMethod("removeSyncBarrier", Int::class.javaPrimitiveType).apply { isAccessible = true }.invoke(q, head.first)
            Log.w(TAG, "main queue freed: barrier ${head.first} was ${head.second} ms old, frame $age ms ago")
        } catch (e: Throwable) {
            Log.w(TAG, "main queue not freed: $e (frame $age ms ago)")
        }
    }
}
