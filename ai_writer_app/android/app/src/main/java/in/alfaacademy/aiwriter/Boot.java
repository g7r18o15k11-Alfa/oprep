package in.alfaacademy.aiwriter;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** फ़ोन चालू होने या ऐप अपडेट होने पर तैरता बटन लौटाना (चालू रखा हो तभी) */
public class Boot extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) { Bub.ensure(c); }
}
