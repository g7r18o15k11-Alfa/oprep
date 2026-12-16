package in.alfaacademy.leads;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;

import androidx.annotation.NonNull;
import androidx.work.Constraints;
import androidx.work.ExistingPeriodicWorkPolicy;
import androidx.work.NetworkType;
import androidx.work.PeriodicWorkRequest;
import androidx.work.WorkManager;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * हर ~15 मिनट (Android की न्यूनतम सीमा) Untitled टैब की पंक्ति-गिनती देखता है।
 * नीचे नई पंक्ति जुड़ी हो तो सूचना। Untitled केवल पढ़ा जाता है।
 * शांत समय (default 22:00–07:00) में सूचना रोकी जाती है; बाद में एक साथ आती है।
 */
public class LeadWorker extends Worker {
    static final String PREFS = "poll";
    static final String CHANNEL = "new_leads";
    private static final String WORK = "alfa_new_leads";

    public LeadWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    static void schedule(Context c, boolean enabled) {
        WorkManager wm = WorkManager.getInstance(c);
        if (!enabled) { wm.cancelUniqueWork(WORK); return; }
        PeriodicWorkRequest req = new PeriodicWorkRequest.Builder(LeadWorker.class, 15, TimeUnit.MINUTES)
                .setConstraints(new Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build();
        wm.enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.UPDATE, req);
    }

    static void ensureChannel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) == null) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "नई लीड", NotificationManager.IMPORTANCE_HIGH);
            ch.setDescription("शीट में नई लीड आने पर सूचना");
            nm.createNotificationChannel(ch);
        }
    }

    static boolean inQuiet(int startMin, int endMin) {
        Calendar k = Calendar.getInstance();
        int now = k.get(Calendar.HOUR_OF_DAY) * 60 + k.get(Calendar.MINUTE);
        if (startMin == endMin) return false;
        return startMin < endMin ? (now >= startMin && now < endMin) : (now >= startMin || now < endMin);
    }

    @NonNull
    @Override
    public Result doWork() {
        Context c = getApplicationContext();
        SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!p.getBoolean("enabled", false)) return Result.success();
        String sheet = p.getString("sheetId", ""), email = p.getString("email", "");
        int seen = p.getInt("seen", -1);
        if (sheet.isEmpty() || email.isEmpty() || seen < 0) return Result.success();
        try {
            JSONArray rows = fetch(c, sheet, email);
            if (rows == null) return Result.success();
            int n = rows.length();
            if (n < seen) { p.edit().putInt("seen", n).apply(); return Result.success(); }
            if (n == seen) return Result.success();
            if (inQuiet(p.getInt("quietStart", 22 * 60), p.getInt("quietEnd", 7 * 60))) return Result.success();
            List<String> lines = new ArrayList<>();
            for (int i = seen; i < n; i++) {
                JSONArray r = rows.optJSONArray(i);
                if (r == null || r.length() == 0) continue;
                String name = cell(r, 10);
                if (name.isEmpty()) name = cell(r, 1);
                if (name.isEmpty()) name = cell(r, 2);
                String interest = cell(r, 4).split("\\|")[0].trim();
                if (interest.length() > 48) interest = interest.substring(0, 47) + "…";
                lines.add(name + (interest.isEmpty() ? "" : " – " + interest));
            }
            p.edit().putInt("seen", n).apply();
            if (!lines.isEmpty()) notifyLeads(c, lines);
            return Result.success();
        } catch (Exception e) {
            return Result.retry();
        }
    }

    private static String cell(JSONArray r, int i) { return i < r.length() ? r.optString(i, "").trim() : ""; }

    private static JSONArray fetch(Context c, String sheet, String email) throws Exception {
        for (int attempt = 0; attempt < 2; attempt++) {
            String tok;
            try { tok = Auth.token(c, email); }
            catch (com.google.android.gms.auth.UserRecoverableAuthException ure) { return null; } // ऐप खोलकर अनुमति देनी होगी
            URL u = new URL("https://sheets.googleapis.com/v4/spreadsheets/" + sheet + "/values/"
                    + Uri.encode("Untitled!A2:L") + "?majorDimension=ROWS");
            HttpURLConnection h = (HttpURLConnection) u.openConnection();
            h.setConnectTimeout(20000);
            h.setReadTimeout(30000);
            h.setRequestProperty("Authorization", "Bearer " + tok);
            int code = h.getResponseCode();
            if (code == 401) { Auth.clear(c, tok); h.disconnect(); continue; }
            if (code != 200) { h.disconnect(); throw new Exception("HTTP " + code); }
            try (InputStream in = h.getInputStream()) {
                ByteArrayOutputStream b = new ByteArrayOutputStream();
                byte[] buf = new byte[16384];
                int k;
                while ((k = in.read(buf)) > 0) b.write(buf, 0, k);
                JSONObject o = new JSONObject(new String(b.toByteArray(), StandardCharsets.UTF_8));
                JSONArray v = o.optJSONArray("values");
                return v == null ? new JSONArray() : v;
            } finally { h.disconnect(); }
        }
        return null;
    }

    private static void notifyLeads(Context c, List<String> lines) {
        ensureChannel(c);
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (!nm.areNotificationsEnabled()) return;
        Intent open = new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        open.putExtra("from", "notification");
        PendingIntent pi = PendingIntent.getActivity(c, 1, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        String title = lines.size() == 1 ? "🔔 नई लीड" : "🔔 " + lines.size() + " नई लीड";
        android.app.Notification.InboxStyle st = new android.app.Notification.InboxStyle();
        for (int i = 0; i < Math.min(6, lines.size()); i++) st.addLine(lines.get(i));
        if (lines.size() > 6) st.setSummaryText("+" + (lines.size() - 6) + " और");
        // लॉक-स्क्रीन पर नाम/नंबर नहीं — केवल "नई लीड आई है"
        android.app.Notification pub = new android.app.Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_notify_chat)
                .setContentTitle(title).setContentText("ऐप खोलकर देखें").build();
        android.app.Notification n = new android.app.Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_notify_chat)
                .setColor(0xFF2563EB)
                .setContentTitle(title)
                .setContentText(lines.get(0))
                .setStyle(st)
                .setContentIntent(pi)
                .setAutoCancel(true)
                .setVisibility(android.app.Notification.VISIBILITY_PRIVATE)
                .setPublicVersion(pub)
                .build();
        nm.notify(1001, n);
    }
}
