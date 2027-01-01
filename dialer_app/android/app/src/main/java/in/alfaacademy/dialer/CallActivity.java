package in.alfaacademy.dialer;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.KeyguardManager;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.telecom.Call;
import android.telecom.CallAudioState;
import android.telecom.PhoneAccountHandle;
import android.telecom.TelecomManager;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.util.ArrayList;
import java.util.List;

/** कॉल का पर्दा: घंटी, चालू कॉल, कीपैड, SIM चुनना। WebView का इस्तेमाल नहीं। */
@SuppressWarnings("deprecation")
public class CallActivity extends Activity implements Calls.Watch {
    static boolean visible;
    private FrameLayout root;
    private TextView clock, boxClock;
    private Ui.Hex hex;
    private boolean pad, shrunk, lk;
    private String typed = "", sig = "";
    private PowerManager.WakeLock near;
    private final Handler h = new Handler(Looper.getMainLooper());
    private final Runnable tick = new Runnable() { @Override public void run() { time(); boolean l = Ui.locked(CallActivity.this); if (l != lk) { lk = l; onCalls(); } h.postDelayed(this, 500); } };
    private boolean asking;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        Ui.load(this);
        setShowWhenLocked(true);
        setTurnScreenOn(true);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        getWindow().setStatusBarColor(0);
        getWindow().setNavigationBarColor(0);
        getWindow().setBackgroundDrawable(Ui.sky(this));
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        if (android.os.Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false);      // लॉक पर पर्दा जगते समय पुरानी झलक (नोट सहित) कभी न दिखे
        root = new FrameLayout(this);
        root.setFitsSystemWindows(true);
        setContentView(root);
        PowerManager p = getSystemService(PowerManager.class);
        if (p.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) near = p.newWakeLock(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "alfa:near");
        Calls.watch.add(this);
        intent(getIntent());
        onCalls();
    }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); intent(i); sig = ""; onCalls(); }

    private void intent(Intent i) {
        if (i == null) return;
        if ("answer".equals(i.getAction())) { i.setAction(null); Calls.answer(Calls.ringing()); }
        if ("open".equals(i.getAction())) {                                    // सूचना छूने पर कॉल का सामान्य पूरा पर्दा: कीपैड बंद; नोट वैसा ही जैसा निदेशक ने छोड़ा (शुरू में छोटा)
            i.setAction(null);
            if (shrunk || PopService.auto) PopService.mini = PopService.auto = false;
            pad = shrunk = false;
        }
    }

    @Override protected void onStart() { super.onStart(); visible = true; if (PopService.auto && !pad) PopService.mini = PopService.auto = false; if (Calls.svc != null) Calls.svc.renote(); h.post(tick); sig = ""; onCalls(); PopService.keep(this); PopService.poke(this); }
    @Override protected void onStop() { visible = false; if (Calls.svc != null) Calls.svc.renote(); h.removeCallbacks(tick); PopService.poke(this); super.onStop(); }

    @Override
    protected void onDestroy() {
        Calls.watch.remove(this);
        near(false);
        super.onDestroy();
    }

    @Override
    public void onBackPressed() {
        if (pad) { pad(false); return; }
        if (Calls.ringing() == null) moveTaskToBack(true);       // घंटी के समय पीछे वाला बटन कॉल नहीं छिपाता
    }

    /** कीपैड खुले तो पॉपअप छोटा हो जाए, ताकि छोटे पर्दे पर अंक न ढकें; बंद हो तो पहले जैसा */
    private void pad(boolean on) {
        pad = on;
        typed = "";
        if (on) { shrunk = !PopService.mini; PopService.mini = true; }
        else if (shrunk) { shrunk = false; PopService.mini = false; }
        sig = "";
        PopService.poke(this);
        onCalls();
    }

    private void near(boolean on) {
        if (near == null) return;
        try { if (on && !near.isHeld()) near.acquire(4 * 3600_000L); else if (!on && near.isHeld()) near.release(PowerManager.RELEASE_FLAG_WAIT_FOR_NO_PROXIMITY); } catch (Exception ignored) {}
    }

    @Override
    public void onCalls() {
        if (isFinishing()) return;
        Call r = Calls.ringing(), m = Calls.main();
        near(r == null && m != null && Calls.audio != null && Calls.audio.getRoute() == CallAudioState.ROUTE_EARPIECE && !pad);
        if (r == null && m == null) {
            if (shrunk) { shrunk = false; PopService.mini = false; PopService.poke(this); }      // कीपैड खुला था और कॉल कट गई: पॉपअप जैसा खोला था वैसा लौटे
            if (!PopService.overlay(this) && Calls.last != null && !PopService.dismissed && !Ui.locked(this)) { after(); return; }
            finishAndRemoveTask();
            return;
        }
        Call c = r != null ? r : m, o = Calls.other(c);
        Who w = Calls.who(c);
        String s = System.identityHashCode(c) + "|" + Calls.st(c) + "|" + w.title() + w.batch + w.hostel + w.known + (w.photo != null) + "|" + Ui.locked(this) + "|" + pad + "|" + (Calls.audio == null ? "" : Calls.audio.getRoute() + "" + Calls.audio.isMuted()) + "|" + (o == null ? "" : System.identityHashCode(o) + "" + Calls.st(o)) + "|" + Calls.list.size() + "|" + PopService.mode() + c.getDetails().can(Call.Details.CAPABILITY_MERGE_CONFERENCE) + PopService.noteStamp + PopService.overlay(this) + (Calls.last == null ? "" : Calls.last.key);
        if (s.equals(sig)) return;
        sig = s;
        root.removeAllViews();
        clock = boxClock = null;
        if (r != null) ring(r, w, m);
        else if (Calls.st(m) == Call.STATE_SELECT_PHONE_ACCOUNT) { pickSim(m); talk(m, w, null); }
        else talk(m, w, o);
        time();
    }

    private void time() {
        PopService.time(boxClock);
        if (clock == null) return;
        Call m = Calls.main();
        if (m == null) return;
        int s = Calls.st(m);
        long t = Calls.started(m);
        PopService.put(clock, s == Call.STATE_HOLDING ? L.t("होल्ड पर", "On hold") : s == Call.STATE_DISCONNECTING ? L.t("कट रही है", "Ending") : t > 0 ? L.clock(System.currentTimeMillis() - t) : L.t("कॉल लग रही है…", "Calling…"));
    }

    private static String simLine(Activity a, Call c) {
        List<PhoneAccountHandle> l = Tel.sims(a);
        PhoneAccountHandle p = c.getDetails().getAccountHandle();
        int i = p == null ? -1 : l.indexOf(p);
        return l.size() > 1 && i >= 0 ? L.t("SIM " + (i + 1) + " पर कॉल आ रही है", "Incoming call on SIM " + (i + 1)) : L.t("कॉल आ रही है", "Incoming call");
    }

    // ---------- घंटी ----------
    private void ring(Call c, Who w, Call busy) {
        boolean lock = Ui.locked(this);
        LinearLayout p = Ui.col(this);
        p.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 16));
        TextView top = Ui.text(this, simLine(this, c), 17, 0xffffffff, false);
        top.setGravity(Gravity.CENTER);
        p.addView(top, Ui.lp(-1, -2, 0));
        ScrollView sc = new ScrollView(this);
        sc.setFillViewport(true);
        sc.setVerticalScrollBarEnabled(false);
        LinearLayout mid = Ui.col(this);
        mid.setGravity(Gravity.CENTER);
        hex = new Ui.Hex(this, true);
        hex.set(w, !lock);
        boolean small = getResources().getDisplayMetrics().heightPixels / (getResources().getDisplayMetrics().density * Ui.z) < 700;
        mid.addView(hex, Ui.lp(Ui.dp(this, small ? 144 : 180), Ui.dp(this, small ? 144 : 180), 0));
        TextView n = Ui.text(this, w.title(), 32, 0xffffffff, true);
        n.setGravity(Gravity.CENTER);
        n.setMaxLines(2);
        n.setLineSpacing(0, .9f);
        n.setEllipsize(android.text.TextUtils.TruncateAt.END);
        mid.addView(n, Ui.lp(-1, -2, 0));
        TextView nu = Ui.text(this, w.key.isEmpty() ? "" : Who.pretty(w.num), 20, 0xffffffff, false);
        nu.setGravity(Gravity.CENTER);
        mid.addView(nu, Ui.lp(-1, -2, 0));
        if (!lock) tag(mid, w);
        if (lock) {
            TextView t = Ui.text(this, L.t("फ़ोन लॉक है, इसलिए बैच, फ़ीस और नोट छिपे हैं।", "Phone is locked, so batch, fees and notes are hidden."), 16, 0xffeceaf8, false);
            t.setGravity(Gravity.CENTER);
            Ui.add(mid, t, 12);
        } else {
            String nt = Db.note(this, w.num);
            if (!nt.isEmpty()) Ui.add(mid, Ui.note(this, nt, small ? 66 : 112, null), 10);
            if (w.card.length > 0) {
                LinearLayout d = Ui.col(this);
                d.setBackground(Ui.round(Ui.sf, Ui.dp(this, 16)));
                d.setPadding(Ui.dp(this, 14), Ui.dp(this, 5), Ui.dp(this, 14), Ui.dp(this, 5));
                for (String[] kv : w.card) d.addView(pair(kv[0], kv[1]));
                Ui.add(mid, d, 10);
            }
        }
        sc.addView(mid, new FrameLayout.LayoutParams(-1, -1));
        p.addView(sc, Ui.lp(-1, 0, 1));
        if (!w.key.isEmpty()) Ui.add(p, Ui.btn(this, Ui.F_SMS, L.t("काटें और संदेश भेजें", "Decline and message"), Ui.SMS, 0xffffffff, 16, 48, v -> { String num = w.num; Calls.end(c); Tel.start(this, Ui.main(this, "reply", num)); }), 10);
        View no = Ui.big(this, Ui.F_CALL, 135, L.t("काटें", "Decline"), Ui.RED, 21, 68, v -> Calls.end(c)), yes = Ui.big(this, Ui.F_CALL, 0, busy == null ? L.t("उठाएँ", "Answer") : L.t("रोककर उठाएँ", "Hold and answer"), Ui.GREEN, busy == null ? 21 : 17, 68, v -> Calls.answer(c));
        Ui.add(p, Ui.grid(this, 2, 12, no, yes), 12);
        root.addView(p, new FrameLayout.LayoutParams(-1, -1));
    }

    /** नाम के नीचे बैच और हॉस्टल, केवल खुले फ़ोन पर */
    private void tag(LinearLayout to, Who w) {
        View t = Ui.tag(this, w, 18, 0xffffffff);
        if (t == null) return;
        LinearLayout.LayoutParams q = Ui.lp(-2, -2, 0);
        q.gravity = Gravity.CENTER_HORIZONTAL;
        q.topMargin = Ui.dp(this, 2);
        to.addView(t, q);
    }

    private View pair(String k, String v) {
        LinearLayout r = Ui.row(this);
        r.setPadding(0, Ui.dp(this, 5), 0, Ui.dp(this, 5));
        r.addView(Ui.text(this, k, 17, Ui.mut, false), Ui.lp(-2, -2, 0));
        TextView t = Ui.text(this, v, 17, Ui.ink, true);
        t.setGravity(Gravity.END);
        LinearLayout.LayoutParams q = Ui.lp(0, -2, 1);
        q.leftMargin = Ui.dp(this, 12);
        r.addView(t, q);
        return r;
    }

    // ---------- चालू कॉल ----------
    /** हर काम का अपना रंग; चालू हो तो सफ़ेद पर वही रंग */
    private View ctl(int color, String icon, String t, boolean on, View.OnClickListener go) {
        View v = Ui.tile(this, icon, t, on ? 0xffffffff : color, on ? color : 0xffffffff, 0xffffffff, dph() < 700 ? 48 : 60, 14, true, go);
        v.setSelected(on);
        return v;
    }

    private float dph() { return getResources().getDisplayMetrics().heightPixels / (getResources().getDisplayMetrics().density * Ui.z); }

    private void talk(Call c, Who w, Call o) {
        LinearLayout p = Ui.col(this);
        p.setPadding(Ui.dp(this, 16), Ui.dp(this, 10), Ui.dp(this, 16), Ui.dp(this, 16));
        LinearLayout mid = Ui.col(this);
        mid.setGravity(Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
        boolean conf = c.getDetails().hasProperty(Call.Details.PROPERTY_CONFERENCE);
        boolean lock = Ui.locked(this), in = !lock && !PopService.dismissed && Calls.last != null && Calls.last.key.equals(w.key), strip = in && PopService.mini;
        if (in) {                                                              // नोट और संदेश का बॉक्स पर्दे के अंदर ही: किसी अनुमति पर टिका नहीं
            View b = PopService.box(this, true, () -> { sig = ""; onCalls(); });
            b.setPadding(0, 0, 0, Ui.dp(this, 8));
            boxClock = b.findViewWithTag("clock");
            mid.addView(b, Ui.lp(-1, -2, 0));
            if (!pad) allow(mid);
            mid.addView(new View(this), Ui.lp(1, 0, 1));
        }
        if ((!in || strip) && !pad) {                                          // बॉक्स छोटा हो या न हो तो चेहरा और नाम यहीं, बड़ा
            hex = new Ui.Hex(this, false);
            hex.set(w, !lock);
            LinearLayout.LayoutParams q = Ui.lp(Ui.dp(this, dph() < 700 ? 96 : 128), Ui.dp(this, dph() < 700 ? 96 : 128), 0);
            q.gravity = Gravity.CENTER_HORIZONTAL;
            if (!conf) mid.addView(hex, q);
        }
        if (!in || strip || pad) {
            TextView n = Ui.line(this, conf ? L.t("कॉन्फ़्रेंस कॉल", "Conference call") : w.title(), 28, 0xffffffff, true);
            n.setGravity(Gravity.CENTER);
            mid.addView(n, Ui.lp(-1, -2, 0));
            if (!conf && !pad && !lock) tag(mid, w);
        }
        if (pad) { TextView t = Ui.line(this, typed.isEmpty() ? " " : typed, 28, 0xffffffff, true); t.setGravity(Gravity.CENTER); mid.addView(t, Ui.lp(-1, -2, 0)); }
        else { TextView nu = Ui.line(this, conf ? c.getChildren().size() + L.t(" लोग", " people") : w.key.isEmpty() ? w.title() : Who.pretty(w.num), 17, 0xffffffff, false); nu.setGravity(Gravity.CENTER); mid.addView(nu, Ui.lp(-1, -2, 0)); }
        clock = Ui.line(this, "", 26, 0xffffffff, true);
        clock.setGravity(Gravity.CENTER);
        mid.addView(clock, Ui.lp(-1, -2, 0));
        if (strip && !pad) mid.addView(new View(this), Ui.lp(1, 0, 1));         // नाम, नंबर और घड़ी खाली जगह के बीच में
        if (lock && !pad && !conf && !w.key.isEmpty()) {
            View b = Ui.btn(this, Ui.P_NOTE, L.t("नोट लिखें (फ़ोन का लॉक खोलकर)", "Write note (unlock first)"), Ui.GOLD, 0xffffffff, 16, 48, v -> getSystemService(KeyguardManager.class).requestDismissKeyguard(this, new KeyguardManager.KeyguardDismissCallback() { @Override public void onDismissSucceeded() { sig = ""; onCalls(); } }));
            Ui.add(mid, b, 10);
        }
        if (!lock && !pad && !conf && !in && PopService.dismissed && Calls.last != null) {      // खिसकाकर हटाया हुआ नोट यहीं से लौटे
            View b = Ui.btn(this, Ui.P_NOTE, L.t("नोट और संदेश", "Notes and messages"), Ui.GOLD, 0xffffffff, 16, 46, v -> { PopService.call(this); PopService.mini = false; PopService.poke(this); sig = ""; onCalls(); });
            LinearLayout.LayoutParams q = Ui.lp(-2, -2, 0);
            q.gravity = Gravity.CENTER_HORIZONTAL;
            q.topMargin = Ui.dp(this, 10);
            q.bottomMargin = Ui.dp(this, 10);
            mid.addView(b, q);
        }
        ScrollView sc = new ScrollView(this);                                  // छोटे पर्दे पर बॉक्स स्क्रॉल हो, नीचे के बटन कभी न कटें
        sc.setFillViewport(true);
        sc.setVerticalScrollBarEnabled(false);
        sc.addView(mid, new FrameLayout.LayoutParams(-1, -1));
        p.addView(sc, Ui.lp(-1, 0, 1));
        if (o != null && !pad) {
            LinearLayout r = Ui.row(this);
            TextView t = Ui.line(this, L.t("दूसरी कॉल: ", "Other call: ") + Calls.who(o).title(), 16, 0xffffffff, true);
            r.addView(t, Ui.lp(0, -2, 1));
            r.addView(Ui.chip(this, L.t("बदलें", "Swap"), Ui.hi, Ui.hii, 16, 46, v -> { if (Calls.st(o) == Call.STATE_HOLDING) o.unhold(); else c.unhold(); }), Ui.lp(Ui.dp(this, 78), -2, 0));
            LinearLayout.LayoutParams q = Ui.lp(Ui.dp(this, 78), -2, 0);
            q.leftMargin = Ui.dp(this, 8);
            r.addView(Ui.chip(this, L.t("मिलाएँ", "Merge"), Ui.ac, Ui.aci, 16, 46, v -> { if (!c.getConferenceableCalls().isEmpty()) c.conference(c.getConferenceableCalls().get(0)); else c.mergeConference(); }), q);
            Ui.add(p, r, 8);
        }
        CallService s = Calls.svc;
        if (pad) {
            List<View> k = new ArrayList<>();
            for (String d : "1 2 3 4 5 6 7 8 9 * 0 #".split(" ")) {
                TextView v = Ui.chip(this, d, 0, 0xffffffff, 27, 56, null);
                v.setTypeface(Ui.bold);
                v.setBackground(new Ui.Up(this, Ui.full2, 22));
                v.setOnTouchListener((x, e) -> {
                    if (e.getAction() == android.view.MotionEvent.ACTION_DOWN) { c.playDtmfTone(d.charAt(0)); x.setAlpha(.6f); }
                    else if (e.getAction() == android.view.MotionEvent.ACTION_UP || e.getAction() == android.view.MotionEvent.ACTION_CANCEL) { c.stopDtmfTone(); x.setAlpha(1); if (e.getAction() == android.view.MotionEvent.ACTION_UP) { typed += d; sig = ""; onCalls(); } }
                    return true;
                });
                k.add(v);
            }
            Ui.add(p, Ui.grid(this, 3, 8, k.toArray(new View[0])), 8);
            Ui.add(p, Ui.btn(this, Ui.P_DN, L.t("कीपैड छिपाएँ", "Hide keypad"), Ui.hi, Ui.hii, 16, 46, v -> pad(false)), 10);
        } else {
            boolean hold = Calls.st(c) == Call.STATE_HOLDING;
            Ui.add(p, Ui.grid(this, 3, 10,
                    ctl(Ui.VIO, Ui.P_MIC, L.t("आवाज़ बंद", "Mute"), Calls.muted(), v -> { if (s != null) s.mute(!Calls.muted()); }),
                    ctl(Ui.TG, Ui.P_SPK, audioName(), Calls.audio != null && Calls.audio.getRoute() != CallAudioState.ROUTE_EARPIECE && Calls.audio.getRoute() != CallAudioState.ROUTE_WIRED_HEADSET, v -> audio()),
                    ctl(Ui.SLATE, Ui.P_PAD, L.t("कीपैड", "Keypad"), false, v -> pad(true)),
                    ctl(Ui.GOLD, hold ? Ui.P_PLAY : Ui.P_HOLD, hold ? L.t("फिर चालू करें", "Resume") : L.t("रोकें", "Hold"), hold, v -> { if (hold) c.unhold(); else c.hold(); }),
                    ctl(Ui.TEAL, Ui.P_ADD, L.t("कॉल जोड़ें", "Add call"), false, v -> Tel.start(this, Ui.main(this, "pad", ""))),
                    ctl(0xff2350a8, Ui.P_CAM, L.t("वीडियो", "Video"), false, v -> Tel.start(this, Ui.main(this, "vid", w.num)))), 8);
        }
        Ui.add(p, Ui.big(this, Ui.F_CALL, 135, L.t("कॉल काटें", "End call"), Ui.RED, 21, 60, v -> Calls.end(c)), 12);
        root.addView(p, new FrameLayout.LayoutParams(-1, -1));
    }

    private String audioName() {
        if (Calls.audio != null && Calls.audio.getRoute() == CallAudioState.ROUTE_BLUETOOTH) return L.t("ब्लूटूथ", "Bluetooth");
        return L.t("स्पीकर", "Speaker");
    }

    private void audio() {
        CallService s = Calls.svc;
        if (s == null || Calls.audio == null) return;
        if ((Calls.audio.getSupportedRouteMask() & CallAudioState.ROUTE_BLUETOOTH) != 0) {
            String[] n = {L.t("फ़ोन कान पर", "Phone"), L.t("स्पीकर", "Speaker"), L.t("ब्लूटूथ", "Bluetooth")};
            int[] r = {CallAudioState.ROUTE_WIRED_OR_EARPIECE, CallAudioState.ROUTE_SPEAKER, CallAudioState.ROUTE_BLUETOOTH};
            new AlertDialog.Builder(this).setTitle(L.t("आवाज़ कहाँ आए", "Audio output")).setItems(n, (d, i) -> s.route(r[i])).show();
        } else s.route(Calls.speaker() ? CallAudioState.ROUTE_WIRED_OR_EARPIECE : CallAudioState.ROUTE_SPEAKER);
    }

    /** फ़ोन पूछे कि कौन-सी SIM: बिना इसके कॉल अटक जाती */
    private void pickSim(Call c) {
        if (asking) return;
        List<PhoneAccountHandle> l = Tel.sims(this);
        if (l.isEmpty()) { c.disconnect(); return; }
        String[] n = new String[l.size()];
        for (int i = 0; i < n.length; i++) n[i] = "SIM " + (i + 1) + (Tel.simName(this, l.get(i)).isEmpty() ? "" : ": " + Tel.simName(this, l.get(i)));
        asking = true;
        AlertDialog d = new AlertDialog.Builder(this).setTitle(L.t("किस SIM से कॉल करें", "Call using")).setItems(n, (x, i) -> { asking = false; c.phoneAccountSelected(l.get(i), false); }).setOnCancelListener(x -> { asking = false; c.disconnect(); }).create();
        d.show();
    }

    // ---------- "दूसरे ऐप के ऊपर" की अनुमति न हो तो कॉल के बाद का पॉपअप यहीं ----------
    private void after() {
        if ("after".equals(sig)) return;
        sig = "after";
        clock = boxClock = null;
        near(false);
        root.removeAllViews();
        LinearLayout p = Ui.col(this);
        p.addView(PopService.box(this, false, () -> { sig = ""; onCalls(); }));
        LinearLayout q = Ui.col(this);
        q.setPadding(Ui.dp(this, 16), 0, Ui.dp(this, 16), 0);
        allow(q);
        p.addView(q);
        root.addView(p, Ui.fl(-1, -2, Gravity.TOP));
    }

    /** "दूसरे ऐप के ऊपर" की अनुमति न हो: साफ़ पंक्ति और सीधा उसी पन्ने का बटन */
    private void allow(LinearLayout to) {
        if (PopService.overlay(this)) return;
        LinearLayout r = Ui.row(this);
        r.setBackground(Ui.round(Ui.full2, Ui.dp(this, 14)));
        r.setPadding(Ui.dp(this, 12), Ui.dp(this, 6), Ui.dp(this, 8), Ui.dp(this, 6));
        r.addView(Ui.text(this, L.t("नोट दूसरे ऐप के ऊपर भी दिखे, इसकी अनुमति बाकी है।", "Permission is needed to keep notes over other apps."), 15, 0xffffffff, false), Ui.lp(0, -2, 1));
        LinearLayout.LayoutParams q = Ui.lp(Ui.dp(this, 96), -2, 0);
        q.leftMargin = Ui.dp(this, 8);
        r.addView(Ui.chip(this, L.t("चालू करें", "Turn on"), Ui.hi, Ui.hii, 16, 46, v -> Tel.start(this, new Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION, android.net.Uri.parse("package:" + getPackageName())))), q);
        Ui.add(to, r, 4);
    }
}
