package com.alfaacademy.oprep

import android.app.Activity
import android.content.Intent
import com.razorpay.Checkout
import com.razorpay.CheckoutActivity
import com.razorpay.ExternalWalletListener
import com.razorpay.PaymentData
import com.razorpay.PaymentResultWithDataListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * Razorpay Standard Checkout का पुल। यह फ़ाइल (src/rzp) और SDK केवल Direct में जाते हैं; Play वाले बिल्ड में तभी, जब वह
 * `-PoprepUcb=true` से बने (Google के "दोनों विकल्प" वाले कार्यक्रम में नाम जुड़ने के बाद)। बाकी सब में src/norzp वाली ख़ाली
 * क्लास है जो "unavailable" लौटाती है (build.gradle.kts)।
 *
 * channel "oprep/razorpay":
 *   open(options: Map) → {type: success, payment_id, order_id, signature}
 *                      | {type: error, code: cancelled|network|tls|invalid|failure|busy, message}
 *                      | {type: wallet, wallet}
 *   available() → true
 *
 * तरीका razorpay_flutter 1.4.7 वाला ही (FlutterActivity के साथ आज़माया हुआ): CheckoutActivity को
 * startActivityForResult(RZP_REQUEST_CODE) से खोलना, फिर MainActivity.onActivityResult →
 * Checkout.handleActivityResult(…, this, this) — जो PaymentResultWithDataListener / ExternalWalletListener बुलाता है।
 */
class RzpBridge(private val activity: Activity) : PaymentResultWithDataListener, ExternalWalletListener {
    private var pending: MethodChannel.Result? = null

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> result.success(true)
                "open" -> open(call.arguments as? Map<*, *>, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun open(args: Map<*, *>?, result: MethodChannel.Result) {
        if (pending != null) {
            result.success(mapOf("type" to "error", "code" to "busy", "message" to "checkout already open"))
            return
        }
        if (args == null) {
            result.success(mapOf("type" to "error", "code" to "invalid", "message" to "no options"))
            return
        }
        try {
            // JSONObject(Map) भीतर के Map/List भी JSON में बदल देता है (notes, theme, retry)
            val options = JSONObject(args)
            val i = Intent(activity, CheckoutActivity::class.java)
                .putExtra("OPTIONS", options.toString())
                .putExtra("FRAMEWORK", "flutter")
            pending = result
            @Suppress("DEPRECATION")
            activity.startActivityForResult(i, Checkout.RZP_REQUEST_CODE)
        } catch (e: Exception) {
            pending = null
            result.success(mapOf("type" to "error", "code" to "failure", "message" to (e.message ?: "open failed")))
        }
    }

    /** MainActivity.onActivityResult से; true = Razorpay का नतीजा था */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != Checkout.RZP_REQUEST_CODE) return false
        try {
            // Java में deprecated, पर SDK 1.7.x में पूरा काम यही करता है (razorpay_flutter भी अंत में यही बुलाता है)
            @Suppress("DEPRECATION")
            Checkout.handleActivityResult(activity, requestCode, resultCode, data, this, this)
        } catch (e: Exception) {
            reply(mapOf("type" to "error", "code" to "failure", "message" to (e.message ?: "result failed")))
        }
        return true
    }

    private fun reply(m: Map<String, Any?>) {
        val r = pending ?: return
        pending = null
        try { r.success(m) } catch (_: Exception) {}
    }

    override fun onPaymentSuccess(paymentId: String?, data: PaymentData?) {
        reply(mapOf(
            "type" to "success",
            "payment_id" to (data?.paymentId ?: paymentId ?: ""),
            "order_id" to (data?.orderId ?: ""),
            "signature" to (data?.signature ?: ""),
        ))
    }

    override fun onPaymentError(code: Int, message: String?, data: PaymentData?) {
        val c = when (code) {
            Checkout.PAYMENT_CANCELED -> "cancelled"
            Checkout.NETWORK_ERROR -> "network"
            Checkout.TLS_ERROR -> "tls"
            Checkout.INVALID_OPTIONS -> "invalid"
            else -> "failure"
        }
        // message अक्सर {"error":{"description":…}} JSON होता है
        val text = try {
            JSONObject(message ?: "").getJSONObject("error").optString("description", message ?: "")
        } catch (_: Exception) { message ?: "" }
        reply(mapOf("type" to "error", "code" to c, "message" to text))
    }

    override fun onExternalWalletSelected(walletName: String?, data: PaymentData?) {
        reply(mapOf("type" to "wallet", "wallet" to (walletName ?: "")))
    }

    companion object {
        const val CHANNEL = "oprep/razorpay"
    }
}
