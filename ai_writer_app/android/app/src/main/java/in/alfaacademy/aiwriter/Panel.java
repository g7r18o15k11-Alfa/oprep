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
        void back();
        void app(String page);              // "" = मुख्य पन्ना, "pay" = Pro, "mic" = माइक और चाबी
        Runnable tabs();                    // Mic पर जाने का रास्ता; null = यहाँ Mic नहीं (चुने पाठ वाला पन्ना)
    }
    private static final String[][] DO = {
        {"write", "✍ लिखो"}, {"fix", "✓ सुधारो"}, {"rewrite", "↻ बेहतर करो"}, {"formal", "औपचारिक"}, {"polite", "विनम्र"}, {"friendly", "दोस्ताना"},
        {"reply", "↩ जवाब दो"}, {"short", "छोटा करो"}, {"long", "बड़ा करो"}, {"tr_hi", "→ हिंदी में"}, {"tr_en", "→ English में"}, {"tags", "# हैशटैग"}};
    private static final java.util.List<String> ABOUT = java.util.Arrays.asList("write", "reply", "formal");   // "मेरी जानकारी" केवल इन्हीं में भेजी जाती है
    private static final String[][] LANG = {{"auto", "अपने आप"}, {"hi", "हिंदी"}, {"en", "English"}, {"hing", "Hinglish"}};
    private final Host host;
    private final TextView left;
    private final FrameLayout body;
    private int turn;                       // हर नया काम या "रद्द" इसे बढ़ाता है: देर से आया पुराना जवाब नहीं दिखता
    private String undoFrom, undoTo;
    static java.lang.ref.WeakReference<Panel> last = new java.lang.ref.WeakReference<>(null);   // केवल जाँच वाले बिल्ड के लिए

    Panel(Context c, Host h, int bodyDp) {
        super(c);
        host = h;
        setOrientation(VERTICAL); setBackground(Ui.box(c, Ui.BG, 0, 0));
        int p = Ui.dp(c, 10);
        setPadding(p, Ui.dp(c, 8), p, Ui.dp(c, 8));
        LinearLayout head = Ui.row(c);
        Runnable mic = h.tabs();
        head.addView(mic == null ? Ui.text(c, "✨ AI Writer", 16, Ui.INK, true) : Ui.tabs(c, false, mic));
        left = Ui.text(c, "", 12.5f, Ui.SOFT, false);
        left.setGravity(Gravity.END); left.setPadding(Ui.dp(c, 4), 0, Ui.dp(c, 8), 0); left.setMaxLines(2); left.setEllipsize(TextUtils.TruncateAt.END);
        head.addView(left, Ui.lp(0, -2, 1));
        TextView b = Ui.button(c, "⌨ वापस", false, host::back); b.setMaxLines(1);
        b.setContentDescription("पिछले कीबोर्ड पर वापस");
        head.addView(b, Ui.lp(-2, Ui.dp(c, 42), 0));
        addView(head);
        body = new FrameLayout(c);
        LayoutParams lp = Ui.fill(c, 6); lp.height = Ui.dp(c, bodyDp);
        addView(body, lp);
    }

    void open() {
        last = new java.lang.ref.WeakReference<>(this);
        turn++; undoFrom = undoTo = null;
        idle(null);
        if (P.agreed(getContext()) && !Own.on(getContext())) Api.call(getContext(), "/me", new JSONObject(), j -> left());
    }

    /** Boss की अपनी चाबी से चल रहा हो तो वह दिखे, वरना सर्वर वाली गिनती */
    private void left() {
        Context c = getContext(); boolean own = Own.on(c), free = own && K.get(c, "which", K.OWN).equals(K.FREE);
        left.setText(free ? "मुफ़्त चाबी: Google देख सकता है" : own ? "🔒 निजी चाबी" : Api.left(Api.me(c))); left.setTextColor(free ? Ui.ORANGE : Ui.SOFT);
    }
    private void show(android.view.View v) { body.removeAllViews(); body.addView(v, new FrameLayout.LayoutParams(-1, -1)); }

    private void idle(String note) {
        Context c = getContext();
        left();
        if (!P.agreed(c)) { message("पहले ऐप खोलकर शर्तें देखें और \"शुरू करें\" दबाएँ।", "AI Writer खोलें", () -> host.app(""), false); return; }
        String t = host.read();
        if (t == null) { message("यह पासवर्ड का बॉक्स है। यहाँ AI Writer कुछ नहीं पढ़ता।", null, null, false); return; }
        LinearLayout l = Ui.col(c);
        LinearLayout top = Ui.row(c);
        TextView see = Ui.text(c, note != null ? note : t.trim().isEmpty() ? "पहले बॉक्स में बात लिखें, जैसे: \"2 दिन की छुट्टी का आवेदन\"" : t.trim().replaceAll("\\s+", " "), 13, note != null ? Ui.GREEN : Ui.SOFT, false);
        see.setMaxLines(2); see.setEllipsize(TextUtils.TruncateAt.END);
        top.addView(see, Ui.lp(0, -2, 1));
        if (undoTo != null) {
            TextView u = Ui.button(c, "पहले जैसा", false, () -> { boolean ok = host.put(undoTo, undoFrom); undoFrom = undoTo = null; idle(ok ? "पुराना पाठ वापस आ गया।" : "पाठ बदल चुका है, इसलिए वापस नहीं हुआ।"); });
            top.addView(u);
        }
        l.addView(top);
        HorizontalScrollView hs = new HorizontalScrollView(c);
        hs.setHorizontalScrollBarEnabled(false);
        LinearLayout chips = Ui.row(c);
        String now = lang();
        for (String[] g : LANG) {
            boolean on = g[0].equals(now);
            TextView b = Ui.text(c, g[1], 13, on ? Ui.WHITE : Ui.INK, on);
            b.setGravity(Gravity.CENTER); b.setMinHeight(Ui.dp(c, 36)); b.setPadding(Ui.dp(c, 13), 0, Ui.dp(c, 13), 0);
            b.setBackground(Ui.box(c, on ? Ui.MAIN : Ui.WHITE, on ? 0 : Ui.LINE, 18));
            b.setSelected(on);
            b.setOnClickListener(v -> { P.put(c, "lang", g[0]); idle(null); });
            LayoutParams lp = Ui.lp(-2, -2, 0); lp.rightMargin = Ui.dp(c, 6);
            chips.addView(b, lp);
        }
        hs.addView(chips);
        l.addView(hs, Ui.fill(c, 6));
        LinearLayout grid = Ui.col(c);
        for (int i = 0; i < DO.length; i += 3) {
            LinearLayout r = Ui.row(c);
            for (int k = i; k < i + 3; k++) {
                String[] d = DO[k];
                TextView b = Ui.text(c, d[1], 14.5f, k == 0 ? Ui.WHITE : Ui.INK, true);
                b.setGravity(Gravity.CENTER); b.setMinHeight(Ui.dp(c, 44)); b.setMaxLines(1);
                b.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x22000000), Ui.box(c, k == 0 ? Ui.MAIN : Ui.WHITE, k == 0 ? 0 : Ui.LINE, 12), null));
                b.setOnClickListener(v -> run(d[0]));
                r.addView(b, Ui.part(c, k == i ? 0 : 6));
            }
            grid.addView(r, Ui.fill(c, i == 0 ? 0 : 6));
        }
        ScrollView s = new ScrollView(c); s.addView(grid);
        LayoutParams lp = Ui.fill(c, 8); lp.height = 0; lp.weight = 1;
        l.addView(s, lp);
        show(l);
    }

    private String lang() { String l = P.get(getContext(), "lang"); return l.isEmpty() ? "auto" : l; }

    private void run(String task) {
        String t = host.read();
        if (t == null || t.trim().isEmpty()) { idle("पहले बॉक्स में कुछ लिखें, फिर यह बटन दबाएँ।"); return; }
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
        LayoutParams lp = Ui.lp(Ui.dp(c, 140), -2, 0); lp.topMargin = Ui.dp(c, 12);
        l.addView(Ui.button(c, "रद्द करें", false, () -> { turn++; idle(null); }), lp);
        show(l);
        JSONObject b = new JSONObject();
        try { b.put("task", task).put("lang", lang()).put("text", t.trim()).put("about", ABOUT.contains(task) ? P.get(c, "about") : "").put("rid", rid); } catch (Exception ignored) {}
        Api.Cb done = j -> {
            if (mine != turn) return;
            left();
            if (j.optBoolean("ok")) { result(task, t, j.optString("text")); return; }
            String e = j.optString("error");
            boolean pay = e.equals("trial_over") || e.equals("day_over") && !"pro".equals(Api.me(c) == null ? "" : Api.me(c).optString("pool"));
            if (j.has("say")) { boolean fix = j.optBoolean("set"); message(j.optString("say"), fix ? "चाबी और सीमा देखें" : "दोबारा कोशिश", fix ? () -> host.app("mic") : () -> send(task, t, rid), true); return; }
            message(Api.say(e, j), pay ? "Pro देखें" : e.equals("too_long") || e.equals("blocked") || e.equals("day_over") ? null : "दोबारा कोशिश", pay ? () -> host.app("pay") : () -> send(task, t, rid), true);
        };
        if (Own.on(c)) Own.write(c, b, done); else Api.call(c, "/write", b, done);
    }

    private void result(String task, String from, String to) {
        Context c = getContext();
        LinearLayout l = Ui.col(c);
        TextView r = Ui.text(c, to, 15.5f, Ui.INK, false);
        r.setPadding(Ui.dp(c, 12), Ui.dp(c, 10), Ui.dp(c, 12), Ui.dp(c, 10));
        ScrollView s = new ScrollView(c); s.setBackground(Ui.box(c, Ui.WHITE, Ui.LINE, 12)); s.addView(r);
        l.addView(s, Ui.lp(-1, 0, 1));
        LinearLayout a = Ui.row(c);
        Runnable copy = () -> { Ui.copy(c, to); idle("कॉपी हो गया। जहाँ चाहिए, वहाँ पेस्ट करें।"); };
        a.addView(Ui.button(c, "पीछे", false, () -> idle(null)), Ui.part(c, 0));
        a.addView(Ui.button(c, "फिर से", false, () -> send(task, from, UUID.randomUUID().toString())), Ui.part(c, 6));
        if (host.canPut()) {
            a.addView(Ui.button(c, "कॉपी", false, copy), Ui.part(c, 6));
            LayoutParams lp = Ui.part(c, 6); lp.weight = 1.4f;
            a.addView(Ui.button(c, "✓ लगाएँ", true, () -> {
                if (host.put(from, to)) { undoFrom = from; undoTo = to; idle("लग गया।"); }
                else { Ui.copy(c, to); idle("बॉक्स का पाठ बदल चुका था, इसलिए नया पाठ कॉपी कर दिया। पेस्ट कर लें।"); }
            }), lp);
        } else a.addView(Ui.button(c, "कॉपी करें", true, copy), Ui.part(c, 6));
        l.addView(a, Ui.fill(c, 8));
        show(l);
    }

    private void message(String m, String btn, Runnable r, boolean back) {
        Context c = getContext();
        LinearLayout l = Ui.col(c);
        l.setGravity(Gravity.CENTER);
        TextView t = Ui.text(c, m, 15.5f, Ui.INK, false); t.setGravity(Gravity.CENTER);
        l.addView(t, Ui.fill(c, 0));
        LinearLayout a = Ui.row(c); a.setGravity(Gravity.CENTER);
        LayoutParams lp = Ui.lp(-2, -2, 0); lp.leftMargin = lp.rightMargin = Ui.dp(c, 4);
        if (back) a.addView(Ui.button(c, "पीछे", false, () -> idle(null)), lp);
        if (btn != null) a.addView(Ui.button(c, btn, true, r), new LayoutParams(lp));
        l.addView(a, Ui.fill(c, 14));
        ScrollView s = new ScrollView(c); s.setFillViewport(true); s.addView(l, new ViewGroup.LayoutParams(-1, -1));
        show(s);
    }
}
