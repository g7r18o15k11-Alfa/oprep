package in.alfaacademy.aiwriter;

import android.content.Context;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;
import java.util.UUID;
import org.json.JSONObject;

/** लिखने का पैनल: कीबोर्ड में और "चुने पाठ" वाले पन्ने में यही एक। */
final class Panel extends LinearLayout {
    interface Host {
        String read();                      // जिस पाठ पर काम करना है; null = इस बॉक्स में नहीं (पासवर्ड)
        boolean put(String from, String to); // from की जगह to; बॉक्स का पाठ बदल चुका हो तो false
        boolean canPut();
        boolean typing();                   // कीबोर्ड वाला रूप (true) या चुने पाठ वाला पन्ना
        void back();
        void app(boolean pay);
    }
    private static final int PEN = Ui.MAIN, TONE = 0xFFC2256E, SIZE = 0xFF0B7A75, LANGS = 0xFFB4530A;   // एक तरह के काम, एक रंग का निशान
    private static final Object[][] DO = {
        {"write", "लिखो", R.drawable.i_write, PEN}, {"fix", "सुधारो", R.drawable.i_fix, PEN}, {"rewrite", "बेहतर करो", R.drawable.i_rewrite, PEN},
        {"formal", "औपचारिक", R.drawable.i_formal, TONE}, {"polite", "विनम्र", R.drawable.i_polite, TONE}, {"friendly", "दोस्ताना", R.drawable.i_friendly, TONE},
        {"reply", "जवाब दो", R.drawable.i_reply, PEN}, {"short", "छोटा करो", R.drawable.i_short, SIZE}, {"long", "बड़ा करो", R.drawable.i_long, SIZE},
        {"tr_hi", "हिंदी में", R.drawable.i_hi, LANGS}, {"tr_en", "English में", R.drawable.i_en, LANGS}, {"tags", "हैशटैग", R.drawable.i_tags, PEN}};
    private static final java.util.List<String> ABOUT = java.util.Arrays.asList("write", "reply", "formal");   // "मेरी जानकारी" केवल इन्हीं में भेजी जाती है
    private static final String[][] LANG = {{"auto", "अपने आप"}, {"hi", "हिंदी"}, {"en", "English"}, {"hing", "Hinglish"}};
    private final Host host;
    private final TextView left;
    private final FrameLayout body;
    private final boolean low;              // आड़ा फ़ोन: जगह कम
    private int turn;                       // हर नया काम या "रद्द" इसे बढ़ाता है: देर से आया पुराना जवाब नहीं दिखता
    private String undoFrom, undoTo;
    private TextView see;                   // ऊपर दिखता पाठ; सूचना या जवाब दिख रहा हो तो null
    static java.lang.ref.WeakReference<Panel> last = new java.lang.ref.WeakReference<>(null);   // केवल जाँच वाले बिल्ड के लिए

    Panel(Context c, Host h, int bodyDp) {
        super(c);
        host = h; low = bodyDp < 200;
        setOrientation(VERTICAL); setBackground(Ui.box(c, Ui.BG, 0, 0));
        int p = Ui.dp(c, 10);
        setPadding(p, Ui.dp(c, 8), p, Ui.dp(c, 8));
        LinearLayout head = Ui.row(c);
        head.addView(Ui.logo(c, 30));
        TextView name = Ui.text(c, "AI Writer", 16, Ui.INK, true);
        name.setMaxLines(1); name.setEllipsize(TextUtils.TruncateAt.END); name.setPadding(Ui.dp(c, 8), 0, Ui.dp(c, 6), 0);
        head.addView(name, Ui.lp(0, -2, 1));
        left = Ui.text(c, "", 12.5f, Ui.SOFT, false);
        left.setPadding(0, 0, p, 0);
        head.addView(left);
        head.addView(h.typing() ? new Btn(c, R.drawable.i_keys, "वापस", Btn.SOFT, host::back).slim(42, 14).say("पिछले कीबोर्ड पर वापस")
            : new Btn(c, R.drawable.i_close, "बंद करें", Btn.SOFT, host::back).slim(42, 14));
        addView(head);
        body = new FrameLayout(c);
        LayoutParams lp = Ui.fill(c, 6); lp.height = Ui.dp(c, bodyDp);
        addView(body, lp);
    }

