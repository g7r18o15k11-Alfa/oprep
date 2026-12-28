package com.alfaacademy.oprep

import android.Manifest
import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import java.io.ByteArrayOutputStream
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var device: MethodChannel? = null
    private var rec: MethodChannel? = null
    private var pendingStart: MethodChannel.Result? = null
    private var pendingMic = false
    private var pendingGame = false
    private var pendingPromo = false
    private var pendingMax = 180
    private var pendingLong = false
    private var music: MusicTrack? = null
    private var musicCh: MethodChannel? = null
    private var notesPdf: NotesPdf? = null
    private var pendingPerms: MethodChannel.Result? = null
    private var pendingPermNames: Array<String> = arrayOf()

    /** भुगतान-पुल: Direct में Razorpay (src/direct), Play/constable में खाली (src/oprep, src/constable) — एक ही नाम */
    private val pay = PayBridge(this)

    /** v0.3.6: सूचना से खुला ("स्वीकार करें" → मैच-रूम) — Dart पहली बार "takeLaunch" से लेता है */
    private var pendingLaunch: Map<String, Any>? = null

    companion object {
        /** ऐप सामने है? (तब लाइव-चैलेंज की FCM सूचना नहीं — ऐप ख़ुद ऊपर पत्ता दिखाता है) */
        @Volatile
        var foreground = false
        private const val REQ_PROJECTION = 7401
        private const val REQ_PERMS = 7402

        /** v0.3.3 सूचना के प्रकार → channel (FCM के संदेश भी यही channel-id इस्तेमाल करते हैं) */
        val CHANNELS = linkedMapOf(
            "challenge" to "चुनौती / Challenges",
            "friend" to "दोस्त / Friends",
            "together" to "साथ पढ़ाई / Study together",
            "group" to "स्टडी ग्रुप / Study groups",
            "loot" to "सिक्का लूट / Coin Loot",
        )

        /** v0.3.7 सूचना छूने पर खुलने वाले पन्ने (Dart: inbox.dart openInboxTarget) */
        val OPEN_KINDS = setOf("loot", "group", "together", "friends", "qa", "mod")
        val OPEN_ARGS = listOf("code", "rid", "gid", "qid", "exam")
    }

    private fun ensureChannels(nm: NotificationManager) {
        LiveNotify.ensureChannel(nm)
        if (Build.VERSION.SDK_INT < 26) return
        for ((id, name) in CHANNELS) {
            if (nm.getNotificationChannel("oprep_$id") == null) {
                nm.createNotificationChannel(NotificationChannel("oprep_$id", name, NotificationManager.IMPORTANCE_DEFAULT))
            }
        }
    }

    private fun canNotify(): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        return nm.areNotificationsEnabled()
    }

    /** [tag] वही जो FCM संदेश में — Android एक ही सूचना रखता है (दोहराव नहीं)। [live] = लाइव चैलेंज (बटन के साथ) */
    private fun showNotice(type: String?, tag: String?, title: String, body: String, live: String? = null, accept: String? = null, timeout: Int? = null,
                           openKind: String? = null, openArgs: Map<String, String> = emptyMap()): Boolean {
        if (live != null) return LiveNotify.post(this, tag ?: "lv:$live", title, body, live, accept ?: "स्वीकार करें", (timeout ?: 120_000).toLong())
        if (!canNotify()) return false
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        ensureChannels(nm)
        val channel = if (type != null && CHANNELS.containsKey(type)) "oprep_$type" else "oprep_friend"
        // v0.3.7: छूने पर सही पन्ना (ग्रुप-चैट, Coin Loot का कमरा…) — हर सूचना का अपना PendingIntent (requestCode = tag)
        val target = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (openKind != null) {
            target.putExtra("open", openKind)
            for ((k, v) in openArgs) target.putExtra(k, v)
        }
        val open = PendingIntent.getActivity(this, (tag ?: "oprep").hashCode(), target,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channel) else Notification.Builder(this)
        val n = b.setSmallIcon(R.drawable.ic_stat_oprep).setContentTitle(title).setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true).setContentIntent(open).build()
        if (tag != null) nm.notify(tag, 0, n) else nm.notify(7201, n)
        return true
    }

    /** सूचना का इशारा: लाइव चैलेंज (mid, स्वीकार?) या Coin Loot का न्योता (FCM data "open": "loot") */
    private fun launchOf(i: Intent?): Map<String, Any>? {
        if (i == null) return null
        lootCodeOf(i)?.let { code ->
            i.data = null
            return mapOf("open" to "loot", "code" to code, "link" to "1")
        }
        val ex = i.extras ?: return null
        val mid = ex.getString(LiveNotify.EXTRA_LIVE)
        if (mid != null) {
            val accept = ex.getBoolean(LiveNotify.EXTRA_ACCEPT, false)
            ex.getString(LiveNotify.EXTRA_TAG)?.let { (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)?.cancel(it, 0) }
            i.removeExtra(LiveNotify.EXTRA_LIVE)
            return mapOf("live" to mid, "accept" to accept)
        }
        // v0.3.7: FCM data / ऐप की अपनी सूचना — open = loot|group|together|friends|qa (+ code/gid/rid/qid/exam)
        val open = ex.getString("open")
        if (open != null && open in OPEN_KINDS) {
            val m = mutableMapOf<String, Any>("open" to open)
            for (k in OPEN_ARGS) ex.getString(k)?.let { m[k] = it }
            i.removeExtra("open")
            return m
        }
        return null
    }

    /** v0.6 न्योता-लिंक: https://oprep-packs.web.app/j/?c=K7Q2ZP या oprep://loot/K7Q2ZP → कमरे का कोड (6 अक्षर/अंक) */
    private fun lootCodeOf(i: Intent): String? {
        if (i.action != Intent.ACTION_VIEW) return null
        val d = i.data ?: return null
        val raw = when {
            d.scheme == "oprep" && d.host == "loot" -> d.lastPathSegment ?: d.getQueryParameter("c")
            d.scheme == "https" && d.host == "oprep-packs.web.app" && (d.path ?: "").startsWith("/j") -> d.getQueryParameter("c")
            else -> null
        } ?: return null
        val code = raw.trim().uppercase()
        return if (Regex("^[A-Z0-9]{4,8}$").matches(code)) code else null
    }

    private fun openPhoneSettings(page: String?): Boolean {
        val info = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
        val first = if (page == "notif" && Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else info
        for (i in listOf(first, info)) {
            try {
                startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return true
            } catch (_: Exception) {
                // इस फ़ोन में वह पन्ना नहीं → अगला
            }
        }
        return false
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val l = launchOf(intent) ?: return
        val ch = device
        if (ch != null) ch.invokeMethod("launch", l) else pendingLaunch = l
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        val m = music ?: MusicTrack(applicationContext).also { music = it }
        m.otherApp = !m.isPlaying && (getSystemService(Context.AUDIO_SERVICE) as? AudioManager)?.isMusicActive == true
        callWatch.removeCallbacks(callTick)
        callTick.run()
    }

    // फ़ोन की घंटी ऊपर की पट्टी में आए तो Android ऐप को "पीछे" नहीं भेजता; आवाज़ की हालत से पहचान, बिना किसी अनुमति के।
    // केवल ऐप सामने हो तब, हर सेकंड एक हल्की पूछ
    private val callWatch = android.os.Handler(android.os.Looper.getMainLooper())
    private var inCall = false
    private val callTick = object : Runnable {
        override fun run() {
            val mode = (getSystemService(Context.AUDIO_SERVICE) as? AudioManager)?.mode ?: AudioManager.MODE_NORMAL
            val now = mode == AudioManager.MODE_RINGTONE || mode == AudioManager.MODE_IN_CALL || mode == AudioManager.MODE_IN_COMMUNICATION
            if (now != inCall) musicCh?.invokeMethod("call", now)
            inCall = now
            callWatch.postDelayed(this, 1000)
        }
    }

    override fun onPause() {
        foreground = false
        callWatch.removeCallbacks(callTick)
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        launchOf(intent)?.let { pendingLaunch = it }
        pay.attach(flutterEngine.dartExecutor.binaryMessenger)
        notesPdf = NotesPdf(flutterEngine.dartExecutor.binaryMessenger)
        ListenService.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        (getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager)?.let { ensureChannels(it) }
        // देश की पहचान SIM से (कोई permission नहीं चाहिए)
        device = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "oprep/device").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "simCountry" -> {
                        val tm = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
                        val iso = tm?.simCountryIso?.takeIf { it.isNotBlank() }
                            ?: tm?.networkCountryIso?.takeIf { it.isNotBlank() }
                        result.success(iso?.uppercase())
                    }
                    "deviceId" -> result.success(
                        android.provider.Settings.Secure.getString(contentResolver, android.provider.Settings.Secure.ANDROID_ID))
                    "phoneMark" -> PhoneMark.read(result)
                    "lowRam" -> {
                        // "हल्के इफ़ेक्ट" अपने-आप: low-RAM फ़ोन या 3 GB से कम RAM (कोई permission नहीं चाहिए)
                        val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
                        val mi = ActivityManager.MemoryInfo()
                        am?.getMemoryInfo(mi)
                        result.success((am?.isLowRamDevice ?: false) || (mi.totalMem in 1 until 3L * 1024 * 1024 * 1024))
                    }
                    "requestNotifications" -> {
                        // Android 13+: सिर्फ़ तब पूछते हैं जब ऐप ने पहले पूरे वाक्य में कारण बता दिया हो
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7101)
                        }
                        result.success(true)
                    }
                    "notifStatus" -> {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                        result.success(when {
                            Build.VERSION.SDK_INT < 33 -> if (nm?.areNotificationsEnabled() == false) "denied" else "na"
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED -> "granted"
                            shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS) -> "denied"
                            else -> "ask"
                        })
                    }
                    "notify" -> result.success(showNotice(call.argument<String>("type"), call.argument<String>("tag"),
                        call.argument<String>("title") ?: "OPrep", call.argument<String>("body") ?: "",
                        call.argument<String>("live"), call.argument<String>("accept"), call.argument<Int>("timeout"),
                        call.argument<String>("open"),
                        OPEN_ARGS.mapNotNull { k -> call.argument<String>(k)?.let { k to it } }.toMap()))
                    // रोज़ की पढ़ाई की याद (StudyReminder.kt): on=false → बंद
                    "studyReminder" -> {
                        if (call.argument<Boolean>("on") == true) {
                            StudyReminder.set(this, call.argument<Int>("h") ?: 19, call.argument<Int>("m") ?: 0,
                                call.argument<String>("title") ?: "OPrep", call.argument<String>("body") ?: "",
                                call.argument<Boolean>("skipToday") ?: false)
                        } else {
                            StudyReminder.cancel(this)
                        }
                        result.success(true)
                    }
                    // बैटरी-छूट पहले से है? (केवल पढ़ना — सीधे छूट माँगने वाली अनुमति Play नीति के कारण नहीं)
                    "batteryFree" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        result.success(pm?.isIgnoringBatteryOptimizations(packageName) ?: true)
                    }
                    // फ़ोन की सेटिंग: "notif" = इस ऐप की सूचनाएँ, नहीं तो "ऐप की जानकारी" (वहीं "बैटरी" की पंक्ति)
                    "openSettings" -> result.success(openPhoneSettings(call.argument<String>("page")))
                    "takeLaunch" -> { result.success(pendingLaunch); pendingLaunch = null }
                    else -> result.notImplemented()
                }
            }
        }
        // खंड SB2_voice: OPrep Study Bot पन्ने पर स्क्रीनशॉट/स्क्रीन-रिकॉर्ड बंद (FLAG_SECURE), पन्ना छोड़ते ही हटे।
        // गिनती Dart में (core/secure_screen.dart); यहाँ केवल चालू/बंद — सब flavors में समान, कोई तीसरे-पक्ष पैकेज नहीं।
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "oprep/secure").setMethodCallHandler { call, result ->
            when (call.method) {
                "on" -> { window.addFlags(WindowManager.LayoutParams.FLAG_SECURE); result.success(true) }
                "off" -> { window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE); result.success(true) }
                // वन-लाइनर ऑडियो सुनते समय स्क्रीन जागी रहे
                "awake_on" -> { window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); result.success(true) }
                // किनारे का रफ़-हैंडल: उस छोटी पट्टी पर Android का "पीछे" इशारा नहीं (null = हटाएँ)
                "gesture_exclude" -> {
                    if (Build.VERSION.SDK_INT >= 29) {
                        val l = call.argument<List<Int>>("r")
                        window.decorView.systemGestureExclusionRects =
                            if (l == null || l.size < 4) emptyList() else listOf(android.graphics.Rect(l[0], l[1], l[2], l[3]))
                    }
                    result.success(true)
                }
                "awake_off" -> { window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); result.success(true) }
                else -> result.notImplemented()
            }
        }
        // v0.3.3 खेल-रिकॉर्डिंग (RecordService)
        rec = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "oprep/recorder").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "sdk" -> result.success(Build.VERSION.SDK_INT)
                    "permissions" -> {
                        val names = (call.argument<List<String>>("names") ?: emptyList()).mapNotNull {
                            when (it) {
                                "camera" -> Manifest.permission.CAMERA
                                "mic" -> Manifest.permission.RECORD_AUDIO
                                "storage" -> if (Build.VERSION.SDK_INT <= 28) Manifest.permission.WRITE_EXTERNAL_STORAGE else null
                                else -> null
                            }
                        }.toTypedArray()
                        val missing = names.filter { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }.toTypedArray()
                        if (missing.isEmpty()) {
                            result.success(permMap(names))
                        } else if (pendingPerms != null) {
                            result.error("busy", "permission request running", null)
                        } else {
                            pendingPerms = result
                            pendingPermNames = names
                            requestPermissions(missing, REQ_PERMS)
                        }
                    }
                    "start" -> {
                        if (RecordService.running || pendingStart != null) {
                            result.success(mapOf("ok" to false, "error" to "busy"))
                        } else {
                            pendingMic = call.argument<Boolean>("mic") ?: (call.argument<Boolean>("audio") ?: false)
                            pendingGame = call.argument<Boolean>("game") ?: false
                            pendingPromo = call.argument<Boolean>("promo") ?: false
                            pendingMax = call.argument<Int>("maxSec") ?: 180
                            pendingLong = call.argument<Boolean>("long") ?: false
                            pendingStart = result
                            try {
                                val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                                @Suppress("DEPRECATION")
                                // Android 14+ पहले "एक ऐप / पूरी स्क्रीन" पूछता है; "एक ऐप" पर सूची खुलती और छात्र अटकता
                                startActivityForResult(
                                    if (Build.VERSION.SDK_INT >= 34) mpm.createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay()) else mpm.createScreenCaptureIntent(),
                                    REQ_PROJECTION
                                )
                            } catch (e: Exception) {
                                pendingStart = null
                                result.success(mapOf("ok" to false, "error" to "intent"))
                            }
                        }
                    }
                    "stop" -> {
                        val s = RecordService.instance
                        if (s == null || !RecordService.running) result.success(false) else { s.finish("user"); result.success(true) }
                    }
                    "pause" -> result.success(RecordService.instance?.pause() ?: false)
                    "resume" -> result.success(RecordService.instance?.resume() ?: false)
                    "installed" -> result.success(installed(call.argument<String>("pkg") ?: ""))
                    "share" -> result.success(shareVideo(call.argument<String>("uri"), call.argument<String>("pkg"), call.argument<String>("text") ?: ""))
                    "view" -> result.success(viewVideo(call.argument<String>("uri")))
                    "thumb" -> result.success(thumb(call.argument<String>("path")))
                    "running" -> result.success(RecordService.running)
                    // लंबे वीडियो के लिए फ़ोन की जगह (मिनट) और पिछली बार बची रिकॉर्डिंग
                    "longMinutes" -> result.success(longMinutes(filesDir.usableSpace))
                    "recover" -> {
                        val app = applicationContext
                        Thread({
                            val m = try { RecordService.recoverLong(app) } catch (_: Exception) { null }
                            runOnUiThread { result.success(m) }
                        }, "oprep-rec-recover").start()
                    }
                    else -> result.notImplemented()
                }
            }
        }
        RecordService.onStopped = { m -> runOnUiThread { rec?.invokeMethod("stopped", m) } }
        RecordService.onProgress = { p -> runOnUiThread { rec?.invokeMethod("saving", p) } }
        // v0.3.4 खेल-संगीत (MusicTrack) — फ़ोन silent हो तो Dart की आवाज़ें भी चुप
        musicCh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "oprep/music").also { ch ->
            ch.setMethodCallHandler { call, result ->
                val m = music ?: MusicTrack(applicationContext).also { music = it }
                when (call.method) {
                    "load" -> {
                        val layers = call.argument<List<ByteArray>>("layers") ?: emptyList()
                        m.load(call.argument<String>("id") ?: "", layers)
                        result.success(true)
                    }
                    "has" -> result.success(m.has(call.argument<String>("id") ?: ""))
                    "play" -> result.success(m.play(call.argument<String>("id") ?: "", floats(call.argument<List<Double>>("gains")),
                        (call.argument<Double>("volume") ?: 0.8).toFloat(), call.argument<Boolean>("force") ?: false))
                    "gains" -> { m.setGains(floats(call.argument<List<Double>>("gains"))); result.success(true) }
                    "duck" -> { m.duck(call.argument<Int>("ms") ?: 600); result.success(true) }
                    "volume" -> { m.volume((call.argument<Double>("v") ?: 0.8).toFloat()); result.success(true) }
                    "pause" -> { m.pause(); result.success(true) }
                    "resume" -> { m.resume(); result.success(true) }
                    "stop" -> { m.stop(); result.success(true) }
                    "silent" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        result.success(am != null && am.ringerMode != AudioManager.RINGER_MODE_NORMAL)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun floats(l: List<Double>?): FloatArray = FloatArray(l?.size ?: 0) { (l!![it]).toFloat() }

    override fun onDestroy() {
        try { music?.stop() } catch (_: Exception) {}
        notesPdf?.dispose()
        ListenService.detach(this)
        if (isFinishing && RecordService.running) RecordService.instance?.finish("destroy") // बैक से ऐप बंद: रिकॉर्डिंग पीछे चलती न रहे, सहेजी जाए
        super.onDestroy()
    }

    private fun installed(pkg: String): Boolean {
        if (pkg.isEmpty()) return false
        return try {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(pkg, 0)
            true
        } catch (_: Exception) { false }
    }

    /** v0.3.4: वीडियो सीधे WhatsApp/Instagram/YouTube को (package-targeted ACTION_SEND); पैकेज न हो = "missing" (Dart system sheet खोलता है) */
    private fun shareVideo(uri: String?, pkg: String?, text: String): String {
        if (uri == null || !uri.startsWith("content://")) return "nouri"
        if (pkg != null && pkg.isNotEmpty() && !installed(pkg)) return "missing"
        val i = Intent(Intent.ACTION_SEND).apply {
            type = "video/mp4"
            putExtra(Intent.EXTRA_STREAM, Uri.parse(uri))
            if (text.isNotEmpty()) putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (pkg != null && pkg.isNotEmpty()) setPackage(pkg)
        }
        return try {
            startActivity(if (pkg.isNullOrEmpty()) Intent.createChooser(i, null) else i)
            "ok"
        } catch (_: Exception) { "missing" }
    }

    private fun viewVideo(uri: String?): Boolean {
        if (uri == null || !uri.startsWith("content://")) return false
        return try {
            startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(Uri.parse(uri), "video/mp4").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
            true
        } catch (_: Exception) { false }
    }

    /** पहला frame (0.6 s पर) → PNG (360 चौड़ा) */
    private fun thumb(path: String?): ByteArray? {
        if (path == null) return null
        val r = MediaMetadataRetriever()
        return try {
            if (path.startsWith("content://")) r.setDataSource(this, Uri.parse(path)) else r.setDataSource(path)
            val b = r.getFrameAtTime(600_000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC) ?: return null
            val w = 360
            val h = (b.height.toLong() * w / b.width.coerceAtLeast(1)).toInt().coerceAtLeast(1)
            val sc = Bitmap.createScaledBitmap(b, w, h, true)
            val out = ByteArrayOutputStream()
            sc.compress(Bitmap.CompressFormat.PNG, 90, out)
            out.toByteArray()
        } catch (_: Exception) { null } finally { try { r.release() } catch (_: Exception) {} }
    }

    private fun permMap(names: Array<String>): Map<String, Boolean> {
        val out = HashMap<String, Boolean>()
        for (n in names) {
            val key = when (n) { Manifest.permission.CAMERA -> "camera"; Manifest.permission.RECORD_AUDIO -> "mic"; else -> "storage" }
            out[key] = checkSelfPermission(n) == PackageManager.PERMISSION_GRANTED
        }
        return out
    }

    @Deprecated("Flutter v2 embedding still forwards this")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (pay.onActivityResult(requestCode, resultCode, data)) return
        if (requestCode != REQ_PROJECTION) return
        val r = pendingStart ?: return
        pendingStart = null
        if (resultCode != RESULT_OK || data == null) {
            r.success(mapOf("ok" to false, "error" to "denied"))
            return
        }
        RecordService.onStarted = { ok, err, info -> runOnUiThread { try { r.success(mapOf("ok" to ok, "error" to err) + info) } catch (_: Exception) {} } }
        val i = Intent(this, RecordService::class.java)
            .putExtra(RecordService.EXTRA_CODE, resultCode)
            .putExtra(RecordService.EXTRA_DATA, data)
            .putExtra(RecordService.EXTRA_MIC, pendingMic)
            .putExtra(RecordService.EXTRA_GAME, pendingGame)
            .putExtra(RecordService.EXTRA_PROMO, pendingPromo)
            .putExtra(RecordService.EXTRA_MAX, pendingMax)
            .putExtra(RecordService.EXTRA_LONG, pendingLong)
        try {
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
        } catch (e: Exception) {
            RecordService.onStarted = null
            r.success(mapOf("ok" to false, "error" to "service"))
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQ_PERMS) return
        val r = pendingPerms ?: return
        pendingPerms = null
        r.success(permMap(pendingPermNames))
    }
}
