package com.alfaacademy.oprep

import android.media.MediaDrm
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.UUID
import kotlin.concurrent.thread

/**
 * MediaDrm (Widevine) की फ़ोन-पहचान का SHA-256 (hex): Android ID बदल जाए (दूसरी प्रोफ़ाइल, दोहरा ऐप) तब भी वही फ़ोन पहचाना जाए।
 * असली संख्या यहाँ से बाहर नहीं जाती। न मिले (Widevine नहीं, DRM सेवा बंद) तो null; ऐप तब केवल Android ID से चलता है।
 */
object PhoneMark {
    private val WIDEVINE = UUID(-0x121074568629b532L, -0x5c37d8232ae2de13L)

    /** कुछ फ़ोन पर DRM सेवा धीमी है, इसलिए अलग thread; जवाब main thread पर */
    fun read(result: MethodChannel.Result) {
        thread(name = "phone-mark") {
            val mark = try { hash() } catch (_: Throwable) { null }
            Handler(Looper.getMainLooper()).post { result.success(mark) }
        }
    }

    private fun hash(): String? {
        val drm = MediaDrm(WIDEVINE)
        try {
            val id = drm.getPropertyByteArray(MediaDrm.PROPERTY_DEVICE_UNIQUE_ID)
            if (id.isEmpty() || id.all { it == id[0] }) return null // ख़ाली या भराव वाली पहचान सबकी एक जैसी होती है
            val d = MessageDigest.getInstance("SHA-256").digest("oprep-drm|".toByteArray() + id)
            return d.joinToString("") { "%02x".format(java.util.Locale.ROOT, it) }
        } finally {
            if (Build.VERSION.SDK_INT >= 28) drm.close() else @Suppress("DEPRECATION") drm.release()
        }
    }
}