    void open() {
        last = new java.lang.ref.WeakReference<>(this);
        turn++; undoFrom = undoTo = null;
        idle(null, false);
        if (P.agreed(getContext())) Api.call(getContext(), "/me", new JSONObject(), j -> left.setText(Api.left(Api.me(getContext()))));
    }

    /** बॉक्स में लिखते या पेस्ट करते ही ऊपर की पंक्ति भी वही दिखाए */
    void typed() {
        if (see == null || !P.agreed(getContext())) return;
        String t = host.read();
        if (t != null) seen(see, t);
    }
    private void seen(TextView v, String t) {
        boolean blank = t.trim().isEmpty();
        v.setText(blank ? "पहले बॉक्स में बात लिखें, जैसे: \"2 दिन की छुट्टी का आवेदन\"" : t.trim().replaceAll("\\s+", " "));
        v.setTextColor(blank ? Ui.SOFT : Ui.INK);
    }
    private void show(android.view.View v) { see = null; body.removeAllViews(); body.addView(v, new FrameLayout.LayoutParams(-1, -1)); }

    private void idle(String note, boolean warn) {
        Context c = getContext();
        left.setText(Api.left(Api.me(c)));
        if (!P.agreed(c)) { message("पहले ऐप खोलकर शर्तें देखें और \"शुरू करें\" दबाएँ।", R.drawable.i_shield, "AI Writer खोलें", R.drawable.i_open, () -> host.app(false), false); return; }
        String t = host.read();
        if (t == null) { message("यह पासवर्ड का बॉक्स है। यहाँ AI Writer कुछ नहीं पढ़ता।", R.drawable.i_lock, null, 0, null, false); return; }
        LinearLayout l = Ui.col(c);
        LinearLayout top = Ui.row(c);
        TextView see = Ui.note(c, note == null ? R.drawable.i_text : warn ? R.drawable.i_alert : R.drawable.i_done,
            note, note == null ? Ui.SOFT : warn ? Ui.AMBER : Ui.GREEN, note == null ? Ui.WHITE : warn ? Ui.PALE_AMBER : Ui.PALE_GREEN);
        see.setMaxLines(2); see.setEllipsize(TextUtils.TruncateAt.END); see.setMinHeight(Ui.dp(c, 40));
        if (note == null) seen(see, t);
        top.addView(see, Ui.lp(0, -2, 1));
        if (undoTo != null) {
            LayoutParams up = Ui.lp(-2, -2, 0); up.leftMargin = Ui.dp(c, 6);
            top.addView(new Btn(c, R.drawable.i_undo, "पहले जैसा", Btn.SOFT, () -> { boolean ok = host.put(undoTo, undoFrom); undoFrom = undoTo = null; idle(ok ? "पुराना पाठ वापस आ गया।" : "पाठ बदल चुका है, इसलिए वापस नहीं हुआ।", !ok); }).slim(40, 13.5f), up);
        }
        if (!low) l.addView(top);
        HorizontalScrollView hs = new HorizontalScrollView(c);
        hs.setHorizontalScrollBarEnabled(false);
        LinearLayout chips = Ui.row(c);
        String now = lang();
        for (String[] g : LANG) {
            boolean on = g[0].equals(now);
            Btn b = new Btn(c, 0, g[1], on ? Btn.MAIN : Btn.LINE, () -> { P.put(c, "lang", g[0]); idle(null, false); }).slim(38, 13.5f).round(19);
            b.setElevation(0); b.setSelected(on);
            LayoutParams lp = Ui.lp(-2, -2, 0); lp.rightMargin = Ui.dp(c, 6);
            chips.addView(b, lp);
        }
        hs.addView(chips);
        if (low) {   // आड़े फ़ोन में पाठ और भाषा एक ही पंक्ति में, ताकि सारे काम बिना सरकाए दिखें
            LinearLayout one = Ui.row(c);
            one.addView(top, Ui.lp(0, -2, 1));
            LayoutParams hp = Ui.lp(-2, -2, 0); hp.leftMargin = Ui.dp(c, 8);
            one.addView(hs, hp);
            l.addView(one);
        } else l.addView(hs, Ui.fill(c, 6));
        hs.post(() -> { for (int i = 0; i < chips.getChildCount(); i++) if (chips.getChildAt(i).isSelected()) hs.scrollTo(Math.max(0, chips.getChildAt(i).getRight() - hs.getWidth()), 0); });   // चुनी भाषा कटी न रहे
        LinearLayout grid = Ui.col(c);
        int per = low ? 6 : 3;
        for (int i = 0; i < DO.length; i += per) {
            LinearLayout r = Ui.row(c);
            for (int k = i; k < i + per; k++) {
                Object[] d = DO[k];
                Btn b = new Btn(c, (int) d[2], (String) d[1], k == 0 ? Btn.MAIN : Btn.LINE, () -> run((String) d[0])).fit();
                if (k > 0) b.tint((int) d[3]);
                LayoutParams bp = Ui.part(c, k == i ? 0 : 6); bp.height = Ui.dp(c, 46);
                r.addView(b, bp);
            }
            grid.addView(r, Ui.fill(c, i == 0 ? 0 : 6));
        }
        ScrollView s = new ScrollView(c); s.addView(grid);
        LayoutParams lp = Ui.fill(c, 8); lp.height = 0; lp.weight = 1;
        l.addView(s, lp);
        show(l);
        this.see = note == null ? see : null;
    }

