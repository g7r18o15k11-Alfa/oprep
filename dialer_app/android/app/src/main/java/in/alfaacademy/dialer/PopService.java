package in.alfaacademy.dialer;

import android.app.Notification;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.graphics.PixelFormat;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.provider.Settings;
import android.telecom.Call;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

/**
 * दूसरे ऐप के ऊपर टिका बॉक्स: (1) कॉल का पॉपअप, पूरी कॉल में और उसके बाद, "हटाएँ" या उँगली से खिसकाने तक; (2) शेड्यूल की हुई कॉल का बॉक्स।
 * सारी स्थिति static है; यह service केवल प्रक्रिया को ज़िंदा और खिड़की को ऊपर रखती है।
 */
public class PopService extends Service {
    static boolean dismissed = true, mini, auto;      // auto: बटन दबाने से अपने-आप छोटा हुआ, कॉल के पर्दे पर लौटते ही खुले
    static long noteStamp;
    static String remNum = "", remName = "";
    static long remAt;
    static boolean remMini;
    static java.util.function.Consumer<Context> starter = c -> c.startForegroundService(new Intent(c, PopService.class));
    private static PopService me;
    private static Win win;

    static boolean overlay(Context c) { return Settings.canDrawOverlays(c); }
    static String mode() { return dismissed + "" + mini; }

    /** कॉल शुरू: छोटी पट्टी ऊपर */
    static void drop(Context c) { dismissed = true; mini = auto = false; poke(c); Calls.changed(); }     // हर नोट लिखते ही भंडार में सहेजा जा चुका होता है
    static void call(Context c) { dismissed = auto = false; mini = true; keep(c); }          // हमेशा छोटी पट्टी; पूरा केवल छूने पर (निदेशक, 30 दिसं)
    static void poke(Context c) { if (win != null) win.render(); if (ExtWin.one != null) Ext.render(c); }
    static void rem(Context c, String num, String name, long at) { remNum = num; remName = name; remAt = at; remMini = false; keep(c); }

    /** खिड़की पहले, service बाद में: Android service शुरू न करने दे तब भी बॉक्स दिखे */
    static void keep(Context x) {
        Context c = x.getApplicationContext();
        if (dismissed && remNum.isEmpty() || !overlay(c)) return;
        if (win == null) win = new Win(c);
        if (me == null) try { starter.accept(c); } catch (RuntimeException e) { android.util.Log.e("alfa", "pop", e); }
        win.render();
    }

    /** बाहरी कॉल का कार्ड (ExtWin) भी इसी service के सहारे टिका रहता है */
    static void hold(Context c) { if (me == null) try { starter.accept(c); } catch (RuntimeException e) { android.util.Log.e("alfa", "pop", e); } }
    static void free() { if (me != null && win == null && ExtWin.one == null) me.stopSelf(); }

    @Override public IBinder onBind(Intent i) { return null; }
    @Override public void onCreate() { super.onCreate(); me = this; }
    @Override public void onDestroy() { me = null; super.onDestroy(); }

    @Override
    public int onStartCommand(Intent i, int f, int id) {
        PendingIntent off = PendingIntent.getBroadcast(this, 6, new Intent(this, ActReceiver.class).setAction("drop"), PendingIntent.FLAG_IMMUTABLE);
        Notification n = new Notification.Builder(this, App.CH_CALL).setSmallIcon(R.drawable.ic_call).setGroup("box").setContentTitle(L.t("नोट का बॉक्स खुला है", "Note box is open"))
                .setDeleteIntent(off).addAction(new Notification.Action.Builder(null, L.t("हटाएँ", "Dismiss"), off).build())
                .setContentIntent(PendingIntent.getActivity(this, 4, new Intent(this, MainActivity.class), PendingIntent.FLAG_IMMUTABLE)).build();
        try {
            if (Build.VERSION.SDK_INT >= 34) startForeground(2, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE); else startForeground(2, n);
        } catch (Exception e) { android.util.Log.e("alfa", "fgs", e); }
        if (win == null && ExtWin.one == null) stopSelf();
        return START_NOT_STICKY;
    }

