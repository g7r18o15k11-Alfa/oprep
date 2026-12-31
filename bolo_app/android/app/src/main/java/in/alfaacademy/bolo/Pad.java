package in.alfaacademy.bolo;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.Gravity;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;
import java.util.Locale;

/** कीबोर्ड की जगह दिखने वाला पैनल। हालत BoloIme में रहती है; यह केवल दिखाता है। */
final class Pad extends LinearLayout {
    static java.lang.ref.WeakReference<Pad> last = new java.lang.ref.WeakReference<>(null);   // केवल जाँच वाले बिल्ड के लिए
    private final BoloIme ime; private final TextView key; private final FrameLayout body; private TextView time, hint; private Bars bars;

    Pad(BoloIme i, boolean wide) {
        super(i);
        ime = i; last = new java.lang.ref.WeakReference<>(this);
        setOrientation(VERTICAL); setBackgroundColor(Ui.BG);
        int p = Ui.dp(i, 10); setPadding(p, Ui.dp(i, 8), p, Ui.dp(i, 8));
        LinearLayout head = Ui.row(i);
        key = Ui.text(i, "", 13.5f, Ui.WHITE, true);
        key.setGravity(Gravity.CENTER_VERTICAL); key.setMinHeight(Ui.dp(i, 40)); key.setPadding(Ui.dp(i, 12), 0, Ui.dp(i, 12), 0);
        key.setOnClickListener(v -> { if (ime.at == BoloIme.At.REC || ime.at == BoloIme.At.WAIT) return; ime.which = ime.which.equals(P.OWN) ? P.FREE : P.OWN; if (ime.at == BoloIme.At.FAIL && ime.clip != null) ime.err = "other"; draw(); });
        head.addView(key); head.addView(new View(i), Ui.lp(0, 1, 1));
        TextView b = Ui.button(i, "⌨ वापस", false, ime::back); b.setContentDescription("पिछले कीबोर्ड पर वापस");
        head.addView(b, Ui.lp(-2, Ui.dp(i, 44), 0));
        addView(head);
        body = new FrameLayout(i);
        LayoutParams lp = Ui.fill(i, 6); lp.height = Ui.dp(i, wide ? 140 : 208); addView(body, lp);
        draw();
    }

