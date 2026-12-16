package in.alfaacademy.leads;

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
import java.util.Arrays;
import java.util.Calendar;
import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * रोज़ सुबह (default 08:00) "आज की कॉल-सूची" की सूचना।
 * केवल App_Actions (ऐप का अपना लीड बैंक) पढ़ता है; Untitled को छूता भी नहीं।
 */
public class MorningWorker extends Worker {
    static final String CHANNEL = "morning";
    private static final String WORK = "alfa_morning";
    private static final List<String> CLOSED = Arrays.asList("Joined", "Cold", "Number galat/spam", "Dusre shehar");
    private static final List<String> WARM = Arrays.asList("Ichchhuk", "Join karna", "Demo tay", "Demo aaya", "Pakka");

    public MorningWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    /** समय बदले या चालू/बंद हो तभी दोबारा कतार में डालो (हर बार खोलने पर नहीं)। */
    static void schedule(Context c, boolean enabled, int atMin) {
        SharedPreferences p = c.getSharedPreferences(LeadWorker.PREFS, Context.MODE_PRIVATE);
        WorkManager wm = WorkManager.getInstance(c);
        boolean was = p.getBoolean("mEnabled", false);
        int old = p.getInt("mAt", -1);
        p.edit().putBoolean("mEnabled", enabled).putInt("mAt", atMin).apply();
        if (!enabled) { wm.cancelUniqueWork(WORK); return; }
        if (was && old == atMin) return;
        Calendar now = Calendar.getInstance(), next = Calendar.getInstance();
        next.set(Calendar.HOUR_OF_DAY, atMin / 60);
        next.set(Calendar.MINUTE, atMin % 60);
        next.set(Calendar.SECOND, 0);
        if (!next.after(now)) next.add(Calendar.DAY_OF_MONTH, 1);
        long delay = next.getTimeInMillis() - now.getTimeInMillis();
        PeriodicWorkRequest req = new PeriodicWorkRequest.Builder(MorningWorker.class, 24, TimeUnit.HOURS, 30, TimeUnit.MINUTES)
                .setInitialDelay(delay, TimeUnit.MILLISECONDS)
                .setConstraints(new Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build();
        wm.enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.CANCEL_AND_REENQUEUE, req);
    }

