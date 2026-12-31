package in.alfaacademy.aiwriter;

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

/** कीबोर्ड की जगह दिखने वाला पैनल। हालत Mic में रहती है; यह केवल दिखाता है। */
final class Pad extends LinearLayout {
    static java.lang.ref.WeakReference<Pad> last = new java.lang.ref.WeakReference<>(null);   // केवल जाँच वाले बिल्ड के लिए
    private static final String LOOK = "मुफ़्त चाबी: Google देख सकता है, निजी बात न बोलें";
    private final WriterIme c; private final Mic m; private final TextView key; private final FrameLayout body; private TextView time, hint; private Bars bars;

    Pad(WriterIme i, Mic mic, boolean wide) {
        super(i);
        c = i; m = mic; last = new java.lang.ref.WeakReference<>(this);
        setOrientation(VERTICAL); setBackgroundColor(Ui.BG);
        int p = Ui.dp(i, 10); setPadding(p, Ui.dp(i, 8), p, Ui.dp(i, 8));
        LinearLayout head = Ui.row(i);
        head.addView(Ui.tabs(i, true, () -> { if (m.at != Mic.At.REC && m.at != Mic.At.WAIT) c.mode(false); }));      // बोलते या लिखते समय नहीं: बोला हुआ खो न जाए
        key = Ui.text(i, "", 13, Ui.WHITE, true); key.setMaxLines(1); key.setEllipsize(android.text.TextUtils.TruncateAt.END);
        key.setGravity(Gravity.CENTER); key.setMinHeight(Ui.dp(i, 40)); key.setPadding(Ui.dp(i, 8), 0, Ui.dp(i, 8), 0);
        key.setOnClickListener(v -> { if (m.at == Mic.At.REC || m.at == Mic.At.WAIT) return; m.which = m.which.equals(K.OWN) ? K.FREE : K.OWN; if (m.at == Mic.At.FAIL && m.clip != null) m.err = "other"; draw(); });
        LayoutParams kp = Ui.part(i, 6); kp.rightMargin = Ui.dp(i, 6); head.addView(key, kp);
        TextView b = Ui.button(i, "⌨ वापस", false, c::back, Ui.TEAL, Ui.MINT); b.setContentDescription("पिछले कीबोर्ड पर वापस"); b.setMaxLines(1);
        head.addView(b, Ui.lp(-2, Ui.dp(i, 44), 0));
        addView(head);
        body = new FrameLayout(i);
        LayoutParams lp = Ui.fill(i, 6); lp.height = Ui.dp(i, wide ? 150 : 214); addView(body, lp);
        draw();
    }

