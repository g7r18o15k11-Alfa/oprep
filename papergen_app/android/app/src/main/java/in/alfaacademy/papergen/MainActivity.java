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
import android.os.CancellationSignal;
import android.os.ParcelFileDescriptor;
import android.print.PageRange;
import android.print.PdfWriter;
import android.print.PrintAttributes;
import android.print.PrintDocumentAdapter;
import android.print.PrintDocumentInfo;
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
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ALFA स्टडी मटेरियल जनरेटर: पूरा UI और प्रश्न-बैंक assets/www (HTML/JS/JSON) में; v1.5 से प्रश्न-बैंक Hosting से (/cloud/), APK की प्रति ऑफ़लाइन fallback।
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
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true);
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
                WebResourceResponse c = cloud(r.getUrl(), r.getMethod());     // v1.5: /cloud/<फ़ाइल> → Hosting
                if (c != null) return c;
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

    /**
     * v1.5 क्लाउड-डेटा: https://appassets.androidplatform.net/cloud/<फ़ाइल> को Firebase Hosting
     * (oprep-packs.web.app/papergen/<फ़ाइल>) से लाकर उसी origin पर देना — WebView में CORS नहीं लगता।
     * केवल सादे फ़ाइल-नाम (अक्षर/अंक . _ -), केवल GET; इंटरनेट न हो तो 504 (तब JS फ़ोन में सहेजा सेट या APK की प्रति लेता है)।
     * sha256 की जाँच JS (cloud.js) करता है।
     */
    private static final String CLOUD = "https://oprep-packs.web.app/papergen/";
    private WebResourceResponse cloud(Uri u, String method) {
        if (u == null || !HOST.equals(u.getHost())) return null;
        String path = u.getPath();
        if (path == null || !path.startsWith("/cloud/")) return null;
        String name = path.substring(7);
        java.util.Map<String, String> h = new java.util.HashMap<>();
        h.put("Cache-Control", "no-store");
        if (!"GET".equalsIgnoreCase(method)) return new WebResourceResponse("text/plain", "utf-8", 405, "Method Not Allowed", h, new java.io.ByteArrayInputStream(new byte[0]));
        if (!name.matches("[A-Za-z0-9_.-]{1,80}") || name.contains("..")) return new WebResourceResponse("text/plain", "utf-8", 400, "Bad Request", h, new java.io.ByteArrayInputStream(new byte[0]));
        try {
            java.net.HttpURLConnection c = (java.net.HttpURLConnection) new java.net.URL(CLOUD + name).openConnection();
            c.setConnectTimeout(8000); c.setReadTimeout(60000); c.setUseCaches(false);
            c.setRequestProperty("Cache-Control", "no-cache");
            int code = c.getResponseCode();
            if (code != 200) { c.disconnect(); int sc = (code >= 400 && code <= 599) ? code : 502;   // WebResourceResponse 3xx स्वीकार नहीं करता
                return new WebResourceResponse("text/plain", "utf-8", sc, "Upstream " + code, h, new java.io.ByteArrayInputStream(new byte[0])); }
            String mime = name.endsWith(".json") ? "application/json" : "application/octet-stream";
            return new WebResourceResponse(mime, null, 200, "OK", h, c.getInputStream());
        } catch (Exception e) {
            return new WebResourceResponse("text/plain", "utf-8", 504, "Offline", h, new java.io.ByteArrayInputStream(new byte[0]));
        }
    }

    /**
     * v1.9 AI रिले: सर्वर का पता बदलता रहता है, इसलिए Drive की छोटी सार्वजनिक फ़ाइल {"url" या "base": …} से पढ़ा जाता है (याद रखा, न मिले तो एक बार दोबारा)।
     * केवल https और केवल *.trycloudflare.com / *.alfaacademy.in; रास्ता हमेशा /papergen/teach।
     */
    private static final String RELAY_PTR = "https://drive.google.com/uc?export=download&id=1tDhF_uVjeLapsO3luTqmIPKyO-n_yT6f";
    private volatile String relayUrl;

    private static String readText(InputStream in, int max) throws Exception {
        if (in == null) return "";
        java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream();
        try (InputStream i = in) {
            byte[] b = new byte[16384]; int n;
            while ((n = i.read(b)) > 0) { o.write(b, 0, n); if (o.size() > max) throw new Exception("too big"); }
        }
        return o.toString("UTF-8");
    }

    private String findRelay() throws Exception {
        java.net.HttpURLConnection c = (java.net.HttpURLConnection) new java.net.URL(RELAY_PTR).openConnection();
        try {
            c.setConnectTimeout(10000); c.setReadTimeout(15000); c.setUseCaches(false);
            if (c.getResponseCode() != 200) return null;
            JSONObject j = new JSONObject(readText(c.getInputStream(), 8192));
            Uri u = Uri.parse(j.optString("url", j.optString("base", "")));     // "base" में /ait/v1 भी रहता है; नीचे केवल host लिया जाता है
            String h = u.getHost() == null ? "" : u.getHost();
            boolean okHost = h.endsWith(".trycloudflare.com") || h.endsWith(".alfaacademy.in");
            return "https".equals(u.getScheme()) && okHost ? "https://" + h : null;
        } finally { c.disconnect(); }
    }

    private JSONObject teachCall(byte[] body) throws Exception {
        for (int k = 0; k < 2; k++) {
            boolean known = relayUrl != null;
            if (!known) relayUrl = findRelay();
            if (relayUrl == null) return err("NO_RELAY", "AI सर्वर का पता नहीं मिला");
            java.net.HttpURLConnection c = null;
            try {
                c = (java.net.HttpURLConnection) new java.net.URL(relayUrl + "/papergen/teach").openConnection();
                c.setConnectTimeout(10000); c.setReadTimeout(90000); c.setUseCaches(false);
                c.setInstanceFollowRedirects(false);
                c.setRequestMethod("POST"); c.setDoOutput(true);
                c.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                c.setFixedLengthStreamingMode(body.length);
                try (OutputStream o = c.getOutputStream()) { o.write(body); }
                int st = c.getResponseCode();
                if (known && (st == 404 || st == 502 || st == 530)) { relayUrl = null; continue; }   // पता बदल गया
                JSONObject r = ok();
                r.put("status", st); r.put("body", readText(st < 400 ? c.getInputStream() : c.getErrorStream(), 1 << 20));
                return r;
            } catch (java.io.IOException e) {
                relayUrl = null;
                if (!known) return err("NET", e.getClass().getSimpleName());
            } finally { if (c != null) c.disconnect(); }
        }
        return err("NET", "AI सर्वर से जवाब नहीं आया");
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
    private void startPrint(final String html, final String job) { startRender(html, job, null); }

    /** pdfCb == null → Android Print-स्क्रीन; नहीं तो सीधे PDF फ़ाइल (Download में) और JS को कॉलबैक */
    private void startRender(final String html, final String job, final String pdfCb) {
        if (printWeb != null) { root.removeView(printWeb); printWeb.destroy(); printWeb = null; }
        final WebView pw = new WebView(this);
        pw.getSettings().setJavaScriptEnabled(true);
        pw.getSettings().setAllowFileAccess(false);
        pw.getSettings().setTextZoom(100);
        final boolean[] started = {false};
        final Runnable go = () -> { if (started[0]) return; started[0] = true; waitFonts(pw, job, pdfCb, 0); };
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
        if (pdfCb == null) Toast.makeText(this, "PDF तैयार हो रही है…", Toast.LENGTH_SHORT).show();
        pw.loadDataWithBaseURL(BASE, html, "text/html", "UTF-8", null);
        pw.postDelayed(go, 8000);   // onPageFinished न आए तो भी 8 सेकंड में Print खुले
    }

    private void waitFonts(final WebView pw, final String job, final String pdfCb, final int n) {
        pw.evaluateJavascript("document.fonts?document.fonts.status:'loaded'", v -> {
            if ((v != null && v.contains("loaded")) || n > 20) pw.postDelayed(() -> { if (pdfCb == null) openPrint(pw, job); else writePdf(pw, job, pdfCb); }, 400);
            else pw.postDelayed(() -> waitFonts(pw, job, pdfCb, n + 1), 150);
        });
    }

    /** v1.6: स्टडी-नोट PDF मोबाइल-पन्ने (400×711 pt = 5556×9875 mils) पर; बाकी सब A4 */
    private static final PrintAttributes.MediaSize MOBILE = new PrintAttributes.MediaSize("ALFA_MOBILE", "ALFA Mobile 400x711pt", 5556, 9875);
    private PrintAttributes.MediaSize pdfMedia = PrintAttributes.MediaSize.ISO_A4;

    private PrintAttributes a4() {
        return new PrintAttributes.Builder()
                .setMediaSize(pdfMedia)
                .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
                .setResolution(new PrintAttributes.Resolution("pdf", "pdf", 600, 600))
                .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
                .build();
    }

    /** WebView → PDF फ़ाइल (cache/pdf) → Download/ALFA प्रश्न-पत्र में प्रति → JS को {ok,path,file} */
    private void writePdf(final WebView pw, final String job, final String cbId) {
        final String name = job + ".pdf";
        final File dir = new File(getCacheDir(), "pdf");
        if (!dir.exists()) dir.mkdirs();
        File[] old = dir.listFiles();
        if (old != null) for (File f : old) if (System.currentTimeMillis() - f.lastModified() > 86400000L) f.delete();
        final File out = new File(dir, name);
        final PrintDocumentAdapter ad;
        try { ad = pw.createPrintDocumentAdapter(job); }
        catch (Throwable e) { cb(cbId, err("ADAPTER", e.getMessage())); return; }
        try {
            PdfWriter.write(ad, a4(), out, (ok, msg) -> {
                if (!ok || out.length() < 800) { cb(cbId, err("WRITE", ok ? "PDF ख़ाली बनी" : msg)); return; }
                io.execute(() -> {
                    String shown = "ऐप के भीतर";
                    try { shown = copyToDownloads(out, name); } catch (Throwable ignored) {}
                    try {
                        JSONObject r = ok();
                        r.put("path", shown); r.put("file", out.getAbsolutePath()); r.put("kb", out.length() / 1024);
                        cb(cbId, r);
                    } catch (Exception ignored) {}
                });
            });
        } catch (Throwable e) { cb(cbId, err("WRITER", e.getClass().getSimpleName() + ": " + e.getMessage())); }
    }

    private String copyToDownloads(File src, String name) throws Exception { return copyToDownloads(src, name, "application/pdf"); }

    private String copyToDownloads(File src, String name, String mime) throws Exception {
        if (Build.VERSION.SDK_INT < 29) return "ऐप के भीतर";
        ContentResolver cr = getContentResolver();
        ContentValues v = new ContentValues();
        v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
        v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
        v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/" + DIR);
        v.put(MediaStore.MediaColumns.IS_PENDING, 1);
        Uri u = cr.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
        if (u == null) throw new Exception("insert");
        try (OutputStream o = cr.openOutputStream(u); InputStream i = new FileInputStream(src)) {
            byte[] b = new byte[65536]; int n; while ((n = i.read(b)) > 0) o.write(b, 0, n);
        }
        ContentValues d = new ContentValues(); d.put(MediaStore.MediaColumns.IS_PENDING, 0); cr.update(u, d, null, null);
        return "Download/" + DIR + "/" + name;
    }

    private File pdfFile(String path) { return cacheFile(path, "pdf"); }

    /** path केवल तभी मान्य जब वह ऐप के cache/<dirs> में से किसी के भीतर की मौजूद फ़ाइल हो */
    private File cacheFile(String path, String... dirs) {
        File f = new File(path == null ? "" : path);
        for (String d : dirs) {
            File dir = new File(getCacheDir(), d);
            try { if (f.getCanonicalPath().startsWith(dir.getCanonicalPath() + File.separator)) return f.isFile() ? f : null; } catch (Exception e) { return null; }
        }
        return null;
    }

    private static final String DOCX = "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
    private static String mimeOf(String name, String mime) {
        if (mime != null && !mime.trim().isEmpty()) return mime.trim();
        String n = name.toLowerCase(java.util.Locale.ROOT);
        return n.endsWith(".pdf") ? "application/pdf" : n.endsWith(".docx") ? DOCX : n.endsWith(".txt") ? "text/plain"
                : n.endsWith(".csv") ? "text/csv" : n.endsWith(".json") ? "application/json" : "application/octet-stream";
    }

    /**
     * v1.8: saveFile / saveFileB64 का साझा काम (io-धागे पर)। फ़ाइल पहले cache/share में (ताकि fileAction से खोल/भेज सकें),
     * फिर Download/ALFA प्रश्न-पत्र में प्रति। Android 8–9 (SDK<29) पर Download की जगह सीधे "भेजें" सूची खुलती है।
     * जवाब: {ok:true, path, file, kb} या {ok:false, code, msg}
     */
    private void store(String cbId, String name, String mime, byte[] bom, byte[] body, boolean share) throws Exception {
        String nm = name == null ? "" : name.trim().replaceAll("[\\\\/:*?\"<>|\\p{Cntrl}]", " ");
        if (nm.isEmpty() || nm.startsWith(".")) nm = "ALFA" + nm;
        final String mt = mimeOf(nm, mime);
        File dir = new File(getCacheDir(), "share");
        if (!dir.exists()) dir.mkdirs();
        File[] old = dir.listFiles();
        if (old != null) for (File x : old) if (System.currentTimeMillis() - x.lastModified() > 86400000L) x.delete();
        final File f = new File(dir, nm);
        try (FileOutputStream o = new FileOutputStream(f)) { o.write(bom); o.write(body); }
        boolean legacy = Build.VERSION.SDK_INT < 29;   // पुराने फ़ोन: केवल शेयर
        String shown = legacy ? nm : copyToDownloads(f, nm, mt);
        JSONObject r = ok();
        r.put("path", shown); r.put("file", f.getAbsolutePath()); r.put("kb", Math.max(1, (f.length() + 512) / 1024));
        cb(cbId, r);
        if (share || legacy) runOnUiThread(() -> shareUri(FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f), mt));
    }

    /** बनी हुई PDF को Android Print-स्क्रीन पर भेजना (प्रिंटर / "PDF के रूप में सहेजें") */
    private void printPdfFile(final File f) {
        try {
            PrintManager pm = (PrintManager) getSystemService(PRINT_SERVICE);
            final String nm = f.getName();
            pm.print(nm.replaceAll("\\.pdf$", ""), new PrintDocumentAdapter() {
                @Override
                public void onLayout(PrintAttributes o, PrintAttributes n, CancellationSignal c, LayoutResultCallback cb, Bundle x) {
                    if (c.isCanceled()) { cb.onLayoutCancelled(); return; }
                    cb.onLayoutFinished(new PrintDocumentInfo.Builder(nm).setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(), true);
                }
                @Override
                public void onWrite(PageRange[] pages, ParcelFileDescriptor dest, CancellationSignal c, WriteResultCallback cb) {
                    try (InputStream i = new FileInputStream(f); OutputStream o = new FileOutputStream(dest.getFileDescriptor())) {
                        byte[] b = new byte[65536]; int n; while ((n = i.read(b)) > 0) o.write(b, 0, n);
                        cb.onWriteFinished(new PageRange[]{PageRange.ALL_PAGES});
                    } catch (Exception e) { cb.onWriteFailed(e.getMessage()); }
                }
            }, a4());
        } catch (Exception e) { Toast.makeText(this, "प्रिंट नहीं खुला: " + e.getMessage(), Toast.LENGTH_LONG).show(); }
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
        /** मुख्य रास्ता: सीधे PDF बनाना (Print-स्क्रीन पर निर्भर नहीं) */
        @JavascriptInterface
        public void makePdf(String cbId, String html, String job) {
            final String j = (job == null || job.trim().isEmpty()) ? "ALFA प्रश्न-पत्र" : job.trim().replaceAll("[\\\\/:*?\"<>|]", " ");
            runOnUiThread(() -> { pdfMedia = PrintAttributes.MediaSize.ISO_A4; startRender(html, j, cbId); });
        }

        /** v1.6: APK में रखी तैयार PDF (assets/www/<path>) → cache/pdf + Download प्रति → {ok,file,path,kb}; फिर pdfAction */
        @JavascriptInterface
        public void openAsset(String cbId, String path, String name) {
            io.execute(() -> {
                try {
                    if (path == null || path.contains("..") || !path.matches("[A-Za-z0-9_/.\\-]+\\.pdf")) { cb(cbId, err("PATH", "ग़लत पथ")); return; }
                    String nm = (name == null || name.trim().isEmpty()) ? new File(path).getName() : name.trim().replaceAll("[\\\\/:*?\"<>|]", " ");
                    if (!nm.endsWith(".pdf")) nm += ".pdf";
                    File dir = new File(getCacheDir(), "pdf"); if (!dir.exists()) dir.mkdirs();
                    File out = new File(dir, nm);
                    try (InputStream i = getAssets().open("www/" + path); OutputStream o = new FileOutputStream(out)) {
                        byte[] b = new byte[65536]; int k; while ((k = i.read(b)) > 0) o.write(b, 0, k);
                    }
                    String shown = "ऐप के भीतर";
                    try { shown = copyToDownloads(out, nm); } catch (Throwable ignored) {}
                    JSONObject r = ok(); r.put("path", shown); r.put("file", out.getAbsolutePath()); r.put("kb", out.length() / 1024);
                    cb(cbId, r);
                } catch (Throwable e) { cb(cbId, err("ASSET", e.getMessage())); }
            });
        }

        /** v1.6: वही, पर मोबाइल-पन्ना (स्टडी-नोट / वन-लाइनर / MCQ PDF) */
        @JavascriptInterface
        public void makePdfMobile(String cbId, String html, String job) {
            final String j = (job == null || job.trim().isEmpty()) ? "ALFA Study" : job.trim().replaceAll("[\\\\/:*?\"<>|]", " ");
            runOnUiThread(() -> { pdfMedia = MOBILE; startRender(html, j, cbId); });
        }

        /** action: open (PDF देखने वाले ऐप में) · share (WhatsApp आदि) · print (प्रिंटर) */
        @JavascriptInterface
        public void pdfAction(String path, String action) {
            runOnUiThread(() -> {
                File f = pdfFile(path);
                if (f == null) { Toast.makeText(MainActivity.this, "PDF नहीं मिली — दोबारा बनाएँ", Toast.LENGTH_LONG).show(); return; }
                if ("print".equals(action)) { printPdfFile(f); return; }
                Uri u = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                if ("share".equals(action)) { shareUri(u, "application/pdf"); return; }
                Intent i = new Intent(Intent.ACTION_VIEW);
                i.setDataAndType(u, "application/pdf");
                i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                try { startActivity(Intent.createChooser(i, "PDF खोलें")); }
                catch (ActivityNotFoundException e) { Toast.makeText(MainActivity.this, "PDF खोलने वाला ऐप नहीं मिला — “प्रिंट” से खोलें", Toast.LENGTH_LONG).show(); printPdfFile(f); }
            });
        }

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
                    store(cbId, name, mime, bom, body, share);
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        /** v1.9: चुने हुए तथ्य → अकादमी का AI रिले (मुफ़्त Gemini) → {ok, status, body}। पता JS से नहीं आता; चाबी ऐप में नहीं है। */
        @JavascriptInterface
        public void teach(String cbId, String json) {
            new Thread(() -> {
                try {
                    byte[] body = json == null ? new byte[0] : json.getBytes(StandardCharsets.UTF_8);
                    if (body.length < 2 || body.length > 65536) { cb(cbId, err("SIZE", "अनुरोध का आकार ग़लत")); return; }
                    cb(cbId, teachCall(body));
                } catch (Throwable e) { cb(cbId, err("NET", e.getClass().getSimpleName())); }
            }).start();
        }

        /** v1.8: द्विआधारी फ़ाइल (Word .docx) base64 से; जवाब saveFile जैसा {ok,path,file,kb} */
        @JavascriptInterface
        public void saveFileB64(String cbId, String name, String mime, String base64, boolean share) {
            io.execute(() -> {
                try {
                    byte[] body = android.util.Base64.decode(base64 == null ? "" : base64, android.util.Base64.DEFAULT);
                    if (body.length == 0) { cb(cbId, err("EMPTY", "फ़ाइल ख़ाली है")); return; }
                    store(cbId, name, mime, new byte[0], body, share);
                } catch (Throwable e) { cb(cbId, err("ERROR", e.getMessage())); }   // बहुत बड़ी फ़ाइल पर OutOfMemoryError भी
            });
        }

        /** v1.8: saveFile/saveFileB64/makePdf से मिली `file` पर काम। action: open · share · print (केवल PDF)। mime ख़ाली हो तो नाम से */
        @JavascriptInterface
        public void fileAction(String path, String action, String mime) {
            runOnUiThread(() -> {
                File f = cacheFile(path, "share", "pdf");
                if (f == null) { Toast.makeText(MainActivity.this, "फ़ाइल नहीं मिली, दोबारा बनाएँ", Toast.LENGTH_LONG).show(); return; }
                String mt = mimeOf(f.getName(), mime);
                if ("print".equals(action)) {
                    if (f.getName().toLowerCase(java.util.Locale.ROOT).endsWith(".pdf")) printPdfFile(f);
                    else Toast.makeText(MainActivity.this, "प्रिंट केवल PDF का होता है", Toast.LENGTH_LONG).show();
                    return;
                }
                Uri u = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                if ("share".equals(action)) { shareUri(u, mt); return; }
                Intent i = new Intent(Intent.ACTION_VIEW);
                i.setDataAndType(u, mt);
                i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                try { startActivity(i); }   // chooser नहीं: ऐप न होने पर तभी ActivityNotFoundException मिलता है
                catch (ActivityNotFoundException e) {
                    Toast.makeText(MainActivity.this, "यह फ़ाइल खोलने वाला ऐप नहीं मिला, किसी ऐप में भेजिए", Toast.LENGTH_LONG).show();
                    shareUri(u, mt);
                }
            });
        }

        /** v1.8: बाहरी ब्राउज़र/ऐप में लिंक खोलना। केवल https://; बाकी (http, intent:, file: …) पर false */
        @JavascriptInterface
        public boolean openUrl(String url) {
            if (url == null) return false;
            final Uri u = Uri.parse(url.trim());
            if (!"https".equalsIgnoreCase(u.getScheme()) || u.getHost() == null || u.getHost().isEmpty()) return false;
            runOnUiThread(() -> openExternal(u.toString()));
            return true;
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
