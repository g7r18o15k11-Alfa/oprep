package com.alfaacademy.oprep

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** बिना Razorpay वाला बिल्ड (Play, constable): SDK आता ही नहीं, इसलिए हर कॉल पर "unavailable"। असली पुल src/rzp में। */
class RzpBridge(@Suppress("unused") private val activity: Activity) {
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