    void draw() {
        boolean own = ime.which.equals(P.OWN);
        key.setText(own ? "🔒 निजी चाबी" : "मुफ़्त चाबी: Google देख सकता है");
        key.setBackground(Ui.box(ime, own ? Ui.MAIN : Ui.ORANGE, 0, 20));
        key.setContentDescription(own ? "निजी चाबी चालू। छूने पर इस बार मुफ़्त चाबी" : "मुफ़्त चाबी चालू। छूने पर निजी चाबी");
        time = hint = null; bars = null;
        LinearLayout l = Ui.col(ime); l.setGravity(Gravity.CENTER);
        String no = ime.at == BoloIme.At.IDLE ? ime.ready() : null;
        switch (ime.at) {
            case IDLE -> {
                if (no != null) switch (no) {
                    case "secret" -> say(l, "यह पासवर्ड का बॉक्स है। यहाँ बोलना बंद है।");
                    case "mic" -> say(l, "माइक की अनुमति नहीं मिली है।", act("अनुमति दें", true, ime::app));
                    case "cap" -> say(l, Gem.say("cap"), act("ऐप खोलें", true, ime::app));
                    default -> say(l, own ? "निजी चाबी अभी नहीं डली है।" : "मुफ़्त चाबी अभी नहीं डली है।", act("चाबी डालें", true, ime::app));
                } else { l.addView(mic(R.drawable.ic_mic, Ui.MAIN, "बोलना शुरू करें", ime::start), Ui.lp(Ui.dp(ime, 92), Ui.dp(ime, 92), 0)); l.addView(mid("छूकर बोलें: हिंदी, English या मिला-जुला", Ui.SOFT), Ui.fill(ime, 10)); }
            }
            case REC -> {
                LinearLayout r = Ui.row(ime); r.setGravity(Gravity.CENTER);
                time = Ui.text(ime, "0:00", 22, Ui.INK, true); r.addView(time, Ui.lp(Ui.dp(ime, 74), -2, 0));
                bars = new Bars(ime); r.addView(bars, Ui.lp(0, Ui.dp(ime, 54), 1));
                l.addView(r, Ui.fill(ime, 0));
                hint = mid("बोलिए, सुन रहा हूँ", Ui.SOFT); l.addView(hint, Ui.fill(ime, 4));
                LinearLayout a = Ui.row(ime);
                a.addView(big(act("रद्द", false, ime::cancel)), Ui.part(ime, 0));
                LayoutParams lp = Ui.part(ime, 8); lp.weight = 2.4f; a.addView(big(act("✓ हो गया, लिखो", true, ime::stop)), lp);
                l.addView(a, Ui.fill(ime, 10)); live();
            }
            case WAIT -> {
                l.addView(new ProgressBar(ime), Ui.lp(Ui.dp(ime, 42), Ui.dp(ime, 42), 0)); l.addView(mid("समझकर लिख रहा हूँ…", Ui.INK), Ui.fill(ime, 8));
                LayoutParams lp = Ui.lp(Ui.dp(ime, 140), -2, 0); lp.topMargin = Ui.dp(ime, 12); l.addView(act("रद्द करें", false, ime::cancel), lp);
            }
            case DONE -> {
                if (ime.unsure) { shown(l, "बॉक्स में न दिखे तो कॉपी करके चिपका दें:"); buttons(l, act("कॉपी", false, () -> { Ui.copy(ime, ime.text); ime.back(); }), act("ठीक है", true, ime::back)); }
                else shown(l, ime.raw ? "लिख दिया, पर साफ़ नहीं हो पाया। एक बार पढ़ लें:" : "लिख दिया:");
                if (!ime.unsure) buttons(l, act("हटाओ", false, () -> { if (ime.undo()) { ime.at = BoloIme.At.IDLE; draw(); } else if (hint != null) hint.setText("पाठ बदल चुका है, इसलिए अपने-आप नहीं हटा।"); }), act("और बोलें", true, ime::start));
            }
            case ASK -> { shown(l, "आपका पाठ तैयार है, पर बॉक्स बदल गया था:"); buttons(l, act("छोड़ें", false, ime::cancel), act("कॉपी", false, () -> { Ui.copy(ime, ime.text); ime.cancel(); }), act("यहाँ लगाएँ", true, ime::insertHere)); }
            case FAIL -> {
                TextView drop = act("छोड़ें", false, ime::cancel);
                switch (ime.err) {
                    case "hidden" -> say(l, "बोलते समय कीबोर्ड बंद हो गया था। वह आवाज़ अभी भेजी नहीं गई है।", drop, ime.clip == null ? null : act("अब लिखो", true, ime::send));
                    case "quiet" -> say(l, "साफ़ आवाज़ नहीं आई, इसलिए कुछ नहीं भेजा।", drop, act("फिर भी भेजें", false, ime::send), act("फिर बोलें", true, ime::start));
                    case "nothing" -> say(l, "आवाज़ में कोई बात समझ नहीं आई, इसलिए कुछ नहीं लिखा।", drop, act("फिर बोलें", true, ime::start));
                    case "micbusy" -> say(l, "माइक अभी किसी और ऐप या कॉल के पास है।", drop, act("फिर बोलें", true, ime::start));
                    case "cap", "isfree", "badkey", "nokey", "money" -> say(l, Gem.say(ime.err), drop, act("ऐप खोलें", false, ime::app), act("फिर भेजें", true, ime::send));
                    case "other" -> {                                     // चाबी बदली: पुराना संदेश अब इस चाबी का नहीं
                        if (P.key(ime, ime.which).isEmpty()) say(l, (own ? "निजी" : "मुफ़्त") + " चाबी अभी नहीं डली है। आपकी आवाज़ बची हुई है।", drop, act("चाबी डालें", true, ime::app));
                        else say(l, "चाबी बदल गई। आपकी वही आवाज़ अब " + (own ? "निजी" : "मुफ़्त") + " चाबी से लिखवाएँ?", drop, act("अब लिखो", true, ime::send));
                    }
                    default -> say(l, Gem.say(ime.err), drop, act("फिर भेजें", true, ime::send));
                }
            }
        }
        ScrollView s = new ScrollView(ime); s.setFillViewport(true); s.addView(l, new FrameLayout.LayoutParams(-1, -1));
        body.removeAllViews(); body.addView(s, new FrameLayout.LayoutParams(-1, -1));
    }
    void live() {
        if (time == null) return;
        int s = (int) ime.sec, left = Core.MAX_SEC - s;
        time.setText(String.format(Locale.US, "%d:%02d", s / 60, s % 60)); bars.add(ime.level);
        String h = ime.silenced ? "माइक किसी और ऐप या कॉल के पास है" : left <= 30 ? left + " सेकंड बाकी, फिर अपने-आप लिख देगा" : !ime.spoke && s >= 4 ? "आवाज़ नहीं आ रही, थोड़ा पास से बोलें" : "बोलिए, सुन रहा हूँ";
        if (!h.contentEquals(hint.getText())) { hint.setText(h); hint.setTextColor(h.startsWith("बोलिए") ? Ui.SOFT : Ui.RED); }
    }

