package in.alfaacademy.dialer;

import android.app.NotificationManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.telecom.Call;

/** सूचना के बटन: काटें, स्पीकर, म्यूट, नोट का बॉक्स हटाना, क्लास मोड बंद। */
public class ActReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        String a = String.valueOf(i.getAction());
        if (a.equals("end")) { Call r = Calls.ringing(); Calls.end(r != null ? r : Calls.main()); }
        else if (a.equals("spk")) { if (Calls.svc != null) Calls.svc.speaker(!Calls.speaker()); }
        else if (a.equals("mute")) { if (Calls.svc != null) Calls.svc.mute(!Calls.muted()); }
        else if (a.equals("drop")) { PopService.drop(c); Ext.drop(c); }
        else if (a.equals("back")) Ext.back(c);
        else if (a.equals("again")) Ext.again(c);
        else if (a.equals("poke")) { PopService.noteStamp++; PopService.poke(c); }
        else if (a.equals("mini")) { PopService.mini = true; PopService.remMini = true; PopService.poke(c); }   // आपातकालीन कॉल: कुछ न ढके
        else if (a.equals("classoff")) { Db.kvSet(c, "cls", "0"); classNote(c); }
    }

    /** क्लास मोड चालू रहे तो ऊपर याद दिखती रहे, ताकि भूलने पर कॉल न छूटें */
    static void classNote(Context c) {
        NotificationManager n = c.getSystemService(NotificationManager.class);
        if (!"1".equals(Db.kv(c, "cls", "0"))) { n.cancel(5); return; }
        android.app.PendingIntent off = android.app.PendingIntent.getBroadcast(c, 9, new Intent(c, ActReceiver.class).setAction("classoff"), android.app.PendingIntent.FLAG_IMMUTABLE);
        n.notify(5, new android.app.Notification.Builder(c, App.CH_CALL).setSmallIcon(R.drawable.ic_call).setOngoing(true).setGroup("mode").setContentTitle(L.t("क्लास मोड चालू है", "Class mode is on"))
                .setContentText(L.t("केवल पसंदीदा नंबर बजेंगे", "Only favourites will ring")).addAction(new android.app.Notification.Action.Builder(null, L.t("बंद करें", "Turn off"), off).build()).build());
    }
}
