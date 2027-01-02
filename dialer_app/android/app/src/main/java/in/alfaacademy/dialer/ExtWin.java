package in.alfaacademy.dialer;

import android.content.Context;
import android.content.Intent;
import android.graphics.PixelFormat;
import android.text.Editable;
import android.text.TextWatcher;
import android.util.DisplayMetrics;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

/**
 * मूल डायलर वाली कॉल के ऊपर का कार्ड। छोटी पट्टी पर्दे के क़रीब एक तिहाई नीचे रहती है: ऊपर "उठाएँ/काटें" वाली सूचना और नीचे म्यूट, स्पीकर, काटें खुले रहें।
 * ऊपर-नीचे खींचकर जगह बदलती है (याद रहती है), दाएँ-बाएँ खिसकाने से हटती है। खुला कार्ड ऊपर रहता है और कॉल के दौरान पर्दे के ऊपरी 41% में ही रहता है (वहीं से म्यूट, स्पीकर वाले बटन शुरू होते हैं); बाकी बटन उसी में खिसकाकर।
 */
final class ExtWin {
    static ExtWin one;
    private static final float AT = .285f, LIVE = .41f, AFTER = .84f;

    private final Context c;
    private final WindowManager wm;
    private Box root;
    private WindowManager.LayoutParams lp;
    private TextView clock;
    private EditText field;
    private boolean edit, finger, wait, locked;
    private String sig = "", last;
    private final android.os.Handler h = new android.os.Handler(android.os.Looper.getMainLooper());
    private final Runnable save = this::save;

    ExtWin(Context c) { this.c = c; wm = c.getSystemService(WindowManager.class); }

    void render() {
        if (one != this) return;
        if (Ext.dismissed) { close(); return; }
        try { draw(); } catch (Exception e) { android.util.Log.e("alfa", "ext", e); rest(); drop(); sig = ""; }
    }

    private void close() { rest(); drop(); one = null; PopService.free(); }
    private void drop() { if (root != null) try { wm.removeViewImmediate(root); } catch (Exception ignored) {} root = null; clock = null; field = null; edit = finger = wait = false; last = null; }

    private int high() { DisplayMetrics m = new DisplayMetrics(); wm.getDefaultDisplay().getRealMetrics(m); return m.heightPixels; }
    private int bar() { int i = c.getResources().getIdentifier("status_bar_height", "dimen", "android"); return i > 0 ? c.getResources().getDimensionPixelSize(i) : Ui.dp(c, 24); }

    private void draw() {
        boolean live = Ext.on(), lock = live && Ui.locked(c);
        if (edit && !lock && Ext.shown(c)) { tick(); return; }                     // लिखते समय खिड़की दोबारा न बने, वरना कीबोर्ड बंद हो जाए
        Who w = Ext.who;
        String s = !Ext.shown(c) ? "" : Ext.mini + "|" + live + Ext.st + lock + "|" + Ext.num + "|" + w.title() + w.batch + w.hostel + w.kind + w.known + (w.photo != null) + "|" + Ext.hist + "|" + Ext.other + "|" + Ext.talkMs + PopService.noteStamp + L.en + Ui.z + Ui.ac + Ui.sf;
        if (s.equals(sig)) { tick(); return; }
        if (finger && root != null && !lock && !s.isEmpty()) { wait = true; tick(); return; }        // उँगली दबी है: बटन उसके नीचे से न बदले, उठते ही नया रूप
        rest();
        if (s.isEmpty() || lock != locked) drop();                                // लॉक होते ही पुराना रूप एक पल भी न रहे
        sig = s;
        locked = lock;
        if (s.isEmpty()) return;
        clock = null; field = null; last = null;
        Ui.load(c);
        boolean mini = Ext.mini || lock;
        Runnable gone = () -> { Ext.drop(c); if (live) Toast.makeText(c, L.t("नोट सहेजा है। ALFA फ़ोन खोलने पर कार्ड लौटेगा।", "Note is saved. Open ALFA Phone to bring the card back."), Toast.LENGTH_SHORT).show(); };
        Ui.Slide f = new Ui.Slide(c, false, gone);
        if (mini) f.move = new Ui.Slide.Move() {
            private int y0 = -1;
            @Override public void by(float dy) { if (y0 < 0) y0 = lp.y; lp.y = fit(y0 + Math.round(dy)); wm.updateViewLayout(root, lp); }
            @Override public void end() { y0 = -1; try { Db.kvSet(c, "popY", "" + Math.round(lp.y * 1000f / high())); } catch (Exception ignored) {} }
        };
        f.addView(mini ? strip(lock, gone) : card(live, gone));
        boolean fresh = root == null;                                             // वही खिड़की, भीतर का रूप नया: हटाकर दोबारा लगाने के बीच का छूना नीचे के डायलर पर न गिरे
        if (fresh) root = new Box();
        root.removeAllViews();
        root.addView(f);
        lp = new WindowManager.LayoutParams(-1, -2, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, flags(false, live), PixelFormat.TRANSLUCENT);
        lp.gravity = Gravity.TOP;
        lp.softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING;
        lp.setTitle("ALFA-ext");
        lp.y = mini ? fit(at()) : live ? Ui.dp(c, 4) : Ui.dp(c, 10);
        if (fresh) wm.addView(root, lp); else wm.updateViewLayout(root, lp);
        tick();
    }