    static void ensureChannel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) == null) {
            android.app.NotificationChannel ch = new android.app.NotificationChannel(CHANNEL, "सुबह की कॉल-सूची", NotificationManager.IMPORTANCE_DEFAULT);
            ch.setDescription("रोज़ सुबह: आज किसे कॉल करना है");
            nm.createNotificationChannel(ch);
        }
    }

    private static Calendar day(String s) {
        try {
            String[] d = s.trim().split("[/\\-. ]");
            Calendar k = Calendar.getInstance();
            k.clear();
            k.set(Integer.parseInt(d[2]), Integer.parseInt(d[1]) - 1, Integer.parseInt(d[0]));
            return k;
        } catch (Exception e) { return null; }
    }

    @NonNull
    @Override
    public Result doWork() {
        Context c = getApplicationContext();
        SharedPreferences p = c.getSharedPreferences(LeadWorker.PREFS, Context.MODE_PRIVATE);
        if (!p.getBoolean("mEnabled", false)) return Result.success();
        String sheet = p.getString("sheetId", ""), email = p.getString("email", "");
        if (sheet.isEmpty() || email.isEmpty()) return Result.success();
        try {
            JSONArray rows = fetch(c, sheet, email);
            if (rows == null || rows.length() < 2) return Result.success();
            JSONArray h = rows.getJSONArray(0);
            int iSt = -1, iFu = -1, iLc = -1, iWa = -1, iName = -1, iNum = -1;
            for (int i = 0; i < h.length(); i++) {
                String k = h.optString(i).trim();
                if (k.equals("AppStatus")) iSt = i; else if (k.equals("FollowUpDate")) iFu = i; else if (k.equals("LastCalled")) iLc = i;
                else if (k.equals("LastWA")) iWa = i; else if (k.equals("Naam")) iName = i; else if (k.equals("Number")) iNum = i;
            }
            Calendar today = Calendar.getInstance();
            today.set(Calendar.HOUR_OF_DAY, 0); today.set(Calendar.MINUTE, 0); today.set(Calendar.SECOND, 0); today.set(Calendar.MILLISECOND, 0);
            int over = 0, due = 0, fresh = 0, warm = 0;
            List<String> names = new ArrayList<>();
            for (int r = 1; r < rows.length(); r++) {
                JSONArray v = rows.optJSONArray(r);
                if (v == null) continue;
                String st = cell(v, iSt);
                if (st.isEmpty()) st = "Naya";
                if (CLOSED.contains(st)) continue;
                Calendar fu = day(cell(v, iFu));
                boolean touched = !cell(v, iLc).isEmpty() || !cell(v, iWa).isEmpty();
                String nm = cell(v, iName);
                if (nm.isEmpty()) { String n = cell(v, iNum); nm = n.length() > 5 ? "…" + n.substring(n.length() - 5) : "बिना नाम"; }
                if (fu != null && fu.before(today)) { over++; if (names.size() < 6) names.add("🔴 " + nm); }
                else if (fu != null && !fu.after(today)) { due++; if (names.size() < 6) names.add("⏰ " + nm); }
                else if (!touched && st.equals("Naya")) fresh++;
                else if (WARM.contains(st) && fu == null) warm++;
            }
            int total = over + due + fresh;
            if (total == 0 && warm == 0) return Result.success();
            StringBuilder t = new StringBuilder();
            if (over + due > 0) t.append(over + due).append(" फ़ॉलो-अप");
            if (fresh > 0) t.append(t.length() > 0 ? " · " : "").append(fresh).append(" नई लीड से बात बाकी");
            if (warm > 0) t.append(t.length() > 0 ? " · " : "").append(warm).append(" इच्छुक बिना फ़ॉलो-अप");
            notifyMorning(c, t.toString(), names);
            return Result.success();
        } catch (Exception e) {
            return Result.retry();
        }
    }

    private static String cell(JSONArray r, int i) { return i >= 0 && i < r.length() ? r.optString(i, "").trim() : ""; }

    private static JSONArray fetch(Context c, String sheet, String email) throws Exception {
        for (int attempt = 0; attempt < 2; attempt++) {
            String tok;
            try { tok = Auth.token(c, email); }
            catch (com.google.android.gms.auth.UserRecoverableAuthException ure) { return null; }
            URL u = new URL("https://sheets.googleapis.com/v4/spreadsheets/" + sheet + "/values/"
                    + Uri.encode("App_Actions!A1:Z") + "?majorDimension=ROWS");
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
                JSONArray v = new JSONObject(new String(b.toByteArray(), StandardCharsets.UTF_8)).optJSONArray("values");
                return v == null ? new JSONArray() : v;
            } finally { h.disconnect(); }
        }
        return null;
    }

    private static void notifyMorning(Context c, String text, List<String> names) {
        ensureChannel(c);
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (!nm.areNotificationsEnabled()) return;
        Intent open = new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        open.putExtra("tab", "today");
        PendingIntent pi = PendingIntent.getActivity(c, 2, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        String title = "☀️ आज की कॉल-सूची";
        android.app.Notification.InboxStyle st = new android.app.Notification.InboxStyle().setBigContentTitle(title).setSummaryText(text);
        for (String n : names) st.addLine(n);
        android.app.Notification pub = new android.app.Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_menu_today).setContentTitle(title).setContentText("ऐप खोलकर देखें").build();
        android.app.Notification n = new android.app.Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_menu_today)
                .setColor(0xFF2563EB)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(names.isEmpty() ? new android.app.Notification.BigTextStyle().bigText(text) : st)
                .setContentIntent(pi)
                .setAutoCancel(true)
                .setVisibility(android.app.Notification.VISIBILITY_PRIVATE)
                .setPublicVersion(pub)
                .build();
        nm.notify(1002, n);
    }
}
