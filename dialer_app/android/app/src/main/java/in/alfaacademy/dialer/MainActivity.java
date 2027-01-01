package in.alfaacademy.dialer;

import android.Manifest;
import android.accounts.AccountManager;
import android.app.Activity;
import android.app.NotificationManager;
import android.app.role.RoleManager;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ContentProviderOperation;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.database.ContentObserver;
import android.database.Cursor;
import android.graphics.Color;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.provider.BlockedNumberContract.BlockedNumbers;
import android.provider.CallLog;
import android.provider.ContactsContract;
import android.provider.ContactsContract.CommonDataKinds.Phone;
import android.provider.ContactsContract.CommonDataKinds.StructuredName;
import android.provider.MediaStore;
import android.provider.Settings;
import android.speech.RecognizerIntent;
import android.telecom.PhoneAccountHandle;
import android.telecom.TelecomManager;
import android.util.Base64;
import android.view.View;
import android.view.Window;
import android.webkit.JavascriptInterface;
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

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * सूची, कीपैड और अकादमी का पर्दा (assets/www)। कॉल का पर्दा इसमें नहीं है (CallActivity, अलग प्रक्रिया)।
 * यह खोल पन्ने को फ़ोन की क्षमताएँ देता है: कॉन्टैक्ट, कॉल-सूची, ब्लॉक, नोट, शेड्यूल, Google खाता, फ़ोटो।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final int RC_AUTH = 21, RC_PICK = 22, RC_FILE = 23, RC_SPEAK = 24, RC_ROLE = 25, RC_SET = 26, RC_TONE = 27, RP = 11, RP_LOG = 12;

    private WebView web;
    private final ExecutorService io = Executors.newSingleThreadExecutor(), net = Executors.newSingleThreadExecutor();
    private final Handler h = new Handler(Looper.getMainLooper());
    private String authCb, authEmail, pickCb, speakCb, toneCb;
    private Runnable logGo;                // कॉल-सूची बदलने की अनुमति मिलते ही यह काम
    private ValueCallback<Uri[]> files;
    private File cam;
    private boolean ready;
    private JSONObject waiting;
    private ContentObserver logs, people;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor(Db.kv(this, "bg", "#05060a")));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        setContentView(web);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setCacheMode(WebSettings.LOAD_NO_CACHE);
        final WebViewAssetLoader loader = new WebViewAssetLoader.Builder().setDomain(HOST)
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
                .addPathHandler("/photo/", p -> {
                    try {
                        if (!p.matches("[A-Za-z0-9_-]+\\.jpg")) return null;
                        File f = new File(new File(getFilesDir(), "photo"), p);
                        return f.exists() ? new WebResourceResponse("image/jpeg", null, new java.io.FileInputStream(f)) : null;
                    } catch (Exception e) { return null; }
                }).build();
        web.setWebViewClient(new WebViewClient() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return loader.shouldInterceptRequest(r.getUrl()); }
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                if (HOST.equals(r.getUrl().getHost())) return false;
                Tel.start(MainActivity.this, new Intent(Intent.ACTION_VIEW, r.getUrl()));
                return true;
            }
            @Override public boolean onRenderProcessGone(WebView v, android.webkit.RenderProcessGoneDetail d) { recreate(); return true; }
        });
        web.setWebChromeClient(new WebChromeClient() {
            @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (files != null) files.onReceiveValue(null);
                files = cb;
                Intent g = new Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
                String t = p.getAcceptTypes().length > 0 ? p.getAcceptTypes()[0] : "";
                boolean img = t.startsWith("image/");
                if (img) g.setType("image/*");
                Intent c = Intent.createChooser(g, img ? L.t("फ़ोटो कहाँ से", "Photo from") : L.t("फ़ाइल चुनें", "Choose file"));
                if (img) try {        // फ़ोन का कैमरा ऐप खुलता है, इसलिए CAMERA अनुमति नहीं चाहिए
                    File d = new File(getCacheDir(), "cam");
                    d.mkdirs();
                    cam = new File(d, "p" + System.currentTimeMillis() + ".jpg");
                    c.putExtra(Intent.EXTRA_INITIAL_INTENTS, new Intent[]{new Intent(MediaStore.ACTION_IMAGE_CAPTURE).putExtra(MediaStore.EXTRA_OUTPUT, FileProvider.getUriForFile(MainActivity.this, getPackageName() + ".files", cam)).addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)});
                } catch (Exception ignored) {}
                try { startActivityForResult(c, RC_FILE); } catch (Exception e) { files = null; return false; }
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");
        io.execute(() -> { try { RemReceiver.plan(getApplicationContext()); } catch (Exception ignored) {} });
        take(getIntent());
        web.loadUrl("https://" + HOST + "/assets/www/index.html");
    }

    // ---------- बाहर से आया काम: नंबर मिलाना, जवाब, शेड्यूल … ----------
    private void take(Intent i) {
        if (i == null) return;
        try {
            JSONObject o = new JSONObject();
            Uri u = i.getData();
            if (i.getStringExtra("act") != null) { o.put("act", i.getStringExtra("act")); o.put("num", i.getStringExtra("num")); i.removeExtra("act"); }
            else if (u != null && "tel".equals(u.getScheme())) { o.put("act", "dial"); o.put("num", Uri.decode(u.getSchemeSpecificPart())); i.setData(null); }
            else if (Intent.ACTION_DIAL.equals(i.getAction())) { o.put("act", "pad"); i.setAction(null); }
            else if (Intent.ACTION_VIEW.equals(i.getAction())) { o.put("act", "recent"); i.setAction(null); }
            else return;
            waiting = o;
            push();
        } catch (Exception ignored) {}
    }

    private void push() { if (ready && waiting != null) { js("window.alfaIntent&&window.alfaIntent(" + waiting + ")"); waiting = null; } }
    private void js(String s) { runOnUiThread(() -> { if (web != null) web.evaluateJavascript(s, null); }); }
    private void evt(String k) { js("window.alfaEvt&&window.alfaEvt('" + k + "')"); }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); take(i); }

    @Override
    protected void onResume() {
        super.onResume();
        L.load(this);
        watch();
        phoneState();
        card("again");
        evt("resume");
    }

    /** मूल डायलर वाली कॉल का कार्ड (:call प्रक्रिया): again = कॉल के बीच ऐप खुला, back = कार्ड से खुला काम पूरा */
    private void card(String act) { if (!Tel.isDefault(this)) sendBroadcast(new Intent(this, ActReceiver.class).setAction(act)); }
    @Override protected void onStop() { super.onStop(); card("back"); }

    /** READ_PHONE_STATE उसी समूह की है जिसमें "कॉल करना" है; वह मिली हो तो फ़ोन यह बिना कुछ पूछे दे देता है। 1.2.3 से ऊपर आने वालों के लिए */
    private void phoneState() {
        if (!has(Manifest.permission.CALL_PHONE) || has(Manifest.permission.READ_PHONE_STATE) || "1".equals(Db.kv(this, "askedS", "0"))) return;
        Db.kvSet(this, "askedS", "1");
        requestPermissions(new String[]{Manifest.permission.READ_PHONE_STATE}, RP);
    }

    private void watch() {
        try {
            if (logs == null && has(Manifest.permission.READ_CALL_LOG)) getContentResolver().registerContentObserver(CallLog.Calls.CONTENT_URI, true, logs = obs("calls"));
            if (people == null && has(Manifest.permission.READ_CONTACTS)) getContentResolver().registerContentObserver(ContactsContract.Contacts.CONTENT_URI, true, people = obs("contacts"));
        } catch (Exception ignored) {}
    }

    private ContentObserver obs(String k) {
        return new ContentObserver(h) {
            private final Runnable r = () -> evt(k);
            @Override public void onChange(boolean self) { h.removeCallbacks(r); h.postDelayed(r, 700); }
        };
    }

    @Override
    public void onBackPressed() {
        web.evaluateJavascript("(window.alfaBack&&window.alfaBack())?'1':'0'", v -> { if (v == null || !v.contains("1")) moveTaskToBack(true); });
    }

    @Override
    protected void onDestroy() {
        if (logs != null) getContentResolver().unregisterContentObserver(logs);
        if (people != null) getContentResolver().unregisterContentObserver(people);
        io.shutdown();
        net.shutdown();
        super.onDestroy();
    }

    private boolean has(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    // ---------- JS कॉलबैक ----------
    private void cb(String id, JSONObject o) { if (id != null) js("window.__nb&&window.__nb(" + JSONObject.quote(id) + "," + JSONObject.quote(o.toString()) + ")"); }
    private static JSONObject ok() { JSONObject o = new JSONObject(); try { o.put("ok", true); } catch (Exception ignored) {} return o; }
    private static JSONObject err(String code, String msg) { JSONObject o = new JSONObject(); try { o.put("ok", false); o.put("code", code); o.put("msg", msg == null ? "" : msg); } catch (Exception ignored) {} return o; }

    private interface Job { Object run() throws Exception; }
    private void bg(String id, Job j) { io.execute(() -> { try { JSONObject o = ok(); o.put("v", j.run()); cb(id, o); } catch (Exception e) { cb(id, err("ERROR", String.valueOf(e.getMessage()))); } }); }

    // ---------- Google खाता ----------
    private void fetchToken(final String id, final String email, final boolean ask) {
        net.execute(() -> {
            try { JSONObject o = ok(); o.put("token", Auth.token(this, email)); o.put("email", email); cb(id, o); }
            catch (UserRecoverableAuthException u) {
                Intent i = u.getIntent();
                if (ask && i != null) { authCb = id; authEmail = email; runOnUiThread(() -> startActivityForResult(i, RC_AUTH)); }
                else cb(id, err("NEED_CONSENT", "अनुमति देनी है"));
            }
            catch (GoogleAuthException g) { cb(id, err("AUTH", String.valueOf(g.getMessage()))); }
            catch (java.io.IOException x) { cb(id, err("OFFLINE", String.valueOf(x.getMessage()))); }
            catch (Exception e) { cb(id, err("ERROR", String.valueOf(e.getMessage()))); }
        });
    }

    @Override
    protected void onActivityResult(int rc, int res, Intent d) {
        super.onActivityResult(rc, res, d);
        if (rc == RC_AUTH) { String c = authCb; authCb = null; if (res == RESULT_OK && c != null) fetchToken(c, authEmail, false); else cb(c, err("CANCELLED", "अनुमति नहीं दी गई")); }
        else if (rc == RC_PICK) {
            String c = pickCb, n = res == RESULT_OK && d != null ? d.getStringExtra(AccountManager.KEY_ACCOUNT_NAME) : null;
            pickCb = null;
            if (n == null) { cb(c, err("CANCELLED", "खाता नहीं चुना")); return; }
            try { JSONObject o = ok(); o.put("email", n); cb(c, o); } catch (Exception ignored) {}
        } else if (rc == RC_FILE) {
            Uri[] u = null;
            if (res == RESULT_OK) { if (d != null && d.getData() != null) u = new Uri[]{d.getData()}; else if (cam != null && cam.length() > 0) u = new Uri[]{Uri.fromFile(cam)}; }
            if (u != null && "file".equals(u[0].getScheme())) u[0] = FileProvider.getUriForFile(this, getPackageName() + ".files", cam);
            if (files != null) files.onReceiveValue(u);
            files = null;
            cam = null;
        } else if (rc == RC_SPEAK) {
            ArrayList<String> l = d == null ? null : d.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
            if (l == null || l.isEmpty()) cb(speakCb, err("CANCELLED", "")); else try { JSONObject o = ok(); o.put("v", l.get(0)); cb(speakCb, o); } catch (Exception ignored) {}
        } else if (rc == RC_TONE) {
            String c = toneCb;
            toneCb = null;
            if (res != RESULT_OK || d == null) { cb(c, err("CANCELLED", "")); return; }
            Uri u = d.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI);
            try { JSONObject o = ok(); o.put("v", u == null ? "sil" : RingtoneManager.isDefault(u) ? "def" : u.toString()); o.put("name", u == null || RingtoneManager.isDefault(u) ? "" : People.tone(this, u.toString())); cb(c, o); } catch (Exception ignored) {}
        } else if (rc == RC_ROLE || rc == RC_SET) { App.unsafe(this); evt("setup"); }
    }

    @Override public void onRequestPermissionsResult(int rc, String[] p, int[] r) { super.onRequestPermissionsResult(rc, p, r); if (rc == RP_LOG) { Runnable g = logGo; logGo = null; if (g != null) g.run(); return; } watch(); evt("setup"); }

    // ---------- फ़ोन के कॉन्टैक्ट ----------
    private JSONArray contacts() throws Exception {
        Map<Long, JSONObject> m = new LinkedHashMap<>();
        if (!has(Manifest.permission.READ_CONTACTS)) return new JSONArray();
        try (Cursor q = getContentResolver().query(Phone.CONTENT_URI, new String[]{Phone.CONTACT_ID, Phone.DISPLAY_NAME_PRIMARY, Phone.NUMBER, Phone.STARRED, Phone.PHOTO_THUMBNAIL_URI, Phone.PHOTO_ID, Phone.PHOTO_FILE_ID}, null, null, null)) {
            while (q != null && q.moveToNext()) {
                JSONObject o = m.get(q.getLong(0));
                if (o == null) {
                    o = new JSONObject();
                    o.put("id", q.getLong(0));
                    o.put("name", q.getString(1) == null ? "" : q.getString(1));
                    o.put("nums", new JSONArray());
                    o.put("star", q.getInt(3));
                    o.put("ph", q.getString(4) == null ? "" : q.getLong(5) + "." + q.getLong(6));     // तस्वीर बदले तो यह भी बदले
                    m.put(q.getLong(0), o);
                }
                JSONArray n = o.getJSONArray("nums");
                boolean dup = false;
                for (int i = 0; i < n.length(); i++) if (Db.key(n.getString(i)).equals(Db.key(q.getString(2)))) dup = true;
                if (!dup && q.getString(2) != null) n.put(q.getString(2));
            }
        }
        return new JSONArray(m.values());
    }

    private String thumb(long id) throws Exception {
        try (java.io.InputStream in = ContactsContract.Contacts.openContactPhotoInputStream(getContentResolver(), android.content.ContentUris.withAppendedId(ContactsContract.Contacts.CONTENT_URI, id))) {
            if (in == null) return "";
            java.io.ByteArrayOutputStream b = new java.io.ByteArrayOutputStream();
            byte[] x = new byte[8192];
            for (int n; (n = in.read(x)) > 0; ) b.write(x, 0, n);
            return "data:image/jpeg;base64," + Base64.encodeToString(b.toByteArray(), Base64.NO_WRAP);
        }
    }

    private void insert(ArrayList<ContentProviderOperation> op, String email, String name, List<String> nums) {
        int at = op.size();
        op.add(ContentProviderOperation.newInsert(ContactsContract.RawContacts.CONTENT_URI).withValue(ContactsContract.RawContacts.ACCOUNT_TYPE, email == null ? null : "com.google").withValue(ContactsContract.RawContacts.ACCOUNT_NAME, email).build());
        op.add(ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValueBackReference(ContactsContract.Data.RAW_CONTACT_ID, at).withValue(ContactsContract.Data.MIMETYPE, StructuredName.CONTENT_ITEM_TYPE).withValue(StructuredName.DISPLAY_NAME, name).build());
        for (String n : nums) op.add(ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValueBackReference(ContactsContract.Data.RAW_CONTACT_ID, at).withValue(ContactsContract.Data.MIMETYPE, Phone.CONTENT_ITEM_TYPE).withValue(Phone.NUMBER, n).withValue(Phone.TYPE, Phone.TYPE_MOBILE).build());
    }

    private static List<String> strs(JSONArray a) throws Exception { List<String> l = new ArrayList<>(); for (int i = 0; i < a.length(); i++) if (!a.getString(i).trim().isEmpty()) l.add(a.getString(i).trim()); return l; }

    private int save(JSONArray a, String email) throws Exception {
        int n = 0;
        for (int i = 0; i < a.length(); i += 40) {
            for (String em : email == null || email.isEmpty() ? new String[]{null} : new String[]{email, null}) {
                ArrayList<ContentProviderOperation> op = new ArrayList<>();
                int k = 0;
                for (int j = i; j < Math.min(a.length(), i + 40); j++, k++) insert(op, em, a.getJSONObject(j).getString("name"), strs(a.getJSONObject(j).getJSONArray("nums")));
                try { getContentResolver().applyBatch(ContactsContract.AUTHORITY, op); n += k; break; } catch (Exception e) { if (em == null) throw e; }     // Google खाता न चले तो फ़ोन में
            }
        }
        return n;
    }

    // ---------- कॉल-सूची ----------
    private JSONArray calls(int max, long since) throws Exception {
        JSONArray out = new JSONArray();
        if (!has(Manifest.permission.READ_CALL_LOG)) return out;
        List<PhoneAccountHandle> sims = Tel.sims(this);
        try (Cursor q = getContentResolver().query(CallLog.Calls.CONTENT_URI, new String[]{CallLog.Calls.NUMBER, CallLog.Calls.TYPE, CallLog.Calls.DATE, CallLog.Calls.DURATION, CallLog.Calls.CACHED_NAME, CallLog.Calls.PHONE_ACCOUNT_ID, CallLog.Calls.NUMBER_PRESENTATION, CallLog.Calls._ID}, CallLog.Calls.DATE + ">?", new String[]{"" + since}, CallLog.Calls.DATE + " DESC")) {
            while (q != null && q.moveToNext() && out.length() < max) {
                JSONObject o = new JSONObject();
                o.put("n", q.getInt(6) == CallLog.Calls.PRESENTATION_ALLOWED && q.getString(0) != null ? q.getString(0) : "");
                o.put("i", q.getLong(7));
                o.put("t", q.getInt(1));
                o.put("at", q.getLong(2));
                o.put("d", q.getLong(3));
                if (q.getString(4) != null) o.put("c", q.getString(4));
                if (sims.size() > 1) for (int i = 0; i < sims.size(); i++) if (sims.get(i).getId().equals(q.getString(5))) o.put("s", i + 1);
                out.put(o);
            }
        }
        return out;
    }

    /** कॉल-सूची से हटाना: num भरा हो तो उस नंबर की सारी (पुरानी भी), वरना केवल ids। नोट, लीड और कॉन्टैक्ट को यह नहीं छूता */
    private int callsDel(JSONArray ids, String num) throws Exception {
        List<Long> l = new ArrayList<>();
        for (int i = 0; i < ids.length(); i++) l.add(ids.getLong(i));
        String k = Db.key(num);
        if (!k.isEmpty()) try (Cursor q = getContentResolver().query(CallLog.Calls.CONTENT_URI, new String[]{CallLog.Calls._ID, CallLog.Calls.NUMBER}, CallLog.Calls.NUMBER_PRESENTATION + "=" + CallLog.Calls.PRESENTATION_ALLOWED, null, null)) {
            while (q != null && q.moveToNext()) if (k.equals(Db.key(q.getString(1))) && !l.contains(q.getLong(0))) l.add(q.getLong(0));
        }
        int n = 0;
        for (int i = 0; i < l.size(); i += 200) n += getContentResolver().delete(CallLog.Calls.CONTENT_URI, CallLog.Calls._ID + " IN (" + android.text.TextUtils.join(",", l.subList(i, Math.min(l.size(), i + 200))) + ")", null);
        return n;
    }

    // ---------- WhatsApp वीडियो (कॉन्टैक्ट में WhatsApp की अपनी पंक्ति से) ----------
    private boolean waVideo(String num) {
        try (Cursor q = getContentResolver().query(ContactsContract.Data.CONTENT_URI, new String[]{ContactsContract.Data._ID, ContactsContract.Data.DATA1, ContactsContract.Data.MIMETYPE}, ContactsContract.Data.MIMETYPE + " IN (?,?)", new String[]{"vnd.android.cursor.item/vnd.com.whatsapp.video.call", "vnd.android.cursor.item/vnd.com.whatsapp.w4b.video.call"}, null)) {
            while (q != null && q.moveToNext()) {
                String j = q.getString(1);
                if (j == null || !Db.key(j.split("@")[0]).equals(Db.key(num))) continue;
                return Tel.start(this, new Intent(Intent.ACTION_VIEW).setDataAndType(Uri.withAppendedPath(ContactsContract.Data.CONTENT_URI, q.getString(0)), q.getString(2)).setPackage(q.getString(2).contains("w4b") ? "com.whatsapp.w4b" : "com.whatsapp"));
            }
        } catch (Exception ignored) {}
        return false;
    }

    private static boolean xiaomi() { return (Build.MANUFACTURER + " " + Build.BRAND).toLowerCase(java.util.Locale.ROOT).matches(".*(xiaomi|redmi|poco).*"); }
    private boolean fsi() { return Build.VERSION.SDK_INT < 34 || getSystemService(NotificationManager.class).canUseFullScreenIntent(); }
    private boolean cid() { RoleManager r = getSystemService(RoleManager.class); return r != null && r.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING) && r.isRoleHeld(RoleManager.ROLE_CALL_SCREENING); }
    private static final String[] PERMS = {Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS, Manifest.permission.READ_CALL_LOG, Manifest.permission.CALL_PHONE};

    // ================= JS पुल =================
    private class Bridge {
        @JavascriptInterface public void ready() { runOnUiThread(() -> { ready = true; push(); }); }

        @JavascriptInterface
        public String info() {
            try {
                JSONObject o = new JSONObject();
                o.put("version", getPackageManager().getPackageInfo(getPackageName(), 0).versionName);
                o.put("sdk", Build.VERSION.SDK_INT);
                o.put("role", Tel.isDefault(MainActivity.this));
                boolean p = true;
                for (String x : PERMS) p &= has(x);
                o.put("perms", p);
                o.put("notif", getSystemService(NotificationManager.class).areNotificationsEnabled() && fsi());
                o.put("overlay", PopService.overlay(MainActivity.this));
                o.put("cid", cid());
                o.put("phone", has(Manifest.permission.READ_PHONE_STATE));
                o.put("xm", !xiaomi() ? 0 : "1".equals(Db.kv(MainActivity.this, "xm", "0")) ? 2 : 1);
                o.put("battery", getSystemService(PowerManager.class).isIgnoringBatteryOptimizations(getPackageName()));
                o.put("safe", App.safe(MainActivity.this));
                JSONArray s = new JSONArray();
                for (PhoneAccountHandle x : Tel.sims(MainActivity.this)) s.put(Tel.simName(MainActivity.this, x));
                o.put("sims", s);
                return o.toString();
            } catch (Exception e) { return "{}"; }
        }

        /** पहली बार के कदम, एक-एक करके */
        @JavascriptInterface
        public void setup(String k) {
            runOnUiThread(() -> {
                Uri me = Uri.parse("package:" + getPackageName());
                try {
                    switch (k) {
                        case "role":
                            App.unsafe(MainActivity.this);
                            startActivityForResult(getSystemService(RoleManager.class).createRequestRoleIntent(RoleManager.ROLE_DIALER), RC_ROLE);
                            break;
                        case "cid":      // केवल कॉल की ख़बर और नाम; कॉल उठाना, काटना और रिकॉर्डिंग फ़ोन के अपने डायलर के पास ही रहती है
                            startActivityForResult(getSystemService(RoleManager.class).createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING), RC_ROLE);
                            break;
                        case "phone":
                            if (!"2".equals(Db.kv(MainActivity.this, "askedS", "0")) || shouldShowRequestPermissionRationale(Manifest.permission.READ_PHONE_STATE)) { Db.kvSet(MainActivity.this, "askedS", "2"); requestPermissions(new String[]{Manifest.permission.READ_PHONE_STATE}, RP); }
                            else startActivityForResult(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, me), RC_SET);
                            break;
                        case "perms": {
                            boolean blocked = true;
                            List<String> l = new ArrayList<>();
                            for (String p : PERMS) if (!has(p)) { l.add(p); if (shouldShowRequestPermissionRationale(p) || !"1".equals(Db.kv(MainActivity.this, "asked", "0"))) blocked = false; }
                            if (!l.isEmpty() && !has(Manifest.permission.READ_PHONE_STATE)) l.add(Manifest.permission.READ_PHONE_STATE);       // उसी सवाल में; अकेले इसके न मिलने से कदम अधूरा नहीं गिना जाता
                            Db.kvSet(MainActivity.this, "asked", "1");
                            if (blocked) startActivityForResult(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, me), RC_SET);
                            else requestPermissions(l.toArray(new String[0]), RP);
                            break;
                        }
                        case "notif":
                            if (Build.VERSION.SDK_INT >= 33 && !has(Manifest.permission.POST_NOTIFICATIONS) && !"1".equals(Db.kv(MainActivity.this, "askedN", "0"))) { Db.kvSet(MainActivity.this, "askedN", "1"); requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, RP); }
                            else if (!fsi()) startActivityForResult(new Intent("android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT", me), RC_SET);
                            else startActivityForResult(new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName()), RC_SET);
                            break;
                        case "overlay": startActivityForResult(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, me), RC_SET); break;
                        case "xm":       // Xiaomi/Redmi/POCO की अपनी अनुमति; Android इसका हाल नहीं बताता, इसलिए पन्ना खुलते ही हो गया मानते हैं
                            Db.kvSet(MainActivity.this, "xm", "1");
                            try { startActivityForResult(new Intent("miui.intent.action.APP_PERM_EDITOR").putExtra("extra_pkgname", getPackageName()), RC_SET); }
                            catch (Exception e) { startActivityForResult(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, me), RC_SET); }
                            break;
                        case "battery": startActivityForResult(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, me), RC_SET); break;
                        case "app": startActivityForResult(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, me), RC_SET); break;
                        case "back": startActivityForResult(new Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS), RC_SET); break;
                        case "sysdial": Tel.start(MainActivity.this, Tel.sysDial(MainActivity.this, Uri.parse("tel:"))); break;
                        default:
                    }
                } catch (Exception e) { Toast.makeText(MainActivity.this, L.t("यह सेटिंग यहाँ से नहीं खुली", "Could not open this setting"), Toast.LENGTH_LONG).show(); }
            });
        }

        // ---- भंडार ----
        @JavascriptInterface public String storeGet(String n) { return CryptoStore.get(MainActivity.this, n); }
        @JavascriptInterface public boolean storePut(String n, String v) { return CryptoStore.put(MainActivity.this, n, v); }
        @JavascriptInterface public String kvGet(String k) { return Db.kv(MainActivity.this, k, ""); }
        @JavascriptInterface public void kvSet(String k, String v) { Db.kvSet(MainActivity.this, k, v); if (k.equals("lang")) App.channels(MainActivity.this); if (k.equals("cls")) ActReceiver.classNote(MainActivity.this); }

        @JavascriptInterface
        public String db() {
            try {
                JSONObject o = new JSONObject();
                o.put("note", Db.rows(MainActivity.this, "SELECT num,txt,at FROM note"));
                o.put("meta", Db.rows(MainActivity.this, "SELECT num,kind,fav,name,at FROM meta"));
                o.put("sch", Db.rows(MainActivity.this, "SELECT num,COALESCE(tel,num) tel,name,at FROM sch"));
                o.put("done", Db.rows(MainActivity.this, "SELECT num FROM done WHERE day=?", Db.today()));
                return o.toString();
            } catch (Exception e) { return "{\"err\":" + JSONObject.quote(String.valueOf(e)) + "}"; }
        }

        @JavascriptInterface public void noteSet(String n, String t) { Db.noteSet(MainActivity.this, n, t); sendBroadcast(new Intent(MainActivity.this, ActReceiver.class).setAction("poke")); }
        @JavascriptInterface public void metaSet(String n, String col, String v) { if (col.matches("kind|name")) Db.meta(MainActivity.this, n, col, v); else if (col.equals("fav")) Db.meta(MainActivity.this, n, "fav", "1".equals(v) ? 1 : 0); }
        @JavascriptInterface public void schSet(String n, String name, String at) { Db.schSet(MainActivity.this, n, name, Long.parseLong(at)); Db.doneSet(MainActivity.this, n, Db.today(), false); RemReceiver.plan(getApplicationContext()); }
        /** कार्ड से खुला पन्ना (लीड, नाम, याद) बंद हुआ: कार्ड लौटे और नया नाम दिखाए */
        @JavascriptInterface public void cardBack() { card("back"); }
        @JavascriptInterface public void schDel(String n) { Db.schDel(MainActivity.this, n); RemReceiver.plan(getApplicationContext()); }
        @JavascriptInterface public void doneSet(String n, boolean on) { Db.doneSet(MainActivity.this, n, Db.today(), on); }
        @JavascriptInterface public void idxPut(String id, String json) { bg(id, () -> { Db.idxPut(MainActivity.this, new JSONArray(json)); return 1; }); }

        // ---- फ़ोन ----
        @JavascriptInterface public void contacts(String id) { bg(id, MainActivity.this::contacts); }
        @JavascriptInterface public void thumb(String id, String cid) { bg(id, () -> MainActivity.this.thumb(Long.parseLong(cid))); }
        @JavascriptInterface public void calls(String id, int max, String since) { bg(id, () -> MainActivity.this.calls(max, Long.parseLong(since))); }
        @JavascriptInterface public void saveContacts(String id, String json, String email) { bg(id, () -> save(new JSONArray(json), email)); }
        @JavascriptInterface public void contactGet(String id, String cid) { bg(id, () -> People.get(MainActivity.this, Long.parseLong(cid))); }
        @JavascriptInterface public void contactPut(String id, String json) { bg(id, () -> People.put(MainActivity.this, new JSONObject(json))); }
        @JavascriptInterface public void contactDel(String id, String cid) { bg(id, () -> People.del(MainActivity.this, Long.parseLong(cid))); }
        @JavascriptInterface public void contactStar(String id, String cid, boolean on) { bg(id, () -> { People.star(MainActivity.this, Long.parseLong(cid), on); return 1; }); }
        @JavascriptInterface public boolean contactShare(String cid, String text) { Intent i = "0".equals(cid) ? null : People.share(MainActivity.this, Long.parseLong(cid)); return Tel.start(MainActivity.this, i != null ? i : Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), L.t("नंबर भेजें", "Share number"))); }
        @JavascriptInterface public void accounts(String id) { bg(id, () -> People.accounts(MainActivity.this)); }
        @JavascriptInterface public void groups(String id, String type, String name) { bg(id, () -> People.groups(MainActivity.this, type, name)); }
        @JavascriptInterface public void photoBig(String id, String cid) { bg(id, () -> People.photo(MainActivity.this, Long.parseLong(cid), 720)); }
        @JavascriptInterface public void pickTone(String id, String cur) {
            runOnUiThread(() -> {
                try {
                    toneCb = id;
                    Uri def = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE);
                    startActivityForResult(new Intent(RingtoneManager.ACTION_RINGTONE_PICKER).putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_RINGTONE).putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true).putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, true)
                            .putExtra(RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI, def).putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, cur.equals("sil") ? null : cur.equals("def") ? def : Uri.parse(cur)), RC_TONE);
                } catch (Exception e) { toneCb = null; cb(id, err("NONE", "")); }
            });
        }
        /** WRITE_CALL_LOG उसी समूह की है जिसकी अनुमति पहले से है, इसलिए फ़ोन आम तौर पर बिना पूछे दे देता है */
        @JavascriptInterface public void callsDel(String id, String ids, String num) {
            Runnable go = () -> { if (!has(Manifest.permission.WRITE_CALL_LOG)) cb(id, err("PERM", "")); else bg(id, () -> MainActivity.this.callsDel(new JSONArray(ids), num)); };
            runOnUiThread(() -> { if (has(Manifest.permission.WRITE_CALL_LOG)) go.run(); else { logGo = go; requestPermissions(new String[]{Manifest.permission.WRITE_CALL_LOG}, RP_LOG); } });
        }
        @JavascriptInterface public void place(String num, int sim) { runOnUiThread(() -> { if (!Tel.place(MainActivity.this, num, sim)) Toast.makeText(MainActivity.this, L.t("कॉल नहीं लग सकी", "Could not place call"), Toast.LENGTH_LONG).show(); }); }
        @JavascriptInterface public boolean emergency(String n) { return Tel.emergency(MainActivity.this, n); }
        /** छूटी कॉलें "देखी हुई": Telecom ख़ुद कॉल-सूची में निशान लगाता है, इसलिए WRITE_CALL_LOG नहीं चाहिए */
        @JavascriptInterface public void seen() { try { getSystemService(TelecomManager.class).cancelMissedCallsNotification(); } catch (Exception ignored) {} }

        @JavascriptInterface
        public void blocked(String id) {
            bg(id, () -> {
                JSONArray a = new JSONArray();
                try (Cursor q = getContentResolver().query(BlockedNumbers.CONTENT_URI, new String[]{BlockedNumbers.COLUMN_ORIGINAL_NUMBER}, null, null, null)) { while (q != null && q.moveToNext()) a.put(q.getString(0)); }
                return a;
            });
        }

        @JavascriptInterface
        public void block(String id, String num, boolean on) {
            bg(id, () -> {
                if (on) { ContentValues v = new ContentValues(); v.put(BlockedNumbers.COLUMN_ORIGINAL_NUMBER, num); getContentResolver().insert(BlockedNumbers.CONTENT_URI, v); }
                else android.provider.BlockedNumberContract.unblock(MainActivity.this, num);
                return 1;
            });
        }

        // ---- बाहर के ऐप ----
        @JavascriptInterface public boolean whatsapp(String n, String t) { return Tel.whatsapp(MainActivity.this, n, t); }
        @JavascriptInterface public boolean telegram(String n) { return Tel.telegram(MainActivity.this, n); }
        @JavascriptInterface public boolean sms(String n, String t) { return Tel.sms(MainActivity.this, n, t); }
        @JavascriptInterface public boolean waVideo(String n) { return MainActivity.this.waVideo(n); }
        @JavascriptInterface public boolean open(String url) { return Tel.start(MainActivity.this, new Intent(Intent.ACTION_VIEW, Uri.parse(url))); }

        @JavascriptInterface
        public String upiApps() {
            JSONArray a = new JSONArray();
            try {
                List<String> seen = new ArrayList<>();
                for (ResolveInfo r : getPackageManager().queryIntentActivities(new Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay")), 0)) {
                    String p = r.activityInfo.packageName;
                    if (seen.contains(p) || getPackageManager().getLaunchIntentForPackage(p) == null) continue;
                    seen.add(p);
                    a.put(new JSONObject().put("p", p).put("n", r.activityInfo.applicationInfo.loadLabel(getPackageManager())));
                }
            } catch (Exception ignored) {}
            return a.toString();
        }

        @JavascriptInterface public boolean openApp(String p) { Intent i = getPackageManager().getLaunchIntentForPackage(p); return i != null && Tel.start(MainActivity.this, i); }
        /** अकादमी ऐप में इसी छात्र की फ़ीस: 2 = फ़ीस का पन्ना खुला, 1 = केवल ऐप खुला (पुराना संस्करण), 0 = ऐप नहीं है। रकम हम नहीं भेजते, हिसाब वहीं दर्ज होता है */
        @JavascriptInterface public int openFee(String key) {
            String p = "in.alfaacademy.academy";
            Intent i = new Intent(p + ".FEE").setPackage(p).addCategory(Intent.CATEGORY_DEFAULT).putExtra("key", key);
            if (getPackageManager().resolveActivity(i, 0) != null && Tel.start(MainActivity.this, i)) return 2;
            return openApp(p) ? 1 : 0;
        }
        @JavascriptInterface public void copy(String t) { runOnUiThread(() -> getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("ALFA", t))); }
        @JavascriptInterface public void clip(String id) { runOnUiThread(() -> { try { ClipData d = getSystemService(ClipboardManager.class).getPrimaryClip(); JSONObject o = ok(); o.put("v", d == null || d.getItemCount() == 0 ? "" : String.valueOf(d.getItemAt(0).coerceToText(MainActivity.this))); cb(id, o); } catch (Exception e) { cb(id, err("ERROR", "")); } }); }

        @JavascriptInterface
        public void speak(String id) {
            runOnUiThread(() -> {
                try { speakCb = id; startActivityForResult(new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE, "hi-IN"), RC_SPEAK); }
                catch (Exception e) { cb(id, err("NONE", "")); }
            });
        }

        // ---- फ़ोटो ----
        @JavascriptInterface public boolean photoPut(String key, String b64) { try (FileOutputStream o = new FileOutputStream(Who.photoFile(MainActivity.this, key))) { o.write(Base64.decode(b64, Base64.DEFAULT)); return true; } catch (Exception e) { return false; } }
        @JavascriptInterface public void photoDel(String key) { Who.photoFile(MainActivity.this, key).delete(); }

        // ---- Google ----
        @JavascriptInterface public void pickAccount(String id) { runOnUiThread(() -> { try { pickCb = id; startActivityForResult(AccountManager.newChooseAccountIntent(null, null, new String[]{"com.google"}, null, null, null, null), RC_PICK); } catch (Exception e) { cb(id, err("ERROR", e.getMessage())); } }); }
        @JavascriptInterface public void getToken(String id, String email, boolean ask) { fetchToken(id, email, ask); }
        @JavascriptInterface public void clearToken(String t) { net.execute(() -> Auth.clear(MainActivity.this, t)); }

        @JavascriptInterface public void vib() { runOnUiThread(() -> web.performHapticFeedback(android.view.HapticFeedbackConstants.KEYBOARD_TAP)); }

        @JavascriptInterface
        public void bars(String top, String bottom, boolean light) {
            Db.kvSet(MainActivity.this, "bg", bottom);
            runOnUiThread(() -> {
                Window w = getWindow();
                w.setStatusBarColor(Color.parseColor(top));
                w.setNavigationBarColor(Color.parseColor(bottom));
                web.setBackgroundColor(Color.parseColor(bottom));
                w.getDecorView().setSystemUiVisibility(light ? View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR : 0);
            });
        }
    }
}
