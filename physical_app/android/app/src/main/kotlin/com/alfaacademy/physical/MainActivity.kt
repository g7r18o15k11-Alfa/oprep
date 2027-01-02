package com.alfaacademy.physical

import android.Manifest
import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Dart की ओर: lib/device.dart */
class MainActivity : FlutterActivity() {
    companion object {
        /**
         * ऐप का इंजन पन्ने से अलग जीता है: दौड़ के बीच कोई ऐप को "हाल के ऐप" से हटा दे या Android पन्ना बंद कर दे,
         * तो भी location वाली service के साथ घड़ी, GPS और कोच चलते रहते हैं; लौटने पर वही दौड़ सामने होती है।
         */
        @SuppressLint("StaticFieldLeak")
        private var engine: FlutterEngine? = null
        private var keys: FinishKeys? = null
    }

    private lateinit var channel: MethodChannel

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        engine ?: FlutterEngine(context.applicationContext).also { engine = it }

    override fun shouldDestroyEngineWithHost() = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alfa_physical/device")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Android 13+: दौड़ की सूचना दिखाने की अनुमति
                "requestNotifications" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7101)
                    }
                    result.success(true)
                }
                // फ़ोन silent/vibrate पर है? (तब मार्गदर्शन अपने-आप नहीं बोलता)
                "silent" -> {
                    val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    result.success(am != null && am.ringerMode != AudioManager.RINGER_MODE_NORMAL)
                }
                // WhatsApp/ब्राउज़र या डायलर (डायलर केवल नंबर भरता है, कॉल छात्र ख़ुद लगाता है)
                "open" -> {
                    val uri = Uri.parse(call.arguments as? String ?: "")
                    val action = when (uri.scheme) { "tel" -> Intent.ACTION_DIAL; "https" -> Intent.ACTION_VIEW; else -> null }
                    result.success(action != null && go(Intent(action, uri)))
                }
                // बैटरी बचत से छूट: स्क्रीन बंद होने पर फ़ोन दौड़ को न सुलाए
                "batteryFree" -> result.success((getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(packageName))
                "askBattery" -> result.success(
                    go(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))) ||
                        go(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)))
                "armFinish" -> {
                    keys?.release()
                    keys = null
                    if (call.arguments == true) {
                        val main = Handler(Looper.getMainLooper())
                        val ch = channel
                        keys = FinishKeys(applicationContext) { main.post { ch.invokeMethod("finishKey", null) } }
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun go(intent: Intent) = try {
        startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val k = keys
        val up = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP
        if (k == null || (!up && event.keyCode != KeyEvent.KEYCODE_VOLUME_DOWN)) return super.dispatchKeyEvent(event)
        if (event.action == KeyEvent.ACTION_DOWN && (event.repeatCount == 0 || event.repeatCount == 5)) k.press(if (up) 1 else -1)
        return true
    }
}
