package in.alfaacademy.dialer;

import android.app.Activity;
import android.app.KeyguardManager;
import android.os.Bundle;

/** लॉक स्क्रीन पर पट्टी छूने पर: पहले फ़ोन का लॉक खुले, तभी नोट और बाकी बातें दिखें। */
public class UnlockActivity extends Activity {
    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        setShowWhenLocked(true);
        if (!Ui.locked(this)) { done(); return; }
        getSystemService(KeyguardManager.class).requestDismissKeyguard(this, new KeyguardManager.KeyguardDismissCallback() {
            @Override public void onDismissSucceeded() { done(); }
            @Override public void onDismissCancelled() { finish(); }
            @Override public void onDismissError() { finish(); }
        });
    }

    private void done() { Ext.open(this); finish(); }
}
