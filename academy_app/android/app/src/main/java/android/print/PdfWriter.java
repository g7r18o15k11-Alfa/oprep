package android.print;

import android.os.Bundle;
import android.os.CancellationSignal;
import android.os.ParcelFileDescriptor;

import java.io.File;

/**
 * WebView के PrintDocumentAdapter से सीधे PDF फ़ाइल लिखना — Android का Print-स्क्रीन खोले बिना।
 * (LayoutResultCallback/WriteResultCallback के constructor package-private हैं, इसलिए यह class
 *  android.print package में है।)
 */
public final class PdfWriter {
    public interface Done { void done(boolean ok, String msg); }

    private PdfWriter() {}

    public static void write(final PrintDocumentAdapter a, final PrintAttributes attrs, final File out, final Done cb) {
        try { a.onStart(); } catch (Throwable ignored) {}
        a.onLayout(null, attrs, new CancellationSignal(), new PrintDocumentAdapter.LayoutResultCallback() {
            @Override
            public void onLayoutFinished(PrintDocumentInfo info, boolean changed) {
                final ParcelFileDescriptor fd;
                try {
                    fd = ParcelFileDescriptor.open(out, ParcelFileDescriptor.MODE_READ_WRITE
                            | ParcelFileDescriptor.MODE_CREATE | ParcelFileDescriptor.MODE_TRUNCATE);
                } catch (Throwable e) { finish(a); cb.done(false, "फ़ाइल नहीं खुली: " + e.getMessage()); return; }
                a.onWrite(new PageRange[]{PageRange.ALL_PAGES}, fd, new CancellationSignal(), new PrintDocumentAdapter.WriteResultCallback() {
                    @Override
                    public void onWriteFinished(PageRange[] pages) { close(fd); finish(a); cb.done(true, null); }
                    @Override
                    public void onWriteFailed(CharSequence e) { close(fd); finish(a); cb.done(false, "PDF लिखना विफल: " + e); }
                    @Override
                    public void onWriteCancelled() { close(fd); finish(a); cb.done(false, "PDF लिखना रद्द"); }
                });
            }
            @Override
            public void onLayoutFailed(CharSequence e) { finish(a); cb.done(false, "पन्ने नहीं बने: " + e); }
            @Override
            public void onLayoutCancelled() { finish(a); cb.done(false, "पन्ने बनाना रद्द"); }
        }, new Bundle());
    }

    private static void close(ParcelFileDescriptor fd) { try { fd.close(); } catch (Throwable ignored) {} }
    private static void finish(PrintDocumentAdapter a) { try { a.onFinish(); } catch (Throwable ignored) {} }
}
