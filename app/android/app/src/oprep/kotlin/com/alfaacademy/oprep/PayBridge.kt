package com.alfaacademy.oprep

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Play flavor (in.oprep.app): कोई भुगतान SDK नहीं (Play नीति — Play Billing के सिवा कुछ नहीं)। असली पुल केवल
 * src/direct/…/PayBridge.kt में। Dart यहाँ channel बुलाता ही नहीं (Flavor.isDirect की जाँच); बुलाए तो भी "unavailable"।
 * src/constable/…/PayBridge.kt इसी की प्रति है — एक बदलो तो दूसरी भी।
 */
class PayBridge(@Suppress("unused") private val activity: Activity) {
    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> result.success(false)
                "open" -> result.success(mapOf("type" to "unavailable"))
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("UNUSED_PARAMETER")
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean = false

    companion object {
        const val CHANNEL = "oprep/razorpay"
    }
}
