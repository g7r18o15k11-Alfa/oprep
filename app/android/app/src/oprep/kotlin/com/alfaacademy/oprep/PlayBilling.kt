package com.alfaacademy.oprep

import android.app.Activity
import android.os.Handler
import android.os.Looper
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClient.BillingResponseCode
import com.android.billingclient.api.BillingClient.ProductType
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ConsumeParams
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Google Play Billing का पुल, केवल Play Store वाले रूप में (src/oprep)। यहाँ कोई फ़ैसला नहीं: क्या बिकेगा, किसे मिलेगा और पैसा सच
 * में आया या नहीं, यह पे-रिले तय करती है (core/play_pay.dart → /pay/play/…)।
 *
 * channel "oprep/play" (हर जवाब में code: ok | cancelled | network | owned | unavailable | failure | busy | choice):
 *   products({ids})                        → {code, items: [{id, micros, currency}]}
 *   buy({ids, acct, nonce, ucb})           → {code, items: [ख़रीद]} · choice = छात्र ने दूसरा रास्ता चुना: {code, token}
 *   purchases()                            → {code, items: [{token, ids, state: paid|pending, id, at}]}
 *   consume({token})                       → {code}
 * ऐप को बुलावा: changed() = ऐप खुला रहते किसी पुरानी ख़रीद की हालत बदली
 */
class PlayBilling(private val activity: Activity) {
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var client: BillingClient? = null
    private var clientUcb = false
    private var buying: MethodChannel.Result? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "products" -> products(call.argument<List<String>>("ids").orEmpty(), result)
                    "buy" -> buy(
                        call.argument<List<String>>("ids").orEmpty(),
                        call.argument<String>("acct").orEmpty(),
                        call.argument<String>("nonce").orEmpty(),
                        call.argument<Boolean>("ucb") == true,
                        result,
                    )
                    "purchases" -> purchases(result)
                    "consume" -> consume(call.argument<String>("token").orEmpty(), result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun MethodChannel.Result.send(code: String, vararg more: Pair<String, Any?>) {
        main.post { try { success(mapOf("code" to code, *more)) } catch (_: Exception) {} }
    }

    private fun code(r: BillingResult) = when (r.responseCode) {
        BillingResponseCode.OK -> "ok"
        BillingResponseCode.USER_CANCELED -> "cancelled"
        BillingResponseCode.ITEM_ALREADY_OWNED -> "owned"
        BillingResponseCode.NETWORK_ERROR, BillingResponseCode.SERVICE_UNAVAILABLE, BillingResponseCode.SERVICE_DISCONNECTED -> "network"
        BillingResponseCode.BILLING_UNAVAILABLE, BillingResponseCode.FEATURE_NOT_SUPPORTED -> "unavailable"
        else -> "failure"
    }

    // ------------------------------------------------------------------ जुड़ना

    private fun build(ucb: Boolean): BillingClient {
        val b = BillingClient.newBuilder(activity.applicationContext)
            .setListener { r, list -> updated(r, list) }
            .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
            .enableAutoServiceReconnection()
        if (ucb) {
            b.enableUserChoiceBilling { choice ->
                val token = choice.externalTransactionToken
                main.post { finish("choice", "token" to token) }
            }
        }
        return b.build()
    }

    /** Play Store से जुड़कर [go]; न जुड़े तो [fail] */
    private fun connect(ucb: Boolean, fail: (String) -> Unit, go: (BillingClient) -> Unit) {
        var c = client
        if (c == null || clientUcb != ucb) {
            c?.endConnection()
            c = build(ucb)
            client = c
            clientUcb = ucb
        }
        if (c.isReady) return go(c)
        var answered = false
        c.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                main.post {
                    if (answered) return@post
                    answered = true
                    if (result.responseCode == BillingResponseCode.OK) go(c) else fail(code(result))
                }
            }

            override fun onBillingServiceDisconnected() {
                main.post {
                    if (answered) return@post
                    answered = true
                    fail("network")
                }
            }
        })
    }

    // ------------------------------------------------------------------ दाम

    private fun details(c: BillingClient, ids: List<String>, done: (BillingResult, List<ProductDetails>) -> Unit) {
        val list = ids.map { QueryProductDetailsParams.Product.newBuilder().setProductId(it).setProductType(ProductType.INAPP).build() }
        c.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build()) { r, found ->
            main.post { done(r, found.productDetailsList) }
        }
    }

    private fun products(ids: List<String>, result: MethodChannel.Result) {
        if (ids.isEmpty()) return result.send("failure")
        connect(clientUcb, { result.send(it) }) { c ->
            details(c, ids) { r, found ->
                result.send(code(r), "items" to found.mapNotNull { d ->
                    d.oneTimePurchaseOfferDetails?.let { mapOf("id" to d.productId, "micros" to it.priceAmountMicros, "currency" to it.priceCurrencyCode) }
                })
            }
        }
    }

    // ------------------------------------------------------------------ ख़रीद

    private fun buy(ids: List<String>, acct: String, nonce: String, ucb: Boolean, result: MethodChannel.Result) {
        if (buying != null) return result.send("busy")
        if (ids.isEmpty() || acct.isEmpty() || nonce.isEmpty()) return result.send("failure")
        buying = result
        connect(ucb, { finish(it) }) { c ->
            details(c, ids) { r, found ->
                // सारी चीज़ें मिलें तभी: आधी ख़रीद कभी नहीं
                val each = ids.mapNotNull { id ->
                    val d = found.firstOrNull { it.productId == id } ?: return@mapNotNull null
                    val offer = d.oneTimePurchaseOfferDetails ?: return@mapNotNull null
                    BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).apply {
                        offer.offerToken?.takeIf { it.isNotEmpty() }?.let { setOfferToken(it) }
                    }.build()
                }
                if (each.size != ids.size) return@details finish(if (r.responseCode == BillingResponseCode.OK) "failure" else code(r))
                val opened = c.launchBillingFlow(
                    activity,
                    BillingFlowParams.newBuilder()
                        .setProductDetailsParamsList(each)
                        .setObfuscatedAccountId(acct)
                        .setObfuscatedProfileId(nonce)
                        .build(),
                )
                if (opened.responseCode != BillingResponseCode.OK) finish(code(opened))
            }
        }
    }

    private fun finish(code: String, vararg more: Pair<String, Any?>) {
        val r = buying ?: return
        buying = null
        r.send(code, *more)
    }

    private fun updated(r: BillingResult, list: List<Purchase>?) {
        main.post {
            if (buying != null) finish(code(r), "items" to list.orEmpty().map(::map)) else channel?.invokeMethod("changed", null)
        }
    }

    // ------------------------------------------------------------------ हो चुकी ख़रीद

    private fun map(p: Purchase) = mapOf(
        "token" to p.purchaseToken,
        "ids" to p.products,
        "state" to if (p.purchaseState == Purchase.PurchaseState.PURCHASED) "paid" else "pending",
        "id" to p.orderId.orEmpty(),
        "at" to p.purchaseTime,
    )

    private fun purchases(result: MethodChannel.Result) = connect(clientUcb, { result.send(it) }) { c ->
        c.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(ProductType.INAPP).build()) { r, list ->
            result.send(code(r), "items" to list.map(::map))
        }
    }

    private fun consume(token: String, result: MethodChannel.Result) {
        if (token.isEmpty()) return result.send("failure")
        connect(clientUcb, { result.send(it) }) { c ->
            c.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build()) { r, _ -> result.send(code(r)) }
        }
    }

    companion object {
        const val CHANNEL = "oprep/play"
    }
}
