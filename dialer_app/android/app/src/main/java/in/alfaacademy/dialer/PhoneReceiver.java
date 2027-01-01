package in.alfaacademy.dialer;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.telephony.TelephonyManager;

/** फ़ोन का अपना डायलर कॉल संभाल रहा हो, तब कॉल की शुरुआत और अंत की ख़बर यहीं आती है (यह ख़बर केवल Android भेज सकता है)। */
@SuppressWarnings("deprecation")
public class PhoneReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        if (!TelephonyManager.ACTION_PHONE_STATE_CHANGED.equals(i.getAction())) return;
        try { Ext.phone(c.getApplicationContext(), String.valueOf(i.getStringExtra(TelephonyManager.EXTRA_STATE)), i.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER)); }
        catch (Exception e) { android.util.Log.e("alfa", "phone", e); }
    }
}