    private TextView act(String s, boolean main, Runnable r) { return Ui.button(ime, s, main, r); }
    private TextView big(TextView t) { t.setMinHeight(Ui.dp(ime, 62)); t.setTextSize(17); return t; }
    private TextView mid(String s, int color) { TextView t = Ui.text(ime, s, 15, color, false); t.setGravity(Gravity.CENTER); return t; }
    private void say(LinearLayout l, String s, TextView... b) { l.addView(mid(s, Ui.INK), Ui.fill(ime, 0)); buttons(l, b); }
    private void buttons(LinearLayout l, TextView... b) {
        LinearLayout a = Ui.row(ime); int n = 0;
        for (TextView t : b) if (t != null) a.addView(t, Ui.part(ime, n++ == 0 ? 0 : 6));
        if (n > 0) l.addView(a, Ui.fill(ime, 12));
    }
    private void shown(LinearLayout l, String s) {
        hint = Ui.text(ime, s, 13.5f, ime.raw ? Ui.ORANGE : Ui.GREEN, true); l.addView(hint, Ui.fill(ime, 0));
        TextView t = Ui.text(ime, ime.text, 15.5f, Ui.INK, false); int p = Ui.dp(ime, 10); t.setPadding(p, p, p, p);
        ScrollView v = new ScrollView(ime); v.setBackground(Ui.box(ime, Ui.WHITE, Ui.LINE, 12)); v.addView(t); v.setNestedScrollingEnabled(true);
        LayoutParams lp = Ui.fill(ime, 6); lp.height = 0; lp.weight = 1; l.addView(v, lp);
    }
    private View mic(int icon, int color, String name, Runnable r) {
        ImageView v = new ImageView(ime); v.setImageResource(icon); v.setScaleType(ImageView.ScaleType.CENTER);
        v.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x44FFFFFF), Ui.box(ime, color, 0, 46), null));
        v.setContentDescription(name); v.setClickable(true); v.setFocusable(true); v.setOnClickListener(x -> r.run()); return v;
    }

    /** आवाज़ की चलती लकीरें: आवाज़ पहुँच रही है या नहीं, यह दिखता है */
    static final class Bars extends View {
        private final double[] h = new double[40]; private int n; private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        Bars(Context c) { super(c); p.setColor(Ui.MAIN); p.setStrokeCap(Paint.Cap.ROUND); setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO); }
        void add(double level) { h[n++ % h.length] = Math.min(1, Math.max(0, Math.log10(Math.max(1, level) / 40) / 2)); invalidate(); }
        @Override protected void onDraw(Canvas c) {
            float w = getWidth() / (float) h.length, m = getHeight() / 2f; p.setStrokeWidth(w * .55f);
            for (int i = 0; i < h.length; i++) { float a = (float) (h[(n + i) % h.length] * (m - w)) + 1, x = (i + .5f) * w; c.drawLine(x, m - a, x, m + a, p); }
        }
    }
}
