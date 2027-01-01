package in.alfaacademy.dialer;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

public class TestCrash extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) { throw new IllegalStateException("जाँच के लिए गिराया"); }
}
