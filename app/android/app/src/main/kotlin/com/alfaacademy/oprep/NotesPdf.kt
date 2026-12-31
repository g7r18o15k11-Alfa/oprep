package com.alfaacademy.oprep

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * स्टडी नोट्स की PDF ऐप के अंदर (v0.5.7): Android का अपना PdfRenderer, कोई बाहरी पैकेज नहीं।
 * PdfRenderer एक समय में एक ही पन्ना खोलता है और thread-safe नहीं, इसलिए सब काम एक ही पीछे वाले thread पर।
 */
class NotesPdf(messenger: BinaryMessenger) {
    private class Doc(val fd: ParcelFileDescriptor, val pdf: PdfRenderer)

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val docs = HashMap<Int, Doc>()
    private var next = 1

    init {
        MethodChannel(messenger, "oprep/pdf").setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> run(result) { open(call.argument<String>("path")!!) }
                "render" -> run(result) {
                    render(call.argument<Int>("id")!!, call.argument<Int>("page")!!, call.argument<Int>("width")!!)
                }
                "close" -> run(result) { shut(docs.remove(call.argument<Int>("id")!!)); null }
                else -> result.notImplemented()
            }
        }
    }

    private fun run(result: MethodChannel.Result, job: () -> Any?) {
        worker.execute {
            try {
                val v = job()
                main.post { result.success(v) }
            } catch (e: Throwable) { // ख़राब फ़ाइल या कम memory: ऐप बंद न हो
                main.post { result.error("pdf", e.javaClass.simpleName, null) }
            }
        }
    }

    private fun open(path: String): Map<String, Int> {
        val fd = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
        val pdf = try {
            PdfRenderer(fd)
        } catch (e: Throwable) {
            fd.close()
            throw e
        }
        val id = next++
        docs[id] = Doc(fd, pdf)
        return mapOf("id" to id, "count" to pdf.pageCount)
    }

    private fun render(id: Int, page: Int, width: Int): ByteArray {
        val p = docs.getValue(id).pdf.openPage(page)
        try {
            val w = width.coerceIn(200, 2400)
            val h = (w.toLong() * p.height / p.width).toInt().coerceIn(1, 6000)
            val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            try {
                b.eraseColor(Color.WHITE)
                p.render(b, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                val out = ByteArrayOutputStream()
                b.compress(Bitmap.CompressFormat.PNG, 100, out)
                return out.toByteArray()
            } finally {
                b.recycle()
            }
        } finally {
            p.close()
        }
    }

    private fun shut(d: Doc?) {
        d ?: return
        d.pdf.close() // fd भी यही बंद करता है
    }

    fun dispose() {
        worker.execute {
            docs.values.forEach { try { shut(it) } catch (_: Throwable) {} }
            docs.clear()
        }
        worker.shutdown()
    }
}
