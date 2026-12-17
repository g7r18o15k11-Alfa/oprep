package in.alfaacademy.studio;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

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

import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.TimeUnit;

/**
 * हर ~15 मिनट index.vm.json देखकर सूचना: नई पोस्ट मंज़ूरी के लिए, पोस्टिंग विफल/रुकी, VM बंद लगता है, स्टॉक कम।
 * शांत समय 22:00–07:00 (सूचना बाद में)। index केवल पढ़ा जाता है।
 */
public class StatusWorker extends Worker {
    static final String CHANNEL = "studio";
    private static final String WORK = "alfa_studio_status";

    public StatusWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    static void schedule(Context c, boolean on) {
        WorkManager wm = WorkManager.getInstance(c);
        if (!on) { wm.cancelUniqueWork(WORK); return; }
        PeriodicWorkRequest r = new PeriodicWorkRequest.Builder(StatusWorker.class, 15, TimeUnit.MINUTES)
                .setConstraints(new Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()).build();
        wm.enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.UPDATE, r);
    }

    static void ensureChannel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) == null) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "पोस्ट और मंज़ूरी", NotificationManager.IMPORTANCE_DEFAULT);
            ch.setDescription("नई पोस्ट मंज़ूरी के लिए, पोस्टिंग की दिक़्क़त");
            nm.createNotificationChannel(ch);
        }
    }

    private static boolean quiet() {
        int h = java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("Asia/Kolkata")).get(java.util.Calendar.HOUR_OF_DAY);
        return h >= 22 || h < 7;
    }

    @NonNull
    @Override
    public Result doWork() {
        Context c = getApplicationContext();
        SharedPreferences cfg = c.getSharedPreferences(Uploads.CFG, Context.MODE_PRIVATE);
        String idx = cfg.getString("indexId", "");
        if (idx.isEmpty() || !cfg.getBoolean("notify", true)) return Result.success();
        try {
            String tok = Drive.token(c);
            JSONObject j = new JSONObject(Drive.getText(tok, idx));
            CryptoStore.put(c, "index_bg", j.toString());     // ऐप खुलते ही ताज़ा दिखे
            if (quiet()) return Result.success();
            SharedPreferences seen = c.getSharedPreferences("seen", Context.MODE_PRIVATE);
            Set<String> pend = new HashSet<>(seen.getStringSet("pending", new HashSet<>()));
            Set<String> bad = new HashSet<>(seen.getStringSet("bad", new HashSet<>()));
            int newPend = 0, newBad = 0;
            String badTitle = "";
            JSONArray posts = j.optJSONArray("posts");
            Set<String> nowPend = new HashSet<>(), nowBad = new HashSet<>();
            for (int i = 0; posts != null && i < posts.length(); i++) {
                JSONObject p = posts.getJSONObject(i);
                String id = p.optString("id"), st = p.optString("state"), ap = p.optString("approval");
                if ("READY".equals(st) && "PENDING".equals(ap)) { nowPend.add(id); if (!pend.contains(id)) newPend++; }
                if ("FAILED".equals(st) || "HOLD".equals(st)) { nowBad.add(id); if (!bad.contains(id)) { newBad++; badTitle = p.optString("title"); } }
            }
            if (newPend > 0) notify(c, 1, "मंज़ूरी के लिए " + nowPend.size() + " पोस्ट", newPend + " नई पोस्ट तैयार हैं — देखकर ✓ दबाइए", "approve");
            if (newBad > 0) notify(c, 2, "पोस्टिंग रुकी", "“" + badTitle + "”" + (newBad > 1 ? " और " + (newBad - 1) + " अन्य" : "") + " — ऐप में कारण देखें", "today");
            // VM की धड़कन
            long hb = parseIso(j.optString("heartbeat"));
            boolean stale = hb > 0 && System.currentTimeMillis() - hb > 45 * 60_000L;
            if (stale && !seen.getBoolean("staleSent", false)) notify(c, 3, "VM जवाब नहीं दे रहा", "45 मिनट से कोई अपडेट नहीं — शेड्यूल रुक सकता है", "today");
            // स्टॉक: कल तक की मंज़ूर पोस्ट नहीं
            double stock = j.optDouble("stock_days", 9);
            boolean low = stock < 1;
            if (low && !seen.getBoolean("lowSent", false)) notify(c, 4, "कल के लिए मंज़ूर पोस्ट नहीं", "कतार में पोस्ट देखकर मंज़ूर करें, नहीं तो कल कुछ नहीं जाएगा", "approve");
            seen.edit().putStringSet("pending", nowPend).putStringSet("bad", nowBad)
                    .putBoolean("staleSent", stale).putBoolean("lowSent", low).apply();
        } catch (com.google.android.gms.auth.UserRecoverableAuthException ure) {
            return Result.success();
        } catch (Exception e) {
            return Result.retry();
        }
        return Result.success();
    }

    static long parseIso(String s) {
        try {
            java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX", java.util.Locale.US);
            return f.parse(s).getTime();
        } catch (Exception e) { return 0; }
    }

    private static void notify(Context c, int id, String title, String text, String tab) {
        ensureChannel(c);
        PendingIntent pi = PendingIntent.getActivity(c, id, new Intent(c, MainActivity.class).putExtra("tab", tab)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        android.app.Notification n = new android.app.Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_menu_gallery).setContentTitle(title).setContentText(text)
                .setStyle(new android.app.Notification.BigTextStyle().bigText(text))
                .setAutoCancel(true).setContentIntent(pi).build();
        try { c.getSystemService(NotificationManager.class).notify(id, n); } catch (SecurityException ignored) {}
    }
}
