package com.alfaacademy.physical

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Dart की ओर: lib/device.dart */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alfa_physical/device").setMethodCallHandler { call, result ->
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
                    result.success(try {
                        if (action != null) startActivity(Intent(action, uri))
                        action != null
                    } catch (e: ActivityNotFoundException) {
                        false
                    })
                }
                else -> result.notImplemented()
            }
        }
    }
}