    private String lang() { String l = P.get(getContext(), "lang"); return l.isEmpty() ? "auto" : l; }

    private void run(String task) {
        String t = host.read();
        if (t == null || t.trim().isEmpty()) { idle("पहले बॉक्स में कुछ लिखें, फिर यह बटन दबाएँ।", true); return; }
        send(task, t, UUID.randomUUID().toString());
    }

    private void send(String task, String t, String rid) {
        Context c = getContext();
        int mine = ++turn;
        LinearLayout l = Ui.col(c);
        l.setGravity(Gravity.CENTER);
        l.addView(new ProgressBar(c), Ui.lp(Ui.dp(c, 40), Ui.dp(c, 40), 0));
        TextView w = Ui.text(c, "लिख रहा है…", 15, Ui.INK, true); w.setGravity(Gravity.CENTER);
        l.addView(w, Ui.fill(c, 8));
        LayoutParams lp = Ui.lp(Ui.dp(c, 150), -2, 0); lp.topMargin = Ui.dp(c, low ? 6 : 14);
        l.addView(new Btn(c, R.drawable.i_close, "रद्द करें", Btn.LINE, () -> { turn++; idle(null, false); }), lp);
        show(l);
        JSONObject b = new JSONObject();
        try { b.put("task", task).put("lang", lang()).put("text", t.trim()).put("about", ABOUT.contains(task) ? P.get(c, "about") : "").put("rid", rid); } catch (Exception ignored) {}
        Api.call(c, "/write", b, j -> {
            if (mine != turn) return;
            left.setText(Api.left(Api.me(c)));
            if (j.optBoolean("ok")) { result(task, t, j.optString("text")); return; }
            String e = j.optString("error");
            boolean pay = e.equals("trial_over") || e.equals("day_over") && !"pro".equals(Api.me(c) == null ? "" : Api.me(c).optString("pool"));
            message(Api.say(e, j), pay ? R.drawable.i_pro : R.drawable.i_alert, pay ? "Pro देखें" : e.equals("too_long") || e.equals("blocked") || e.equals("day_over") ? null : "दोबारा कोशिश", pay ? R.drawable.i_pro : R.drawable.i_again, pay ? () -> host.app(true) : () -> send(task, t, rid), true);
        });
    }