    /** दूसरे ऐप के ऊपर की खिड़कियाँ। कॉल का अपना पर्दा सामने हो तो कॉल वाला बॉक्स उसी पर्दे के अंदर रहता है, यहाँ नहीं। */
    private static final class Win implements Calls.Watch {
        private final Context c;
        private final WindowManager wm;
        private View callV, remV;
        private String callSig = "", remSig = "";
        private TextView clock;
        private final Handler h = new Handler(Looper.getMainLooper());
        private final Runnable tick = new Runnable() { @Override public void run() { time(clock); h.postDelayed(this, 500); } };

        Win(Context c) { this.c = c; wm = c.getSystemService(WindowManager.class); Calls.watch.add(this); h.post(tick); }

        @Override public void onCalls() { render(); }

        private void drop(View v) { if (v != null) try { wm.removeViewImmediate(v); } catch (Exception ignored) {} }

        void render() {
            if (win != this) return;
            try { draw(); } catch (Exception e) { android.util.Log.e("alfa", "draw", e); drop(callV); drop(remV); callV = remV = null; clock = null; callSig = remSig = null; }     // अगली बार फिर कोशिश
            if (dismissed && remNum.isEmpty()) close();
        }

        private void close() {
            win = null;
            Calls.watch.remove(this);
            h.removeCallbacks(tick);
            drop(callV);
            drop(remV);
            free();
        }

        private void draw() {
            if (!overlay(c)) return;
            Ui.load(c);
            // कॉल का पॉपअप: घंटी के समय छिपे, ताकि उठाएँ/काटें कभी न ढके
            boolean show = !dismissed && Calls.last != null && Calls.ringing() == null && !CallActivity.visible;
            String s = show ? mini + "|" + live() + "|" + Calls.last.key + Calls.last.title() + Calls.last.batch + Calls.last.hostel + Calls.last.kind + (Calls.last.photo != null) + noteStamp + Calls.lastMs : "";
            if (!s.equals(callSig)) {
                callSig = s;
                drop(callV);
                callV = null;
                clock = null;
                if (show) {
                    boolean live = live();
                    Ui.Slide w = new Ui.Slide(c, mini, () -> { PopService.drop(c); if (live) Toast.makeText(c, L.t("नोट सहेजा है। कॉल के पर्दे से वापस खुलेगा।", "Note is saved. Reopen it from the call screen."), Toast.LENGTH_SHORT).show(); });
                    w.addView(box(c, false, () -> { callSig = null; render(); }));
                    callV = w; clock = callV.findViewWithTag("clock"); wm.addView(callV, lp(Gravity.TOP, -2, false));
                    time(clock);
                }
            }
            boolean rs = !remNum.isEmpty() && Calls.ringing() == null && !(Calls.main() != null && CallActivity.visible) && !Ext.on();       // मूल डायलर वाली कॉल में उसके बटन न ढकें; कॉल कटते ही आएगा
            String r = rs ? remNum + remMini + remAt + noteStamp : "";
            if (!r.equals(remSig)) {
                remSig = r;
                drop(remV);
                remV = null;
                if (rs) { remV = remMini ? remPill(c, () -> { remSig = null; render(); }) : remBox(c, () -> { remSig = null; render(); }); wm.addView(remV, lp(remMini ? Gravity.TOP : Gravity.CENTER, remMini ? -2 : -1, !remMini)); }
            }
        }
    }

    private static WindowManager.LayoutParams lp(int g, int hh, boolean dim) {
        WindowManager.LayoutParams p = new WindowManager.LayoutParams(-1, hh, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL | WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED, PixelFormat.TRANSLUCENT);
        p.gravity = g;
        p.setTitle(dim ? "ALFA-rem" : "ALFA-call");
        return p;
    }

    static boolean live() { return Calls.main() != null; }

    /** घड़ी आधे सेकंड में देखी जाती है; अक्षर बदले तभी पर्दा दोबारा बने */
    static void put(TextView t, String s) { if (!s.contentEquals(t.getText())) t.setText(s); }

    static void time(TextView t) {
        if (t == null) return;
        Call m = Calls.main();
        if (m != null) { long s = Calls.started(m); put(t, s > 0 ? L.clock(System.currentTimeMillis() - s) : L.t("लग रही है", "Calling")); }
        else put(t, Calls.lastMs > 0 ? L.t("बात हुई ", "Talked ") + L.clock(Calls.lastMs) : Calls.lastWhy.isEmpty() ? L.t("बात नहीं हुई", "No answer") : Calls.lastWhy);
    }

