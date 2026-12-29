package in.alfaacademy.aiwriter;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** केवल जाँच वाले बिल्ड में: नक़ली सर्वर का पता */
public class TestRx extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) { P.of(c).edit().putString("test_base", i.getStringExtra("base")).commit(); }
}
