package in.alfaacademy.dialer;

import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.telecom.PhoneAccount;
import android.telecom.PhoneAccountHandle;
import android.telecom.TelecomManager;

/** adb से: reg = नक़ली SIM 2 दर्ज, in = उस पर कॉल आना, sch = शेड्यूल, kv = सेटिंग। */
public class TestRx extends BroadcastReceiver {
    static PhoneAccountHandle handle(Context c) { return new PhoneAccountHandle(new ComponentName(c, TestConn.class), "sim2"); }

    @Override
    public void onReceive(Context c, Intent i) {
        TelecomManager t = c.getSystemService(TelecomManager.class);
        switch (String.valueOf(i.getStringExtra("do"))) {
            case "reg": t.registerPhoneAccount(PhoneAccount.builder(handle(c), "TestSIM").setCapabilities(PhoneAccount.CAPABILITY_CALL_PROVIDER).addSupportedUriScheme("tel").build()); break;
            case "in": { Bundle b = new Bundle(); b.putParcelable(TelecomManager.EXTRA_INCOMING_CALL_ADDRESS, Uri.parse("tel:" + i.getStringExtra("num"))); t.addNewIncomingCall(handle(c), b); break; }
            case "end": TestConn.end(); break;
            case "sch": Db.schSet(c, i.getStringExtra("num"), i.getStringExtra("name"), System.currentTimeMillis() + 1000L * i.getIntExtra("sec", 10)); RemReceiver.plan(c); break;
            case "note": Db.noteSet(c, i.getStringExtra("num"), i.getStringExtra("txt")); break;
            case "kv": Db.kvSet(c, i.getStringExtra("k"), i.getStringExtra("v")); break;
            case "log": { ContentValues v = new ContentValues(); v.put("number", i.getStringExtra("num")); v.put("type", i.getIntExtra("type", 1)); v.put("date", System.currentTimeMillis() - 1000L * i.getIntExtra("ago", 0)); v.put("duration", 5); v.put("presentation", 1); v.put("new", 0); c.getContentResolver().insert(Uri.parse("content://call_log/calls"), v); break; }
            case "place": Tel.place(c, i.getStringExtra("num"), i.getIntExtra("sim", 0)); break;
            default:
        }
    }
}