    // ================= कॉल का पॉपअप =================
    /** onCall: कॉल का अपना पर्दा, जहाँ नाम और घड़ी नीचे बड़े दिखते हैं, इसलिए पट्टी में नहीं दोहराते */
    static View box(Context c, boolean onCall, Runnable redraw) {
        Who w = Calls.last;
        boolean live = live();
        FrameLayout f = new FrameLayout(c);
        f.setPadding(Ui.dp(c, 8), Ui.dp(c, 6), Ui.dp(c, 8), Ui.dp(c, mini ? 10 : 12));
        LinearLayout p = Ui.col(c);
        p.setBackground(Ui.round(Ui.sf, Ui.dp(c, mini ? 22 : 24)));
        p.setElevation(Ui.dp(c, 8));
        p.setPadding(Ui.dp(c, mini ? 8 : 12), Ui.dp(c, mini ? 5 : 7), Ui.dp(c, mini ? 8 : 12), Ui.dp(c, mini ? 5 : 11));
        LinearLayout head = Ui.row(c);
        head.setMinimumHeight(Ui.dp(c, 46));
        String nt = Db.note(c, w.num).trim(), first = nt.isEmpty() ? "" : nt.split("\\s*\\n")[0];
        LinearLayout.LayoutParams q = Ui.lp(Ui.dp(c, 40), Ui.dp(c, 40), 0);
        q.rightMargin = Ui.dp(c, 10);
        if (w.photo != null && !(mini && onCall)) { Ui.Hex x = new Ui.Hex(c, false); x.set(w, true); head.addView(x, q); }
        else if (mini) { View i = new View(c); i.setBackground(new android.graphics.drawable.LayerDrawable(new android.graphics.drawable.Drawable[]{new Ui.Up(c, Ui.GOLD, 13), new Ui.Pic(c, Ui.P_NOTE, 20, 0xffffffff, 0)})); head.addView(i, q); }
        LinearLayout nm = Ui.col(c);
        if (mini && onCall) {
            nm.addView(Ui.line(c, first.isEmpty() ? L.t("नोट और संदेश", "Notes and messages") : first, 17, Ui.ink, true));
            if (!first.isEmpty()) nm.addView(Ui.line(c, L.t("पिछला नोट", "Last note"), 14, Ui.mut, false));
        } else {
            nm.addView(Ui.line(c, w.title(), mini ? 18 : 20, Ui.ink, true));
            View tag = mini ? null : Ui.tag(c, w, 14, Ui.ac);
            if (tag != null) nm.addView(tag);
        }
        head.addView(nm, Ui.lp(0, -2, 1));
        if (!(mini && onCall)) {
            TextView ck = Ui.line(c, "", mini ? 14 : 16, live ? Ui.oki : Ui.mut, true);
            ck.setTag("clock");
            time(ck);
            q = Ui.lp(-2, -2, 0);
            if (mini) {                                                        // पट्टी में नाम को पूरी जगह; घड़ी और नोट की झलक उसके नीचे
                LinearLayout r = Ui.row(c);
                r.addView(ck, q);
                if (!first.isEmpty()) { q = Ui.lp(0, -2, 1); q.leftMargin = Ui.dp(c, 8); r.addView(Ui.line(c, first, 14, Ui.mut, false), q); }
                nm.addView(r);
            } else { q.leftMargin = Ui.dp(c, 8); head.addView(ck, q); }
        }
        Runnable flip = () -> { mini = !mini; auto = false; redraw.run(); Calls.changed(); };
        View tg = Ui.btn(c, mini ? Ui.P_DN : Ui.P_UPV, mini ? L.t("खोलें", "Open") : L.t("छोटा करें", "Shrink"), mini ? Ui.ac : Ui.soft(Ui.VIO), mini ? Ui.aci : Ui.softInk(Ui.VIO), 15, 40, v -> flip.run());
        q = Ui.lp(-2, -2, 0);
        q.leftMargin = Ui.dp(c, 8);
        head.addView(tg, q);
        Runnable off = () -> { dismissed = true; redraw.run(); poke(c); };
        if (mini && !live) {                                                   // कॉल के बाद पट्टी को खोले बिना भी हटा सकें
            View x = new View(c);
            x.setBackground(new android.graphics.drawable.LayerDrawable(new android.graphics.drawable.Drawable[]{new Ui.Up(c, Ui.SLATE, 14), new Ui.Pic(c, Ui.P_X, 18, 0xffffffff, 0)}));
            x.setContentDescription(L.t("हटाएँ", "Dismiss"));
            Ui.press(x, v -> off.run());
            q = Ui.lp(Ui.dp(c, 40), Ui.dp(c, 40), 0);
            q.leftMargin = Ui.dp(c, 6);
            head.addView(x, q);
        }
        Ui.press(head, v -> flip.run());
        p.addView(head, Ui.lp(-1, -2, 0));
        f.addView(p, Ui.fl(-1, -2, Gravity.TOP));
        if (mini) return f;
        Runnable small = () -> { auto |= !mini; mini = true; redraw.run(); };
        float dph = c.getResources().getDisplayMetrics().heightPixels / (c.getResources().getDisplayMetrics().density * Ui.z);
        Ui.add(p, Ui.note(c, nt, dph < 620 ? 70 : 112, () -> { small.run(); NoteActivity.open(c, w.num, w.title()); }), 0);
        String[] ic = {Ui.F_WA, Ui.F_SMS, Ui.F_TG, Ui.P_GIFT, Ui.P_RS, Ui.P_MAP, Ui.P_BELL, Ui.P_NOTE};
        String[][] t = {{"WhatsApp", "", "w"}, {"SMS", "", "s"}, {"Telegram", "", "t"}, {L.t("बधाई भेजें", "Greeting"), Db.kv(c, "tpl_bday", BDAY), "w"}, {L.t("फ़ीस भेजें", "Fees"), Db.kv(c, "tpl_fee", FEE), "w"}, {L.t("पता भेजें", "Address"), Db.kv(c, "tpl_addr", ADDR), "w"}, {L.t("शेड्यूल", "Schedule"), "", "r"}, {L.t("नोट लिखें", "Write note"), "", "n"}};
        int[] bg = {Ui.WA, Ui.SMS, Ui.TG, 0xff7a1f5c, Ui.BLUE, Ui.BLUE, Ui.GOLD, Ui.GOLD};
        float fs = c.getResources().getDisplayMetrics().widthPixels / (c.getResources().getDisplayMetrics().density * Ui.z) < 380 ? 13 : 15;      // सँकरे पर्दे पर WhatsApp दो पंक्ति में न टूटे
        List<View> b = new ArrayList<>();
        for (int i = 0; i < t.length; i++) {
            String[] x = t[i];
            b.add(Ui.tile(c, ic[i], x[0], bg[i], 0xffffffff, Ui.ink, dph < 700 ? 40 : 46, fs - 1, false, v -> {
                small.run();
                if (x[2].equals("w")) miss(c, Tel.whatsapp(c, w.num, x[1]));
                else if (x[2].equals("s")) miss(c, Tel.sms(c, w.num, ""));
                else if (x[2].equals("t")) miss(c, Tel.telegram(c, w.num));
                else if (x[2].equals("r")) Tel.start(c, Ui.main(c, "rem", w.num));
                else NoteActivity.open(c, w.num, w.title());
            }));
        }
        Ui.add(p, Ui.grid(c, 4, 5, b.toArray(new View[0])), 9);
        if (!live) {
            if (!w.kind.equals("छात्र")) {
                Ui.add(p, Ui.text(c, L.t("यह कौन है", "Who is this"), 15, Ui.ac, true), 7);
                List<View> k = new ArrayList<>();
                k.add(Ui.pad(c, Ui.P_LEAD, L.t("लीड", "Lead"), LEAD, 0xffffffff, fs - 1.5f, 52, x -> { small.run(); Tel.start(c, Ui.main(c, "lead", w.num)); }));
                kinds(c, w, fs - 1.5f, 52, k, redraw);
                Ui.add(p, Ui.grid(c, 5, 5, k.toArray(new View[0])), 2);
            }
            if (!w.known && !w.key.isEmpty()) Ui.add(p, Ui.btn(c, Ui.P_USER, L.t("नाम सहेजें", "Save name"), Ui.TEAL, 0xffffffff, 16, 48, v -> { small.run(); Tel.start(c, Ui.main(c, "save", w.num)); }), 7);
            Ui.add(p, Ui.btn(c, Ui.P_X, L.t("हटाएँ", "Dismiss"), Ui.SLATE, 0xffffffff, 18, 50, v -> off.run()), 9);
        }
        return f;
    }

