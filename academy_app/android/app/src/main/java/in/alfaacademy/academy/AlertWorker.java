package in.alfaacademy.academy;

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

import java.util.concurrent.TimeUnit;

/**
 * समय पर सूचना। ऐप अगले दिनों की सूची देता है: [{id, at (ms), title, text}]। समय होने के 3 घंटे के भीतर एक बार दिखती है।
 * इंटरनेट या सर्वर नहीं। सूचना में छात्र का नाम, नंबर या रक़म नहीं आती (लॉक स्क्रीन पर दिखती है), केवल गिनती।
 */
public class AlertWorker extends Worker {
    static final String PREFS = "alerts", CHANNEL = "work";

    public AlertWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    static void ensureChannel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) == null)
            nm.createNotificationChannel(new NotificationChannel(CHANNEL, "काम की याद", NotificationManager.IMPORTANCE_DEFAULT));
    }

    static void schedule(Context c) {
        WorkManager.getInstance(c).enqueueUniquePeriodicWork("alfa_academy_alerts", ExistingPeriodicWorkPolicy.KEEP,
                new PeriodicWorkRequest.Builder(AlertWorker.class, 30, TimeUnit.MINUTES).build());
    }

    @NonNull
    @Override
    public Result doWork() {
        try {
            Context c = getApplicationContext();
            SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            NotificationManager nm = c.getSystemService(NotificationManager.class);
            if (!nm.areNotificationsEnabled()) return Result.success();
            ensureChannel(c);
            LeadWatch.check(c, nm);
            JSONArray l = new JSONArray(p.getString("list", "[]"));
            String done = p.getString("done", "");
            long now = System.currentTimeMillis();
            for (int i = 0; i < l.length(); i++) {
                JSONObject a = l.getJSONObject(i);
                String id = a.getString("id");
                long at = a.getLong("at");
                if (now < at || now > at + 3 * 3600_000L || done.contains("|" + id + "|")) continue;
                Intent it = new Intent(c, MainActivity.class).setAction(id.startsWith("f") ? MainActivity.ACT_LEADS : Intent.ACTION_MAIN).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                PendingIntent pi = PendingIntent.getActivity(c, 0, it, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
                nm.notify(id.hashCode(), new Notification.Builder(c, CHANNEL).setSmallIcon(android.R.drawable.ic_menu_agenda)
                        .setContentTitle(a.optString("title")).setContentText(a.optString("text")).setContentIntent(pi).setAutoCancel(true).build());
                done += "|" + id + "|";
            }
            if (done.length() > 4000) done = done.substring(done.length() - 2000);
            p.edit().putString("done", done).apply();
        } catch (Exception ignored) {}
        return Result.success();
    }
}