    private int at() { float a = AT; try { a = Integer.parseInt(Db.kv(c, "popY", "")) / 1000f; } catch (Exception ignored) {} return Math.round(a * high()); }
    private int fit(int y) { return Math.max(0, Math.min(y, high() - bar() - Ui.dp(c, 130))); }

    /** लॉक स्क्रीन पर केवल चालू कॉल में, और तब भी सिर्फ़ नाम वाली पट्टी */
    private static int flags(boolean typing, boolean live) {
        return (typing ? WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH : WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE) | WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL | WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
                | (live ? WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED : 0);
    }

    private void tick() { if (clock != null) PopService.put(clock, Ext.state()); }

    // ================= छोटी पट्टी =================
    private View strip(boolean lock, Runnable gone) {
        Who w = Ext.who;
        FrameLayout f = new FrameLayout(c);
        f.setPadding(Ui.dp(c, 8), Ui.dp(c, 6), Ui.dp(c, 8), Ui.dp(c, 10));
        LinearLayout r = Ui.row(c);
        r.setBackground(edge(22));
        r.setElevation(Ui.dp(c, 4));
        r.setMinimumHeight(Ui.dp(c, 56));
        r.setPadding(Ui.dp(c, 8), Ui.dp(c, 5), Ui.dp(c, 8), Ui.dp(c, 5));
        LinearLayout.LayoutParams q = Ui.lp(Ui.dp(c, 42), Ui.dp(c, 42), 0);
        q.rightMargin = Ui.dp(c, 10);
        Ui.Hex x = new Ui.Hex(c, false);
        x.set(w, !lock);
        r.addView(x, q);
        LinearLayout n = Ui.col(c);
        n.addView(Ui.line(c, w.title(), 18, Ui.ink, true));
        LinearLayout b = Ui.row(c);
        clock = Ui.line(c, "", 14, Ext.on() ? Ui.oki : Ui.mut, true);
        b.addView(clock, Ui.lp(-2, -2, 0));
        String nt = lock ? "" : Db.note(c, w.num).trim(), sub = lock ? Who.kindT(w.kind) : !nt.isEmpty() ? nt.split("\\s*\\n")[0] : Ext.hist;      // बंद फ़ोन पर नोट, बैच या गिनती नहीं
        if (!sub.isEmpty()) { q = Ui.lp(0, -2, 1); q.leftMargin = Ui.dp(c, 8); b.addView(Ui.line(c, sub, 14, Ui.mut, false), q); }
        n.addView(b);
        r.addView(n, Ui.lp(0, -2, 1));
        View.OnClickListener open = v -> { if (lock) Tel.start(c, new Intent(c, UnlockActivity.class).addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION)); else Ext.open(c); };
        q = Ui.lp(-2, -2, 0);
        q.leftMargin = Ui.dp(c, 8);
        r.addView(Ui.btn(c, Ui.P_NOTE, L.t("नोट", "Note"), Ui.ac, Ui.aci, 15, 42, open), q);
        q = Ui.lp(Ui.dp(c, 38), Ui.dp(c, 42), 0);
        q.leftMargin = Ui.dp(c, 6);
        r.addView(cross(gone), q);
        Ui.press(r, open);
        f.addView(r, Ui.fl(-1, -2, Gravity.TOP));
        return f;
    }

    private View cross(Runnable gone) {
        View x = new View(c);
        x.setBackground(new android.graphics.drawable.LayerDrawable(new android.graphics.drawable.Drawable[]{new Ui.Up(c, Ui.SLATE, 14), new Ui.Pic(c, Ui.P_X, 18, 0xffffffff, 0)}));
        x.setContentDescription(L.t("हटाएँ", "Dismiss"));
        Ui.press(x, v -> gone.run());
        return x;
    }

    /** मूल डायलर का पर्दा अक्सर सफ़ेद या काला होता है; हल्की किनारी से कार्ड दोनों पर अलग दिखे */
    private android.graphics.drawable.GradientDrawable edge(float r) { android.graphics.drawable.GradientDrawable g = Ui.round(Ui.sf, Ui.dp(c, r)); g.setStroke(Math.max(1, Ui.dp(c, 1.2f)), Ui.ln); return g; }

    // ================= खुला कार्ड =================
    private View card(boolean live, Runnable gone) {
        Who w = Ext.who;
        Runnable again = () -> { sig = ""; render(); };
        FrameLayout f = new FrameLayout(c);
        f.setPadding(Ui.dp(c, 8), Ui.dp(c, 4), Ui.dp(c, 8), Ui.dp(c, 12));
        LinearLayout p = Ui.col(c);
        p.setBackground(edge(24));
        p.setElevation(Ui.dp(c, 4));
        p.setPadding(Ui.dp(c, 12), Ui.dp(c, 8), Ui.dp(c, 12), Ui.dp(c, 10));
        LinearLayout head = Ui.row(c);
        head.setMinimumHeight(Ui.dp(c, 48));
        LinearLayout.LayoutParams q = Ui.lp(Ui.dp(c, 44), Ui.dp(c, 44), 0);
        q.rightMargin = Ui.dp(c, 10);
        Ui.Hex x = new Ui.Hex(c, false);
        x.set(w, true);
        head.addView(x, q);
        LinearLayout nm = Ui.col(c);
        nm.addView(Ui.line(c, w.title(), 19, Ui.ink, true));
        LinearLayout r = Ui.row(c);
        clock = Ui.line(c, "", 15, live ? Ui.oki : Ui.mut, true);
        r.addView(clock, Ui.lp(-2, -2, 0));
        View tag = Ui.tag(c, w, 14, Ui.ac);
        if (tag == null && !(w.known ? w.kind : w.num).isEmpty()) tag = Ui.line(c, !w.known ? Who.pretty(w.num) : w.kind.equals("नया छात्र") && !w.info.isEmpty() ? w.info : Who.kindT(w.kind), 14, Ui.ac, true);
        if (tag != null) { q = Ui.lp(0, -2, 1); q.leftMargin = Ui.dp(c, 9); r.addView(tag, q); }
        nm.addView(r);
        head.addView(nm, Ui.lp(0, -2, 1));
        q = Ui.lp(-2, -2, 0);
        q.leftMargin = Ui.dp(c, 8);
        head.addView(Ui.btn(c, Ui.P_UPV, L.t("छोटा करें", "Shrink"), Ui.soft(Ui.VIO), Ui.softInk(Ui.VIO), 15, 42, v -> small()), q);
        p.addView(head);

        LinearLayout in = Ui.col(c);
        if (!Ext.hist.isEmpty()) in.addView(Ui.line(c, Ext.hist, 15, Ui.mut, false));
        String nt = Db.note(c, w.num).trim();
        if (!Ext.line.isEmpty() && !nt.startsWith(Ext.line.trim())) Ext.line = "";        // नोट कहीं और से बदला गया: अब नई पंक्ति नए सिरे से
        String mine = Ext.line.trim(), old = mine.isEmpty() ? nt : nt.substring(Math.min(nt.length(), mine.length())).trim();
        if (!old.isEmpty()) Ui.add(in, Ui.note(c, old, 54, () -> { rest(); Ext.leave(c, new Intent(c, NoteActivity.class).putExtra("num", w.num).putExtra("name", w.title()).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)); }), 5);
        Ui.add(in, field(), 7);
        if (!Ext.other.isEmpty() && live) {
            Who o = Who.find(c, Ext.other, "");
            Ui.add(in, Ui.btn(c, Ui.F_CALL, L.t("दूसरी कॉल: ", "Other call: ") + (o.known ? o.name : Who.pretty(o.num)), Ui.soft(Ui.TEAL), Ui.softInk(Ui.TEAL), 15, 42, v -> { rest(); Ext.swap(c); }), 7);
        }
        Ui.add(in, tiles(w), 9);
        if (!live) {
            float fs = narrow() ? 13 : 15;
            if (!w.kind.equals("छात्र")) {
                Ui.add(in, Ui.text(c, L.t("यह कौन है", "Who is this"), 15, Ui.ac, true), 7);
                List<View> k = new ArrayList<>();
                PopService.kinds(c, w, fs, 50, k, again);
                Ui.add(in, Ui.grid(c, 4, 6, k.toArray(new View[0])), 2);
            }
            if (!w.known) Ui.add(in, Ui.btn(c, Ui.P_USER, L.t("नाम सहेजें", "Save name"), Ui.TEAL, 0xffffffff, 16, 46, v -> page("save")), 7);
            Ui.add(in, Ui.btn(c, Ui.P_X, L.t("हटाएँ", "Dismiss"), Ui.SLATE, 0xffffffff, 18, 48, v -> gone.run()), 9);
        }
        int cap = Math.round(high() * (live ? LIVE : AFTER)) - bar() - Ui.dp(c, live ? 96 : 90);
        ScrollView sc = new ScrollView(c) { @Override protected void onMeasure(int ww, int hh) { super.onMeasure(ww, MeasureSpec.makeMeasureSpec(cap, MeasureSpec.AT_MOST)); } };
        sc.setScrollbarFadingEnabled(false);
        sc.setFocusable(false);
        sc.addView(in);
        Ui.add(p, sc, 2);
        f.addView(p, Ui.fl(-1, -2, Gravity.TOP));
        return f;
    }

    private boolean narrow() { DisplayMetrics m = c.getResources().getDisplayMetrics(); return m.widthPixels / (m.density * Ui.z) < 380; }
    private void small() { rest(); Ext.mini = true; sig = ""; render(); }
    private void page(String act) { rest(); Ext.leave(c, Ui.main(c, act, Ext.num)); }

    private View tiles(Who w) {
        boolean stu = w.kind.equals("छात्र");                                            // छात्र पहले से अपना है, उसके लिए लीड नहीं
        String[] ic = {stu ? Ui.P_NOTE : Ui.P_LEAD, Ui.F_WA, Ui.P_BELL, Ui.F_SMS, Ui.P_MAP, Ui.P_RS, Ui.F_TG, Ui.P_GIFT};
        String[] t = {stu ? L.t("पूरा नोट", "Full note") : L.t("लीड", "Lead"), "WhatsApp", L.t("याद दिलाएँ", "Remind me"), "SMS", L.t("पता भेजें", "Address"), L.t("फ़ीस भेजें", "Fees"), "Telegram", L.t("बधाई भेजें", "Greeting")};
        int[] bg = {stu ? Ui.GOLD : PopService.LEAD, Ui.WA, Ui.GOLD, Ui.SMS, Ui.BLUE, Ui.BLUE, Ui.TG, 0xff7a1f5c};
        float fs = narrow() ? 12 : 14;
        List<View> b = new ArrayList<>();
        for (int i = 0; i < t.length; i++) {
            final int k = i;
            b.add(Ui.tile(c, ic[i], t[i], bg[i], 0xffffffff, Ui.ink, 42, fs, false, v -> go(k, stu)));
        }
        return Ui.grid(c, 4, 5, b.toArray(new View[0]));
    }

    private void go(int k, boolean stu) {
        final String n = Ext.num;
        if (k == 0) { if (!stu) page("lead"); else { rest(); Ext.leave(c, new Intent(c, NoteActivity.class).putExtra("num", n).putExtra("name", Ext.who.title()).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)); } return; }
        if (k == 2) { page("rem"); return; }
        small();
        PopService.miss(c, k == 3 ? Tel.sms(c, n, "") : k == 6 ? Tel.telegram(c, n)
                : Tel.whatsapp(c, n, k == 1 ? "" : k == 4 ? Db.kv(c, "tpl_addr", PopService.ADDR) : k == 5 ? Db.kv(c, "tpl_fee", PopService.FEE) : Db.kv(c, "tpl_bday", PopService.BDAY)));
    }

    // ================= नोट वहीं लिखना =================
    private View field() {
        EditText e = new EditText(c) {
            @Override public boolean onKeyPreIme(int k, KeyEvent v) { if (k == KeyEvent.KEYCODE_BACK && v.getAction() == KeyEvent.ACTION_UP) { rest(); return true; } return super.onKeyPreIme(k, v); }
            @Override public boolean onTouchEvent(MotionEvent v) { if (v.getActionMasked() == MotionEvent.ACTION_DOWN) type(); return super.onTouchEvent(v); }
        };
        e.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 17 * Ui.z * c.getResources().getDisplayMetrics().density);
        e.setTypeface(Ui.reg);
        e.setTextColor(Ui.ink);
        e.setHintTextColor(Ui.mut);
        e.setHint(L.t("नया नोट यहीं लिखिए", "Write a new note here"));
        e.setContentDescription(L.t("नया नोट", "New note"));
        android.graphics.drawable.GradientDrawable g = Ui.round(Ui.sf2, Ui.dp(c, 16));
        g.setStroke(Ui.dp(c, 1.5f), Ui.ac);
        e.setBackground(g);
        e.setPadding(Ui.dp(c, 13), Ui.dp(c, 9), Ui.dp(c, 13), Ui.dp(c, 9));
        e.setMinHeight(Ui.dp(c, 46));
        e.setMaxLines(3);
        e.setGravity(Gravity.CENTER_VERTICAL);
        e.setInputType(android.text.InputType.TYPE_CLASS_TEXT | android.text.InputType.TYPE_TEXT_FLAG_MULTI_LINE | android.text.InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        e.setImeOptions(android.view.inputmethod.EditorInfo.IME_FLAG_NO_EXTRACT_UI);
        String t = Ext.typed(c);
        e.setText(t);
        e.setSelection(t.length());
        last = t;
        e.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int a, int b, int n) {}
            @Override public void onTextChanged(CharSequence s, int a, int b, int n) {}
            @Override public void afterTextChanged(Editable s) { h.removeCallbacks(save); h.postDelayed(save, 300); }
        });
        return field = e;
    }

    private void save() {
        h.removeCallbacks(save);
        if (field == null) return;
        String t = field.getText().toString();
        if (t.equals(last)) return;
        try { Ext.note(c, t); last = t; } catch (Exception e) { android.util.Log.e("alfa", "note", e); h.postDelayed(save, 800); }     // भंडार व्यस्त: थोड़ी देर में फिर
    }

    /** लिखना शुरू: केवल अभी खिड़की कीबोर्ड लेती है; बाकी समय फ़ोन के बटन और पीछे का पर्दा पहले जैसे चलते हैं */
    private void type() {
        if (edit || root == null) return;
        edit = true;
        lp.flags = flags(true, Ext.on());
        try { wm.updateViewLayout(root, lp); } catch (Exception e) { edit = false; return; }
        field.requestFocus();
        for (int w : new int[]{60, 260, 600}) h.postDelayed(() -> { if (edit && field != null) { InputMethodManager m = c.getSystemService(InputMethodManager.class); if (!m.isAcceptingText() || w < 600) m.showSoftInput(field, 0); } }, w);
    }

    /** लिखना ख़त्म: सहेजो और कीबोर्ड छोड़ो */
    void rest() {
        save();
        if (!edit) return;
        edit = false;
        if (root == null) return;
        try {
            c.getSystemService(InputMethodManager.class).hideSoftInputFromWindow(root.getWindowToken(), 0);
            if (field != null) field.clearFocus();
            lp.flags = flags(false, Ext.on());
            wm.updateViewLayout(root, lp);
        } catch (Exception ignored) {}
        h.post(this::render);                                 // लिखते समय रुका बदलाव (जैसे कॉल कटना) अब दिखे
    }

    boolean typing() { return edit; }

    /** सबसे बाहर का डिब्बा: दाएँ-बाएँ खिसकाने पर हटे; बाहर छूने या "वापस" दबाने पर लिखना ख़त्म */
    private final class Box extends FrameLayout {
        Box() { super(c); }
        @Override public boolean dispatchTouchEvent(MotionEvent e) {
            int a = e.getActionMasked();
            if (a == MotionEvent.ACTION_OUTSIDE) { rest(); return true; }
            if (a == MotionEvent.ACTION_DOWN) finger = true;
            boolean r = super.dispatchTouchEvent(e);
            if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_CANCEL) { finger = false; if (wait) { wait = false; h.post(ExtWin.this::render); } }       // बटन का काम पहले, नया रूप उसके बाद
            return r;
        }
        @Override public boolean dispatchKeyEvent(KeyEvent e) { if (e.getKeyCode() == KeyEvent.KEYCODE_BACK) { if (e.getAction() == KeyEvent.ACTION_UP) rest(); return true; } return super.dispatchKeyEvent(e); }
    }
}