    static final int LEAD = 0xffb0380b;

    /** "यह कौन है" के चार निशान, दोनों कार्ड में एक जैसे */
    static void kinds(Context c, Who w, float fs, float hh, List<View> to, Runnable redraw) {
        String[] nn = {"नया छात्र", "अभिभावक", "सप्लायर", "निजी"}, ki = {Ui.P_CAP, Ui.P_DUO, Ui.P_VAN, Ui.P_LOCK};
        int[] kc = {0xff0f6b45, Ui.TEAL, 0xff8a4b08, Ui.BLUE};
        for (int i = 0; i < 4; i++) {
            String n = nn[i];
            boolean on = n.equals(w.kind);
            View v = Ui.pad(c, on ? Ui.P_OK : ki[i], Who.kindT(n), on ? kc[i] : Ui.soft(kc[i]), on ? 0xffffffff : Ui.softInk(kc[i]), fs, hh, x -> { w.kind = n; Db.meta(c, w.num, "kind", n); redraw.run(); });
            v.setSelected(on);
            to.add(v);
        }
    }

    static void miss(Context c, boolean ok) { if (!ok) Toast.makeText(c, L.t("यह ऐप फ़ोन में नहीं मिला", "App not found"), Toast.LENGTH_SHORT).show(); }

    static final String BDAY = "जन्मदिन की हार्दिक शुभकामनाएँ! आपका चयन जल्द हो, यही कामना है। ALFA Academy";
    static final String FEE = "नमस्ते, इस महीने की फ़ीस बाकी है। कृपया जल्द जमा करें। ALFA Academy";
    static final String ADDR = "ALFA Academy, इंसान स्कूल कैंपस, किशनगंज, बिहार\nhttps://maps.app.goo.gl/XVSvKPErbnoGsCCP9";

