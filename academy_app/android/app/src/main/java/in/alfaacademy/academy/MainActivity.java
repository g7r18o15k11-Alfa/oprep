package in.alfaacademy.academy;

import android.Manifest;
import android.accounts.AccountManager;
import android.app.Activity;
import android.app.PendingIntent;
import android.content.ActivityNotFoundException;
import android.content.BroadcastReceiver;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.media.AudioManager;
import android.media.ToneGenerator;
import android.net.ConnectivityManager;
import android.net.NetworkCapabilities;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.CancellationSignal;
import android.os.Environment;
import android.os.ParcelFileDescriptor;
import android.print.PageRange;
import android.print.PdfWriter;
import android.print.PrintAttributes;
import android.print.PrintDocumentAdapter;
import android.print.PrintDocumentInfo;
import android.print.PrintManager;
import android.provider.MediaStore;
import android.provider.Settings;
import android.speech.RecognizerIntent;
import android.telephony.SmsManager;
import android.util.Base64;
import android.util.Log;
import android.view.HapticFeedbackConstants;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.PermissionRequest;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import android.widget.Toast;

import androidx.core.content.FileProvider;
import androidx.webkit.WebViewAssetLoader;

import com.google.android.gms.auth.GoogleAuthException;
import com.google.android.gms.auth.UserRecoverableAuthException;
import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.text.TextRecognition;
import com.google.mlkit.vision.text.TextRecognizer;
import com.google.mlkit.vision.text.latin.TextRecognizerOptions;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ALFA अकादमी: पूरा UI assets/www (HTML/JS) में। यह खोल केवल फ़ोन की क्षमताएँ देता है: Google खाता, एन्क्रिप्टेड डेटा,
 * कैमरा, कॉल, SMS, WhatsApp पर फ़ाइल, PDF बनाना, सहेजना, छापना, बोलकर लिखना, रसीद की तस्वीर से पाठ, सूचना।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net", BASE = "https://" + HOST + "/assets/www/", FOLDER = "ALFA अकादमी";
    private static final int RC_AUTH = 21, RC_PICK = 22, RC_FILE = 24, RC_TALK = 25, RP_CALL = 11, RP_SMS = 12, RP_NOTIF = 13, RP_CAM = 14;
    private static final String ACT_SMS = "in.alfaacademy.academy.SMS";

    /** ALFA फ़ोन (या कोई भी ऐप) यह action भेजे तो केवल उस छात्र का फ़ीस पन्ना खुलता है; पन्ना feeKey() से एक बार पढ़ता है */
    private static final String ACT_FEE = "in.alfaacademy.academy.FEE";
    private volatile String feeKey;
    /** आइकन वाला "QR स्कैन" और सूचना का टैप: पन्ने को केवल यह शब्द मिलता है ("qr" या "leads"), कोई डेटा नहीं */
    static final String ACT_QR = "in.alfaacademy.academy.QR", ACT_LEADS = "in.alfaacademy.academy.LEADS";
    private volatile String goTo;
    /** "मेरे ऐप": इनके सिवा कोई ऐप यहाँ से नहीं खुलता */
    private static final String[] MY = {"in.alfaacademy.dialer", "in.alfaacademy.papergen", "in.alfaacademy.studio", "in.alfaacademy.unlocker"};

    private FrameLayout root;
    private WebView web, printWeb;
    private WebViewAssetLoader loader;
    private final ExecutorService io = Executors.newSingleThreadExecutor(), net = Executors.newSingleThreadExecutor();   // token अलग धागे पर, ताकि PDF का काम उसे न रोके
    private String authCb, authEmail, pickCb, talkCb, smsCb, callNum;
    private boolean authRead;
    private PermissionRequest camReq;
    private ValueCallback<Uri[]> fileCb;
    private static long goneAt;      // पन्ना पिछली बार कब गिरा, और एक मिनट में कितनी बार
    private static int goneN;
    private ToneGenerator tone;
    private TextRecognizer ocr;
    private int smsReq = (int) (System.currentTimeMillis() & 0xFFFFFFF);   // हर टुकड़े का अलग PendingIntent (data नहीं: IntentFilter में data न होने से जवाब नहीं पहुँचता)
    private final Map<String, int[]> smsLeft = new HashMap<>();   // cbId → {बाकी टुकड़े, गड़बड़}

    private final BroadcastReceiver smsRx = new BroadcastReceiver() {
        @Override
        public void onReceive(Context c, Intent i) {
            String id = i.getStringExtra("cb");
            int[] s = smsLeft.get(id);
            if (s == null) return;
            if (getResultCode() != RESULT_OK) s[1] = getResultCode() == 0 ? 1 : getResultCode();
            if (--s[0] > 0) return;
            smsLeft.remove(id);
            cb(id, s[1] == 0 ? ok() : err("SEND", String.valueOf(s[1])));
        }
    };

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        SharedPreferences ui = getSharedPreferences("ui", MODE_PRIVATE);
        int bg = Color.parseColor(ui.getString("bg", "#0B0D14"));
        root = new FrameLayout(this);
        web = new WebView(this);
        web.setBackgroundColor(bg);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        root.addView(web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        setContentView(root);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMediaPlaybackRequiresUserGesture(false);   // स्कैन-कैमरा का <video> अपने-आप चले
        s.setCacheMode(WebSettings.LOAD_NO_CACHE);

        loader = new WebViewAssetLoader.Builder().setDomain(HOST)
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this)).build();
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return loader.shouldInterceptRequest(r.getUrl()); }
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                if (HOST.equals(r.getUrl().getHost())) return false;
                openExternal(r.getUrl().toString(), null);
                return true;
            }
            /** पन्ना चलाने वाली प्रक्रिया सिस्टम ने मारी (कम मेमोरी) या गिरी: न सँभालें तो Android पूरा ऐप चुपचाप बंद कर देता है। पन्ना नए सिरे से खोलते हैं; हर काम फ़ोन में पहले ही सहेजा होता है */
            @Override
            public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
                Log.w("ALFA", "पन्ना फिर से खोल रहे हैं, crash=" + d.didCrash());
                root.removeView(v);
                v.destroy();
                web = null;
                long now = System.currentTimeMillis();
                goneN = now - goneAt < 60000 ? goneN + 1 : 1;
                goneAt = now;
                if (goneN > 3) { toast("पन्ना नहीं खुल रहा। फ़ोन के दूसरे ऐप बंद करके फिर खोलिए"); finish(); } else recreate();
                return true;
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            /** getUserMedia: पहले Android की CAMERA अनुमति, फिर WebView को। */
            @Override
            public void onPermissionRequest(final PermissionRequest req) {
                runOnUiThread(() -> {
                    boolean cam = false;
                    for (String r : req.getResources()) if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(r)) cam = true;
                    if (!cam) { req.deny(); return; }
                    if (has(Manifest.permission.CAMERA)) req.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE});
                    else { camReq = req; requestPermissions(new String[]{Manifest.permission.CAMERA}, RP_CAM); }
                });
            }
            @Override
            public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (fileCb != null) fileCb.onReceiveValue(null);
                fileCb = cb;
                try {
                    String[] acc = p.getAcceptTypes();
                    String a = acc != null && acc.length > 0 && acc[0] != null ? acc[0] : "";
                    startActivityForResult(Intent.createChooser(new Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE)
                            .setType(a.startsWith("image") ? "image/*" : "*/*"), null), RC_FILE);
                } catch (Exception e) { fileCb = null; return false; }
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");
        AlertWorker.ensureChannel(this);
        IntentFilter f = new IntentFilter(ACT_SMS);
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(smsRx, f, Context.RECEIVER_NOT_EXPORTED); else registerReceiver(smsRx, f);
        if (state == null) takeFee(getIntent());
        web.loadUrl(BASE + "index.html");
    }

    private void takeFee(Intent i) {
        if (i != null && (i.getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0) {
            if (ACT_QR.equals(i.getAction())) goTo = "qr"; else if (ACT_LEADS.equals(i.getAction())) goTo = "leads";
        }
        if (i == null || !ACT_FEE.equals(i.getAction()) || (i.getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return;
        String k = null;
        try { k = i.getStringExtra("key"); } catch (RuntimeException ignored) {}   // दूसरे ऐप का बिगड़ा हुआ Bundle
        feeKey = k == null || k.trim().isEmpty() ? "?" : k.trim().substring(0, Math.min(80, k.trim().length()));
    }

    @Override
    protected void onNewIntent(Intent i) { super.onNewIntent(i); takeFee(i); if (feeKey != null) js("window.alfaFee&&window.alfaFee()"); if (goTo != null) js("window.alfaGo&&window.alfaGo()"); }

    @Override
    protected void onResume() { super.onResume(); js("window.alfaResume&&window.alfaResume()"); }

    @Override
    protected void onPause() { js("window.alfaPause&&window.alfaPause()"); super.onPause(); }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        if (web == null) return;
        web.evaluateJavascript("(window.__back&&window.__back())?'1':'0'", v -> {
            if (v == null || !v.contains("1")) moveTaskToBack(true);   // ऐप बंद नहीं, पीछे: अधूरा काम बचा रहे
        });
    }

    @Override
    protected void onDestroy() {
        try { unregisterReceiver(smsRx); } catch (Exception ignored) {}
        io.shutdown(); net.shutdown();
        if (tone != null) tone.release();
        super.onDestroy();
    }

    // ---------- JS कॉलबैक ----------
    /** यह अनुमति इस APK के manifest में है या नहीं (SMS वाली हटाकर बनी APK में पन्ना SMS ऐप वाला रास्ता चुनता है) */
    private boolean declared(String p) {
        try {
            String[] l = getPackageManager().getPackageInfo(getPackageName(), PackageManager.GET_PERMISSIONS).requestedPermissions;
            return l != null && java.util.Arrays.asList(l).contains(p);
        } catch (Exception e) { return true; }
    }

    private void js(String s) { runOnUiThread(() -> { if (web != null) web.evaluateJavascript(s, null); }); }

    private void cb(String id, JSONObject o) { if (id != null) js("window.__nb&&window.__nb(" + JSONObject.quote(id) + "," + JSONObject.quote(o.toString()) + ")"); }

    private static JSONObject ok() { JSONObject o = new JSONObject(); try { o.put("ok", true); } catch (Exception ignored) {} return o; }

    private static JSONObject err(String code, String msg) {
        JSONObject o = new JSONObject();
        try { o.put("ok", false); o.put("code", code); o.put("msg", msg == null ? "" : msg); } catch (Exception ignored) {}
        return o;
    }

    private void toast(String t) { runOnUiThread(() -> Toast.makeText(this, t, Toast.LENGTH_LONG).show()); }

    // ---------- बाहरी ऐप ----------
    private boolean openExternal(String url, String pkg) {
        try {
            Uri u = Uri.parse(url);
            Intent i = new Intent("tel".equals(u.getScheme()) ? Intent.ACTION_DIAL : Intent.ACTION_VIEW, u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            if (pkg != null && !pkg.isEmpty() && installed(pkg)) i.setPackage(pkg);
            startActivity(i);
            return true;
        } catch (ActivityNotFoundException e) { toast("यह खोलने वाला ऐप नहीं मिला"); return false; }
    }

    private boolean installed(String pkg) { try { getPackageManager().getPackageInfo(pkg, 0); return true; } catch (Exception e) { return false; } }
    private boolean has(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    private void doCall(String number, boolean direct) {
        try { startActivity(new Intent(direct ? Intent.ACTION_CALL : Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode(number)))); }
        catch (Exception e) { openExternal("tel:" + number, null); }
    }

    // ---------- Google खाता ----------
    private void fetchToken(final String id, final String email, final boolean ask, final boolean read) {
        net.execute(() -> {
            try { cb(id, ok().put("token", Auth.token(this, email, read)).put("email", email)); }
            catch (UserRecoverableAuthException ure) {
                Intent i = ure.getIntent();
                if (ask && i != null) { authCb = id; authEmail = email; authRead = read; runOnUiThread(() -> startActivityForResult(i, RC_AUTH)); }
                else cb(id, err("NEED_CONSENT", ""));
            } catch (GoogleAuthException e) { cb(id, err("AUTH", e.getMessage())); }
            catch (java.io.IOException e) { cb(id, err("OFFLINE", e.getMessage())); }
            catch (Exception e) { cb(id, err("ERROR", e.getMessage())); }
        });
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req == RC_FILE && fileCb != null) {
            Uri u = res == RESULT_OK && data != null ? data.getData() : null;
            fileCb.onReceiveValue(u != null ? new Uri[]{u} : null);
            fileCb = null;
        } else if (req == RC_AUTH) {
            String c = authCb; authCb = null;
            if (res == RESULT_OK && c != null) fetchToken(c, authEmail, false, authRead); else cb(c, err("CANCELLED", ""));
        } else if (req == RC_PICK) {
            String c = pickCb, name = res == RESULT_OK && data != null ? data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME) : null; pickCb = null;
            try { cb(c, name == null ? err("CANCELLED", "") : ok().put("email", name)); } catch (Exception ignored) {}
        } else if (req == RC_TALK) {
            String c = talkCb; talkCb = null;
            ArrayList<String> l = res == RESULT_OK && data != null ? data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS) : null;
            try { cb(c, l == null || l.isEmpty() ? err("CANCELLED", "") : ok().put("text", l.get(0))); } catch (Exception ignored) {}
        }
    }

    @Override
    public void onRequestPermissionsResult(int rc, String[] perms, int[] res) {
        super.onRequestPermissionsResult(rc, perms, res);
        boolean yes = res.length > 0 && res[0] == PackageManager.PERMISSION_GRANTED;
        if (rc == RP_CALL && callNum != null) { String n = callNum; callNum = null; doCall(n, yes); }
        else if (rc == RP_SMS && smsCb != null) { String c = smsCb; smsCb = null; cb(c, yes ? ok() : err("PERM", "")); }
        else if (rc == RP_CAM && camReq != null) {
            PermissionRequest r = camReq; camReq = null;
            if (yes) r.grant(new String[]{PermissionRequest.RESOURCE_VIDEO_CAPTURE}); else r.deny();
        }
    }

    // ---------- फ़ाइल ----------
    private static String clean(String n) { String x = n == null ? "" : n.trim().replaceAll("[\\\\/:*?\"<>|\\p{Cntrl}]", " "); return x.isEmpty() ? "ALFA" : x; }

    /** cache/share में जगह; एक दिन पुरानी फ़ाइलें हटती हैं */
    private File shareFile(String name) {
        File d = new File(getCacheDir(), "share");
        if (!d.exists()) d.mkdirs();
        File[] old = d.listFiles();
        if (old != null) for (File f : old) if (System.currentTimeMillis() - f.lastModified() > 86400000L) f.delete();
        return new File(d, clean(name));
    }

    /** केवल cache/share के भीतर की मौजूद फ़ाइल मान्य */
    private File known(String path) {
        try {
            File f = new File(path == null ? "" : path), d = new File(getCacheDir(), "share");
            return f.getCanonicalPath().startsWith(d.getCanonicalPath() + File.separator) && f.isFile() ? f : null;
        } catch (Exception e) { return null; }
    }

    private Uri uri(File f) { return FileProvider.getUriForFile(this, getPackageName() + ".files", f); }

    private static String mime(String n) { n = n.toLowerCase(java.util.Locale.ROOT); return n.endsWith(".pdf") ? "application/pdf" : n.endsWith(".png") ? "image/png" : n.endsWith(".jpg") ? "image/jpeg" : n.endsWith(".csv") ? "text/csv" : n.endsWith(".json") ? "application/json" : "application/octet-stream"; }

    /** तस्वीर → Pictures/ALFA अकादमी, बाकी → Download/ALFA अकादमी */
    private String publish(File f) throws Exception {
        if (Build.VERSION.SDK_INT < 29) throw new Exception("OLD");
        String mt = mime(f.getName());
        boolean img = mt.startsWith("image/");
        String dir = (img ? Environment.DIRECTORY_PICTURES : Environment.DIRECTORY_DOWNLOADS) + "/" + FOLDER;
        ContentResolver cr = getContentResolver();
        ContentValues v = new ContentValues();
        v.put(MediaStore.MediaColumns.DISPLAY_NAME, f.getName());
        v.put(MediaStore.MediaColumns.MIME_TYPE, mt);
        v.put(MediaStore.MediaColumns.RELATIVE_PATH, dir);
        v.put(MediaStore.MediaColumns.IS_PENDING, 1);
        Uri u = cr.insert(img ? MediaStore.Images.Media.EXTERNAL_CONTENT_URI : MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
        if (u == null) throw new Exception("insert");
        try (OutputStream o = cr.openOutputStream(u); InputStream i = new FileInputStream(f)) { byte[] b = new byte[65536]; int n; while ((n = i.read(b)) > 0) o.write(b, 0, n); }
        ContentValues d = new ContentValues();
        d.put(MediaStore.MediaColumns.IS_PENDING, 0);
        cr.update(u, d, null, null);
        return dir + "/" + f.getName();
    }

    // ---------- PDF: छिपे WebView में पन्ना खोलकर सीधे फ़ाइल ----------
    private static PrintAttributes a4() {
        return new PrintAttributes.Builder().setMediaSize(PrintAttributes.MediaSize.ISO_A4).setColorMode(PrintAttributes.COLOR_MODE_COLOR)
                .setResolution(new PrintAttributes.Resolution("pdf", "pdf", 600, 600)).setMinMargins(PrintAttributes.Margins.NO_MARGINS).build();
    }

    private void render(final String cbId, final String html, final File out) {
        if (printWeb != null) { root.removeView(printWeb); printWeb.destroy(); }
        final WebView pw = new WebView(this);
        pw.getSettings().setJavaScriptEnabled(true);
        pw.getSettings().setAllowFileAccess(false);
        pw.getSettings().setTextZoom(100);
        final boolean[] go = {false};
        final Runnable run = () -> { if (!go[0]) { go[0] = true; fonts(pw, cbId, out, 0); } };
        pw.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return loader.shouldInterceptRequest(r.getUrl()); }
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return true; }
            @Override
            public void onPageFinished(WebView v, String url) { pw.postDelayed(run, 200); }
        });
        printWeb = pw;
        root.addView(pw, 0, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        pw.loadDataWithBaseURL(BASE, html, "text/html", "UTF-8", null);
        pw.postDelayed(run, 8000);
    }

    private void fonts(final WebView pw, final String cbId, final File out, final int n) {
        pw.evaluateJavascript("document.fonts?document.fonts.status:'loaded'", v -> {
            if ((v == null || !v.contains("loaded")) && n < 25) { pw.postDelayed(() -> fonts(pw, cbId, out, n + 1), 150); return; }
            pw.postDelayed(() -> {
                try {
                    PdfWriter.write(pw.createPrintDocumentAdapter(out.getName()), a4(), out, (good, msg) -> {
                        try { cb(cbId, good && out.length() > 800 ? ok().put("file", out.getAbsolutePath()).put("kb", out.length() / 1024) : err("PDF", good ? "ख़ाली" : msg)); } catch (Exception ignored) {}
                    });
                } catch (Throwable e) { cb(cbId, err("PDF", e.getClass().getSimpleName() + ": " + e.getMessage())); }
            }, 350);
        });
    }

    private void printPdf(final File f) {
        try {
            ((PrintManager) getSystemService(PRINT_SERVICE)).print(f.getName(), new PrintDocumentAdapter() {
                @Override
                public void onLayout(PrintAttributes o, PrintAttributes n, CancellationSignal c, LayoutResultCallback cb, Bundle x) {
                    if (c.isCanceled()) { cb.onLayoutCancelled(); return; }
                    cb.onLayoutFinished(new PrintDocumentInfo.Builder(f.getName()).setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(), true);
                }
                @Override
                public void onWrite(PageRange[] p, ParcelFileDescriptor dest, CancellationSignal c, WriteResultCallback cb) {
                    try (InputStream i = new FileInputStream(f); OutputStream o = new FileOutputStream(dest.getFileDescriptor())) {
                        byte[] b = new byte[65536]; int n; while ((n = i.read(b)) > 0) o.write(b, 0, n);
                        cb.onWriteFinished(new PageRange[]{PageRange.ALL_PAGES});
                    } catch (Exception e) { cb.onWriteFailed(e.getMessage()); }
                }
            }, a4());
        } catch (Exception e) { toast("प्रिंट नहीं खुला: " + e.getMessage()); }
    }

    // ---------- JS पुल ----------
    private class Bridge {
        @JavascriptInterface
        public String feeKey() { String k = feeKey; feeKey = null; return k; }

        @JavascriptInterface
        public String goTo() { String k = goTo; goTo = null; return k; }

        // --- मेरे ऐप, QR ---
        @JavascriptInterface
        public String myApps() { JSONArray a = new JSONArray(); for (String p : MY) if (getPackageManager().getLaunchIntentForPackage(p) != null) a.put(p); return a.toString(); }

        @JavascriptInterface
        public boolean openApp(String pkg) {
            if (!java.util.Arrays.asList(MY).contains(pkg)) return false;
            Intent i = getPackageManager().getLaunchIntentForPackage(pkg);
            if (i == null) return false;
            try { startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); return true; } catch (Exception e) { return false; }
        }

        // --- निजी पन्ने: टू-डू, नोटबुक, डायरी, पासवर्ड ---
        @JavascriptInterface
        public boolean mineGate(boolean on) { return Mine.gate(MainActivity.this, on); }

        @JavascriptInterface
        public boolean mineOpen(String route) { return Mine.open(MainActivity.this, route); }

        /** QR से पढ़ा लिंक, निदेशक के "खोलें" दबाने पर: केवल http और https */
        @JavascriptInterface
        public boolean openWeb(String url) {
            if (url == null || !(url.startsWith("https://") || url.startsWith("http://"))) return false;
            return view(url);
        }

        /** केवल upi://pay; रक़म और नाम UPI ऐप ख़ुद दिखाता है, भुगतान वहीं PIN से */
        @JavascriptInterface
        public boolean openUpi(String url) {
            if (url == null || !url.regionMatches(true, 0, "upi://pay?", 0, 10)) return false;
            return view("upi://pay?" + url.substring(10));
        }

        private boolean view(String url) {
            try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); return true; } catch (Exception e) { return false; }
        }

        @JavascriptInterface
        public void copy(String text) { runOnUiThread(() -> { try { ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("ALFA", text)); } catch (Exception ignored) {} }); }

        @JavascriptInterface
        public void shareText(String text) { runOnUiThread(() -> { try { startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null)); } catch (Exception ignored) {} }); }

        /** {id, email, n}: नई पूछताछ की सूचना चालू; "" = बंद और पता भी मिटे (कोच रूप या दूसरा खाता) */
        @JavascriptInterface
        public void watchLeads(String json) { LeadWatch.set(MainActivity.this, json); }

        @JavascriptInterface
        public String info() {
            try {
                return new JSONObject().put("version", getPackageManager().getPackageInfo(getPackageName(), 0).versionName).put("sdk", Build.VERSION.SDK_INT)
                        .put("wa", installed("com.whatsapp")).put("wab", installed("com.whatsapp.w4b")).put("bridge", 1)
                        .put("sms", declared(Manifest.permission.SEND_SMS)).toString();
            } catch (Exception e) { return "{}"; }
        }

        @JavascriptInterface
        public boolean isOnline() {
            try {
                ConnectivityManager m = (ConnectivityManager) getSystemService(CONNECTIVITY_SERVICE);
                NetworkCapabilities n = m.getNetworkCapabilities(m.getActiveNetwork());
                return n != null && n.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET);
            } catch (Exception e) { return true; }
        }

        @JavascriptInterface
        public void pickAccount(String cbId) {
            runOnUiThread(() -> {
                try { pickCb = cbId; startActivityForResult(AccountManager.newChooseAccountIntent(null, null, new String[]{"com.google"}, null, null, null, null), RC_PICK); }
                catch (Exception e) { pickCb = null; cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        /** read=true: केवल रसीद की फ़ोटो पढ़ने वाली अलग अनुमति */
        @JavascriptInterface
        public void getToken(String cbId, String email, boolean ask, boolean read) { fetchToken(cbId, email, ask, read); }

        @JavascriptInterface
        public void clearToken(String token) { net.execute(() -> Auth.clear(MainActivity.this, token)); }

        // --- डेटा ---
        @JavascriptInterface
        public String storeGet(String name) { return CryptoStore.get(MainActivity.this, name); }
        @JavascriptInterface
        public boolean storePut(String name, String value) { return CryptoStore.put(MainActivity.this, name, value); }
        @JavascriptInterface
        public String storeKeys(String prefix) { return CryptoStore.keys(MainActivity.this, prefix); }

        // --- कॉल, संदेश ---
        @JavascriptInterface
        public void call(String number) {
            runOnUiThread(() -> {
                if (!declared(Manifest.permission.CALL_PHONE)) doCall(number, false);   // डायलर नंबर भरकर खुले, कॉल हाथ से
                else if (has(Manifest.permission.CALL_PHONE)) doCall(number, true);
                else { callNum = number; requestPermissions(new String[]{Manifest.permission.CALL_PHONE}, RP_CALL); }
            });
        }

        @JavascriptInterface
        public boolean openUrl(String url, String pkg) {
            if (url == null || !url.startsWith("https://")) return false;
            runOnUiThread(() -> openExternal(url, pkg));
            return true;
        }

        /** फ़ोन का SMS ऐप खुलेगा, नंबर और संदेश भरे हुए; भेजना हाथ से। इसमें कोई अनुमति नहीं लगती */
        @JavascriptInterface
        public void smsOpen(String cbId, String number, String text) {
            runOnUiThread(() -> {
                try {
                    startActivity(new Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:" + number)).putExtra("sms_body", text));
                    cb(cbId, ok());
                } catch (Exception e) { cb(cbId, err("NOSMS", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void askSms(String cbId) {
            runOnUiThread(() -> {
                if (has(Manifest.permission.SEND_SMS)) cb(cbId, ok());
                else { smsCb = cbId; requestPermissions(new String[]{Manifest.permission.SEND_SMS}, RP_SMS); }
            });
        }

        /** एक SMS अपनी SIM से; जवाब तब आता है जब फ़ोन "भेज दिया" या "नहीं गया" बताए */
        @JavascriptInterface
        public void sendSms(String cbId, String number, String text) {
            runOnUiThread(() -> {
                if (!has(Manifest.permission.SEND_SMS)) { cb(cbId, err("PERM", "")); return; }
                try {
                    SmsManager m = Build.VERSION.SDK_INT >= 31 ? getSystemService(SmsManager.class) : SmsManager.getDefault();
                    ArrayList<String> parts = m.divideMessage(text);
                    ArrayList<PendingIntent> pi = new ArrayList<>();
                    smsLeft.put(cbId, new int[]{parts.size(), 0});
                    for (int i = 0; i < parts.size(); i++) pi.add(PendingIntent.getBroadcast(MainActivity.this, ++smsReq,
                            new Intent(ACT_SMS).setPackage(getPackageName()).putExtra("cb", cbId), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_ONE_SHOT));
                    m.sendMultipartTextMessage(number, null, parts, pi, null);
                } catch (Exception e) { smsLeft.remove(cbId); cb(cbId, err("SEND", e.getMessage())); }
            });
        }

        // --- फ़ाइल बनाना, भेजना, सहेजना, छापना ---
        /** base64 → cache/share → {file} */
        @JavascriptInterface
        public void makeFile(String cbId, String name, String b64) {
            io.execute(() -> {
                try {
                    File f = shareFile(name);
                    try (FileOutputStream o = new FileOutputStream(f)) { o.write(Base64.decode(b64, Base64.DEFAULT)); }
                    cb(cbId, ok().put("file", f.getAbsolutePath()).put("kb", f.length() / 1024));
                } catch (Throwable e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void makePdf(String cbId, String html, String name) { runOnUiThread(() -> render(cbId, html, shareFile(name.endsWith(".pdf") ? name : name + ".pdf"))); }

        /**
         * files = JSON सूची (makeFile/makePdf वाले पथ)। phone "91XXXXXXXXXX" हो और pkg WhatsApp हो तो सीधे उसी की चैट।
         * संदेश साथ भी जाता है और क्लिपबोर्ड में भी, क्योंकि कई फ़ाइलों के साथ WhatsApp उसे कभी-कभी छोड़ देता है।
         */
        @JavascriptInterface
        public void shareFiles(String cbId, String files, String phone, String text, String pkg) {
            runOnUiThread(() -> {
                try {
                    JSONArray a = new JSONArray(files);
                    ArrayList<Uri> l = new ArrayList<>();
                    String mt = null;
                    for (int i = 0; i < a.length(); i++) {
                        File f = known(a.getString(i));
                        if (f == null) { cb(cbId, err("NOFILE", "")); return; }
                        l.add(uri(f));
                        String m = mime(f.getName());
                        mt = mt == null || mt.equals(m) ? m : "*/*";
                    }
                    Intent i = new Intent(l.size() > 1 ? Intent.ACTION_SEND_MULTIPLE : Intent.ACTION_SEND).setType(mt).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    if (l.size() > 1) i.putParcelableArrayListExtra(Intent.EXTRA_STREAM, l); else i.putExtra(Intent.EXTRA_STREAM, l.get(0));
                    ClipData cd = ClipData.newRawUri("", l.get(0));
                    for (int k = 1; k < l.size(); k++) cd.addItem(new ClipData.Item(l.get(k)));
                    i.setClipData(cd);
                    if (text != null && !text.isEmpty()) {
                        i.putExtra(Intent.EXTRA_TEXT, text);
                        ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("ALFA", text));
                    }
                    String n = phone == null ? "" : phone.replaceAll("\\D", "");
                    if (pkg != null && !pkg.isEmpty() && installed(pkg)) {
                        i.setPackage(pkg);
                        if (n.length() >= 10) i.putExtra("jid", n + "@s.whatsapp.net");
                        startActivity(i);
                    } else startActivity(Intent.createChooser(i, null));
                    cb(cbId, ok());
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void saveFile(String cbId, String path) {
            io.execute(() -> {
                try { File f = known(path); cb(cbId, f == null ? err("NOFILE", "") : ok().put("path", publish(f))); }
                catch (Exception e) { cb(cbId, err("OLD".equals(e.getMessage()) ? "OLD" : "ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void printFile(String path) { runOnUiThread(() -> { File f = known(path); if (f != null && f.getName().endsWith(".pdf")) printPdf(f); }); }

        // --- बोलकर लिखना, रसीद पढ़ना ---
        @JavascriptInterface
        public void talk(String cbId, String lang) {
            runOnUiThread(() -> {
                try {
                    talkCb = cbId;
                    startActivityForResult(new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang), RC_TALK);
                } catch (Exception e) { talkCb = null; cb(cbId, err("NO_TALK", "")); }
            });
        }

        /** तस्वीर → पाठ की पंक्तियाँ [{t, y, h}]; सब फ़ोन में */
        @JavascriptInterface
        public void ocr(String cbId, String b64) {
            io.execute(() -> {
                try {
                    byte[] b = Base64.decode(b64, Base64.DEFAULT);
                    Bitmap bm = BitmapFactory.decodeByteArray(b, 0, b.length);
                    if (bm == null) { cb(cbId, err("IMAGE", "")); return; }
                    if (ocr == null) ocr = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS);
                    ocr.process(InputImage.fromBitmap(bm, 0)).addOnSuccessListener(t -> {
                        try {
                            JSONArray a = new JSONArray();
                            for (com.google.mlkit.vision.text.Text.TextBlock k : t.getTextBlocks()) for (com.google.mlkit.vision.text.Text.Line l : k.getLines())
                                a.put(new JSONObject().put("t", l.getText()).put("y", l.getBoundingBox() == null ? 0 : l.getBoundingBox().top).put("h", l.getBoundingBox() == null ? 0 : l.getBoundingBox().height()));
                            cb(cbId, ok().put("lines", a));
                        } catch (Exception e) { cb(cbId, err("OCR", e.getMessage())); }
                    }).addOnFailureListener(e -> cb(cbId, err("OCR", e.getMessage())));
                } catch (Throwable e) { cb(cbId, err("OCR", e.getMessage())); }
            });
        }

        // --- छोटी चीज़ें ---
        @JavascriptInterface
        public void beep(boolean good) {
            try {
                if (tone == null) tone = new ToneGenerator(AudioManager.STREAM_NOTIFICATION, 90);
                if (good) tone.startTone(ToneGenerator.TONE_PROP_BEEP, 120); else tone.startTone(ToneGenerator.TONE_SUP_ERROR, 350);
            } catch (Exception ignored) {}
            runOnUiThread(() -> { if (web != null) web.performHapticFeedback(good ? HapticFeedbackConstants.VIRTUAL_KEY : HapticFeedbackConstants.LONG_PRESS); });
        }

        @JavascriptInterface
        public void keepOn(boolean on) {
            runOnUiThread(() -> { if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); });
        }

        /** [{id, at, title, text}] */
        @JavascriptInterface
        public void setAlerts(String json) {
            getSharedPreferences(AlertWorker.PREFS, MODE_PRIVATE).edit().putString("list", json).apply();
            AlertWorker.schedule(MainActivity.this);
        }

        @JavascriptInterface
        public void askNotify() {
            if (Build.VERSION.SDK_INT >= 33 && !has(Manifest.permission.POST_NOTIFICATIONS))
                runOnUiThread(() -> requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, RP_NOTIF));
        }

        @JavascriptInterface
        public void appSettings() {
            runOnUiThread(() -> startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()))));
        }

        @JavascriptInterface
        @SuppressWarnings("deprecation")
        public void setBars(String color, boolean light) {
            runOnUiThread(() -> {
                try {
                    int c = Color.parseColor(color);
                    getSharedPreferences("ui", MODE_PRIVATE).edit().putString("bg", color).apply();
                    Window w = getWindow();
                    w.setStatusBarColor(c); w.setNavigationBarColor(c);
                    int m = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR, f = w.getDecorView().getSystemUiVisibility();
                    w.getDecorView().setSystemUiVisibility(light ? f | m : f & ~m);
                } catch (Exception ignored) {}
            });
        }
    }
}
