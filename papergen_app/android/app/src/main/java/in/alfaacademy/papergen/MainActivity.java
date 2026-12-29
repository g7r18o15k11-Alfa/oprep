package in.alfaacademy.papergen;

import android.Manifest;
import android.accounts.AccountManager;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.content.ActivityNotFoundException;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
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

import com.google.android.gms.auth.GoogleAuthException;
import com.google.android.gms.auth.UserRecoverableAuthException;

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
    private static final int RC_FILE = 24, RC_AUTH = 21, RC_PICK = 22, RP_CAM = 14;
    private PermissionRequest pendingCamReq;

    private WebView web;
    private FrameLayout root;
    private WebView printWeb;          // छपाई चलने तक संदर्भ बना रहे
    private WebViewAssetLoader loader;
    private final ExecutorService io = Executors.newSingleThreadExecutor();
    private ValueCallback<Uri[]> fileCb;
    private final ExecutorService authIo = Executors.newSingleThreadExecutor();   // token अलग धागे पर, ताकि PDF/वीडियो का लंबा काम उसे न रोके
    private String pendingPickCb, pendingAuthCb, pendingAuthEmail;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true);
        web = new WebView(this);
        applyLook(look());                    // v2.5: पिछली चुनी थीम खुलते ही, सफ़ेद झपक के बिना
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
                    boolean img = false;                                   // <input accept="image/*"> → गैलरी
                    String[] at = p == null ? null : p.getAcceptTypes();
                    if (at != null) for (String t : at) if (t != null && t.startsWith("image/")) img = true;
                    i.setType(img ? "image/*" : "*/*");
                    startActivityForResult(Intent.createChooser(i, img ? tr("फ़ोटो चुनें", "Choose photo") : tr("फ़ाइल चुनें", "Choose file")), RC_FILE);
                } catch (Exception e) { fileCb = null; return false; }
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");
        web.loadUrl(BASE + "index.html");
    }

    // ---------- v2.5: ऐप की थीम और भाषा (चुनाव JS में, ui/look.js; यहाँ केवल पट्टियाँ, पृष्ठभूमि और सूचनाएँ) ----------
    private volatile boolean en;                                                 // सूचनाएँ English में
    private String tr(String hi, String eng) { return en ? eng : hi; }
    private SharedPreferences look() { return getSharedPreferences("look", MODE_PRIVATE); }
    private static int col(SharedPreferences p, String k, String def) {
        try { return Color.parseColor(p.getString(k, def)); } catch (Exception e) { return Color.parseColor(def); }
    }
    private void applyLook(SharedPreferences p) {
        en = "en".equals(p.getString("lang", "hi"));
        int bg = col(p, "bg", "#F2F4F9"); boolean dark = p.getBoolean("dark", false);
        Window w = getWindow();
        w.setBackgroundDrawable(new ColorDrawable(bg));
        web.setBackgroundColor(bg);
        w.setStatusBarColor(col(p, "bar", "#0A1F4B"));
        w.setNavigationBarColor(col(p, "nav", "#FFFFFF"));
        View d = w.getDecorView();                                               // ऊपर की पट्टी हर थीम में गहरी; नीचे के निशान लाइट में गहरे
        int f = d.getSystemUiVisibility() & ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
        d.setSystemUiVisibility(dark ? (f & ~View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR) : (f | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR));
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

    // ---------- v2.0: फ़ोन की अपनी आवाज़ (TextToSpeech) और VM पर वीडियो/ऑडियो का काम ----------
    private android.speech.tts.TextToSpeech tts;
    private volatile boolean jobStop;
    private final java.util.Map<String, java.util.concurrent.CountDownLatch> ttsWait = new java.util.concurrent.ConcurrentHashMap<>();
    private final java.util.Set<String> ttsBad = java.util.concurrent.ConcurrentHashMap.newKeySet();
    private static final java.util.Locale HI = new java.util.Locale("hi", "IN");

    private interface TtsUse { void run(android.speech.tts.TextToSpeech t); }
    /** इंजन एक ही बार खुलता है; न खुले तो null */
    private void withTts(final TtsUse use) {
        runOnUiThread(() -> {
            if (tts != null) { use.run(tts); return; }
            final android.speech.tts.TextToSpeech[] h = new android.speech.tts.TextToSpeech[1];
            h[0] = new android.speech.tts.TextToSpeech(this, st -> runOnUiThread(() -> {
                if (st != android.speech.tts.TextToSpeech.SUCCESS || h[0] == null) { use.run(null); return; }
                tts = h[0];
                tts.setOnUtteranceProgressListener(new android.speech.tts.UtteranceProgressListener() {
                    @Override public void onStart(String id) { }
                    @Override public void onDone(String id) { end(id, false); }
                    @Override @SuppressWarnings("deprecation") public void onError(String id) { end(id, true); }
                    @Override public void onError(String id, int code) { end(id, true); }
                    private void end(String id, boolean bad) { if (bad) ttsBad.add(id); java.util.concurrent.CountDownLatch l = ttsWait.remove(id); if (l != null) l.countDown(); }
                });
                use.run(tts);
            }));
        });
    }
    private static java.util.List<android.speech.tts.Voice> hindi(android.speech.tts.TextToSpeech t) {
        java.util.List<android.speech.tts.Voice> out = new java.util.ArrayList<>();
        try { for (android.speech.tts.Voice v : t.getVoices()) if ("hi".equals(v.getLocale().getLanguage()) && !v.getFeatures().contains(android.speech.tts.TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)) out.add(v); } catch (Exception ignored) {}
        java.util.Collections.sort(out, (a, z) -> a.isNetworkConnectionRequired() != z.isNetworkConnectionRequired() ? (a.isNetworkConnectionRequired() ? 1 : -1) : z.getQuality() != a.getQuality() ? z.getQuality() - a.getQuality() : a.getName().compareTo(z.getName()));
        return out;
    }
    /** चुनी आवाज़ और गति लगाना; हिंदी न हो तो false */
    private static boolean setVoice(android.speech.tts.TextToSpeech t, String name, float rate) {
        boolean ok = t.setLanguage(HI) >= android.speech.tts.TextToSpeech.LANG_AVAILABLE;
        for (android.speech.tts.Voice v : hindi(t)) if (v.getName().equals(name)) { t.setVoice(v); ok = true; break; }
        t.setSpeechRate(Math.max(.6f, Math.min(1.4f, rate))); return ok;
    }

    private File jobDir() { return new File(getCacheDir(), "job"); }
    private static void wipe(File f) { File[] l = f.listFiles(); if (l != null) for (File x : l) wipe(x); f.delete(); }
    /** लंबे काम की प्रगति: window.__job({k, done, n}) */
    private void tell(String k, long done, long n) {
        final String js = "window.__job&&window.__job({k:'" + k + "',done:" + done + ",n:" + n + "})";
        runOnUiThread(() -> { if (web != null) web.evaluateJavascript(js, null); });
    }
    private void awake(final boolean on) {
        runOnUiThread(() -> { if (on) getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); else getWindow().clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); });
    }

    private static int le(byte[] b, int o, int n) { int v = 0; for (int i = 0; i < n; i++) v |= (b[o + i] & 255) << (8 * i); return v; }
    /** 16-bit mono WAV → 8-bit µ-law WAV (आधा आकार); कोई और रूप हो तो वैसा ही */
    static byte[] ulaw(byte[] w) {
        int p = 12, rate = 0, ds = -1, dn = 0;
        while (p + 8 <= w.length) {
            String id = new String(w, p, 4, StandardCharsets.US_ASCII); int n = le(w, p + 4, 4); if (n < 0 || p + 8 + (long) n > w.length) n = w.length - p - 8;
            if ("fmt ".equals(id)) { if (le(w, p + 8, 2) != 1 || le(w, p + 10, 2) != 1 || le(w, p + 22, 2) != 16) return w; rate = le(w, p + 12, 4); }
            else if ("data".equals(id)) { ds = p + 8; dn = n; break; }
            p += 8 + n + (n & 1);
        }
        if (ds < 0 || rate == 0) return w;
        int m = dn / 2; java.nio.ByteBuffer o = java.nio.ByteBuffer.allocate(58 + m + (m & 1)).order(java.nio.ByteOrder.LITTLE_ENDIAN);
        o.put("RIFF".getBytes(StandardCharsets.US_ASCII)).putInt(50 + m + (m & 1)).put("WAVEfmt ".getBytes(StandardCharsets.US_ASCII)).putInt(18).putShort((short) 7).putShort((short) 1).putInt(rate).putInt(rate).putShort((short) 1).putShort((short) 8).putShort((short) 0);
        o.put("fact".getBytes(StandardCharsets.US_ASCII)).putInt(4).putInt(m).put("data".getBytes(StandardCharsets.US_ASCII)).putInt(m);
        for (int i = 0; i < m; i++) {
            int x = (short) le(w, ds + 2 * i, 2), sg = x < 0 ? 0x80 : 0; x = Math.min(Math.abs(x), 32635) + 132; int e = 7; for (int k = 0x4000; (x & k) == 0 && e > 0; e--, k >>= 1) { }
            o.put((byte) ~(sg | (e << 4) | ((x >> (e + 3)) & 15)));
        }
        return o.array();
    }
    private static byte[] bytes(File f) throws Exception {
        byte[] b = new byte[(int) f.length()]; int o = 0, n; try (InputStream i = new FileInputStream(f)) { while (o < b.length && (n = i.read(b, o, b.length - o)) > 0) o += n; } return b;
    }
    private static final long JOB_MAX = 94L * 1000 * 1000;                     // Cloudflare की सीमा 100 MB
    /** cache/job के deck.pptx, say.json, job.json, audio/*.wav → एक zip (बिना दबाए; बड़ी आवाज़ हो तो µ-law) */
    private File jobZip() throws Exception {
        File d = jobDir(), out = new File(getCacheDir(), "job.zip"); File[] top = d.listFiles(), au = new File(d, "audio").listFiles(); long sum = 0;
        java.util.List<File> all = new java.util.ArrayList<>();
        if (top != null) for (File f : top) if (f.isFile()) { all.add(f); sum += f.length(); }
        if (au != null) for (File f : au) { all.add(f); sum += f.length(); }
        boolean small = sum > 60L * 1000 * 1000;
        try (java.util.zip.ZipOutputStream z = new java.util.zip.ZipOutputStream(new java.io.BufferedOutputStream(new FileOutputStream(out)))) {
            z.setLevel(1);
            for (File f : all) {
                boolean wav = f.getName().endsWith(".wav"); byte[] b = bytes(f); if (wav && small) b = ulaw(b);
                z.putNextEntry(new java.util.zip.ZipEntry((wav ? "audio/" : "") + f.getName())); z.write(b); z.closeEntry();
            }
        }
        return out;
    }

    /** रिले पर एक अनुरोध; पता बदल गया हो तो एक बार दोबारा। body == null → GET (post हो तो ख़ाली POST) */
    private java.net.HttpURLConnection vm(String path, File body, String code, boolean post, boolean retry) throws Exception {
        if (relayUrl == null || retry) relayUrl = findRelay();
        if (relayUrl == null) throw new java.io.IOException("NO_RELAY");
        java.net.HttpURLConnection c = (java.net.HttpURLConnection) new java.net.URL(relayUrl + path).openConnection();
        c.setConnectTimeout(15000); c.setReadTimeout(120000); c.setUseCaches(false); c.setInstanceFollowRedirects(false);
        if (code != null && !code.isEmpty()) c.setRequestProperty("X-Video-Code", code);
        if (body != null) {
            c.setRequestMethod("POST"); c.setDoOutput(true); c.setRequestProperty("Content-Type", "application/zip"); c.setFixedLengthStreamingMode(body.length());
            long n = 0, all = body.length(), last = 0;
            try (OutputStream o = c.getOutputStream(); InputStream i = new FileInputStream(body)) {
                byte[] b = new byte[65536]; int k;
                while ((k = i.read(b)) > 0) { if (jobStop) { c.disconnect(); throw new java.io.IOException("STOP"); } o.write(b, 0, k); n += k; if (n - last > 400000 || n == all) { last = n; tell("send", n, all); } }
            }
        } else if (post) { c.setRequestMethod("POST"); c.setDoOutput(true); c.setFixedLengthStreamingMode(0); c.getOutputStream().close(); }
        return c;
    }
    private static boolean moved(int st) { return st == 404 || st == 502 || st == 503 || st == 530; }
    private static boolean okPath(String p) { return p != null && p.matches("/papergen/video(/[A-Za-z0-9_-]{6,64}(/[a-z0-9]{2,10})?)?"); }

    private JSONObject vmCall(String path, File body, String code, boolean post) throws Exception {
        for (int k = 0; ; k++) {
            boolean known = relayUrl != null; java.net.HttpURLConnection c = null;
            try {
                c = vm(path, body, code, post, k > 0); int st = c.getResponseCode();
                String tx = readText(st < 400 ? c.getInputStream() : c.getErrorStream(), 1 << 20);
                if (moved(st) && known && k == 0 && !tx.startsWith("{")) continue;          // पुराना पता: बीच का सर्वर JSON नहीं देता
                JSONObject r = ok(); r.put("status", st); r.put("body", tx); return r;
            } catch (java.io.IOException e) {
                if (jobStop) return err("STOP", "रोक दिया गया");
                if ("NO_RELAY".equals(e.getMessage())) return err("NO_RELAY", "सर्वर का पता नहीं मिला");
                if (k > 0 || !known) return err("NET", "सर्वर तक नहीं पहुँचे, इंटरनेट देखिए");
            } finally { if (c != null) c.disconnect(); }
        }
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
        io.shutdown(); jobStop = true;
        if (tts != null) { tts.stop(); tts.shutdown(); tts = null; }
        super.onDestroy();
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req == RC_FILE && fileCb != null) {
            Uri u = (res == RESULT_OK && data != null) ? data.getData() : null;
            fileCb.onReceiveValue(u != null ? new Uri[]{u} : null);
            fileCb = null;
        } else if (req == RC_AUTH) {
            String c = pendingAuthCb, e = pendingAuthEmail;
            pendingAuthCb = null;
            boolean d = pendingAuthDrive; pendingAuthDrive = false;
            if (res == RESULT_OK && c != null) { if (d) fetchDrive(c, e, false); else fetchToken(c, e, false); }
            else cb(c, err("CANCELLED", "अनुमति नहीं दी गई"));
        } else if (req == RC_PICK) {
            String c = pendingPickCb;
            pendingPickCb = null;
            String name = (res == RESULT_OK && data != null) ? data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME) : null;
            if (name == null) { cb(c, err("CANCELLED", "खाता नहीं चुना")); return; }
            try { JSONObject o = ok(); o.put("email", name); cb(c, o); } catch (Exception ignored) {}
        }
    }

    // ---------- v2.4: Google खाता (साझा छात्र-शीट) ----------
    private boolean pendingAuthDrive;
    /** v2.8: Drive पढ़ने की अनुमति है या नहीं → {ok}; token कभी पन्ने (JS) तक नहीं जाता */
    private void fetchDrive(final String cbId, final String email, final boolean interactive) {
        authIo.execute(() -> {
            try { Auth.drive(this, email); cb(cbId, ok()); }
            catch (UserRecoverableAuthException ure) {
                Intent i = ure.getIntent();
                if (interactive && i != null) { pendingAuthCb = cbId; pendingAuthEmail = email; pendingAuthDrive = true; runOnUiThread(() -> startActivityForResult(i, RC_AUTH)); }
                else cb(cbId, err("NEED_CONSENT", "अनुमति देनी है"));
            } catch (GoogleAuthException gae) { cb(cbId, err("AUTH", String.valueOf(gae.getMessage())));
            } catch (java.io.IOException ioe) { cb(cbId, err("OFFLINE", String.valueOf(ioe.getMessage())));
            } catch (Exception e) { cb(cbId, err("ERROR", String.valueOf(e.getMessage()))); }
        });
    }

    private static final String PPTX = "application/vnd.openxmlformats-officedocument.presentationml.presentation";
    private static boolean okId(String id) { return id != null && id.matches("[A-Za-z0-9_-]{20,80}"); }
    private File deckDir() { return new File(getFilesDir(), "ppt"); }
    private static void wipeTree(File f) { File[] l = f.listFiles(); if (l != null) for (File x : l) wipeTree(x); f.delete(); }

    /** केवल googleapis.com पर, केवल पढ़ना। 401 पर token एक बार नया */
    private java.net.HttpURLConnection driveOpen(String email, String id) throws Exception {
        for (int k = 0; ; k++) {
            String t = Auth.drive(this, email);
            java.net.HttpURLConnection c = (java.net.HttpURLConnection) new java.net.URL("https://www.googleapis.com/drive/v3/files/" + id + "?alt=media&supportsAllDrives=true").openConnection();
            c.setConnectTimeout(20000); c.setReadTimeout(45000); c.setRequestProperty("Authorization", "Bearer " + t); c.setRequestProperty("Accept-Encoding", "identity");
            int st = c.getResponseCode();
            if (st == 401 && k == 0) { c.disconnect(); Auth.clear(this, t); continue; }
            if (st != 200) {
                String m = ""; try (InputStream i = c.getErrorStream()) { if (i != null) { byte[] b = new byte[4000]; int n = i.read(b); if (n > 0) m = new String(b, 0, n, "UTF-8"); } } catch (Exception ignored) {}
                c.disconnect(); throw new DriveErr("HTTP" + st + (m.contains("accessNotConfigured") || m.contains("SERVICE_DISABLED") ? "_API" : ""));
            }
            return c;
        }
    }
    private static final class DriveErr extends Exception { DriveErr(String m) { super(m); } }
    private JSONObject driveWhy(Throwable e) {
        if (e instanceof DriveErr) return err(e.getMessage(), e.getMessage());
        if (e instanceof UserRecoverableAuthException) return err("NEED_CONSENT", "अनुमति देनी है");
        if (e instanceof GoogleAuthException) return err("AUTH", String.valueOf(e.getMessage()));
        if (e instanceof java.io.IOException) return err("OFFLINE", e.getClass().getSimpleName());
        return err("ERROR", String.valueOf(e.getMessage()));
    }

    private void fetchToken(final String cbId, final String email, final boolean interactive) {
        authIo.execute(() -> {
            try {
                String t = Auth.token(this, email);
                JSONObject o = ok(); o.put("token", t); o.put("email", email);
                cb(cbId, o);
            } catch (UserRecoverableAuthException ure) {
                Intent i = ure.getIntent();
                if (interactive && i != null) {
                    pendingAuthCb = cbId; pendingAuthEmail = email;
                    runOnUiThread(() -> startActivityForResult(i, RC_AUTH));
                } else cb(cbId, err("NEED_CONSENT", "अनुमति देनी है"));
            } catch (GoogleAuthException gae) {
                cb(cbId, err("AUTH", String.valueOf(gae.getMessage())));
            } catch (java.io.IOException ioe) {
                cb(cbId, err("OFFLINE", String.valueOf(ioe.getMessage())));
            } catch (Exception e) {
                cb(cbId, err("ERROR", String.valueOf(e.getMessage())));
            }
        });
    }

    @Override
    public void onRequestPermissionsResult(int rc, String[] perms, int[] res) {
        super.onRequestPermissionsResult(rc, perms, res);
        if (rc == RP_CAM && pendingCamReq != null) {
            PermissionRequest r = pendingCamReq;
            pendingCamReq = null;
            if (res.length > 0 && res[0] == PackageManager.PERMISSION_GRANTED) r.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
            else { r.deny(); Toast.makeText(this, tr("कैमरे की अनुमति के बिना यह काम नहीं होगा", "This needs camera permission"), Toast.LENGTH_LONG).show(); }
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
            Toast.makeText(this, tr("यह खोलने वाला ऐप नहीं मिला", "No app found to open this"), Toast.LENGTH_SHORT).show();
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
        if (pdfCb == null) Toast.makeText(this, tr("PDF तैयार हो रही है…", "Preparing the PDF…"), Toast.LENGTH_SHORT).show();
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
        } catch (Exception e) { Toast.makeText(this, tr("प्रिंट नहीं खुला: ", "Print did not open: ") + e.getMessage(), Toast.LENGTH_LONG).show(); }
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
            Toast.makeText(this, tr("प्रिंट नहीं खुला: ", "Print did not open: ") + e.getMessage(), Toast.LENGTH_LONG).show();
        }
    }

    // ---------- JS पुल ----------
    private class Bridge {
        /** v2.4: फ़ोन के Google खातों में से एक चुनना → {ok,email} */
        @JavascriptInterface
        public void pickAccount(String cbId) {
            runOnUiThread(() -> {
                try {
                    pendingPickCb = cbId;
                    startActivityForResult(AccountManager.newChooseAccountIntent(null, null, new String[]{"com.google"}, null, null, null, null), RC_PICK);
                } catch (Exception e) { pendingPickCb = null; cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void getToken(String cbId, String email, boolean interactive) { fetchToken(cbId, email, interactive); }

        // ---------- v2.8: समझाने वाली PPT (Drive से, केवल पढ़ना) ----------
        /** अनुमति है? interactive = पहली बार अनुमति का पन्ना दिखाओ → {ok} */
        @JavascriptInterface
        public void driveAllow(String cbId, String email, boolean interactive) { fetchDrive(cbId, email, interactive); }

        /** छोटी सूची-फ़ाइल (JSON, 1 MB तक) → {ok, text} */
        @JavascriptInterface
        public void driveText(String cbId, String email, String id) {
            new Thread(() -> {
                try {
                    if (!okId(id)) { cb(cbId, err("PATH", "ग़लत पता")); return; }
                    java.net.HttpURLConnection c = driveOpen(email, id); java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream(); byte[] b = new byte[16384]; int k;
                    try (InputStream i = c.getInputStream()) { while ((k = i.read(b)) > 0) { o.write(b, 0, k); if (o.size() > 1048576) throw new Exception("सूची बहुत बड़ी है"); } }
                    JSONObject r = ok(); r.put("text", o.toString("UTF-8")); cb(cbId, r);
                } catch (Throwable e) { cb(cbId, driveWhy(e)); }
            }).start();
        }

        /** PPT फ़ोन में उतारना; आकार और md5 मिलने पर ही रखी जाती है, पुराना रूप तभी हटता है → {ok, file, bytes} */
        @JavascriptInterface
        public void deckGet(String cbId, String email, String id, String name, String md5, String bytes) {
            new Thread(() -> {
                File tmp = null; awake(true); jobStop = false;
                try {
                    if (!okId(id) || name == null || !name.matches("[A-Za-z0-9][A-Za-z0-9._+-]{3,110}\\.pptx") || md5 == null || !md5.matches("[0-9a-f]{32}")) { cb(cbId, err("PATH", "ग़लत पता")); return; }
                    long all = Long.parseLong(bytes); File dir = new File(new File(deckDir(), id), md5), out = new File(dir, name); dir.mkdirs();
                    if (dir.getUsableSpace() < all + 20000000L) { cb(cbId, err("SPACE", "फ़ोन में जगह कम है")); return; }
                    tmp = new File(dir, "part"); java.security.MessageDigest h = java.security.MessageDigest.getInstance("MD5"); long n = 0, last = 0; byte[] b = new byte[65536]; int k;
                    java.net.HttpURLConnection c = driveOpen(email, id);
                    try (InputStream i = c.getInputStream(); OutputStream o = new FileOutputStream(tmp)) {
                        while ((k = i.read(b)) > 0) { if (jobStop) { c.disconnect(); throw new DriveErr("STOP"); } o.write(b, 0, k); h.update(b, 0, k); n += k; if (n > all) break; if (n - last > 300000) { last = n; tell("deck", n, all); } }
                    }
                    StringBuilder s = new StringBuilder(); for (byte x : h.digest()) s.append(String.format("%02x", x));
                    if (n != all || !s.toString().equals(md5)) throw new DriveErr(n < all ? "SHORT" : "CHANGED");
                    if (!tmp.renameTo(out)) throw new Exception("फ़ाइल नहीं रखी जा सकी");
                    File[] old = new File(deckDir(), id).listFiles(); if (old != null) for (File x : old) if (!x.getName().equals(md5)) wipeTree(x);
                    JSONObject r = ok(); r.put("file", out.getAbsolutePath()); r.put("bytes", n); cb(cbId, r);
                } catch (Throwable e) { if (tmp != null) tmp.delete(); cb(cbId, driveWhy(e)); } finally { awake(false); }
            }).start();
        }

        /** फ़ोन में रखी PPT → [{id, md5, file, bytes}] */
        @JavascriptInterface
        public String deckList() {
            org.json.JSONArray a = new org.json.JSONArray(); File[] ids = deckDir().listFiles();
            if (ids != null) for (File d : ids) { File[] vs = d.listFiles(); if (vs != null) for (File v : vs) { File[] fs = v.listFiles(); if (fs != null) for (File f : fs) if (f.getName().endsWith(".pptx")) try { a.put(new JSONObject().put("id", d.getName()).put("md5", v.getName()).put("file", f.getAbsolutePath()).put("bytes", f.length())); } catch (Exception ignored) {} } }
            return a.toString();
        }

        /** action: open (PowerPoint में) · share · save (Download में प्रति) · del */
        @JavascriptInterface
        public void deckDo(String cbId, String id, String action) {
            io.execute(() -> {
                try {
                    File f = null; if (okId(id)) { File[] vs = new File(deckDir(), id).listFiles(); if (vs != null) for (File v : vs) { File[] fs = v.listFiles(); if (fs != null) for (File x : fs) if (x.getName().endsWith(".pptx")) f = x; } }
                    if (f == null) { cb(cbId, err("GONE", "फ़ाइल फ़ोन में नहीं है")); return; }
                    if ("del".equals(action)) { wipeTree(new File(deckDir(), id)); cb(cbId, ok()); return; }
                    if ("save".equals(action)) { if (Build.VERSION.SDK_INT >= 29) { JSONObject r = ok(); r.put("path", copyToDownloads(f, f.getName(), PPTX)); cb(cbId, r); return; } }
                    final Uri u = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                    runOnUiThread(() -> {
                        if (!"open".equals(action)) { shareUri(u, PPTX); cb(cbId, ok()); return; }
                        Intent i = new Intent(Intent.ACTION_VIEW); i.setDataAndType(u, PPTX); i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                        try { startActivity(i); cb(cbId, ok()); } catch (ActivityNotFoundException e) { cb(cbId, err("NOAPP", "PowerPoint खोलने वाला ऐप नहीं मिला")); }
                    });
                } catch (Throwable e) { cb(cbId, err("ERROR", String.valueOf(e.getMessage()))); }
            });
        }

        @JavascriptInterface
        public void clearToken(String token) { authIo.execute(() -> Auth.clear(MainActivity.this, token)); }

        @JavascriptInterface
        public boolean isOnline() {
            try {
                android.net.ConnectivityManager m = (android.net.ConnectivityManager) getSystemService(CONNECTIVITY_SERVICE);
                android.net.NetworkCapabilities n = m.getNetworkCapabilities(m.getActiveNetwork());
                return n != null && n.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_INTERNET);
            } catch (Exception e) { return true; }
        }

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
                if (f == null) { Toast.makeText(MainActivity.this, tr("PDF नहीं मिली — दोबारा बनाएँ", "PDF not found. Please make it again"), Toast.LENGTH_LONG).show(); return; }
                if ("print".equals(action)) { printPdfFile(f); return; }
                Uri u = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                if ("share".equals(action)) { shareUri(u, "application/pdf"); return; }
                Intent i = new Intent(Intent.ACTION_VIEW);
                i.setDataAndType(u, "application/pdf");
                i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                try { startActivity(Intent.createChooser(i, tr("PDF खोलें", "Open PDF"))); }
                catch (ActivityNotFoundException e) { Toast.makeText(MainActivity.this, tr("PDF खोलने वाला ऐप नहीं मिला — “प्रिंट” से खोलें", "No app found to open PDFs. Open it with “Print”"), Toast.LENGTH_LONG).show(); printPdfFile(f); }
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

        /** v2.0: फ़ोन में हिंदी की आवाज़ें → {ok, list:[{name, net, q}], base: हिंदी चल सकती है} */
        @JavascriptInterface
        public void voices(String cbId) {
            withTts(t -> {
                if (t == null) { cb(cbId, err("NO_TTS", "इस फ़ोन में आवाज़ का इंजन नहीं मिला")); return; }
                try {
                    org.json.JSONArray a = new org.json.JSONArray();
                    for (android.speech.tts.Voice v : hindi(t)) a.put(new JSONObject().put("name", v.getName()).put("net", v.isNetworkConnectionRequired()).put("q", v.getQuality()));
                    JSONObject r = ok(); r.put("list", a); r.put("base", t.isLanguageAvailable(HI) >= android.speech.tts.TextToSpeech.LANG_AVAILABLE); r.put("engine", t.getDefaultEngine()); cb(cbId, r);
                } catch (Exception e) { cb(cbId, err("TTS", e.getMessage())); }
            });
        }

        /** एक वाक्य सुनाना */
        @JavascriptInterface
        public void say(String cbId, String text, String voice, float rate) {
            withTts(t -> {
                if (t == null || !setVoice(t, voice, rate)) { cb(cbId, err("NO_HINDI", "फ़ोन में हिंदी आवाज़ नहीं है")); return; }
                t.speak(text, android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, "say"); cb(cbId, ok());
            });
        }

        /** फ़ोन की हिंदी आवाज़ उतारने का पन्ना */
        @JavascriptInterface
        public void voiceSetup() {
            runOnUiThread(() -> {
                for (String a : new String[]{android.speech.tts.TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA, "com.android.settings.TTS_SETTINGS", android.provider.Settings.ACTION_SETTINGS})
                    try { startActivity(new Intent(a).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); if (tts != null) { tts.shutdown(); tts = null; } return; } catch (Exception ignored) {}
            });
        }

        /** नए काम का ख़ाली फ़ोल्डर */
        @JavascriptInterface
        public void jobNew() { jobStop = false; wipe(jobDir()); jobDir().mkdirs(); }

        @JavascriptInterface
        public void jobStop() { jobStop = true; runOnUiThread(() -> { if (tts != null) tts.stop(); }); for (java.util.concurrent.CountDownLatch l : ttsWait.values()) l.countDown(); }

        /** काम की एक फ़ाइल (deck.pptx, say.json, job.json) */
        @JavascriptInterface
        public void jobPut(String cbId, String name, String base64) {
            io.execute(() -> {
                try {
                    if (name == null || !name.matches("[a-z]+\\.(pptx|json)")) { cb(cbId, err("NAME", "ग़लत नाम")); return; }
                    File f = new File(jobDir(), name); f.getParentFile().mkdirs();
                    try (OutputStream o = new FileOutputStream(f)) { o.write(android.util.Base64.decode(base64, android.util.Base64.DEFAULT)); }
                    cb(cbId, ok());
                } catch (Throwable e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        /** cache/job/audio/<i>.wav → {ok, b64}: फ़ोन की आवाज़ सीधे PowerPoint में रखने के लिए */
        @JavascriptInterface
        public void jobRead(String cbId, String i) {
            io.execute(() -> {
                try {
                    if (i == null || !i.matches("\\d{1,4}_\\d{1,3}")) { cb(cbId, err("NAME", "ग़लत नाम")); return; }
                    File f = new File(new File(jobDir(), "audio"), i + ".wav"); if (!f.isFile() || f.length() > 24_000_000) { cb(cbId, err("NOFILE", "आवाज़ का टुकड़ा नहीं मिला")); return; }
                    java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream((int) f.length()); byte[] b = new byte[65536];
                    try (java.io.InputStream in = new java.io.FileInputStream(f)) { int n; while ((n = in.read(b)) > 0) o.write(b, 0, n); }
                    cb(cbId, ok().put("b64", android.util.Base64.encodeToString(o.toByteArray(), android.util.Base64.NO_WRAP)));
                } catch (Throwable e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        /** segs = {voice, rate, segs:[{i:"3_0", t:"…"}]} → cache/job/audio/<i>.wav, एक-एक करके; प्रगति __job({k:'voice'}) */
        @JavascriptInterface
        public void jobSpeak(String cbId, String json) {
            withTts(t -> new Thread(() -> {
                awake(true);
                try {
                    JSONObject j = new JSONObject(json); org.json.JSONArray a = j.getJSONArray("segs");
                    if (t == null || !setVoice(t, j.optString("voice"), (float) j.optDouble("rate", .92))) { cb(cbId, err("NO_HINDI", "फ़ोन में हिंदी आवाज़ नहीं है")); return; }
                    File d = new File(jobDir(), "audio"); d.mkdirs();
                    for (int i = 0; i < a.length(); i++) {
                        JSONObject q = a.getJSONObject(i); String id = q.getString("i"); if (!id.matches("[0-9]{1,4}_[0-9]{1,3}")) throw new Exception("खंड " + id);
                        File f = new File(d, id + ".wav"); boolean done = false;
                        for (int k = 0; k < 3 && !done; k++) {
                            if (jobStop) { cb(cbId, err("STOP", "रोक दिया गया")); return; }
                            String u = id + "#" + k; java.util.concurrent.CountDownLatch l = new java.util.concurrent.CountDownLatch(1); ttsWait.put(u, l); f.delete();
                            if (t.synthesizeToFile(q.getString("t"), new Bundle(), f, u) == android.speech.tts.TextToSpeech.SUCCESS && l.await(90, java.util.concurrent.TimeUnit.SECONDS) && !ttsBad.remove(u) && f.length() > 1000) done = true;
                            else { ttsWait.remove(u); Thread.sleep(400); }
                        }
                        if (jobStop) { cb(cbId, err("STOP", "रोक दिया गया")); return; }
                        if (!done) { cb(cbId, err("TTS", "फ़ोन की आवाज़ बीच में रुक गई (खंड " + (i + 1) + ")")); return; }
                        tell("voice", i + 1, a.length());
                    }
                    cb(cbId, ok());
                } catch (Throwable e) { cb(cbId, err("TTS", e.getMessage())); } finally { awake(false); }
            }).start());
        }

        /** cache/job → zip → VM; जवाब {ok, status, body} */
        @JavascriptInterface
        public void jobSend(String cbId, String code) {
            new Thread(() -> {
                awake(true); File z = null;
                try {
                    z = jobZip(); if (z.length() > JOB_MAX) { cb(cbId, err("BIG", "काम बहुत बड़ा है (" + z.length() / 1000000 + " MB), छोटा पाठ चुनिए")); return; }
                    cb(cbId, vmCall("/papergen/video", z, code, true));
                } catch (Throwable e) { cb(cbId, err("ERROR", e.getMessage())); } finally { if (z != null) z.delete(); awake(false); }
            }).start();
        }

        /** स्थिति (GET) या रद्द करना (post) */
        @JavascriptInterface
        public void jobGet(String cbId, String path, boolean post, String code) {
            new Thread(() -> { try { cb(cbId, okPath(path) ? vmCall(path, null, code, post) : err("PATH", "ग़लत पथ")); } catch (Throwable e) { cb(cbId, err("NET", e.getClass().getSimpleName())); } }).start();
        }

        /** बना हुआ वीडियो/ऑडियो सीधे VM से फ़ोन में → {ok, path, file, kb} */
        @JavascriptInterface
        public void jobFetch(String cbId, String path, String name, String mime, String code) {
            new Thread(() -> {
                awake(true); File f = null;
                try {
                    if (!okPath(path) || name == null || !name.matches("[A-Za-z0-9._-]{4,120}")) { cb(cbId, err("PATH", "ग़लत पथ")); return; }
                    File dir = new File(getCacheDir(), "share"); dir.mkdirs(); f = new File(dir, name); java.net.HttpURLConnection c = vm(path, null, code, false, false);
                    int st = c.getResponseCode(); if (st != 200) { c.disconnect(); c = vm(path, null, code, false, true); st = c.getResponseCode(); }
                    if (st != 200) { c.disconnect(); cb(cbId, err("HTTP" + st, st == 404 || st == 410 ? "यह फ़ाइल सर्वर से हट चुकी है" : "फ़ाइल नहीं मिली (" + st + ")")); return; }
                    long n = 0, all = Math.max(0, c.getContentLengthLong()), last = 0; byte[] b = new byte[65536]; int k;
                    try (InputStream i = c.getInputStream(); OutputStream o = new FileOutputStream(f)) { while ((k = i.read(b)) > 0) { if (jobStop) throw new Exception("रोक दिया गया"); o.write(b, 0, k); n += k; if (n - last > 700000) { last = n; tell("get", n, all); } } }
                    if (all > 0 && n != all) throw new Exception("फ़ाइल अधूरी आई, दोबारा कोशिश कीजिए");
                    String shown = Build.VERSION.SDK_INT < 29 ? name : copyToDownloads(f, name, mime);
                    JSONObject r = ok(); r.put("path", shown); r.put("file", f.getAbsolutePath()); r.put("kb", f.length() / 1024); cb(cbId, r);
                } catch (Throwable e) { if (f != null) f.delete(); cb(cbId, err("NET", e.getMessage())); } finally { awake(false); }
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
                if (f == null) { Toast.makeText(MainActivity.this, tr("फ़ाइल नहीं मिली, दोबारा बनाएँ", "File not found. Please make it again"), Toast.LENGTH_LONG).show(); return; }
                String mt = mimeOf(f.getName(), mime);
                if ("print".equals(action)) {
                    if (f.getName().toLowerCase(java.util.Locale.ROOT).endsWith(".pdf")) printPdfFile(f);
                    else Toast.makeText(MainActivity.this, tr("प्रिंट केवल PDF का होता है", "Only a PDF can be printed"), Toast.LENGTH_LONG).show();
                    return;
                }
                Uri u = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                if ("share".equals(action)) { shareUri(u, mt); return; }
                Intent i = new Intent(Intent.ACTION_VIEW);
                i.setDataAndType(u, mt);
                i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                try { startActivity(i); }   // chooser नहीं: ऐप न होने पर तभी ActivityNotFoundException मिलता है
                catch (ActivityNotFoundException e) {
                    Toast.makeText(MainActivity.this, tr("यह फ़ाइल खोलने वाला ऐप नहीं मिला, किसी ऐप में भेजिए", "No app found to open this file. Share it to an app"), Toast.LENGTH_LONG).show();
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
                startActivity(Intent.createChooser(i, tr("भेजें", "Share")));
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

        /** v2.5: थीम के रंग (#RRGGBB) और भाषा (hi/en); याद रहते हैं, अगली बार खुलते ही लगते हैं */
        @JavascriptInterface
        public void setLook(String bar, String nav, String bg, boolean dark, String lang) {
            for (String c : new String[]{bar, nav, bg}) if (c == null || !c.matches("#[0-9A-Fa-f]{6}")) return;
            final SharedPreferences p = look();
            p.edit().putString("bar", bar).putString("nav", nav).putString("bg", bg).putBoolean("dark", dark).putString("lang", "en".equals(lang) ? "en" : "hi").apply();
            runOnUiThread(() -> applyLook(p));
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
        startActivity(Intent.createChooser(i, tr("फ़ाइल भेजें", "Share file")));
    }
}