    // ================= शेड्यूल का बॉक्स =================
    static View remBox(Context c, Runnable redraw) {
        final String num = remNum;
        Who w = Who.find(c, num, "");
        if (!w.known && !remName.isEmpty()) { w.known = true; w.name = remName; }
        FrameLayout f = new FrameLayout(c);
        f.setBackgroundColor(0x991e0818);
        f.setPadding(Ui.dp(c, 10), Ui.dp(c, 10), Ui.dp(c, 10), Ui.dp(c, 10));
        f.setClickable(true);
        ScrollView sc = new ScrollView(c);
        LinearLayout p = Ui.col(c);
        p.setBackground(Ui.round(Ui.sf, Ui.dp(c, 26)));
        LinearLayout in = Ui.col(c);
        in.setPadding(Ui.dp(c, 16), Ui.dp(c, 14), Ui.dp(c, 16), Ui.dp(c, 16));
        p.addView(in);
        LinearLayout head = Ui.row(c);
        Ui.Hex x = new Ui.Hex(c, false);
        x.set(w, true);
        head.addView(x, Ui.lp(Ui.dp(c, 54), Ui.dp(c, 54), 0));
        LinearLayout tx = Ui.col(c);
        tx.addView(Ui.line(c, L.t("शेड्यूल कॉल, ", "Scheduled call, ") + L.when(remAt), 15, Ui.ac, true));
        tx.addView(Ui.line(c, w.title(), 23, Ui.ink, true));
        View tag = Ui.tag(c, w, 15, Ui.ac);
        if (tag != null) tx.addView(tag);
        tx.addView(Ui.line(c, w.known && !w.info.isEmpty() ? w.info : Who.pretty(num), 14, Ui.mut, false));
        LinearLayout.LayoutParams q = Ui.lp(0, -2, 1);
        q.leftMargin = Ui.dp(c, 12);
        head.addView(tx, q);
        in.addView(head);
        Runnable small = () -> { remMini = true; redraw.run(); };
        Ui.add(in, Ui.note(c, Db.note(c, num), 136, () -> { small.run(); NoteActivity.open(c, num, w.title()); }), 9);
        Ui.add(in, Ui.grid(c, 3, 7,
                Ui.pad(c, Ui.F_CALL, L.t("कॉल", "Call"), Ui.GREEN, 0xffffffff, 16, 62, v -> { finish(c, num, true); redraw.run(); Tel.place(c, num, sim(c)); }),
                Ui.pad(c, Ui.F_SMS, "SMS", Ui.SMS, 0xffffffff, 16, 62, v -> { small.run(); miss(c, Tel.sms(c, num, "")); }),
                Ui.pad(c, Ui.F_WA, "WhatsApp", Ui.WA, 0xffffffff, 16, 62, v -> { small.run(); miss(c, Tel.whatsapp(c, num, "")); })), 10);
        Ui.add(in, Ui.grid(c, 3, 7,
                Ui.pad(c, Ui.P_BELL, L.t("10 मिनट बाद", "In 10 min"), Ui.soft(Ui.GOLD), Ui.softInk(Ui.GOLD), 15, 54, v -> { later(c, num, w.title()); redraw.run(); }),
                Ui.pad(c, Ui.P_PEN, L.t("समय बदलें", "Change time"), Ui.soft(Ui.TEAL), Ui.softInk(Ui.TEAL), 15, 54, v -> { Db.schSet(c, num, w.title(), System.currentTimeMillis() + 600_000L); finish(c, num, false); redraw.run(); Tel.start(c, Ui.main(c, "rem", num)); }),
                Ui.pad(c, Ui.P_OK, L.t("हो गया", "Done"), Ui.VIO, 0xffffffff, 15, 54, v -> { finish(c, num, true); redraw.run(); })), 7);
        sc.addView(p);
        f.addView(sc, Ui.fl(Math.min(c.getResources().getDisplayMetrics().widthPixels - Ui.dp(c, 20), Ui.dp(c, 400)), -2, Gravity.CENTER));
        return f;
    }

