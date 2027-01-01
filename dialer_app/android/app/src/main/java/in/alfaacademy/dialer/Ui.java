package in.alfaacademy.dialer;

import android.app.KeyguardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapShader;
import android.graphics.Canvas;
import android.graphics.ColorFilter;
import android.graphics.LinearGradient;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PixelFormat;
import android.graphics.Shader;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.fonts.Font;
import android.graphics.fonts.FontFamily;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** नमूने वाला रूप (थीम, उभरे गोल बटन, चिह्न, ढाल वाला पर्दा) सीधे Android में, बिना WebView के। */
final class Ui {
    static final int full2 = 0x29ffffff;                    // कॉल के पर्दे पर काँच जैसा बटन
    static int ac, aci, sf, sf2, ln, ink, mut, full, cg1, nt, nti, ok, oki, bad, badi, hi, hii = 0xff0b0d14;
    static float z = 1;
    static Typeface reg, bold;
    private static final int[][] TH = {{0x5b2bd9, 0xb9a2ff, 0x00d0b4}, {0x0063b0, 0x4fd8ff, 0xff5fa8}, {0xa83600, 0xffa366, 0xffcb1f}, {0x00604f, 0x3fe3ba, 0xc4ee4b}, {0xa81059, 0xff8fc0, 0xa594ff}, {0x7a1f5c, 0xf2a5d8, 0xeeb31b}};
    static final int GREEN = 0xff0b7a3e, RED = 0xffc5281f, WA = 0xff0f6b5c, SMS = 0xffa34a08, TG = 0xff1b6fa3, BLUE = 0xff3d4a8a, GOLD = 0xff8a5a00, TEAL = 0xff17586f, VIO = 0xff6a35b8, SLATE = 0xff4b4f63;

    private Ui() {}

    private static int mix(int a, int p, int b) {
        int r = 0;
        for (int s = 0; s <= 16; s += 8) r |= Math.round(((a >> s & 255) * p + (b >> s & 255) * (100 - p)) / 100f) << s;
        return 0xff000000 | r;
    }

    static void load(Context c) {
        L.load(c);
        String[] p = Db.kv(c, "look", "0,1,1").split(",");
        int th = 0, d = 1, s = 1;
        try { th = Integer.parseInt(p[0]); d = Integer.parseInt(p[1]); s = Integer.parseInt(p[2]); } catch (Exception ignored) {}
        int[] t = TH[Math.max(0, Math.min(5, th))];
        int l = t[0], k = t[1];
        hi = 0xff000000 | t[2];
        z = s == 0 ? .92f : s == 2 ? 1.12f : 1f;
        full = mix(l, 36, 0x05060a);
        cg1 = mix(l, 92, 0xffffff);
        if (d == 1) {
            ac = 0xff000000 | k; aci = 0xff0b0d14; sf = mix(k, 5, 0x10131c); sf2 = mix(k, 13, 0x20242f); ln = mix(k, 14, 0x262a36); ink = 0xfff3f4fa; mut = mix(k, 22, 0xb9bdcb);
            nt = 0xff3d3208; nti = 0xffffe99b; ok = 0xff0d3a25; oki = 0xff6ce8a4; bad = 0xff46151a; badi = 0xffff9d97;
        } else {
            ac = 0xff000000 | l; aci = 0xffffffff; sf = mix(l, 4, 0xf9fafd); sf2 = mix(l, 11, 0xffffff); ln = mix(l, 12, 0xf0f1f6); ink = 0xff12131c; mut = 0xff555866;
            nt = 0xfffff1c2; nti = 0xff3f2e00; ok = 0xffdef5e7; oki = 0xff0a6332; bad = 0xfffde6e4; badi = 0xffa01b14;
        }
        if (reg == null) { reg = face(c, "400", Typeface.DEFAULT); bold = face(c, "600", Typeface.DEFAULT_BOLD); }
    }