    void draw() {
        boolean own = m.which.equals(K.OWN);
        key.setText(own ? "🔒 निजी चाबी" : "मुफ़्त चाबी");
        key.setBackground(Ui.box(c, own ? Ui.TEAL : Ui.ORANGE, 0, 20));
        key.setContentDescription(own ? "निजी चाबी चालू। छूने पर इस बार मुफ़्त चाबी" : "मुफ़्त चाबी चालू, Google देख सकता है। छूने पर निजी चाबी");
        time = hint = null; bars = null;
        LinearLayout l = Ui.col(c); l.setGravity(Gravity.CENTER);
        String no = m.at == Mic.At.IDLE ? m.ready() : null;
        switch (m.at) {
            case IDLE -> {
                if (no != null) switch (no) {
                    case "secret" -> say(l, "यह पासवर्ड का बॉक्स है। यहाँ बोलना बंद है।");
                    case "mic" -> say(l, "माइक की अनुमति नहीं मिली है।", act("अनुमति दें", true, this::set));
                    case "cap" -> say(l, Gem.say("cap"), act("ऐप खोलें", true, this::set));
                    default -> say(l, own ? "निजी चाबी अभी नहीं डली है।" : "मुफ़्त चाबी अभी नहीं डली है।", act("चाबी डालें", true, this::set));
                } else { l.addView(mic(R.drawable.ic_mic, Ui.TEAL, "बोलना शुरू करें", m::start), Ui.lp(Ui.dp(c, 92), Ui.dp(c, 92), 0)); l.addView(mid(own ? "छूकर बोलें: हिंदी, English या मिला-जुला" : LOOK, own ? Ui.SOFT : Ui.ORANGE), Ui.fill(c, 10)); }
            }
            case REC -> {
                LinearLayout r = Ui.row(c); r.setGravity(Gravity.CENTER);
                time = Ui.text(c, "0:00", 22, Ui.INK, true); r.addView(time, Ui.lp(Ui.dp(c, 74), -2, 0));
                bars = new Bars(c); r.addView(bars, Ui.lp(0, Ui.dp(c, 54), 1));
                l.addView(r, Ui.fill(c, 0));
                hint = mid("बोलिए, सुन रहा हूँ", Ui.SOFT); l.addView(hint, Ui.fill(c, 4));
                LinearLayout a = Ui.row(c);
                a.addView(big(act("रद्द", false, m::cancel)), Ui.part(c, 0));
                LayoutParams lp = Ui.part(c, 8); lp.weight = 2.4f; a.addView(big(act("✓ हो गया, लिखो", true, m::stop)), lp);
                l.addView(a, Ui.fill(c, 10)); live();
            }
            case WAIT -> {
                l.addView(new ProgressBar(c), Ui.lp(Ui.dp(c, 42), Ui.dp(c, 42), 0)); l.addView(mid("समझकर लिख रहा हूँ…", Ui.INK), Ui.fill(c, 8));
                LayoutParams lp = Ui.lp(Ui.dp(c, 140), -2, 0); lp.topMargin = Ui.dp(c, 12); l.addView(act("रद्द करें", false, m::cancel), lp);
            }
            case DONE -> {
                if (m.unsure) { shown(l, "बॉक्स में न दिखे तो कॉपी करके चिपका दें:"); buttons(l, act("कॉपी", false, () -> { Ui.copy(c, m.text); c.back(); }), act("ठीक है", true, c::back)); }
                else shown(l, m.raw ? "लिख दिया, पर साफ़ नहीं हो पाया। एक बार पढ़ लें:" : "लिख दिया:");
                if (!m.unsure) buttons(l, act("हटाओ", false, () -> { if (m.undo()) { m.at = Mic.At.IDLE; draw(); } else if (hint != null) hint.setText("पाठ बदल चुका है, इसलिए अपने-आप नहीं हटा।"); }), act("और बोलें", true, m::start));
            }
            case ASK -> { shown(l, "आपका पाठ तैयार है, पर बॉक्स बदल गया था:"); buttons(l, act("छोड़ें", false, m::cancel), act("कॉपी", false, () -> { Ui.copy(c, m.text); m.cancel(); }), act("यहाँ लगाएँ", true, m::insertHere)); }
            case FAIL -> {
                TextView drop = act("छोड़ें", false, m::cancel);
                switch (m.err) {
                    case "hidden" -> say(l, "बोलते समय कीबोर्ड बंद हो गया था। वह आवाज़ अभी भेजी नहीं गई है।", drop, m.clip == null ? null : act("अब लिखो", true, m::send));
                    case "quiet" -> say(l, "साफ़ आवाज़ नहीं आई, इसलिए कुछ नहीं भेजा।", drop, act("फिर भी भेजें", false, m::send), act("फिर बोलें", true, m::start));
                    case "nothing" -> say(l, "आवाज़ में कोई बात समझ नहीं आई, इसलिए कुछ नहीं लिखा।", drop, act("फिर बोलें", true, m::start));
                    case "micbusy" -> say(l, "माइक अभी किसी और ऐप या कॉल के पास है।", drop, act("फिर बोलें", true, m::start));
                    case "cap", "isfree", "badkey", "nokey", "money" -> say(l, Gem.say(m.err), drop, act("ऐप खोलें", false, this::set), act("फिर भेजें", true, m::send));
                    case "other" -> {                                     // चाबी बदली: पुराना संदेश अब इस चाबी का नहीं
                        if (K.key(c, m.which).isEmpty()) say(l, (own ? "निजी" : "मुफ़्त") + " चाबी अभी नहीं डली है। आपकी आवाज़ बची हुई है।", drop, act("चाबी डालें", true, this::set));
                        else say(l, "चाबी बदल गई। आपकी वही आवाज़ अब " + (own ? "निजी" : "मुफ़्त") + " चाबी से लिखवाएँ?", drop, act("अब लिखो", true, m::send));
                    }
                    default -> say(l, Gem.say(m.err), drop, act("फिर भेजें", true, m::send));
                }
            }
        }
        ScrollView s = new ScrollView(c); s.setFillViewport(true); s.addView(l, new FrameLayout.LayoutParams(-1, -1));
        body.removeAllViews(); body.addView(s, new FrameLayout.LayoutParams(-1, -1));
    }
    void live() {
        if (time == null) return;
        int s = (int) m.sec, left = Core.MAX_SEC - s;
        time.setText(String.format(Locale.US, "%d:%02d", s / 60, s % 60)); bars.add(m.level);
        String h = m.silenced ? "माइक किसी और ऐप या कॉल के पास है" : left <= 30 ? left + " सेकंड बाकी, फिर अपने-आप लिख देगा" : !m.spoke && s >= 4 ? "आवाज़ नहीं आ रही, थोड़ा पास से बोलें" : m.which.equals(K.OWN) ? "बोलिए, सुन रहा हूँ" : LOOK;
        if (!h.contentEquals(hint.getText())) { hint.setText(h); hint.setTextColor(h.startsWith("बोलिए") ? Ui.SOFT : h.equals(LOOK) ? Ui.ORANGE : Ui.RED); }
    }