    private static void later(Context c, String num, String name) {
        Db.schSet(c, num, name, System.currentTimeMillis() + 600_000L);
        finish(c, num, false);
        Toast.makeText(c, L.t("10 मिनट बाद फिर याद दिलाएगा", "Will remind in 10 minutes"), Toast.LENGTH_SHORT).show();
    }

    /** छोटी पट्टी; खिसकाने पर हटती है और 10 मिनट बाद फिर याद दिलाती है, ताकि तय कॉल भूले नहीं */
    private static View remPill(Context c, Runnable redraw) {
        final String num = remNum, name = remName;
        FrameLayout f = new FrameLayout(c);
        f.setPadding(Ui.dp(c, 8), Ui.dp(c, 6), Ui.dp(c, 8), Ui.dp(c, 10));
        LinearLayout r = Ui.row(c);
        r.setBackground(Ui.round(Ui.sf, Ui.dp(c, 26)));
        r.setElevation(Ui.dp(c, 8));
        r.setMinimumHeight(Ui.dp(c, 48));
        r.setPadding(Ui.dp(c, 14), Ui.dp(c, 5), Ui.dp(c, 8), Ui.dp(c, 5));
        r.addView(Ui.line(c, L.t("शेड्यूल: ", "Scheduled: ") + remName, 17, Ui.ink, true), Ui.lp(0, -2, 1));
        View.OnClickListener open = v -> { remMini = false; redraw.run(); };
        r.addView(Ui.btn(c, Ui.P_DN, L.t("खोलें", "Open"), Ui.ac, Ui.aci, 15, 40, open));
        Ui.press(r, open);
        f.addView(r, Ui.fl(-1, -2, Gravity.TOP));
        Ui.Slide w = new Ui.Slide(c, true, () -> { later(c, num, name); redraw.run(); });
        w.addView(f);
        return w;
    }

    static int sim(Context c) { try { return Integer.parseInt(Db.kv(c, "sim", "1")); } catch (Exception e) { return 1; } }

    static void finish(Context c, String num, boolean done) {
        if (done) { Db.schDel(c, num); Db.doneSet(c, num, Db.today(), true); }
        remNum = "";
        c.getSystemService(android.app.NotificationManager.class).cancel(RemReceiver.NID);
        RemReceiver.plan(c);
        RemReceiver.next(c);
    }
}
