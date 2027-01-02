package in.alfaacademy.academy;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.NotificationManager;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.service.notification.StatusBarNotification;

/**
 * निजी पन्नों (टू-डू, नोटबुक, डायरी, पासवर्ड) का दरवाज़ा। वे एक अलग Activity में हैं, जो कुछ निर्माणों में होती ही नहीं।
 * यहाँ उनका कोई डेटा नहीं पढ़ा जाता। दरवाज़ा केवल मालिक के खाते पर खुलता है; बंद होने पर याद दिलाने वाली सूचना,
 * साझा करने की सूची वाला नाम और विजेट भी चुप हो जाते हैं। डेटा मिटता नहीं।
 */
final class Mine {
    static final String PREFS = "alfa_own", KEY = "ok", PKG = "com.alfaacademy.diary.", ACT = PKG + "MainActivity", ACT_OPEN = "in.alfaacademy.diary.OPEN_SHORTCUT";
    private static final String FLN = "com.dexterous.flutterlocalnotifications.";
    /** दरवाज़े के साथ चालू और बंद होने वाले हिस्से */
    private static final String[] PARTS = {FLN + "ScheduledNotificationReceiver", FLN + "ScheduledNotificationBootReceiver", FLN + "ActionBroadcastReceiver", PKG + "FromOldApp"};
    private static final String[] WIDGETS = {PKG + "DiaryWidgetProvider", PKG + "NoteWidgetProvider"};

    private Mine() {}

    static boolean has(Context c) {
        try { c.getPackageManager().getActivityInfo(new ComponentName(c, ACT), 0); return true; } catch (PackageManager.NameNotFoundException e) { return false; }
    }

    static boolean ok(Context c) { return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY, false); }

    /** लौटाता है: ये पन्ने इस APK में हैं या नहीं */
    static boolean gate(Context c, boolean on) {
        if (!has(c)) return false;
        boolean was = ok(c);
        c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(KEY, on).commit();
        int st = on ? PackageManager.COMPONENT_ENABLED_STATE_ENABLED : PackageManager.COMPONENT_ENABLED_STATE_DISABLED;
        for (String p : PARTS) {
            try { c.getPackageManager().setComponentEnabledSetting(new ComponentName(c, p), st, PackageManager.DONT_KILL_APP); } catch (Exception ignored) {}
        }
        if (!on) { closeOpen(c); hideReminders(c); }
        // बंद रहते जिन यादों का समय निकला या फ़ोन दोबारा चला, वे फिर से लगें
        if (on && !was) c.sendBroadcast(new Intent("android.intent.action.QUICKBOOT_POWERON").setComponent(new ComponentName(c, FLN + "ScheduledNotificationBootReceiver")));
        for (String w : WIDGETS) {
            try {
                ComponentName n = new ComponentName(c, w);
                // पहली बार दरवाज़ा खुलने पर ही विजेट फ़ोन की सूची में आते हैं; बंद होने पर हटाए नहीं जाते (वरना होम स्क्रीन से मिट जाते), केवल ख़ाली दिखते हैं
                if (on) c.getPackageManager().setComponentEnabledSetting(n, st, PackageManager.DONT_KILL_APP);
                if (was == on) continue;
                int[] ids = AppWidgetManager.getInstance(c).getAppWidgetIds(n);
                if (ids.length > 0) c.sendBroadcast(new Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).setComponent(n).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids));
            } catch (Exception ignored) {}
        }
        return true;
    }

    /** पर्दे पर पहले से दिख रही निजी यादें भी हटें; अकादमी और लीड की सूचनाएँ नहीं */
    private static void hideReminders(Context c) {
        try {
            NotificationManager m = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
            for (StatusBarNotification n : m.getActiveNotifications()) {
                String ch = n.getNotification().getChannelId();
                if (ch != null && ch.startsWith("diary_reminders")) m.cancel(n.getTag(), n.getId());
            }
        } catch (Exception ignored) {}
    }

    /** खुला हुआ निजी पन्ना और हाल के ऐप वाली उसकी तस्वीर भी हटे */
    private static void closeOpen(Context c) {
        try {
            for (ActivityManager.AppTask t : ((ActivityManager) c.getSystemService(Context.ACTIVITY_SERVICE)).getAppTasks()) {
                ComponentName b = t.getTaskInfo().baseIntent.getComponent();
                if (b != null && b.getClassName().startsWith(PKG)) t.finishAndRemoveTask();
            }
        } catch (Exception ignored) {}
    }

    static boolean open(Activity a, String route) {
        if (!ok(a) || !java.util.Arrays.asList("/todo", "/notebook", "/diary", "/pm", "/db", "/sync").contains(route)) return false;
        try {
            a.startActivity(new Intent(ACT_OPEN).setClassName(a, ACT).putExtra("kind", "page").putExtra("id", route).putExtra("route", route).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            return true;
        } catch (Exception e) { return false; }
    }
}
