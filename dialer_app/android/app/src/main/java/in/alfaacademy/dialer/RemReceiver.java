package in.alfaacademy.dialer;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;

import java.util.Calendar;

/** शेड्यूल की हुई कॉल का समय और सुबह 8 बजे जन्मदिन की याद। फ़ोन बंद रहा हो तो चालू होते ही दिखता है। */
public class RemReceiver extends BroadcastReceiver {
    static final int NID = 3;

    private static PendingIntent pi(Context c, String a, int rc) { return PendingIntent.getBroadcast(c, rc, new Intent(c, RemReceiver.class).setAction(a), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT); }

    /** अगला सबसे पास वाला समय फ़ोन की घड़ी में लगाना */
    static void plan(Context c) {
        AlarmManager am = c.getSystemService(AlarmManager.class);
        long now = System.currentTimeMillis(), at = 0;
        try (Cursor q = Db.db(c).rawQuery("SELECT MIN(at) FROM sch WHERE at>?", new String[]{"" + now})) { if (q.moveToFirst() && !q.isNull(0)) at = q.getLong(0); }
        PendingIntent p = pi(c, "due", 31);
        am.cancel(p);
        if (at > 0) set(am, c, at, p);
        Calendar m = Calendar.getInstance();
        m.set(Calendar.HOUR_OF_DAY, 8);
        m.set(Calendar.MINUTE, 0);
        m.set(Calendar.SECOND, 0);
        if (m.getTimeInMillis() <= now) m.add(Calendar.DATE, 1);
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, m.getTimeInMillis(), pi(c, "bday", 32));
    }

    private static void set(AlarmManager am, Context c, long at, PendingIntent p) {
        try { am.setAlarmClock(new AlarmManager.AlarmClockInfo(at, PendingIntent.getActivity(c, 33, new Intent(c, MainActivity.class), PendingIntent.FLAG_IMMUTABLE)), p); }
        catch (SecurityException e) { am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, p); }
    }

    @Override
    public void onReceive(Context x, Intent i) {
        Context c = x.getApplicationContext();
        String a = String.valueOf(i.getAction());
        if (a.equals("bday")) bday(c);
        else if (!a.equals("due") && !a.startsWith("android.intent.action.")) return;
        plan(c);
        if (!a.equals("bday")) { next(c); ActReceiver.classNote(c); }
    }

    /** जिनका समय हो चुका, उनमें सबसे पहला बॉक्स */
    static void next(Context c) {
        if (!PopService.remNum.isEmpty()) return;
        try (Cursor q = Db.db(c).rawQuery("SELECT COALESCE(tel,num),name,at FROM sch WHERE at<=? ORDER BY at LIMIT 1", new String[]{"" + (System.currentTimeMillis() + 1500)})) { if (q.moveToFirst()) show(c, q.getString(0), q.getString(1), q.getLong(2)); }
    }

    private static void show(Context c, String num, String name, long at) {
        PopService.rem(c, num, name, at);
        PendingIntent open = PendingIntent.getActivity(c, 34, new Intent(c, BoxActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification pub = new Notification.Builder(c, App.CH_REM).setSmallIcon(R.drawable.ic_call).setContentTitle(L.t("शेड्यूल की हुई कॉल का समय हुआ", "Time for a scheduled call")).build();
        Notification.Builder b = new Notification.Builder(c, App.CH_REM).setSmallIcon(R.drawable.ic_call).setCategory(Notification.CATEGORY_REMINDER).setContentIntent(open).setAutoCancel(true)
                .setContentTitle(Ui.locked(c) ? L.t("शेड्यूल की हुई कॉल का समय हुआ", "Time for a scheduled call") : L.t("कॉल करनी है: ", "Call now: ") + name).setContentText(L.when(at)).setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(pub);
        if (Ui.locked(c) || !PopService.overlay(c)) b.setFullScreenIntent(open, true);
        c.getSystemService(NotificationManager.class).notify(NID, b.build());
    }

    private static void bday(Context c) {
        String d = Db.today().substring(5);
        StringBuilder s = new StringBuilder();
        int n = 0;
        try (Cursor q = Db.db(c).rawQuery("SELECT DISTINCT name FROM idx WHERE dob=? AND kind='छात्र'", new String[]{d})) { while (q.moveToNext()) { s.append(n++ > 0 ? ", " : "").append(q.getString(0)); } }
        if (n == 0) return;
        PendingIntent p = PendingIntent.getActivity(c, 35, Ui.main(c, "bday", ""), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        c.getSystemService(NotificationManager.class).notify(6, new Notification.Builder(c, App.CH_INFO).setSmallIcon(R.drawable.ic_call).setContentTitle(L.t("आज जन्मदिन", "Birthday today")).setContentText(s).setStyle(new Notification.BigTextStyle().bigText(s)).setContentIntent(p).setAutoCancel(true).build());
    }
}
