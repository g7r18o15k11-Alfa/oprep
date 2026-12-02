package com.alfaacademy.oprep

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build

/**
 * v0.3.6 दोस्त का लाइव चैलेंज — सूचना पर सीधा "स्वीकार करें" बटन (ऐप बंद हो तब भी)।
 *
 * Cloud Function `duelWritten` एक data-only, high-priority FCM संदेश भेजता है ({oprep: "live", mid, tag, title, body,
 * accept, left})। data-only संदेश को Android ख़ुद नहीं दिखाता, इसलिए यह receiver (वही c2dm broadcast जो Firebase और
 * firebase_messaging के receivers को भी मिलता है) सूचना बनाता है: ऊँची प्राथमिकता वाला channel "oprep_live",
 * बटन "स्वीकार करें" (MainActivity → सीधे मैच-रूम), छूने पर "दोस्तों के साथ खेलें" पन्ना, 2 मिनट बाद अपने-आप हटे।
 * ऐप सामने खुला हो तो यहाँ कुछ नहीं — ऐप ऊपर से खिसकता पत्ता दिखाता है। कोई नई अनुमति नहीं (POST_NOTIFICATIONS पहले से)।
 */
class LiveInviteReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val ex = intent.extras ?: return
        if (ex.getString("oprep") != "live") return
        if (MainActivity.foreground) return
        val mid = ex.getString("mid") ?: return
        val left = ex.getString("left")?.toLongOrNull() ?: 120_000L
        LiveNotify.post(
            context,
            tag = ex.getString("tag") ?: "lv:$mid",
            title = ex.getString("title") ?: "OPrep",
            body = ex.getString("body") ?: "",
            mid = mid,
            accept = ex.getString("accept") ?: "स्वीकार करें",
            timeoutMs = left,
        )
    }
}

object LiveNotify {
    const val CHANNEL = "oprep_live"
    const val EXTRA_LIVE = "oprep_live"
    const val EXTRA_ACCEPT = "oprep_accept"
    const val EXTRA_TAG = "oprep_tag"

    fun ensureChannel(nm: NotificationManager) {
        if (Build.VERSION.SDK_INT < 26) return
        if (nm.getNotificationChannel(CHANNEL) != null) return
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "लाइव चैलेंज / Live challenge", NotificationManager.IMPORTANCE_HIGH))
    }

    fun canNotify(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        return nm.areNotificationsEnabled()
    }

    private fun open(ctx: Context, mid: String, tag: String, accept: Boolean): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(EXTRA_LIVE, mid)
            .putExtra(EXTRA_ACCEPT, accept)
            .putExtra(EXTRA_TAG, tag)
        return PendingIntent.getActivity(ctx, (mid + accept).hashCode(), i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun post(ctx: Context, tag: String, title: String, body: String, mid: String, accept: String, timeoutMs: Long): Boolean {
        if (!canNotify(ctx)) return false
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        ensureChannel(nm)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, CHANNEL) else Notification.Builder(ctx).setPriority(Notification.PRIORITY_HIGH)
        b.setSmallIcon(R.drawable.ic_stat_oprep)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setCategory(Notification.CATEGORY_EVENT)
            .setAutoCancel(true)
            .setContentIntent(open(ctx, mid, tag, false))
            .addAction(Notification.Action.Builder(Icon.createWithResource(ctx, R.drawable.ic_stat_oprep), accept, open(ctx, mid, tag, true)).build())
        if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(timeoutMs.coerceIn(5_000L, 120_000L))
        nm.notify(tag, 0, b.build())
        return true
    }
}
