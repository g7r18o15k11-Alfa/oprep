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
        StringBuilder s = new StringBuilder("calls=");
        for (Call x : Calls.list) { int t = Calls.st(x); s.append(t == Call.STATE_RINGING ? "inbound" : t == Call.STATE_ACTIVE ? "active" : t == Call.STATE_HOLDING ? "held" : t == Call.STATE_DISCONNECTED || t == Call.STATE_DISCONNECTING ? "gone" : "outbound").append(':').append(Calls.num(x)).append(' '); }
        s.append("| audio=").append(Calls.audio).append(" | visible=").append(CallActivity.visible).append(" | svc=").append(Calls.svc != null);
        setResultData(s.toString());
    }
}