    private void result(String task, String from, String to) {
        Context c = getContext();
        LinearLayout l = Ui.col(c);
        LinearLayout paper = Ui.col(c);
        paper.setBackground(Ui.box(c, Ui.WHITE, Ui.EDGE, 14));
        int p = Ui.dp(c, 14);
        if (!low) {
            LinearLayout h = Ui.row(c);
            h.setPadding(p, Ui.dp(c, 9), p, Ui.dp(c, 7));
            TextView n = Ui.text(c, "नया पाठ", 13, Ui.MAIN, true);
            h.addView(n, Ui.lp(0, -2, 1));
            h.addView(Ui.text(c, to.codePointCount(0, to.length()) + " अक्षर", 12, Ui.SOFT, false));
            paper.addView(h);
            android.view.View line = new android.view.View(c); line.setBackgroundColor(Ui.PALE);
            paper.addView(line, Ui.lp(-1, Ui.dp(c, 1), 0));
        }
        TextView r = Ui.text(c, to, 16, Ui.INK, false);
        r.setLineSpacing(0, 1.2f); r.setPadding(p, Ui.dp(c, 10), p, Ui.dp(c, 12));
        ScrollView s = new ScrollView(c);
        s.setVerticalFadingEdgeEnabled(true); s.setFadingEdgeLength(Ui.dp(c, 18)); s.setScrollbarFadingEnabled(false); s.addView(r);
        paper.addView(s, Ui.lp(-1, 0, 1));
        l.addView(paper, Ui.lp(-1, 0, 1));
        LinearLayout a = Ui.row(c);
        Runnable copy = () -> { Ui.copy(c, to); idle("कॉपी हो गया। जहाँ चाहिए, वहाँ पेस्ट करें।", false); };
        a.addView(new Btn(c, R.drawable.i_back, "", Btn.LINE, () -> idle(null, false)).say("पीछे"), Ui.lp(Ui.dp(c, 48), Ui.dp(c, 48), 0));
        act(a, new Btn(c, R.drawable.i_again, "फिर से", Btn.SOFT, () -> send(task, from, UUID.randomUUID().toString())), 1);
        if (host.canPut()) {
            act(a, new Btn(c, R.drawable.i_copy, "कॉपी", Btn.SOFT, copy), 1);
            act(a, new Btn(c, R.drawable.i_ok, "लगाएँ", Btn.MAIN, () -> {
                if (host.put(from, to)) { undoFrom = from; undoTo = to; idle("लग गया।", false); }
                else { Ui.copy(c, to); idle("बॉक्स का पाठ बदल चुका था, इसलिए नया पाठ कॉपी कर दिया। पेस्ट कर लें।", true); }
            }), 1.3f);
        } else act(a, new Btn(c, R.drawable.i_copy, "कॉपी करें", Btn.MAIN, copy), 1.6f);
        l.addView(a, Ui.fill(c, 8));
        show(l);
    }

    private void act(LinearLayout a, Btn b, float weight) {
        LayoutParams lp = Ui.part(getContext(), 6); lp.weight = weight; lp.height = Ui.dp(getContext(), 48);
        a.addView(b.fit(), lp);
    }

    private void message(String m, int icon, String btn, int bIcon, Runnable r, boolean back) {
        Context c = getContext();
        LinearLayout l = Ui.col(c);
        l.setGravity(Gravity.CENTER);
        boolean warn = icon == R.drawable.i_alert;
        if (!low) l.addView(Ui.badge(c, icon, warn ? Ui.AMBER : Ui.MAIN, warn ? Ui.PALE_AMBER : Ui.PALE, 52));
        TextView t = Ui.text(c, m, 15.5f, Ui.INK, false); t.setGravity(Gravity.CENTER);
        int p = Ui.dp(c, 12); t.setPadding(p, 0, p, 0);
        l.addView(t, Ui.fill(c, low ? 0 : 12));
        LinearLayout a = Ui.row(c); a.setGravity(Gravity.CENTER);
        LayoutParams lp = Ui.lp(-2, -2, 0); lp.leftMargin = lp.rightMargin = Ui.dp(c, 4);
        if (back) a.addView(new Btn(c, R.drawable.i_back, "पीछे", Btn.LINE, () -> idle(null, false)).wide(), lp);
        if (btn != null) a.addView(new Btn(c, bIcon, btn, Btn.MAIN, r).wide(), new LayoutParams(lp));
        a.setPadding(0, 0, 0, Ui.dp(c, 4));
        l.addView(a, Ui.fill(c, 16));
        ScrollView s = new ScrollView(c); s.setFillViewport(true); s.addView(l, new ViewGroup.LayoutParams(-1, -1));
        show(s);
    }
}
