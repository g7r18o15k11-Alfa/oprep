package in.alfaacademy.studio;

import android.Manifest;
import android.accounts.AccountManager;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ComponentName;
import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.media.MediaMetadataRetriever;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.util.Base64;
import android.util.Size;
import android.view.View;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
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

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ALFA Studio: पूरा UI assets/www (HTML/JS) में; यह खोल फ़ोन की क्षमताएँ देता है —
 * Google खाता/टोकन, गैलरी से चुनना, पृष्ठभूमि-अपलोड (WorkManager), Drive-फ़ाइल कैश (preview देखने को), सूचना।
 * ऐप में कोई AI, एडिटिंग या Instagram/YouTube चाबी नहीं — वह सब VM पर।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final int RC_AUTH = 21, RC_PICK = 22, RC_MEDIA = 24;
    private static final int RP_NOTIF = 13;

    private WebView web;
    private final ExecutorService io = Executors.newFixedThreadPool(3);
    private String pendingAuthCb, pendingAuthEmail, pendingPickCb, pendingMediaCb;
    private final List<Uri> sharedIn = new ArrayList<>();

    private File dlDir() { File d = new File(getCacheDir(), "dl"); if (!d.exists()) d.mkdirs(); return d; }
    /** "शेयर" के लिए उतरी मूल फ़ाइलें (preview-कैश से अलग, ताकि एक-दूसरे को न हटाएँ)। */
    private File outDir() { File d = new File(getCacheDir(), "share"); if (!d.exists()) d.mkdirs(); return d; }
    private final java.util.concurrent.atomic.AtomicInteger shareRun = new java.util.concurrent.atomic.AtomicInteger();
    private File shareDir() { File d = new File(getFilesDir(), "shared"); if (!d.exists()) d.mkdirs(); return d; }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor("#0B1E4F"));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setCacheMode(WebSettings.LOAD_NO_CACHE);

        final WebViewAssetLoader loader = new WebViewAssetLoader.Builder()
                .setDomain(HOST)
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
                .addPathHandler("/dl/", new WebViewAssetLoader.InternalStoragePathHandler(this, dlDir()))
                .build();
        web.setWebChromeClient(new WebChromeClient());   // <video> का पूरा-स्क्रीन/नियंत्रण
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
        web.addJavascriptInterface(new Bridge(), "Android");
        UploadWorker.ensureChannel(this);
        StatusWorker.ensureChannel(this);
        takeShare(getIntent());
        String t = getIntent() == null ? null : getIntent().getStringExtra("tab");
        if (!sharedIn.isEmpty()) t = "add";
        web.loadUrl("https://" + HOST + "/assets/www/index.html" + (t != null ? "#tab=" + Uri.encode(t) : ""));
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED)
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, RP_NOTIF);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (web != null) web.evaluateJavascript("window.alfaResume&&window.alfaResume()", null);
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        setIntent(i);
        takeShare(i);
        String t = !sharedIn.isEmpty() ? "add" : i.getStringExtra("tab");
        if (web != null) web.evaluateJavascript(t != null ? "window.alfaOpenTab&&window.alfaOpenTab(" + JSONObject.quote(t) + ")" : "window.alfaRefresh&&window.alfaRefresh()", null);
    }

    /** गैलरी से "शेयर → ALFA Studio" */
    @SuppressWarnings("deprecation")
    private void takeShare(Intent i) {
        if (i == null) return;
        String a = i.getAction();
        if (Intent.ACTION_SEND.equals(a)) {
            Uri u = i.getParcelableExtra(Intent.EXTRA_STREAM);
            if (u != null) sharedIn.add(u);
        } else if (Intent.ACTION_SEND_MULTIPLE.equals(a)) {
            ArrayList<Uri> l = i.getParcelableArrayListExtra(Intent.EXTRA_STREAM);
            if (l != null) sharedIn.addAll(l);
        }
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        web.evaluateJavascript("(window.alfaBack&&window.alfaBack())?'1':'0'", v -> {
            if (v == null || !v.contains("1")) MainActivity.super.onBackPressed();
        });
    }

    @Override
    protected void onDestroy() { io.shutdown(); super.onDestroy(); }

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

    // ---------- Google खाता ----------
    private void fetchToken(final String cbId, final String email, final boolean interactive) {
        io.execute(() -> {
            try {
                String t = Auth.token(this, email);
                JSONObject o = ok();
                o.put("token", t);
                o.put("email", email);
                cb(cbId, o);
            } catch (UserRecoverableAuthException ure) {
                Intent i = ure.getIntent();
                if (interactive && i != null) {
                    pendingAuthCb = cbId;
                    pendingAuthEmail = email;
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
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req == RC_AUTH) {
            String c = pendingAuthCb, e = pendingAuthEmail;
            pendingAuthCb = null;
            if (res == RESULT_OK && c != null) fetchToken(c, e, false);
            else cb(c, err("CANCELLED", "अनुमति नहीं दी गई"));
        } else if (req == RC_PICK) {
            String c = pendingPickCb;
            pendingPickCb = null;
            String name = (res == RESULT_OK && data != null) ? data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME) : null;
            if (name == null) { cb(c, err("CANCELLED", "खाता नहीं चुना")); return; }
            try { JSONObject o = ok(); o.put("email", name); cb(c, o); } catch (Exception ignored) {}
        } else if (req == RC_MEDIA) {
            String c = pendingMediaCb;
            pendingMediaCb = null;
            if (res != RESULT_OK || data == null) { cb(c, err("CANCELLED", "कुछ नहीं चुना")); return; }
            final List<Uri> uris = new ArrayList<>();
            ClipData cd = data.getClipData();
            if (cd != null) for (int i = 0; i < cd.getItemCount(); i++) uris.add(cd.getItemAt(i).getUri());
            else if (data.getData() != null) uris.add(data.getData());
            for (Uri u : uris) {
                try { getContentResolver().takePersistableUriPermission(u, Intent.FLAG_GRANT_READ_URI_PERMISSION); }
                catch (Exception ignored) {}   // कुछ गैलरी स्थायी अनुमति नहीं देतीं → तब भी अभी पढ़ सकते हैं
            }
            io.execute(() -> describe(c, uris));
        }
    }

    /** चुनी फ़ाइलों का ब्योरा + छोटा thumbnail (UI में दिखाने को)। */
    private void describe(String cbId, List<Uri> uris) {
        JSONArray out = new JSONArray();
        ContentResolver cr = getContentResolver();
        for (Uri u : uris) {
            try {
                JSONObject o = new JSONObject();
                String mime = cr.getType(u);
                if (mime == null) mime = "application/octet-stream";
                boolean photo = mime.startsWith("image/");
                if (!photo && !mime.startsWith("video/")) continue;
                long size = 0;
                try (Cursor q = cr.query(u, new String[]{OpenableColumns.SIZE}, null, null, null)) {
                    if (q != null && q.moveToFirst() && !q.isNull(0)) size = q.getLong(0);
                }
                String ext = android.webkit.MimeTypeMap.getSingleton().getExtensionFromMimeType(mime);
                o.put("uri", u.toString()).put("mime", mime).put("kind", photo ? "PHOTO" : "VIDEO")
                        .put("ext", ext == null ? (photo ? "jpg" : "mp4") : ext).put("size", size);
                if (photo) {
                    BitmapFactory.Options b = new BitmapFactory.Options();
                    b.inJustDecodeBounds = true;
                    try (InputStream in = cr.openInputStream(u)) { BitmapFactory.decodeStream(in, null, b); }
                    o.put("width", b.outWidth).put("height", b.outHeight);
                } else {
                    MediaMetadataRetriever r = new MediaMetadataRetriever();
                    try {
                        r.setDataSource(this, u);
                        long ms = Long.parseLong(nz(r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION), "0"));
                        int w = Integer.parseInt(nz(r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH), "0"));
                        int h = Integer.parseInt(nz(r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT), "0"));
                        int rot = Integer.parseInt(nz(r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION), "0"));
                        if (rot % 180 != 0) { int t = w; w = h; h = t; }
                        o.put("duration_s", ms / 1000.0).put("width", w).put("height", h);
                    } finally { try { r.release(); } catch (Exception ignored) {} }
                }
                try {
                    Bitmap bm = cr.loadThumbnail(u, new Size(240, 240), null);
                    ByteArrayOutputStream bo = new ByteArrayOutputStream();
                    bm.compress(Bitmap.CompressFormat.JPEG, 70, bo);
                    o.put("thumb", "data:image/jpeg;base64," + Base64.encodeToString(bo.toByteArray(), Base64.NO_WRAP));
                } catch (Exception ignored) {}
                out.put(o);
            } catch (Exception ignored) {}
        }
        try { JSONObject o = ok(); o.put("items", out); cb(cbId, o); } catch (Exception ignored) {}
    }

    private static String nz(String s, String d) { return s == null || s.isEmpty() ? d : s; }

    // ---------- JS पुल ----------
    private class Bridge {
        @JavascriptInterface
        public String info() {
            try {
                JSONObject o = new JSONObject();
                o.put("version", getPackageManager().getPackageInfo(getPackageName(), 0).versionName);
                o.put("sdk", Build.VERSION.SDK_INT);
                o.put("bridge", 2);
                o.put("shared", sharedIn.size());
                return o.toString();
            } catch (Exception e) { return "{}"; }
        }

        @JavascriptInterface
        public void pickAccount(String cbId) {
            runOnUiThread(() -> {
                try {
                    pendingPickCb = cbId;
                    startActivityForResult(AccountManager.newChooseAccountIntent(null, null, new String[]{"com.google"},
                            null, null, null, null), RC_PICK);
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void getToken(String cbId, String email, boolean interactive) { fetchToken(cbId, email, interactive); }

        @JavascriptInterface
        public void clearToken(String token) { io.execute(() -> Auth.clear(MainActivity.this, token)); }

        /** {email, inbox, indexId, wifiOnly, notify} — पृष्ठभूमि-काम के लिए। */
        @JavascriptInterface
        public void setConfig(String json) {
            try {
                JSONObject j = new JSONObject(json);
                SharedPreferences.Editor e = getSharedPreferences(Uploads.CFG, MODE_PRIVATE).edit();
                for (String k : new String[]{"email", "inbox", "indexId"}) if (j.has(k)) e.putString(k, j.getString(k));
                for (String k : new String[]{"wifiOnly", "notify"}) if (j.has(k)) e.putBoolean(k, j.getBoolean(k));
                e.apply();
                StatusWorker.schedule(MainActivity.this, j.optBoolean("notify", true));
            } catch (Exception ignored) {}
        }

        /** गैलरी/फ़ाइल-चयनकर्ता: कई वीडियो + फ़ोटो एक साथ। */
        @JavascriptInterface
        public void pickMedia(String cbId) {
            runOnUiThread(() -> {
                try {
                    pendingMediaCb = cbId;
                    Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                    i.addCategory(Intent.CATEGORY_OPENABLE);
                    i.setType("*/*");
                    i.putExtra(Intent.EXTRA_MIME_TYPES, new String[]{"video/*", "image/*"});
                    i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
                    i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
                    startActivityForResult(i, RC_MEDIA);
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        /** "शेयर" से आई फ़ाइलें: ऐप की अपनी जगह कॉपी (शेयर की अनुमति अस्थायी होती है), फिर ब्योरा। */
        @JavascriptInterface
        public void takeShared(String cbId) {
            final List<Uri> in = new ArrayList<>(sharedIn);
            sharedIn.clear();
            io.execute(() -> {
                List<Uri> local = new ArrayList<>();
                for (Uri u : in) {
                    try {
                        String mime = getContentResolver().getType(u);
                        String ext = mime == null ? "bin" : nz(android.webkit.MimeTypeMap.getSingleton().getExtensionFromMimeType(mime), "bin");
                        File f = new File(shareDir(), "s" + System.nanoTime() + "." + ext);
                        try (InputStream is = getContentResolver().openInputStream(u); FileOutputStream os = new FileOutputStream(f)) {
                            byte[] b = new byte[1 << 16]; int n;
                            while ((n = is.read(b)) > 0) os.write(b, 0, n);
                        }
                        local.add(u);   // ब्योरा मूल से (thumbnail के लिए)
                        localMap.put(u.toString(), "file:" + f.getAbsolutePath());
                    } catch (Exception ignored) {}
                }
                describe(cbId, local);
            });
        }

        private final java.util.Map<String, String> localMap = new java.util.concurrent.ConcurrentHashMap<>();

        /** UI से कतार में: [{uri, kind, mime, ext, size, duration_s, width, height, note, category, want_date, want_time}] */
        @JavascriptInterface
        public int enqueue(String json) {
            try {
                JSONArray a = new JSONArray(json);
                for (int i = 0; i < a.length(); i++) {
                    JSONObject o = a.getJSONObject(i);
                    o.remove("thumb");
                    String l = localMap.remove(o.optString("uri"));
                    if (l != null) o.put("uri", l);
                }
                int n = Uploads.add(MainActivity.this, a);
                Uploads.kick(MainActivity.this);
                return n;
            } catch (Exception e) { return -1; }
        }

        @JavascriptInterface
        public String uploadStatus() { return Uploads.all(MainActivity.this).toString(); }

        @JavascriptInterface
        public void retryUploads() { Uploads.retryFailed(MainActivity.this); }

        @JavascriptInterface
        public void removeUpload(String id) { Uploads.remove(MainActivity.this, id); }

        @JavascriptInterface
        public void kickUploads() { Uploads.kick(MainActivity.this); }

        /** Drive-फ़ाइल को फ़ोन-कैश में लाओ (preview वीडियो/thumbnail); लौटाता है https://appassets…/dl/<name> */
        @JavascriptInterface
        public void fetchFile(String cbId, String fileId, String name) {
            io.execute(() -> {
                try {
                    String safe = safeName(name);
                    File f = new File(dlDir(), safe);
                    if (!f.exists() || f.length() == 0) {
                        String tok = Drive.token(MainActivity.this);
                        try { Drive.download(tok, fileId, f); }
                        catch (Drive.HttpErr he) {
                            if (he.code != 401) throw he;
                            Auth.clear(MainActivity.this, tok);
                            Drive.download(Drive.token(MainActivity.this), fileId, f);
                        }
                        trimCache(dlDir(), 400, null);
                    }
                    JSONObject o = ok();
                    o.put("url", "https://" + HOST + "/dl/" + safe);
                    cb(cbId, o);
                } catch (Exception e) { cb(cbId, err("ERROR", String.valueOf(e.getMessage()))); }
            });
        }

        /** शेयर के लिए मूल फ़ाइल फ़ोन में लाओ; बीच-बीच में window.alfaShareProg(cbId, उतरा, कुल)। एक समय में एक ही। */
        @JavascriptInterface
        public void fetchShare(String cbId, String fileId, String name) {
            final int run = shareRun.incrementAndGet();
            io.execute(() -> {
                try {
                    File f = new File(outDir(), safeName(name));
                    if (!f.exists() || f.length() == 0) {
                        final long[] last = {0};
                        Drive.Progress p = (got, total) -> {
                            long t = System.currentTimeMillis();
                            if (t - last[0] > 200 || got == total) {
                                last[0] = t;
                                final String js = "window.alfaShareProg&&window.alfaShareProg(" + JSONObject.quote(cbId) + "," + got + "," + total + ")";
                                runOnUiThread(() -> web.evaluateJavascript(js, null));
                            }
                            return shareRun.get() == run;
                        };
                        String tok = Drive.token(MainActivity.this);
                        try { Drive.download(tok, fileId, f, p); }
                        catch (Drive.HttpErr he) {
                            if (he.code != 401) throw he;
                            Auth.clear(MainActivity.this, tok);
                            Drive.download(Drive.token(MainActivity.this), fileId, f, p);
                        }
                    }
                    f.setLastModified(System.currentTimeMillis());
                    trimCache(outDir(), 600, f);
                    cb(cbId, shareRun.get() == run ? ok() : err("CANCELLED", ""));
                } catch (Drive.Cancelled c) { cb(cbId, err("CANCELLED", ""));
                } catch (Drive.NoSpace s) { cb(cbId, err("SPACE", ""));
                } catch (Drive.HttpErr he) { cb(cbId, err(he.code == 404 ? "GONE" : "HTTP", String.valueOf(he.code)));
                } catch (java.io.IOException io) { cb(cbId, err("OFFLINE", String.valueOf(io.getMessage())));
                } catch (Exception e) { cb(cbId, err("ERROR", String.valueOf(e.getMessage()))); }
            });
        }

        @JavascriptInterface
        public void cancelShare() { shareRun.incrementAndGet(); }

        /** उतरी फ़ाइल को Android की शेयर-सूची में दो (लिंक नहीं, असली फ़ाइल; कैप्शन साथ)। */
        @JavascriptInterface
        public void shareFile(String cbId, String name, String mime, String text) {
            runOnUiThread(() -> {
                try {
                    File f = new File(outDir(), safeName(name));
                    if (!f.exists()) { cb(cbId, err("GONE", "")); return; }
                    Uri u = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                    Intent i = new Intent(Intent.ACTION_SEND);
                    i.setType(mime);
                    i.putExtra(Intent.EXTRA_STREAM, u);
                    if (text != null && !text.isEmpty()) i.putExtra(Intent.EXTRA_TEXT, text);
                    i.setClipData(ClipData.newUri(getContentResolver(), "ALFA", u));
                    i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    Intent ch = Intent.createChooser(i, "वीडियो शेयर करें");
                    // ALFA Studio ख़ुद भी "शेयर" लेता है; अपनी ही सूची में न दिखे
                    ch.putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, new ComponentName[]{new ComponentName(MainActivity.this, MainActivity.class)});
                    startActivity(ch);
                    cb(cbId, ok());
                } catch (Exception e) { cb(cbId, err("ERROR", String.valueOf(e.getMessage()))); }
            });
        }

        @JavascriptInterface
        public String storeGet(String name) { return CryptoStore.get(MainActivity.this, name); }

        @JavascriptInterface
        public boolean storePut(String name, String value) { return CryptoStore.put(MainActivity.this, name, value); }

        @JavascriptInterface
        public void openUrl(String url) { runOnUiThread(() -> openExternal(url)); }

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
        public void copy(String text) {
            runOnUiThread(() -> {
                ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
                cm.setPrimaryClip(ClipData.newPlainText("ALFA", text));
            });
        }

        @JavascriptInterface
        public void toast(String text) { runOnUiThread(() -> Toast.makeText(MainActivity.this, text, Toast.LENGTH_SHORT).show()); }

        @JavascriptInterface
        public void setBars(String color) {
            runOnUiThread(() -> {
                try {
                    int c = Color.parseColor(color);
                    getWindow().setStatusBarColor(c);
                    getWindow().setNavigationBarColor(c);
                    web.setBackgroundColor(c);
                } catch (Exception ignored) {}
            });
        }
    }

    private static String safeName(String n) { return n.replaceAll("[^A-Za-z0-9_.\\-]", "_"); }

    /** फ़ोल्डर maxMb से ऊपर हो तो सबसे पुरानी फ़ाइलें हटाओ (keep को कभी नहीं)। */
    private static void trimCache(File dir, long maxMb, File keep) {
        File[] fs = dir.listFiles();
        if (fs == null) return;
        long total = 0;
        for (File f : fs) total += f.length();
        if (total < maxMb << 20) return;
        Arrays.sort(fs, (a, b) -> Long.compare(a.lastModified(), b.lastModified()));
        for (File f : fs) {
            if (total < (maxMb * 3 / 4) << 20) break;
            if (f.equals(keep)) continue;
            total -= f.length();
            f.delete();
        }
    }
}
