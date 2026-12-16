package in.alfaacademy.attendance;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

import androidx.annotation.NonNull;
import androidx.work.ExistingPeriodicWorkPolicy;
import androidx.work.PeriodicWorkRequest;
import androidx.work.WorkManager;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Calendar;
import java.util.Locale;
import java.util.concurrent.TimeUnit;

/**
 * सत्र ख़त्म होने के बाद (3 घंटे के अंदर) एक सूचना: आज कितने नहीं आए + कितने कई दिन से नहीं आ रहे।
 * डेटा ऐप का अपना सार (setAlerts) है — कोई इंटरनेट नहीं, कोई सर्वर नहीं। हर सत्र की सूचना दिन में एक बार।
 */
public class AlertWorker extends Worker {
    static final String PREFS = "alerts", CHANNEL = "absent";
    private static final String WORK = "alfa_att_alerts";

    public AlertWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    static void ensureChannel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) == null) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "हाज़िरी अलर्ट", NotificationManager.IMPORTANCE_DEFAULT);
            ch.setDescription("सत्र के बाद: कौन नहीं आया, कौन कई दिन से नहीं आ रहा");
            nm.createNotificationChannel(ch);
        }
    }

    static void schedule(Context c) {
        SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (p.getBoolean("scheduled", false)) return;
        PeriodicWorkRequest req = new PeriodicWorkRequest.Builder(AlertWorker.class, 30, TimeUnit.MINUTES).build();
        WorkManager.getInstance(c).enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.KEEP, req);
        p.edit().putBoolean("scheduled", true).apply();
    }

    private static int toMin(String hm) {
        try { String[] a = hm.split(":"); return Integer.parseInt(a[0]) * 60 + Integer.parseInt(a[1]); } catch (Exception e) { return -1; }
    }

    @NonNull
    @Override
    public Result doWork() {
        try {
            Context c = getApplicationContext();
            SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            String raw = p.getString("sum", null);
            if (raw == null) return Result.success();
            JSONObject j = new JSONObject(raw);
            Calendar now = Calendar.getInstance();
            String today = String.format(Locale.US, "%04d-%02d-%02d", now.get(Calendar.YEAR), now.get(Calendar.MONTH) + 1, now.get(Calendar.DAY_OF_MONTH));
            if (j.optBoolean("off", false) && today.equals(j.optString("day"))) return Result.success();
            int nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE);
            JSONObject sess = j.optJSONObject("sess");
            if (sess == null) return Result.success();
            for (String k : new String[]{"m", "e"}) {
                JSONObject s = sess.optJSONObject(k);
                if (s == null || !s.optBoolean("on", true)) continue;
                int end = toMin(s.optString("to", ""));
                if (end < 0 || nowMin < end || nowMin > end + 180) continue;
                String key = "n_" + today + "_" + k;
                if (p.getBoolean(key, false)) continue;
                p.edit().putBoolean(key, true).apply();
                notifySession(c, j, k, s.optString("label", k.equals("m") ? "सुबह" : "शाम"), today.equals(j.optString("day")));
            }
        } catch (Exception ignored) {}
        return Result.success();
    }

    private void notifySession(Context c, JSONObject j, String k, String label, boolean fresh) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (!nm.areNotificationsEnabled()) return;
        ensureChannel(c);
        JSONArray d = j.optJSONArray("d");
        int d1 = d != null ? d.optInt(0, 3) : 3, d2 = d != null ? d.optInt(1, 7) : 7, d3 = d != null ? d.optInt(2, 30) : 30;
        int miss = -1;
        JSONObject mm = j.optJSONObject("miss");
        if (fresh && mm != null) miss = mm.optInt(k, -1);
        String title = miss >= 0 ? "📋 " + label + " सत्र: " + miss + " नहीं आए" : "📋 " + label + " सत्र ख़त्म — आज की हाज़िरी देखें";
        Notification.InboxStyle st = new Notification.InboxStyle();
        int a = j.optInt("a"), b = j.optInt("b"), cc = j.optInt("c");
        if (a > 0) st.addLine(d1 + "–" + (d2 - 1) + " दिन से नहीं आ रहे: " + a);
        if (b > 0) st.addLine(d2 + "–" + (d3 - 1) + " दिन से नहीं आ रहे: " + b);
        if (cc > 0) st.addLine(d3 + "+ दिन से नहीं (बंद करें?): " + cc);
        JSONArray names = j.optJSONArray("names");
        if (names != null && names.length() > 0) {
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < Math.min(4, names.length()); i++) { if (i > 0) sb.append(", "); sb.append(names.optString(i)); }
            st.addLine(sb.toString());
        }
        String text = (a + b + cc) > 0 ? "कई दिन से ग़ैरहाज़िर: " + (a + b + cc) + " · टैप करके सूची देखें" : "टैप करके सूची देखें";
        Intent open = new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent pi = PendingIntent.getActivity(c, 2, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification n = new Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_menu_my_calendar)
                .setColor(0xFF0F3D6E)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(st.setBigContentTitle(title))
                .setContentIntent(pi)
                .setAutoCancel(true)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .build();
        nm.notify(k.equals("m") ? 2001 : 2002, n);
    }
}