    private TextView act(String s, boolean main, Runnable r) { return Ui.button(c, s, main, r, Ui.TEAL, Ui.MINT); }
    private void set() { c.app("mic"); }
    private TextView big(TextView t) { t.setMinHeight(Ui.dp(c, 62)); t.setTextSize(17); return t; }
    private TextView mid(String s, int color) { TextView t = Ui.text(c, s, 15, color, false); t.setGravity(Gravity.CENTER); return t; }
    private void say(LinearLayout l, String s, TextView... b) { l.addView(mid(s, Ui.INK), Ui.fill(c, 0)); buttons(l, b); }
    private void buttons(LinearLayout l, TextView... b) {
        LinearLayout a = Ui.row(c); int n = 0;
        for (TextView t : b) if (t != null) a.addView(t, Ui.part(c, n++ == 0 ? 0 : 6));
        if (n > 0) l.addView(a, Ui.fill(c, 12));
    }
    private void shown(LinearLayout l, String s) {
        hint = Ui.text(c, s, 13.5f, m.raw ? Ui.ORANGE : Ui.GREEN, true); l.addView(hint, Ui.fill(c, 0));
        TextView t = Ui.text(c, m.text, 15.5f, Ui.INK, false); int p = Ui.dp(c, 10); t.setPadding(p, p, p, p);
        ScrollView v = new ScrollView(c); v.setBackground(Ui.box(c, Ui.WHITE, Ui.LINE, 12)); v.addView(t); v.setNestedScrollingEnabled(true);
        LayoutParams lp = Ui.fill(c, 6); lp.height = 0; lp.weight = 1; l.addView(v, lp);
    }
    private View mic(int icon, int color, String name, Runnable r) {
        ImageView v = new ImageView(c); v.setImageResource(icon); v.setScaleType(ImageView.ScaleType.CENTER);
        v.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x44FFFFFF), Ui.box(c, color, 0, 46), null));
        v.setContentDescription(name); v.setClickable(true); v.setFocusable(true); v.setOnClickListener(x -> r.run()); return v;
    }

    /** आवाज़ की चलती लकीरें: आवाज़ पहुँच रही है या नहीं, यह दिखता है */
    static final class Bars extends View {
        private final double[] h = new double[40]; private int n; private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        Bars(Context c) { super(c); p.setColor(Ui.TEAL); p.setStrokeCap(Paint.Cap.ROUND); setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO); }
        void add(double level) { h[n++ % h.length] = Math.min(1, Math.max(0, Math.log10(Math.max(1, level) / 40) / 2)); invalidate(); }
        @Override protected void onDraw(Canvas c) {
            float w = getWidth() / (float) h.length, m = getHeight() / 2f; p.setStrokeWidth(w * .55f);
            for (int i = 0; i < h.length; i++) { float a = (float) (h[(n + i) % h.length] * (m - w)) + 1, x = (i + .5f) * w; c.drawLine(x, m - a, x, m + a, p); }
        }
    }
}
