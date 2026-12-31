package com.alfaacademy.oprep

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger

/** Play Store वाला रूप: Google Play Billing, और साथ में Razorpay का पुल (सामान्य बिल्ड में ख़ाली, build.gradle.kts का oprepUcb देखें) */
class PayBridge(activity: Activity) {
    private val rzp = RzpBridge(activity)
    private val play = PlayBilling(activity)

    fun attach(messenger: BinaryMessenger) {
        rzp.attach(messenger)
        play.attach(messenger)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean = rzp.onActivityResult(requestCode, resultCode, data)
}
