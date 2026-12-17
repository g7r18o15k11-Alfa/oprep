package in.alfaacademy.papergen;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.content.ActivityNotFoundException;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.print.PrintAttributes;
import android.print.PrintManager;
import android.provider.MediaStore;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.widget.FrameLayout;
import android.webkit.JavascriptInterface;
import android.webkit.PermissionRequest;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import androidx.core.content.FileProvider;
import androidx.webkit.WebViewAssetLoader;

import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ALFA प्रश्न-पत्र जनरेटर: पूरा UI और प्रश्न-बैंक assets/www (HTML/JS/JSON) में, पूरी तरह ऑफ़लाइन।
 * यह खोल केवल फ़ोन की क्षमताएँ देता है — छपाई/PDF (Android Print), फ़ाइल सेव/चुनना, शेयर।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final String BASE = "https://" + HOST + "/assets/www/";
    private static final String DIR = "ALFA प्रश्न-पत्र";
    private static final int RC_FILE = 24, RP_CAM = 14;
    private PermissionRequest pendingCamReq;

    private WebView web;
    private FrameLayout root;
    private WebView printWeb;          // छपाई चलने तक संदर्भ बना रहे
    private WebViewAssetLoader loader;
    private final ExecutorService io = Executors.newSingleThreadExecutor();
    private ValueCallback<Uri[]> fileCb;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor("#F3F5FA"));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        root = new FrameLayout(this);
        root.addView(web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        setContentView(root);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);          // ट्रैकर/नतीजे localStorage में
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMediaPlaybackRequiresUserGesture(false);   // OMR-कैमरा का <video> अपने-आप चले

        loader = new WebViewAssetLoader.Builder()
                .setDomain(HOST)
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
                .build();
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                return loader.shouldInterceptRequest(r.getUrl());
            }
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl();
                if (HOST.equals(u.getHost())) return false;
                openExternal(u.toString());
                return true;
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            /** OMR कैमरा-जाँच (getUserMedia) — पहले Android की CAMERA अनुमति, फिर WebView को */
            @Override
            public void onPermissionRequest(final PermissionRequest req) {
                runOnUiThread(() -> {
                    boolean cam = false;
                    for (String r : req.getResources()) if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(r)) cam = true;
                    if (!cam) { req.deny(); return; }
                    if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED)
                        req.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
                    else { pendingCamReq = req; requestPermissions(new String[]{Manifest.permission.CAMERA}, RP_CAM); }
                });
            }
            /** <input type=file> — बैकअप फ़ाइल वापस लाना */
            @Override
            public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (fileCb != null) fileCb.onReceiveValue(null);
                fileCb = cb;
                try {
                    Intent i = new Intent(Intent.ACTION_GET_CONTENT);
                    i.addCategory(Intent.CATEGORY_OPENABLE);
                    i.setType("*/*");
                    startActivityForResult(Intent.createChooser(i, "बैकअप फ़ाइल चुनें"), RC_FILE);
                } catch (Exception e) { fileCb = null; return false; }
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");
        web.loadUrl(BASE + "index.html");
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        web.evaluateJavascript("(window.__back&&window.__back())?'1':'0'", v -> {
            if (v == null || !v.contains("1")) MainActivity.super.onBackPressed();
        });
    }

    @Override
    protected void onDestroy() {
        io.shutdown();
        super.onDestroy();
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req == RC_FILE && fileCb != null) {
            Uri u = (res == RESULT_OK && data != null) ? data.getData() : null;
            fileCb.onReceiveValue(u != null ? new Uri[]{u} : null);
            fileCb = null;
        }
    }

    @Override
    public void onRequestPermissionsResult(int rc, String[] perms, int[] res) {
        super.onRequestPermissionsResult(rc, perms, res);
        if (rc == RP_CAM && pendingCamReq != null) {
            PermissionRequest r = pendingCamReq;
            pendingCamReq = null;
            if (res.length > 0 && res[0] == PackageManager.PERMISSION_GRANTED) r.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
            else { r.deny(); Toast.makeText(this, "कैमरे की अनुमति के बिना OMR स्कैन नहीं होगा", Toast.LENGTH_LONG).show(); }
        }
    }

    // ---------- JS कॉलबैक ----------
    private void cb(String id, JSONObject o) {
        if (id == null) return;
        final String js = "window.__nb&&window.__nb(" + JSONObject.quote(id) + "," + JSONObject.quote(o.toString()) + ")";
        runOnUiThread(() -> web.evaluateJavascript(js, null));
    }
    private static JSONObject ok() { JSONObject o = new JSONObject(); try { o.put("ok", true); } catch (Exception ignored) {} return o; }
    private static JSONObject err(String code, String msg) {
        JSONObject o = new JSONObject();
        try { o.put("ok", false); o.put("code", code); o.put("msg", msg == null ? "" : msg); } catch (Exception ignored) {}
        return o;
    }

    private void openExternal(String url) {
        try {
            Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
        } catch (ActivityNotFoundException e) {
            Toast.makeText(this, "यह खोलने वाला ऐप नहीं मिला", Toast.LENGTH_SHORT).show();
        }
    }

    // ---------- छपाई / PDF ----------
    /**
     * print-योग्य HTML को एक अलग (अदृश्य) WebView में उसी asset-loader के साथ खोलकर
     * (ताकि Mukta/Baloo फ़ॉन्ट मिलें) Android Print खोलता है — वहाँ "PDF के रूप में सहेजें" या प्रिंटर।
     */
    /*
     * छपाई वाला WebView असली खिड़की में (मुख्य WebView के पीछे, छिपा) जोड़ा जाता है —
     * बिना जोड़े कुछ फ़ोनों पर पन्ना लोड/लेआउट ही नहीं होता और Print नहीं खुलता।
     */
    private void startPrint(final String html, final String job) {
        if (printWeb != null) { root.removeView(printWeb); printWeb.destroy(); printWeb = null; }
        final WebView pw = new WebView(this);
        pw.getSettings().setJavaScriptEnabled(true);
        pw.getSettings().setAllowFileAccess(false);
        pw.getSettings().setTextZoom(100);
        final boolean[] started = {false};
        final Runnable go = () -> { if (started[0]) return; started[0] = true; waitFonts(pw, job, 0); };
        pw.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                return loader.shouldInterceptRequest(r.getUrl());
            }
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return true; }
            @Override
            public void onPageFinished(WebView v, String url) { pw.postDelayed(go, 300); }
        });
        printWeb = pw;
        root.addView(pw, 0, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        Toast.makeText(this, "PDF तैयार हो रही है…", Toast.LENGTH_SHORT).show();
        pw.loadDataWithBaseURL(BASE, html, "text/html", "UTF-8", null);
        pw.postDelayed(go, 8000);   // onPageFinished न आए तो भी 8 सेकंड में Print खुले
    }

    private void waitFonts(final WebView pw, final String job, final int n) {
        pw.evaluateJavascript("document.fonts?document.fonts.status:'loaded'", v -> {
            if ((v != null && v.contains("loaded")) || n > 20) pw.postDelayed(() -> openPrint(pw, job), 250);
            else pw.postDelayed(() -> waitFonts(pw, job, n + 1), 150);
        });
    }

    private void openPrint(WebView pw, String job) {
        try {
            PrintManager pm = (PrintManager) getSystemService(PRINT_SERVICE);
            PrintAttributes a = new PrintAttributes.Builder()
                    .setMediaSize(PrintAttributes.MediaSize.ISO_A4)
                    .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
                    .build();
            pm.print(job, pw.createPrintDocumentAdapter(job), a);
        } catch (Exception e) {
            Toast.makeText(this, "प्रिंट नहीं खुला: " + e.getMessage(), Toast.LENGTH_LONG).show();
        }
    }

    // ---------- JS पुल ----------
    private class Bridge {
        @JavascriptInterface
        public void printHtml(String html, String job) {
            final String j = (job == null || job.trim().isEmpty()) ? "ALFA प्रश्न-पत्र" : job.trim();
            runOnUiThread(() -> startPrint(html, j));
        }

        /** बैकअप/CSV → Download/ALFA प्रश्न-पत्र (share=true हो तो साथ में भेजने की सूची भी) */
        @JavascriptInterface
        public void saveFile(String cbId, String name, String mime, String content, boolean share) {
            io.execute(() -> {
                try {
                    byte[] bom = mime.startsWith("text/csv") ? new byte[]{(byte) 0xEF, (byte) 0xBB, (byte) 0xBF} : new byte[0];
                    byte[] body = content.getBytes(StandardCharsets.UTF_8);
                    if (Build.VERSION.SDK_INT < 29) {   // पुराने फ़ोन: केवल शेयर
                        File d = new File(getCacheDir(), "share");
                        if (!d.exists()) d.mkdirs();
                        File f = new File(d, name);
                        try (FileOutputStream o = new FileOutputStream(f)) { o.write(bom); o.write(body); }
                        Uri su = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                        runOnUiThread(() -> shareUri(su, mime));
                        JSONObject r = ok(); r.put("path", name); cb(cbId, r); return;
                    }
                    ContentResolver cr = getContentResolver();
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
                    v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
                    v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/" + DIR);
                    v.put(MediaStore.MediaColumns.IS_PENDING, 1);
                    Uri u = cr.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
                    if (u == null) { cb(cbId, err("SAVE", "फ़ाइल नहीं बनी")); return; }
                    try (OutputStream o = cr.openOutputStream(u)) { o.write(bom); o.write(body); }
                    ContentValues done = new ContentValues();
                    done.put(MediaStore.MediaColumns.IS_PENDING, 0);
                    cr.update(u, done, null, null);
                    JSONObject r = ok();
                    r.put("path", "Download/" + DIR + "/" + name);
                    cb(cbId, r);
                    if (share) runOnUiThread(() -> shareUri(u, mime));
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void shareText(String text) {
            runOnUiThread(() -> {
                Intent i = new Intent(Intent.ACTION_SEND);
                i.setType("text/plain");
                i.putExtra(Intent.EXTRA_TEXT, text);
                startActivity(Intent.createChooser(i, "भेजें"));
            });
        }

        @JavascriptInterface
        public void toast(String text) { runOnUiThread(() -> Toast.makeText(MainActivity.this, text, Toast.LENGTH_SHORT).show()); }

        @JavascriptInterface
        public String info() {
            try {
                JSONObject o = ok();
                o.put("version", getPackageManager().getPackageInfo(getPackageName(), 0).versionName);
                o.put("sdk", Build.VERSION.SDK_INT);
                return o.toString();
            } catch (Exception e) { return "{}"; }
        }

        @JavascriptInterface
        public void setBars(String color, boolean light) {
            runOnUiThread(() -> {
                Window w = getWindow();
                w.setStatusBarColor(Color.parseColor(color));
                View d = w.getDecorView();
                int f = d.getSystemUiVisibility();
                f = light ? (f | View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR) : (f & ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
                d.setSystemUiVisibility(f);
            });
        }
    }

    private void shareUri(Uri u, String mime) {
        Intent i = new Intent(Intent.ACTION_SEND);
        i.setType(mime);
        i.putExtra(Intent.EXTRA_STREAM, u);
        i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        startActivity(Intent.createChooser(i, "फ़ाइल भेजें"));
    }
}
