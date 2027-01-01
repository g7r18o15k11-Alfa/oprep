package in.alfaacademy.dialer;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.telecom.Call;

/** adb से, कॉल वाली प्रक्रिया में: चालू कॉलों की स्थिति, और do=ui से कॉल का पर्दा खोलना। */
public class TestSt extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        if ("ui".equals(i.getStringExtra("do"))) c.startActivity(new Intent(c, CallActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        if ("nt".equals(i.getStringExtra("do"))) {                       // सूचनाएँ: id, हटाई जा सकती है या नहीं, बटन; --ei tap N = N वाला बटन, 9 = सूचना ख़ुद
            StringBuilder o = new StringBuilder();
            for (android.service.notification.StatusBarNotification n : c.getSystemService(android.app.NotificationManager.class).getActiveNotifications()) {
                android.app.Notification x = n.getNotification();
                o.append('#').append(n.getId()).append(n.isClearable() ? " clear" : " stay").append(x.deleteIntent != null ? " del" : "").append(" [").append(x.extras.getCharSequence("android.title")).append("] ").append(x.extras.getString("android.template"));
                if (x.actions != null) for (android.app.Notification.Action a : x.actions) o.append(" {").append(a.title).append('}');
                int t = i.getIntExtra("tap", -1);
                try { if (n.getId() == i.getIntExtra("id", 1) && t >= 0) { if (t == 9) x.contentIntent.send(); else x.actions[t].actionIntent.send(); } } catch (Exception e) { o.append(" त्रुटि ").append(e); }
            }
            setResultData(android.util.Base64.encodeToString(o.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8), android.util.Base64.NO_WRAP));
            return;
        }
        if ("nofg".equals(i.getStringExtra("do"))) { PopService.starter = x -> { throw new IllegalStateException("जाँच: service शुरू नहीं होने दी"); }; c.stopService(new Intent(c, PopService.class)); return; }
        if ("fg".equals(i.getStringExtra("do"))) { PopService.starter = x -> x.startForegroundService(new Intent(x, PopService.class)); return; }
        if ("miss".equals(i.getStringExtra("do"))) { try (android.database.Cursor q = c.getContentResolver().query(android.provider.CallLog.Calls.CONTENT_URI, null, "new=1 AND type=3", null, null)) { setResultData("new=" + q.getCount()); } return; }
        if ("ext".equals(i.getStringExtra("do"))) {                      // मूल डायलर वाली कॉल का कार्ड
            String o = "st=" + Ext.st + " num=" + Ext.num + " other=" + Ext.other + " in=" + Ext.in + " mini=" + Ext.mini + " gone=" + Ext.dismissed + " away=" + Ext.away + " up=" + Ext.up() + " typing=" + (ExtWin.one != null && ExtWin.one.typing()) + " ms=" + Ext.talkMs + " popY=" + Db.kv(c, "popY", "") + " hist=[" + Ext.hist + "] note=[" + Db.note(c, Ext.num) + "]";
            setResultData(android.util.Base64.encodeToString(o.getBytes(java.nio.charset.StandardCharsets.UTF_8), android.util.Base64.NO_WRAP));
            return;
        }
        if ("win".equals(i.getStringExtra("do"))) { setResultData(android.util.Base64.encodeToString(win().getBytes(java.nio.charset.StandardCharsets.UTF_8), android.util.Base64.NO_WRAP)); return; }
        StringBuilder s = new StringBuilder("calls=");
        for (Call x : Calls.list) { int t = Calls.st(x); s.append(t == Call.STATE_RINGING ? "inbound" : t == Call.STATE_ACTIVE ? "active" : t == Call.STATE_HOLDING ? "held" : t == Call.STATE_DISCONNECTED || t == Call.STATE_DISCONNECTING ? "gone" : "outbound").append(':').append(Calls.num(x)).append(' '); }
        s.append("| audio=").append(Calls.audio).append(" | visible=").append(CallActivity.visible).append(" | svc=").append(Calls.svc != null);
        setResultData(s.toString());
    }

    /** इस प्रक्रिया की खुली खिड़कियों के अक्षर और जगह (पुराने Android पर uiautomator चलती घड़ी से अटकता है) */
    private static String win() {
        StringBuilder s = new StringBuilder();
        java.util.List<android.view.View> l = android.view.inspector.WindowInspector.getGlobalWindowViews();
        for (int i = l.size() - 1; i >= 0; i--) if (l.get(i).getWindowVisibility() == android.view.View.VISIBLE) walk(l.get(i), s);
        return s.toString();
    }

    private static void walk(android.view.View v, StringBuilder s) {
        if (v.getVisibility() != android.view.View.VISIBLE) return;
        String t = v instanceof android.widget.TextView ? ((android.widget.TextView) v).getText().toString() : "", d = v.getContentDescription() == null ? "" : v.getContentDescription().toString().replace('\n', ' ').replace('\t', ' ');
        int[] p = new int[2];
        v.getLocationOnScreen(p);
        if (!(t + d).isEmpty()) s.append(t.replace('\n', ' ').replace('\t', ' ')).append('\t').append(d).append('\t').append(p[0]).append(' ').append(p[1]).append(' ').append(p[0] + v.getWidth()).append(' ').append(p[1] + v.getHeight()).append('\n');
        if (v instanceof android.view.ViewGroup) for (int i = 0; i < ((android.view.ViewGroup) v).getChildCount(); i++) walk(((android.view.ViewGroup) v).getChildAt(i), s);
    }
}