    private static Typeface face(Context c, String w, Typeface def) {
        try {
            FontFamily a = new FontFamily.Builder(new Font.Builder(c.getAssets(), "fonts/anek-devanagari-devanagari-" + w + ".ttf").build()).build();
            FontFamily b = new FontFamily.Builder(new Font.Builder(c.getAssets(), "fonts/anek-devanagari-latin-" + w + ".ttf").build()).build();
            return new Typeface.CustomFallbackBuilder(a).addCustomFallback(b).setSystemFallback("sans-serif").build();
        } catch (Throwable e) { return def; }
    }

    static int dp(Context c, float v) { return Math.round(v * z * c.getResources().getDisplayMetrics().density); }

    static TextView text(Context c, String s, float size, int color, boolean b) {
        TextView t = new TextView(c);
        t.setText(s);
        t.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, size * z * c.getResources().getDisplayMetrics().density);   // आकार ऐप की अपनी सेटिंग से
        t.setTextColor(color);
        t.setTypeface(b ? bold : reg);
        t.setIncludeFontPadding(true);
        return t;
    }

    static TextView line(Context c, String s, float size, int color, boolean b) { TextView t = text(c, s, size, color, b); t.setSingleLine(true); t.setEllipsize(TextUtils.TruncateAt.END); return t; }

    static TextView chip(Context c, String s, int bg, int fg, float size, float h, View.OnClickListener go) {
        TextView t = text(c, s, size, fg, true);
        t.setGravity(Gravity.CENTER);
        t.setMinHeight(dp(c, h));
        t.setPadding(dp(c, 4), dp(c, 2), dp(c, 4), dp(c, 2));
        t.setLineSpacing(0, .9f);
        t.setBackground(new Up(c, bg, h >= 56 ? h / 2 : 16));
        press(t, go);
        return t;
    }

    /** नाम के नीचे बैच और हॉस्टल का निशान; न हो तो null। बुलाने वाला लॉक देखकर ही लगाए */
    static View tag(Context c, Who w, float size, int color) {
        if (w.batch.isEmpty() && !w.hostel) return null;
        LinearLayout r = row(c);
        if (!w.batch.isEmpty()) r.addView(line(c, w.batch, size, color, true), lp(-2, -2, 0));
        if (w.hostel) {
            TextView h = line(c, L.t("हॉस्टल", "Hostel"), size - 1, 0xffffffff, true);
            h.setBackground(round(0xff8a4b08, dp(c, 7)));
            h.setPadding(dp(c, 8), 0, dp(c, 8), 0);
            LinearLayout.LayoutParams q = lp(-2, -2, 0);
            if (!w.batch.isEmpty()) q.leftMargin = dp(c, 8);
            r.addView(h, q);
        }
        return r;
    }

    static void press(View v, View.OnClickListener go) {
        v.setOnClickListener(go);
        v.setOnTouchListener((x, e) -> {
            int a = e.getAction();
            if (a == MotionEvent.ACTION_DOWN) x.animate().scaleX(.95f).scaleY(.95f).alpha(.85f).setDuration(70).start();
            else if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_CANCEL) x.animate().scaleX(1).scaleY(1).alpha(1).setDuration(140).start();
            return false;
        });
    }

    static GradientDrawable round(int color, float r) { GradientDrawable g = new GradientDrawable(); g.setColor(color); g.setCornerRadius(r); return g; }

    static LinearLayout col(Context c) { LinearLayout l = new LinearLayout(c); l.setOrientation(LinearLayout.VERTICAL); return l; }
    static LinearLayout row(Context c) { LinearLayout l = new LinearLayout(c); l.setGravity(Gravity.CENTER_VERTICAL); return l; }
    static LinearLayout.LayoutParams lp(int w, int h, float wt) { return new LinearLayout.LayoutParams(w, h, wt); }

    /** n कॉलम की बराबर जाली */
    static LinearLayout grid(Context c, int n, float gap, View... vs) {
        LinearLayout g = col(c);
        for (int i = 0; i < vs.length; i += n) {
            LinearLayout r = new LinearLayout(c);
            for (int j = 0; j < n; j++) {
                LinearLayout.LayoutParams p = lp(0, i + j < vs.length ? ViewGroup.LayoutParams.MATCH_PARENT : 0, 1);      // ख़ाली ख़ाना पंक्ति को पूरे पर्दे जितना न खींचे
                if (j > 0) p.leftMargin = dp(c, gap);
                r.addView(i + j < vs.length ? vs[i + j] : new View(c), p);
            }
            LinearLayout.LayoutParams q = lp(-1, -2, 0);
            if (i > 0) q.topMargin = dp(c, gap);
            g.addView(r, q);
        }
        return g;
    }

    static void add(LinearLayout to, View v, float top) { LinearLayout.LayoutParams p = lp(-1, -2, 0); p.topMargin = dp(to.getContext(), top); to.addView(v, p); }

    /** नोट का बॉक्स: वहीं स्क्रॉल होता है, छूने पर पूरा पन्ना */
    static View note(Context c, String txt, float h, Runnable open) {
        LinearLayout b = new LinearLayout(c);
        b.setBackground(round(nt, dp(c, 18)));
        ScrollView s = new ScrollView(c);
        s.setScrollbarFadingEnabled(false);
        s.setVerticalScrollBarEnabled(true);
        TextView t = text(c, txt.isEmpty() ? L.t("छूकर लिखिए", "Tap to write") : txt, 16, nti, false);
        t.setPadding(dp(c, 12), dp(c, 7), dp(c, 6), dp(c, 7));
        t.setContentDescription(L.t("नोट: ", "Note: ") + txt);
        s.addView(t);
        b.addView(s, lp(0, dp(c, h), 1));
        if (open != null) {
            t.setOnClickListener(v -> open.run());
            Icon e = new Icon(c, Icon.EXPAND, nti);
            e.setContentDescription(L.t("नोट पूरे पन्ने पर", "Open note full page"));
            press(e, v -> open.run());
            b.addView(e, lp(dp(c, 44), dp(c, 46), 0));
        }
        return b;
    }

    static boolean locked(Context c) { KeyguardManager k = c.getSystemService(KeyguardManager.class); return k != null && k.isKeyguardLocked(); }

    static Intent main(Context c, String act, String num) {
        return new Intent(c, MainActivity.class).putExtra("act", act).putExtra("num", num).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
    }

    // ---------- उभरा गोल बटन: ऊपर रोशनी, नीचे मोटाई ----------
    static final class Up extends Drawable {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG), e = new Paint(Paint.ANTI_ALIAS_FLAG), l = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final int color;
        private final float r, d;
        Up(Context c, int color, float radius) {
            this.color = color;
            r = dp(c, radius);
            d = color >>> 24 < 255 ? 0 : dp(c, 2.5f);                 // काँच वाले बटन में मोटाई नहीं
            e.setColor(mix(color, 62, 0));
            l.setStyle(Paint.Style.STROKE);
            l.setStrokeWidth(dp(c, 1));
            l.setColor(0x2effffff);
        }
        @Override protected void onBoundsChange(android.graphics.Rect b) {
            p.setShader(null);
            p.setColor(color);
            int hi = d > 0 ? mix(color, 92, 0xffffff) : color & 0xffffff | Math.min(255, (color >>> 24) * 3 / 2) << 24, lo = d > 0 ? mix(color, 90, 0) : color & 0xffffff | (color >>> 24) * 3 / 4 << 24;
            if (color >>> 24 > 0) p.setShader(new LinearGradient(0, b.top, 0, b.bottom, new int[]{hi, color, lo}, new float[]{0, .55f, 1}, Shader.TileMode.CLAMP));      // ऊपर रोशनी, नीचे छाया: पन्ने वाले बटन जैसा
        }
        @Override public void draw(Canvas c) {
            android.graphics.Rect b = getBounds();
            float q = Math.min(r, b.height() / 2f), h = l.getStrokeWidth() / 2;
            if (d > 0) c.drawRoundRect(b.left, b.top + d, b.right, b.bottom, q, q, e);
            c.drawRoundRect(b.left, b.top, b.right, b.bottom - d, q, q, p);
            c.drawRoundRect(b.left + h, b.top + h, b.right - h, b.bottom - d - h, q - h, q - h, l);
        }
        @Override public void setAlpha(int a) { p.setAlpha(a); }
        @Override public void setColorFilter(ColorFilter f) { p.setColorFilter(f); }
        @Override public int getOpacity() { return PixelFormat.TRANSLUCENT; }
    }

    // ---------- चिह्न: पन्ने वाले ही आकार ----------
    static final String P_CAP = "M2 9l10 -5l10 5l-10 5zM6 11.5V17c3 2.5 9 2.5 12 0v-5.5M22 9v6", P_DUO = "M9 11a3.5 3.5 0 1 0 0 -7a3.5 3.5 0 0 0 0 7zM2.5 20c0 -3.5 2.8 -5.5 6.5 -5.5s6.500 2 6.500 5.500M16 4.500a3.500 3.500 0 0 1 0 6.200M18 14.800c2.200 .7 3.500 2.500 3.500 5.200",
            P_VAN = "M2 6h12v11H2zM14 10h4.500l3.500 3.500V17h-8zM6.500 20a2 2 0 1 0 0 -4a2 2 0 0 0 0 4zM17.500 20a2 2 0 1 0 0 -4a2 2 0 0 0 0 4z", P_LOCK = "M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 7 0v3", P_USER = "M12 12a4 4 0 1 0 0 -8a4 4 0 0 0 0 8zM4 21c0 -4 3.500 -6 8 -6s8 2 8 6",
            P_PEN = "M4 20l1 -5L16 4l4 4L9 19zM14 6l4 4", P_SAY = "M12 3a3 3 0 0 1 3 3v5a3 3 0 0 1 -6 0V6a3 3 0 0 1 3 -3zM6 11a6 6 0 0 0 12 0M12 17v4", P_OK = "M5 13l5 5L20 7", P_X = "M6 6l12 12M18 6L6 18", P_DN = "M6 9l6 6l6 -6", P_UPV = "M6 15l6 -6l6 6",
            P_MIC = "M12 3a3 3 0 0 1 3 3v5a3 3 0 0 1 -6 0V6a3 3 0 0 1 3 -3zM6 11a6 6 0 0 0 12 0M12 17v4M4 4l16 16", P_SPK = "M4 9v6h4l5 4V5L8 9zM16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11",
            P_PAD = "M6 5h.01M12 5h.01M18 5h.01M6 12h.01M12 12h.01M18 12h.01M6 19h.01M12 19h.01M18 19h.01", P_HOLD = "M8 5v14M16 5v14", P_PLAY = "M8 5l11 7l-11 7z", P_ADD = "M12 5v14M5 12h14", P_CAM = "M3 7h12v11H3zM15 11l6 -3v9l-6 -3",
            P_LEAD = "M4 4h16l-6 8v6l-4 3v-9z",
            P_NOTE = "M5 3h14v18l-4 -3H5zM9 8h6M9 12h6", P_BELL = "M12 7v5l3 2M12 21a9 9 0 1 0 0 -18a9 9 0 0 0 0 18z", P_GIFT = "M4 11h16v10H4zM3 7h18v4H3zM12 7v14M12 7c-5 0 -5 -5 -2 -4s2 4 2 4s0 -3 2 -4s3 4 -2 4", P_RS = "M7 4h11M7 9h11M7 4c8 0 8 9 0 9l8 8",
            P_MAP = "M12 21s7 -7 7 -12a7 7 0 0 0 -14 0c0 5 7 12 7 12zM12 11.5a2.5 2.5 0 1 0 0 -5a2.5 2.5 0 0 0 0 5z",
            F_CALL = "M6.6 10.8a15 15 0 0 0 6.6 6.6l2.2 -2.2c.3 -.3 .7 -.4 1 -.2c1.1 .4 2.3 .6 3.6 .6c.6 0 1 .4 1 1V20c0 .6 -.4 1 -1 1C10.6 21 3 13.4 3 4c0 -.6 .4 -1 1 -1h3.5c.6 0 1 .4 1 1c0 1.3 .2 2.5 .6 3.6c.1 .4 0 .8 -.2 1z",
            F_WA = "M12 2a10 10 0 0 0 -8.6 15L2 22l5.2 -1.4A10 10 0 1 0 12 2zM8.7 7.2c.3 0 .5 0 .7 .5l.8 1.9c.1 .3 0 .5 -.1 .7l-.7 .8c.8 1.5 2 2.6 3.6 3.4l.9 -1c.2 -.3 .5 -.3 .8 -.2l1.9 .9c.3 .2 .5 .3 .4 .7c-.2 1.3 -1.3 2 -2.4 2c-3.7 -.3 -7.4 -3.9 -7.7 -7.2c0 -1.3 .8 -2.4 1.8 -2.5z",
            F_TG = "M21.8 3.3L2.7 10.7c-.9 .4 -.9 1.6 .1 1.9l4.7 1.5l1.8 5.6c.3 .8 1.2 1 1.8 .4l2.6 -2.5l4.7 3.5c.7 .5 1.6 .1 1.8 -.7l3 -15.7c.2 -1 -.6 -1.7 -1.4 -1.4z",
            F_SMS = "M4 3h16a2 2 0 0 1 2 2v11a2 2 0 0 1 -2 2H9l-5 4v-4a2 2 0 0 1 -2 -2V5a2 2 0 0 1 2 -2z";

    static final class Pic extends Drawable {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Path path;
        private final float turn;
        private final int size;
        Pic(Context c, String d, float dps, int color, float turn) {
            Path q;
            try { q = androidx.core.graphics.PathParser.createPathFromPathData(d); } catch (RuntimeException e) { q = new Path(); }      // चिह्न बिगड़े तब भी बटन और नाम रहें
            path = q;
            path.setFillType(Path.FillType.EVEN_ODD);
            size = dp(c, dps);
            this.turn = turn;
            p.setColor(color);
            if (!d.equals(F_CALL) && !d.equals(F_TG) && !d.equals(F_SMS) && !d.equals(F_WA)) { p.setStyle(Paint.Style.STROKE); p.setStrokeWidth(2.3f); p.setStrokeCap(Paint.Cap.ROUND); p.setStrokeJoin(Paint.Join.ROUND); }
        }
        @Override public void draw(Canvas c) {
            android.graphics.Rect b = getBounds();
            c.save();
            c.translate(b.exactCenterX() - size / 2f, b.exactCenterY() - size / 2f);
            c.scale(size / 24f, size / 24f);
            c.rotate(turn, 12, 12);
            c.drawPath(path, p);
            c.restore();
        }
        @Override public int getIntrinsicWidth() { return size; }
        @Override public int getIntrinsicHeight() { return size; }
        @Override public void setAlpha(int a) { p.setAlpha(a); }
        @Override public void setColorFilter(ColorFilter f) { p.setColorFilter(f); }
        @Override public int getOpacity() { return PixelFormat.TRANSLUCENT; }
    }

    /** चिह्न ऊपर, नाम नीचे; round: कॉल के नियंत्रण जैसा गोल काँच */
    static LinearLayout tile(Context c, String d, String name, int bg, int fg, int label, float box, float fs, boolean round, View.OnClickListener go) {
        LinearLayout l = col(c);
        l.setGravity(Gravity.CENTER_HORIZONTAL);
        View i = new View(c);
        android.graphics.drawable.LayerDrawable y = new android.graphics.drawable.LayerDrawable(new Drawable[]{new Up(c, bg, round ? box / 2 : box * .34f), new Pic(c, d, box * .46f, fg, 0)});
        i.setBackground(y);
        l.addView(i, lp(dp(c, box), dp(c, box), 0));
        TextView t = text(c, name, fs, label, true);
        t.setGravity(Gravity.CENTER);
        t.setMaxLines(2);
        t.setLineSpacing(0, .9f);
        l.addView(t, lp(-1, -2, 0));
        press(l, go);
        return l;
    }

    /** उसी रंग की खिली हुई हल्की परत (गहरे रूप में गहरी), और उस पर पढ़ने लायक रंग: पन्ने के tn() जैसा */
    static int soft(int c) {
        if (aci != 0xffffffff) return mix(c, 48, 0x1a1d28);
        float[] v = new float[3];
        android.graphics.Color.colorToHSV(c, v);
        v[1] = .24f; v[2] = .97f;
        return android.graphics.Color.HSVToColor(v);
    }
    static int softInk(int c) { return aci != 0xffffffff ? mix(c, 18, 0xffffff) : mix(c, 76, 0); }

    /** छोटा बटन: चिह्न ऊपर, नाम नीचे, पूरा रंगा हुआ */
    static View pad(Context c, String d, String name, int bg, int fg, float fs, float h, View.OnClickListener go) {
        LinearLayout l = col(c);
        l.setGravity(Gravity.CENTER);
        l.setMinimumHeight(dp(c, h));
        l.setPadding(dp(c, 3), dp(c, 5), dp(c, 3), dp(c, 5));
        l.setBackground(new Up(c, bg, 16));
        View i = new View(c);
        i.setBackground(new Pic(c, d, 19, fg, 0));
        l.addView(i, lp(dp(c, 20), dp(c, 20), 0));
        TextView t = text(c, name, fs, fg, true);
        t.setGravity(Gravity.CENTER);
        t.setMaxLines(2);
        t.setLineSpacing(0, .85f);
        l.addView(t, lp(-1, -2, 0));
        press(l, go);
        return l;
    }

    /** चिह्न के साथ लंबा बटन (उठाएँ, काटें, कॉल काटें) */
    static View big(Context c, String d, float turn, String name, int bg, float size, float h, View.OnClickListener go) { return btn(c, d, turn, name, bg, 0xffffffff, size, h, h / 2, go); }
    static View btn(Context c, String d, String name, int bg, int fg, float size, float h, View.OnClickListener go) { return btn(c, d, 0, name, bg, fg, size, h, 16, go); }
    private static View btn(Context c, String d, float turn, String name, int bg, int fg, float size, float h, float r, View.OnClickListener go) {
        FrameLayout f = new FrameLayout(c);
        f.setBackground(new Up(c, bg, r));
        f.setPadding(dp(c, 12), 0, dp(c, 12), 0);
        f.setMinimumHeight(dp(c, h));
        TextView t = text(c, name, size, fg, true);
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setLineSpacing(0, .9f);
        t.setMaxLines(2);
        t.setCompoundDrawablesWithIntrinsicBounds(new Pic(c, d, size * 1.25f, fg, turn), null, null, null);
        t.setCompoundDrawablePadding(dp(c, 9));
        f.addView(t, fl(-2, -2, Gravity.CENTER));
        press(f, go);
        return f;
    }

    /** कॉल के पर्दे की पृष्ठभूमि: थीम के रंग की रोशनी, नीचे गहरा */
    static Drawable sky(Context c) {
        GradientDrawable a = new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, new int[]{full, 0xff07080e}), g = new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, new int[]{cg1, cg1 & 0xffffff});
        g.setGradientType(GradientDrawable.RADIAL_GRADIENT);
        g.setGradientCenter(.2f, 0);
        g.setGradientRadius(c.getResources().getDisplayMetrics().heightPixels * .55f);
        return new android.graphics.drawable.LayerDrawable(new Drawable[]{a, g});
    }

    // ---------- उँगली से खिसकाकर हटाना ----------
    static final class Slide extends FrameLayout {
        private final Runnable gone;
        private final boolean up;
        private final int slop;
        private float x0, y0;
        private int dir;                                                // 0 तय नहीं, 1 दाएँ-बाएँ, 2 ऊपर
        private boolean out;
        /** बाहरी कॉल की पट्टी: ऊपर-नीचे खींचने पर हटे नहीं, खिसके */
        interface Move { void by(float dy); void end(); }
        Move move;
        /** up: ऊपर खिसकाने पर भी हटे (छोटी पट्टी) */
        Slide(Context c, boolean up, Runnable gone) { super(c); this.up = up; this.gone = gone; slop = android.view.ViewConfiguration.get(c).getScaledTouchSlop(); }

        private boolean track(MotionEvent e) {
            float dx = e.getRawX() - x0, dy = e.getRawY() - y0;
            if (dir == 0 && Math.abs(dx) > slop && Math.abs(dx) > Math.abs(dy) * 1.2f) dir = 1;
            else if (dir == 0 && move != null && Math.abs(dy) > slop && Math.abs(dy) > Math.abs(dx)) dir = 3;
            else if (dir == 0 && up && dy < -slop && -dy > Math.abs(dx)) dir = 2;
            return dir != 0;
        }
        @Override public boolean onInterceptTouchEvent(MotionEvent e) {
            if (e.getActionMasked() == MotionEvent.ACTION_DOWN) { x0 = e.getRawX(); y0 = e.getRawY(); dir = 0; return out; }
            return e.getActionMasked() == MotionEvent.ACTION_MOVE && track(e);
        }
        @Override public boolean onTouchEvent(MotionEvent e) {
            if (out) return true;
            View v = getChildAt(0);
            int a = e.getActionMasked();
            if (a == MotionEvent.ACTION_DOWN) return true;               // दबी जगह onIntercept में दर्ज है
            if (dir == 3) {
                if (a == MotionEvent.ACTION_MOVE) move.by(e.getRawY() - y0);
                else if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_CANCEL) { dir = 0; move.end(); }
                return true;
            }
            float dx = e.getRawX() - x0, dy = Math.min(0, e.getRawY() - y0);
            if (a == MotionEvent.ACTION_MOVE && track(e)) {
                v.setTranslationX(dir == 1 ? dx : 0);
                v.setTranslationY(dir == 2 ? dy : 0);
                v.setAlpha(Math.max(.25f, 1 - Math.abs(dir == 1 ? dx / getWidth() : dy / getHeight())));
            } else if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_CANCEL) {
                boolean go = a == MotionEvent.ACTION_UP && (dir == 1 && Math.abs(dx) > getWidth() * .25f || dir == 2 && -dy > getHeight() * .4f);
                if (go) { out = true; v.animate().translationX(dir == 1 ? Math.signum(dx) * getWidth() : 0).translationY(dir == 2 ? -getHeight() : 0).alpha(0).setDuration(170).start(); postDelayed(gone, 180); }
                else if (dir != 0) v.animate().translationX(0).translationY(0).alpha(1).setDuration(170).start();
                dir = 0;
            }
            return true;
        }
    }

    // ---------- गोल कोनों वाली फ़ोटो या अक्षर ----------
    static final class Hex extends View {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG), t = new Paint(Paint.ANTI_ALIAS_FLAG), r = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Path path = new Path();
        private Bitmap bmp;
        private String ini = "";
        private int color;
        private final boolean ring;
        Hex(Context c, boolean ring) {
            super(c);
            this.ring = ring;
            t.setColor(0xffffffff);
            t.setTextAlign(Paint.Align.CENTER);
            t.setTypeface(bold);
            r.setStyle(Paint.Style.STROKE);
            r.setStrokeWidth(dp(c, 2));
            r.setColor(hi);
        }
        void set(Who w, boolean photo) { bmp = photo ? w.photo : null; ini = w.initial(); color = w.color(); p.setShader(null); setContentDescription(bmp != null ? L.t("छात्र की फ़ोटो", "Photo") : null); invalidate(); }
        @Override protected void onDraw(Canvas c) {
            float S = Math.min(getWidth(), getHeight()), s = ring ? S / 1.8f : S, x = (getWidth() - s) / 2, y = (getHeight() - s) / 2;
            if (ring) {
                float k = android.animation.ValueAnimator.areAnimatorsEnabled() ? (android.os.SystemClock.uptimeMillis() % 2400) / 2400f : .5f;
                for (int i = 0; i < 3; i++) { float q = (k + i / 3f) % 1f; r.setAlpha((int) (230 * (1 - q))); float k2 = s * (.5f + .38f * q), X = getWidth() / 2f, Y = getHeight() / 2f; c.drawRoundRect(X - k2, Y - k2, X + k2, Y + k2, k2 * .7f, k2 * .7f, r); }
                postInvalidateDelayed(33);
            }
            path.reset();
            path.addRoundRect(x, y, x + s, y + s, s * .34f, s * .34f, Path.Direction.CW);
            if (bmp != null) {
                BitmapShader b = new BitmapShader(bmp, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP);
                float f = Math.max(s / bmp.getWidth(), s / bmp.getHeight());
                Matrix m = new Matrix();
                m.setScale(f, f);
                m.postTranslate(x + (s - bmp.getWidth() * f) / 2, y + Math.min(0, (s - bmp.getHeight() * f) / 3));
                b.setLocalMatrix(m);
                p.setShader(b);
                p.setColor(0xffffffff);
                c.drawPath(path, p);
            } else {
                p.setShader(null);
                p.setColor(color);
                c.drawPath(path, p);
                p.setShader(new LinearGradient(0, y, 0, y + s, new int[]{0x55ffffff, 0x00ffffff, 0x00000000, 0x4d000000}, new float[]{0, .32f, .68f, 1}, Shader.TileMode.CLAMP));
                p.setColor(0xffffffff);
                c.drawPath(path, p);
                p.setShader(null);
                t.setTextSize(s * .42f);
                c.drawText(ini, x + s / 2, y + s / 2 - (t.ascent() + t.descent()) / 2, t);
            }
        }
    }

    // ---------- छोटे चिह्न ----------
    static final class Icon extends View {
        static final int EXPAND = 0, CLOSE = 1;
        private final int kind;
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        Icon(Context c, int kind, int color) { super(c); this.kind = kind; p.setColor(color); p.setStyle(Paint.Style.STROKE); p.setStrokeCap(Paint.Cap.ROUND); p.setStrokeWidth(dp(c, 2.2f)); }
        private void l(Canvas c, float... v) { float s = dp(getContext(), 22) / 24f, x = (getWidth() - 24 * s) / 2, y = (getHeight() - 24 * s) / 2; for (int i = 0; i + 3 < v.length; i += 2) c.drawLine(x + v[i] * s, y + v[i + 1] * s, x + v[i + 2] * s, y + v[i + 3] * s, p); }
        @Override protected void onDraw(Canvas c) {
            if (kind == EXPAND) { l(c, 14, 4, 20, 4, 20, 10); l(c, 20, 4, 13, 11); l(c, 10, 20, 4, 20, 4, 14); l(c, 4, 20, 11, 13); }
            else { l(c, 6, 6, 18, 18); l(c, 18, 6, 6, 18); }
        }
    }

    static FrameLayout.LayoutParams fl(int w, int h, int g) { return new FrameLayout.LayoutParams(w, h, g); }
}
