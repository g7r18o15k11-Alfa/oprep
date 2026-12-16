package in.alfaacademy.leads;

import android.Manifest;
import android.accounts.AccountManager;
import android.app.Activity;
import android.app.KeyguardManager;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ContentResolver;
import android.content.ContentUris;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.CalendarContract;
import android.provider.MediaStore;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import androidx.webkit.WebViewAssetLoader;

import com.google.android.gms.auth.GoogleAuthException;
import com.google.android.gms.auth.UserRecoverableAuthException;

import org.json.JSONObject;

import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * ALFA लीड्स: पूरा UI assets/www (HTML/JS) में; यह खोल केवल फ़ोन की क्षमताएँ देता है —
 * Google खाता/टोकन, कॉल, WhatsApp, Calendar, एन्क्रिप्टेड कैश, फ़ाइल-निर्यात, सूचना।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final int RC_AUTH = 21, RC_PICK = 22, RC_LOCK = 23;
    private static final long LOCK_AFTER_MS = 5 * 60_000L;   // 5 मिनट बाहर रहने पर दोबारा लॉक
    private static final int RP_CALL = 11, RP_CAL = 12, RP_NOTIF = 13;

    private WebView web;
    private boolean askingLock = false, unlocked = false;
    private long pausedAt = 0;
    private final ExecutorService io = Executors.newSingleThreadExecutor();
    private String pendingAuthCb, pendingAuthEmail, pendingPickCb, pendingCall, pendingCalCb, pendingCalJson;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        SharedPreferences ui = getSharedPreferences("ui", MODE_PRIVATE);
        if (ui.getBoolean("secure", true)) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);

        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor(ui.getString("bg", "#F4F6FB")));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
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
        web.addJavascriptInterface(new Bridge(), "Android");
        LeadWorker.ensureChannel(this);
        MorningWorker.ensureChannel(this);
        String t = getIntent() == null ? null : getIntent().getStringExtra("tab");
        web.loadUrl("https://" + HOST + "/assets/www/index.html" + (t != null ? "#tab=" + Uri.encode(t) : ""));
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (needLock()) { askLock(); return; }
        if (web != null) web.evaluateJavascript("window.alfaResume&&window.alfaResume()", null);
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (!askingLock) pausedAt = System.currentTimeMillis();
    }

    // ---------- फ़िंगरप्रिंट / PIN लॉक (फ़ोन का अपना स्क्रीन-लॉक) ----------
    private boolean lockOn() { return getSharedPreferences("ui", MODE_PRIVATE).getBoolean("lock", false); }
    private boolean lockAvailable() { KeyguardManager k = getSystemService(KeyguardManager.class); return k != null && k.isDeviceSecure(); }
    private boolean needLock() {
        if (askingLock || !lockOn() || !lockAvailable()) return false;
        return !unlocked || (pausedAt > 0 && System.currentTimeMillis() - pausedAt > LOCK_AFTER_MS);
    }
    @SuppressWarnings("deprecation")
    private void askLock() {
        KeyguardManager k = getSystemService(KeyguardManager.class);
        Intent i = k.createConfirmDeviceCredentialIntent("ALFA लीड्स", "खोलने के लिए फ़िंगरप्रिंट या PIN");
        if (i == null) { unlocked = true; return; }
        askingLock = true;
        if (web != null) web.setVisibility(View.INVISIBLE);
        startActivityForResult(i, RC_LOCK);
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        String t = i.getStringExtra("tab");
        if (web != null) web.evaluateJavascript(t != null ? "window.alfaOpenTab&&window.alfaOpenTab(" + JSONObject.quote(t) + ")" : "window.alfaRefresh&&window.alfaRefresh()", null);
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

    private void doCall(String number, boolean direct) {
        try {
            Intent i = new Intent(direct ? Intent.ACTION_CALL : Intent.ACTION_DIAL, Uri.parse("tel:" + number));
            startActivity(i);
        } catch (Exception e) {
            openExternal("tel:" + number, null);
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
        if (req == RC_LOCK) {
            askingLock = false;
            if (res == RESULT_OK) { unlocked = true; pausedAt = 0; if (web != null) web.setVisibility(View.VISIBLE); }
            else finish();
            return;
        }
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
        } else if (rc == RP_CAL && pendingCalCb != null) {
            String c = pendingCalCb, j = pendingCalJson;
            pendingCalCb = null;
            pendingCalJson = null;
            boolean all = granted;
            for (int r : res) all &= r == PackageManager.PERMISSION_GRANTED;
            if (all) io.execute(() -> calendarUpsertNow(c, j));
            else cb(c, err("NO_PERMISSION", "Calendar की अनुमति नहीं मिली"));
        }
    }

    private boolean has(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    // ---------- Calendar (फ़ोन का Google Calendar; ऑफ़लाइन भी, बाद में अपने-आप sync) ----------
    private long findCalendar(String email) {
        ContentResolver cr = getContentResolver();
        String[] withPrimary = {CalendarContract.Calendars._ID, CalendarContract.Calendars.ACCOUNT_NAME,
                CalendarContract.Calendars.ACCOUNT_TYPE, CalendarContract.Calendars.OWNER_ACCOUNT,
                CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL, "isPrimary"};
        long best = -1;
        int bestScore = -1;
        Cursor q = null;
        try {
            try { q = cr.query(CalendarContract.Calendars.CONTENT_URI, withPrimary, null, null, null); }
            catch (Exception e) { q = cr.query(CalendarContract.Calendars.CONTENT_URI, java.util.Arrays.copyOf(withPrimary, 5), null, null, null); }
            if (q == null) return -1;
            while (q.moveToNext()) {
                int access = q.getInt(4);
                if (access < CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR) continue;
                String acc = q.getString(1), type = q.getString(2), owner = q.getString(3);
                int score = 0;
                if ("com.google".equals(type)) score += 1;
                if (email != null && email.equalsIgnoreCase(acc)) score += 4;
                if (email != null && email.equalsIgnoreCase(owner)) score += 4;
                if (q.getColumnCount() > 5 && q.getInt(5) == 1) score += 2;
                if (access >= CalendarContract.Calendars.CAL_ACCESS_OWNER) score += 1;
                if (score > bestScore) { bestScore = score; best = q.getLong(0); }
            }
        } finally { if (q != null) q.close(); }
        return best;
    }

    private void calendarUpsertNow(String cbId, String json) {
        try {
            JSONObject j = new JSONObject(json);
            ContentResolver cr = getContentResolver();
            long start = j.getLong("startMs");
            long end = start + j.optInt("durMin", 15) * 60000L;
            ContentValues v = new ContentValues();
            v.put(CalendarContract.Events.TITLE, j.optString("title"));
            v.put(CalendarContract.Events.DESCRIPTION, j.optString("desc"));
            v.put(CalendarContract.Events.DTSTART, start);
            v.put(CalendarContract.Events.DTEND, end);
            v.put(CalendarContract.Events.EVENT_TIMEZONE, "Asia/Kolkata");
            v.put(CalendarContract.Events.HAS_ALARM, 1);
            String old = j.optString("eventId", "");
            if (old.startsWith("dev:")) {
                long id = Long.parseLong(old.substring(4));
                int n = cr.update(ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, id), v, null, null);
                if (n > 0) { JSONObject o = ok(); o.put("eventId", old); o.put("updated", true); cb(cbId, o); return; }
            }
            long cal = findCalendar(j.optString("email", null));
            if (cal < 0) { cb(cbId, err("NO_CALENDAR", "फ़ोन में Google Calendar नहीं मिला")); return; }
            v.put(CalendarContract.Events.CALENDAR_ID, cal);
            Uri u = cr.insert(CalendarContract.Events.CONTENT_URI, v);
            if (u == null) { cb(cbId, err("INSERT", "event नहीं बना")); return; }
            long eid = ContentUris.parseId(u);
            for (int m : new int[]{30, 0}) {
                ContentValues r = new ContentValues();
                r.put(CalendarContract.Reminders.EVENT_ID, eid);
                r.put(CalendarContract.Reminders.MINUTES, m);
                r.put(CalendarContract.Reminders.METHOD, CalendarContract.Reminders.METHOD_ALERT);
                cr.insert(CalendarContract.Reminders.CONTENT_URI, r);
            }
            JSONObject o = ok();
            o.put("eventId", "dev:" + eid);
            cb(cbId, o);
        } catch (Exception e) {
            cb(cbId, err("ERROR", String.valueOf(e.getMessage())));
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
                o.put("secure", getSharedPreferences("ui", MODE_PRIVATE).getBoolean("secure", true));
                o.put("lock", lockOn());
                o.put("lockAvailable", lockAvailable());
                o.put("bridge", 2);
                return o.toString();
            } catch (Exception e) { return "{}"; }
        }

        @JavascriptInterface
        public void pickAccount(String cbId) {
            runOnUiThread(() -> {
                try {
                    pendingPickCb = cbId;
                    Intent i = AccountManager.newChooseAccountIntent(null, null, new String[]{"com.google"},
                            null, null, null, null);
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

        @JavascriptInterface
        public void openUrl(String url, String pkg) { runOnUiThread(() -> openExternal(url, pkg)); }

        @JavascriptInterface
        public String storeGet(String name) { return CryptoStore.get(MainActivity.this, name); }

        @JavascriptInterface
        public boolean storePut(String name, String value) { return CryptoStore.put(MainActivity.this, name, value); }

        @JavascriptInterface
        public void calendarUpsert(String cbId, String json) {
            if (has(Manifest.permission.WRITE_CALENDAR) && has(Manifest.permission.READ_CALENDAR)) {
                io.execute(() -> calendarUpsertNow(cbId, json));
            } else runOnUiThread(() -> {
                pendingCalCb = cbId;
                pendingCalJson = json;
                requestPermissions(new String[]{Manifest.permission.WRITE_CALENDAR, Manifest.permission.READ_CALENDAR}, RP_CAL);
            });
        }

        @JavascriptInterface
        public void calendarDelete(String cbId, String eventId) {
            io.execute(() -> {
                try {
                    if (eventId != null && eventId.startsWith("dev:") && has(Manifest.permission.WRITE_CALENDAR)) {
                        long id = Long.parseLong(eventId.substring(4));
                        getContentResolver().delete(ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, id), null, null);
                    }
                    cb(cbId, ok());
                } catch (Exception e) { cb(cbId, err("ERROR", e.getMessage())); }
            });
        }

        @JavascriptInterface
        public void saveFile(String cbId, String name, String mime, String content, boolean share) {
            io.execute(() -> {
                try {
                    ContentResolver cr = getContentResolver();
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
                    v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
                    v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/ALFA Leads");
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
                    r.put("path", "Download/ALFA Leads/" + name);
                    cb(cbId, r);
                    if (share) runOnUiThread(() -> {
                        Intent i = new Intent(Intent.ACTION_SEND);
                        i.setType(mime);
                        i.putExtra(Intent.EXTRA_STREAM, u);
                        i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                        startActivity(Intent.createChooser(i, "फ़ाइल भेजें"));
                    });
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
        public void copy(String text) {
            runOnUiThread(() -> {
                ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
                cm.setPrimaryClip(ClipData.newPlainText("ALFA", text));
            });
        }

        @JavascriptInterface
        public void toast(String text) { runOnUiThread(() -> Toast.makeText(MainActivity.this, text, Toast.LENGTH_SHORT).show()); }

        /** पृष्ठभूमि में नई-लीड जाँच: {enabled, sheetId, email, seen, quietStart, quietEnd} (मिनट में) */
        @JavascriptInterface
        public void setPoll(String json) {
            try {
                JSONObject j = new JSONObject(json);
                SharedPreferences.Editor e = getSharedPreferences(LeadWorker.PREFS, MODE_PRIVATE).edit();
                boolean en = j.optBoolean("enabled", true);
                e.putBoolean("enabled", en);
                if (j.has("sheetId")) e.putString("sheetId", j.getString("sheetId"));
                if (j.has("email")) e.putString("email", j.getString("email"));
                if (j.has("seen")) e.putInt("seen", j.getInt("seen"));
                if (j.has("quietStart")) e.putInt("quietStart", j.getInt("quietStart"));
                if (j.has("quietEnd")) e.putInt("quietEnd", j.getInt("quietEnd"));
                e.apply();
                LeadWorker.schedule(MainActivity.this, en);
            } catch (Exception ignored) {}
        }

        @JavascriptInterface
        public void setMorning(boolean enabled, int atMin) { MorningWorker.schedule(MainActivity.this, enabled, atMin); }

        @JavascriptInterface
        public boolean setLock(boolean on) {
            if (on && !lockAvailable()) return false;
            getSharedPreferences("ui", MODE_PRIVATE).edit().putBoolean("lock", on).apply();
            if (on) unlocked = true;   // अभी खुला है; अगली बार खोलने पर माँगेगा
            return true;
        }

        @JavascriptInterface
        public void vibrate(int ms) {
            runOnUiThread(() -> web.performHapticFeedback(ms > 30 ? android.view.HapticFeedbackConstants.LONG_PRESS : android.view.HapticFeedbackConstants.VIRTUAL_KEY));
        }

        @JavascriptInterface
        public void requestNotify() {
            if (Build.VERSION.SDK_INT >= 33 && !has(Manifest.permission.POST_NOTIFICATIONS))
                runOnUiThread(() -> requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, RP_NOTIF));
        }

        @JavascriptInterface
        public void setSecure(boolean on) {
            getSharedPreferences("ui", MODE_PRIVATE).edit().putBoolean("secure", on).apply();
            runOnUiThread(() -> {
                if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
                else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
            });
        }

        @JavascriptInterface
        public void setBars(String color, boolean light) {
            getSharedPreferences("ui", MODE_PRIVATE).edit().putString("bg", color).apply();
            runOnUiThread(() -> {
                Window w = getWindow();
                int c = Color.parseColor(color);
                w.setStatusBarColor(c);
                w.setNavigationBarColor(c);
                web.setBackgroundColor(c);
                View d = w.getDecorView();
                int f = d.getSystemUiVisibility();
                f = light ? (f | View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR)
                        : (f & ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR & ~View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
                d.setSystemUiVisibility(f);
            });
        }
    }
}
