package in.alfaacademy.attendance;

import android.Manifest;
import android.accounts.AccountManager;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.media.AudioManager;
import android.media.ToneGenerator;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.MediaStore;
import android.util.Base64;
import android.view.HapticFeedbackConstants;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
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
import java.io.FileOutputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ALFA हाज़िरी: पूरा UI assets/www (HTML/JS) में; यह खोल केवल फ़ोन की क्षमताएँ देता है —
 * कैमरा (QR/चेहरा/फ़ोटो), कॉल, SMS, WhatsApp पर तस्वीर, Google खाता/टोकन, एन्क्रिप्टेड डेटा,
 * फ़ाइल चुनना/सेव करना, बीप, स्क्रीन जगी रखना, सत्र के बाद सूचना।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final int RC_AUTH = 21, RC_PICK = 22, RC_FILE = 24;
    private static final int RP_CALL = 11, RP_NOTIF = 13, RP_CAM = 14;

    private WebView web;
    private final ExecutorService io = Executors.newSingleThreadExecutor();
    private String pendingAuthCb, pendingAuthEmail, pendingPickCb, pendingCall;
    private PermissionRequest pendingCamReq;
    private ValueCallback<Uri[]> fileCb;
    private ToneGenerator tone;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        SharedPreferences ui = getSharedPreferences("ui", MODE_PRIVATE);
        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor(ui.getString("bg", "#F2F4F7")));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMediaPlaybackRequiresUserGesture(false);   // स्कैन-कैमरा का <video> अपने-आप चले
        s.setCacheMode(WebSettings.LOAD_NO_CACHE);

        final WebViewAssetLoader loader = new WebViewAssetLoader.Builder()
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
                openExternal(u.toString(), null);
                return true;
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            /** getUserMedia (स्कैन/फ़ोटो) — पहले Android की CAMERA अनुमति, फिर WebView को अनुमति। */
            @Override
            public void onPermissionRequest(final PermissionRequest req) {
                runOnUiThread(() -> {
                    boolean wantsCam = false;
                    for (String r : req.getResources()) if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(r)) wantsCam = true;
                    if (!wantsCam) { req.deny(); return; }
                    if (has(Manifest.permission.CAMERA)) req.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
                    else { pendingCamReq = req; requestPermissions(new String[]{Manifest.permission.CAMERA}, RP_CAM); }
                });
            }
            /** <input type=file> — गैलरी से फ़ोटो, Appx की Excel/CSV/PDF सूची, बैकअप फ़ाइल। */
            @Override
            public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (fileCb != null) fileCb.onReceiveValue(null);
                fileCb = cb;
                try {
                    Intent i = new Intent(Intent.ACTION_GET_CONTENT);
                    i.addCategory(Intent.CATEGORY_OPENABLE);
                    String[] acc = p.getAcceptTypes();
                    String a = acc != null && acc.length > 0 && acc[0] != null ? acc[0] : "";
                    i.setType(a.startsWith("image") ? "image/*" : "*/*");
                    startActivityForResult(Intent.createChooser(i, "फ़ाइल चुनें"), RC_FILE);
                } catch (Exception e) { fileCb = null; return false; }
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");
        AlertWorker.ensureChannel(this);
        web.loadUrl("https://" + HOST + "/assets/www/index.html");
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (web != null) web.evaluateJavascript("window.alfaResume&&window.alfaResume()", null);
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
        if (tone != null) tone.release();
        super.onDestroy();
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

    // ---------- बाहरी ऐप ----------
    private void openExternal(String url, String pkg) {
        try {
            Uri u = Uri.parse(url);
            Intent i = new Intent("tel".equals(u.getScheme()) ? Intent.ACTION_DIAL : Intent.ACTION_VIEW, u);
            if (pkg != null && !pkg.isEmpty() && installed(pkg)) i.setPackage(pkg);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
        } catch (ActivityNotFoundException e) {
            Toast.makeText(this, "यह खोलने वाला ऐप नहीं मिला", Toast.LENGTH_SHORT).show();
        }
    }

    private boolean installed(String pkg) {
        try { getPackageManager().getPackageInfo(pkg, 0); return true; } catch (Exception e) { return false; }
    }

    private String waPkg() { return installed("com.whatsapp") ? "com.whatsapp" : installed("com.whatsapp.w4b") ? "com.whatsapp.w4b" : null; }

    private void doCall(String number, boolean direct) {
        try {
            startActivity(new Intent(direct ? Intent.ACTION_CALL : Intent.ACTION_DIAL, Uri.parse("tel:" + number)));
        } catch (Exception e) { openExternal("tel:" + number, null); }
    }

    private boolean has(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    /** base64 PNG → cache/share/ में फ़ाइल → FileProvider URI */
    private Uri cacheImage(String b64, String name) throws Exception {
        File d = new File(getCacheDir(), "share");
        if (!d.exists()) d.mkdirs();
        File[] old = d.listFiles();
        if (old != null) for (File f : old) if (System.currentTimeMillis() - f.lastModified() > 3600_000L) f.delete();
        File f = new File(d, name);
        try (FileOutputStream o = new FileOutputStream(f)) { o.write(Base64.decode(b64, Base64.DEFAULT)); }
        return FileProvider.getUriForFile(this, getPackageName() + ".files", f);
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
        if (req == RC_FILE) {
            if (fileCb != null) {
                Uri u = (res == RESULT_OK && data != null) ? data.getData() : null;
                fileCb.onReceiveValue(u != null ? new Uri[]{u} : null);
                fileCb = null;
            }
        } else if (req == RC_AUTH) {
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
        }
    }

    // ---------- अनुमतियाँ ----------
    @Override
    public void onRequestPermissionsResult(int rc, String[] perms, int[] res) {
        super.onRequestPermissionsResult(rc, perms, res);
        boolean granted = res.length > 0 && res[0] == PackageManager.PERMISSION_GRANTED;
        if (rc == RP_CALL && pendingCall != null) {
            String n = pendingCall;
            pendingCall = null;
            doCall(n, granted);
        } else if (rc == RP_CAM && pendingCamReq != null) {
            PermissionRequest r = pendingCamReq;
            pendingCamReq = null;
            if (granted) r.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
            else { r.deny(); Toast.makeText(this, "कैमरे की अनुमति के बिना स्कैन नहीं होगा", Toast.LENGTH_LONG).show(); }
        }
    }

    // ---------- JS पुल ----------
    private class Bridge {
        @JavascriptInterface
        public String info() {
            try {
                JSONObject o = new JSONObject();
                o.put("version", getPackageManager().getPackageInfo(getPackageName(), 0).versionName);
                o.put("sdk", Build.VERSION.SDK_INT);
                o.put("wa", installed("com.whatsapp"));
                o.put("wab", installed("com.whatsapp.w4b"));
                o.put("bridge", 1);
                return o.toString();
            } catch (Exception e) { return "{}"; }
        }

        @JavascriptInterface
        public void pickAccount(String cbId) {
            runOnUiThread(() -> {
                try {
                    pendingPickCb = cbId;
                    Intent i = AccountManager.newChooseAccountIntent(null, null, new String[]{"com.google"}, null, null, null, null);
                    startActivityForResult(i, RC_PICK);
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void getToken(String cbId, String email, boolean interactive) { fetchToken(cbId, email, interactive); }

        @JavascriptInterface
        public void clearToken(String token) { io.execute(() -> Auth.clear(MainActivity.this, token)); }

        @JavascriptInterface
        public void call(String number) {
            runOnUiThread(() -> {
                if (has(Manifest.permission.CALL_PHONE)) doCall(number, true);
                else { pendingCall = number; requestPermissions(new String[]{Manifest.permission.CALL_PHONE}, RP_CALL); }
            });
        }

        /** SMS-ऐप खुलेगा, नंबर और संदेश भरे हुए; "भेजें" आप दबाएँगे (आपके SIM से)। */
        @JavascriptInterface
        public void sms(String number, String text) {
            runOnUiThread(() -> {
                try {
                    Intent i = new Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:" + number));
                    i.putExtra("sms_body", text);
                    startActivity(i);
                } catch (Exception e) { Toast.makeText(MainActivity.this, "SMS ऐप नहीं खुला", Toast.LENGTH_SHORT).show(); }
            });
        }

        @JavascriptInterface
        public void openUrl(String url, String pkg) { runOnUiThread(() -> openExternal(url, pkg)); }

        /**
         * तस्वीर + संदेश WhatsApp पर। phone = "91XXXXXXXXXX" हो तो सीधे उसी की chat खुलती है
         * (WhatsApp का "jid" extra); ख़ाली हो तो WhatsApp में संपर्क चुनने वाली सूची।
         */
        @JavascriptInterface
        public void shareImage(String cbId, String phone, String b64, String caption) {
            io.execute(() -> {
                try {
                    Uri u = cacheImage(b64, "ALFA-" + System.currentTimeMillis() + ".png");
                    runOnUiThread(() -> {
                        try {
                            Intent i = new Intent(Intent.ACTION_SEND);
                            i.setType("image/png");
                            i.putExtra(Intent.EXTRA_STREAM, u);
                            if (caption != null && !caption.isEmpty()) i.putExtra(Intent.EXTRA_TEXT, caption);
                            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                            String pkg = waPkg();
                            if (pkg != null) {
                                i.setPackage(pkg);
                                if (phone != null && phone.replaceAll("\\D", "").length() >= 10)
                                    i.putExtra("jid", phone.replaceAll("\\D", "") + "@s.whatsapp.net");
                                startActivity(i);
                            } else startActivity(Intent.createChooser(i, "भेजें"));
                            cb(cbId, ok());
                        } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
                    });
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        /** तस्वीर फ़ोन की गैलरी में: Pictures/ALFA हाज़िरी */
        @JavascriptInterface
        public void saveImage(String cbId, String name, String b64) {
            io.execute(() -> {
                try {
                    ContentResolver cr = getContentResolver();
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
                    v.put(MediaStore.MediaColumns.MIME_TYPE, "image/png");
                    Uri col;
                    if (Build.VERSION.SDK_INT >= 29) {
                        v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/ALFA हाज़िरी");
                        col = MediaStore.Images.Media.EXTERNAL_CONTENT_URI;
                    } else { cb(cbId, err("OLD", "Android 10 से पुराना फ़ोन — शेयर से सेव करें")); return; }
                    Uri u = cr.insert(col, v);
                    if (u == null) { cb(cbId, err("SAVE", "फ़ाइल नहीं बनी")); return; }
                    try (OutputStream o = cr.openOutputStream(u)) { o.write(Base64.decode(b64, Base64.DEFAULT)); }
                    JSONObject r = ok();
                    r.put("path", "Pictures/ALFA हाज़िरी/" + name);
                    cb(cbId, r);
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public String storeGet(String name) { return CryptoStore.get(MainActivity.this, name); }

        @JavascriptInterface
        public boolean storePut(String name, String value) { return CryptoStore.put(MainActivity.this, name, value); }

        /** CSV/बैकअप → Download/ALFA हाज़िरी (share=true हो तो साथ में भेजने की सूची भी) */
        @JavascriptInterface
        public void saveFile(String cbId, String name, String mime, String content, boolean share) {
            io.execute(() -> {
                try {
                    if (Build.VERSION.SDK_INT < 29) {   // पुराने फ़ोन: केवल शेयर
                        File d = new File(getCacheDir(), "share");
                        if (!d.exists()) d.mkdirs();
                        File f = new File(d, name);
                        try (FileOutputStream o = new FileOutputStream(f)) {
                            if (mime.startsWith("text/csv")) o.write(new byte[]{(byte) 0xEF, (byte) 0xBB, (byte) 0xBF});
                            o.write(content.getBytes(StandardCharsets.UTF_8));
                        }
                        Uri su = FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", f);
                        runOnUiThread(() -> shareUri(su, mime));
                        JSONObject r = ok(); r.put("path", name); cb(cbId, r); return;
                    }
                    ContentResolver cr = getContentResolver();
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
                    v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
                    v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/ALFA हाज़िरी");
                    v.put(MediaStore.MediaColumns.IS_PENDING, 1);
                    Uri u = cr.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
                    if (u == null) { cb(cbId, err("SAVE", "फ़ाइल नहीं बनी")); return; }
                    try (OutputStream o = cr.openOutputStream(u)) {
                        if (mime.startsWith("text/csv")) o.write(new byte[]{(byte) 0xEF, (byte) 0xBB, (byte) 0xBF}); // Excel में हिंदी सही दिखे
                        o.write(content.getBytes(StandardCharsets.UTF_8));
                    }
                    ContentValues done = new ContentValues();
                    done.put(MediaStore.MediaColumns.IS_PENDING, 0);
                    cr.update(u, done, null, null);
                    JSONObject r = ok();
                    r.put("path", "Download/ALFA हाज़िरी/" + name);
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
        public void vibrate(int ms) {
            runOnUiThread(() -> web.performHapticFeedback(ms > 60 ? HapticFeedbackConstants.LONG_PRESS : HapticFeedbackConstants.VIRTUAL_KEY,
                    HapticFeedbackConstants.FLAG_IGNORE_GLOBAL_SETTING));
        }

        /** स्कैन सफल = छोटी ऊँची बीप; ग़लत = लंबी नीची */
        @JavascriptInterface
        public void beep(boolean good) {
            try {
                if (tone == null) tone = new ToneGenerator(AudioManager.STREAM_NOTIFICATION, 90);
                if (good) tone.startTone(ToneGenerator.TONE_PROP_BEEP, 120);
                else tone.startTone(ToneGenerator.TONE_SUP_ERROR, 350);
            } catch (Exception ignored) {}
        }

        @JavascriptInterface
        public void keepScreenOn(boolean on) {
            runOnUiThread(() -> {
                if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            });
        }

        /** हर स्कैन/बदलाव पर ऐप ताज़ा सार भेजता है; AlertWorker सत्र ख़त्म होने के बाद सूचना दिखाता है। */
        @JavascriptInterface
        public void setAlerts(String json) {
            getSharedPreferences(AlertWorker.PREFS, MODE_PRIVATE).edit().putString("sum", json).apply();
            AlertWorker.schedule(MainActivity.this);
        }

        @JavascriptInterface
        public void requestNotify() {
            if (Build.VERSION.SDK_INT >= 33 && !has(Manifest.permission.POST_NOTIFICATIONS))
                runOnUiThread(() -> requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, RP_NOTIF));
        }

        @JavascriptInterface
        public void setBars(String color, boolean light) {
            runOnUiThread(() -> {
                Window w = getWindow();
                int c = Color.parseColor(color);
                w.setStatusBarColor(c);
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
