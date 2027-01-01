package in.alfaacademy.dialer;

import android.app.Application;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;

import java.io.File;

/** कॉल वाली प्रक्रिया (:call) 10 मिनट में दो बार गिरे तो CallService हट जाता है और फ़ोन का मूल डायलर कॉल संभालता है। */
public class App extends Application {
    static final String CH_RING = "ring", CH_CALL = "call", CH_LIVE = "live", CH_REM = "rem", CH_INFO = "info";

    @Override
    public void onCreate() {
        super.onCreate();
        if (getProcessName().endsWith(":call")) {
            final NotificationManager nm = getSystemService(NotificationManager.class);
            nm.cancel(CallService.NID);            // पिछली बार बीच कॉल में गिरा हो तो "कॉल चालू है" वाली बासी सूचना हटे; कॉल हो तो CallService फिर लगाता है
            final Thread.UncaughtExceptionHandler old = Thread.getDefaultUncaughtExceptionHandler();
            Thread.setDefaultUncaughtExceptionHandler((t, e) -> {
                try { nm.cancel(CallService.NID); } catch (Throwable ignored) {}
                try { noteCrash(this, android.util.Log.getStackTraceString(e)); } catch (Throwable ignored) {}
                if (old != null) old.uncaughtException(t, e);
            });
        }
        channels(this);
    }

    static void channels(Context c) {
        L.load(c);
        NotificationManager n = c.getSystemService(NotificationManager.class);
        NotificationChannel r = new NotificationChannel(CH_RING, L.t("आती हुई कॉल", "Incoming call"), NotificationManager.IMPORTANCE_HIGH);
        r.setSound(null, null);            // घंटी फ़ोन ख़ुद बजाता है
        r.enableVibration(false);
        r.setLockscreenVisibility(android.app.Notification.VISIBILITY_PUBLIC);
        n.createNotificationChannel(r);
        NotificationChannel v = new NotificationChannel(CH_LIVE, L.t("चालू कॉल", "Ongoing call"), NotificationManager.IMPORTANCE_DEFAULT);       // बिना आवाज़, पर लॉक स्क्रीन पर भी दिखे
        v.setSound(null, null);
        v.enableVibration(false);
        v.setLockscreenVisibility(android.app.Notification.VISIBILITY_PUBLIC);
        n.createNotificationChannel(v);
        n.createNotificationChannel(new NotificationChannel(CH_CALL, L.t("नोट का बॉक्स", "Note box"), NotificationManager.IMPORTANCE_LOW));
        n.createNotificationChannel(new NotificationChannel(CH_REM, L.t("शेड्यूल की हुई कॉल", "Scheduled calls"), NotificationManager.IMPORTANCE_HIGH));
        n.createNotificationChannel(new NotificationChannel(CH_INFO, L.t("जन्मदिन और क्लास मोड", "Birthdays and class mode"), NotificationManager.IMPORTANCE_DEFAULT));
    }

    // ---------- सुरक्षा: गिरने की गिनती ----------
    private static File f(Context c, String n) { return new File(c.getFilesDir(), n); }

    private static void noteCrash(Context c, String trace) throws Exception {
        long now = System.currentTimeMillis(), last = f(c, "crash1").lastModified();
        try (java.io.FileOutputStream o = new java.io.FileOutputStream(f(c, "crash_log.txt"))) { o.write(trace.getBytes("UTF-8")); }
        if (last > 0 && now - last < 600_000L) f(c, "safe").createNewFile();
        f(c, "crash1").delete();
        f(c, "crash1").createNewFile();
    }

    static boolean safe(Context c) { return f(c, "safe").exists(); }
    static void unsafe(Context c) { f(c, "safe").delete(); f(c, "crash1").delete(); }
}
