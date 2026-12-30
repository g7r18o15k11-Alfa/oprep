package in.alfaacademy.dialer;

import android.app.Activity;
import android.app.KeyguardManager;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

/** शेड्यूल का बॉक्स, जब फ़ोन लॉक हो (नाम छिपा) या "दूसरे ऐप के ऊपर" की अनुमति न हो। */
public class BoxActivity extends Activity {
    @Override protected void onCreate(Bundle b) { super.onCreate(b); Ui.load(this); setShowWhenLocked(true); setTurnScreenOn(true); }
    @Override protected void onResume() { super.onResume(); draw(); }
    @Override protected void onNewIntent(android.content.Intent i) { super.onNewIntent(i); draw(); }

    private void draw() {
        if (PopService.remNum.isEmpty()) RemReceiver.next(this);
        if (PopService.remNum.isEmpty()) { finish(); return; }
        if (!Ui.locked(this)) {
            if (PopService.overlay(this)) { PopService.remMini = false; PopService.rem(this, PopService.remNum, PopService.remName, PopService.remAt); finish(); return; }
            PopService.remMini = false;
            setContentView(PopService.remBox(this, this::finish));
            return;
        }
        FrameLayout f = new FrameLayout(this);
        LinearLayout p = Ui.col(this);
        p.setBackground(Ui.round(Ui.sf, Ui.dp(this, 26)));
        p.setPadding(Ui.dp(this, 18), Ui.dp(this, 18), Ui.dp(this, 18), Ui.dp(this, 18));
        TextView t = Ui.text(this, L.t("शेड्यूल की हुई कॉल का समय हुआ", "Time for a scheduled call"), 22, Ui.ink, true);
        t.setGravity(Gravity.CENTER);
        p.addView(t);
        Ui.add(p, Ui.btn(this, Ui.P_LOCK, L.t("लॉक खोलकर देखें", "Unlock to see"), Ui.ac, Ui.aci, 18, 56, v -> getSystemService(KeyguardManager.class).requestDismissKeyguard(this, new KeyguardManager.KeyguardDismissCallback() { @Override public void onDismissSucceeded() { draw(); } })), 14);
        View no = Ui.btn(this, Ui.P_BELL, L.t("बाद में", "Later"), Ui.soft(Ui.GOLD), Ui.softInk(Ui.GOLD), 16, 48, v -> finish());
        Ui.add(p, no, 8);
        FrameLayout.LayoutParams q = Ui.fl(-1, -2, Gravity.CENTER);
        q.leftMargin = q.rightMargin = Ui.dp(this, 20);
        f.addView(p, q);
        setContentView(f);
    }
}
