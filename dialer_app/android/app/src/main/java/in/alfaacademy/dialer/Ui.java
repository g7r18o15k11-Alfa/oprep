package in.alfaacademy.dialer;

import android.app.KeyguardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapShader;
import android.graphics.Canvas;
import android.graphics.ColorFilter;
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

/** नमूने वाला रूप (थीम, कटे किनारों के बटन, षट्कोण फ़ोटो) सीधे Android में, बिना WebView के। */
final class Ui {
    static int ac, aci, sf, sf2, ln, ink, mut, full, full2, nt, nti, ok, oki, bad, badi, hi, hii = 0xff0b0d14;
    static float z = 1;
    static Typeface reg, bold, num;
    private static final int[][] TH = {{0x5b2bd9, 0xb9a2ff, 0x00d0b4}, {0x0063b0, 0x4fd8ff, 0xff5fa8}, {0xa83600, 0xffa366, 0xffcb1f}, {0x00604f, 0x3fe3ba, 0xc4ee4b}, {0xa81059, 0xff8fc0, 0xa594ff}, {0x7a1f5c, 0xf2a5d8, 0xeeb31b}};
    static final int GREEN = 0xff0b7a3e, RED = 0xffc5281f, WA = 0xff0f6b5c, SMS = 0xffa34a08, TG = 0xff1b6fa3, BLUE = 0xff3d4a8a, GOLD = 0xff8a5a00;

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
        full = mix(l, d == 1 ? 30 : 72, 0x05060a);
        if (d == 1) {
            ac = 0xff000000 | k; aci = 0xff0b0d14; sf = mix(k, 6, 0x0b0d14); sf2 = mix(k, 15, 0x10131c); ln = mix(k, 20, 0x171b26); ink = 0xfff3f4fa; mut = mix(k, 22, 0xb9bdcb);
            full2 = mix(l, 55, 0x141826); nt = 0xff3d3208; nti = 0xffffe99b; ok = 0xff0d3a25; oki = 0xff6ce8a4; bad = 0xff46151a; badi = 0xffff9d97;
        } else {
            ac = 0xff000000 | l; aci = 0xffffffff; sf = 0xffffffff; sf2 = mix(l, 8, 0xffffff); ln = mix(l, 16, 0xffffff); ink = 0xff12131c; mut = 0xff555866;
            full2 = mix(l, 82, 0xffffff); nt = 0xfffff1c2; nti = 0xff3f2e00; ok = 0xffdef5e7; oki = 0xff0a6332; bad = 0xfffde6e4; badi = 0xffa01b14;
        }
        if (reg == null) { reg = face(c, "400", Typeface.DEFAULT); bold = face(c, "600", Typeface.DEFAULT_BOLD); num = one(c, "fonts/rajdhani-latin-700.ttf", bold); }
    }

    private static Typeface face(Context c, String w, Typeface def) {
        try {
            FontFamily a = new FontFamily.Builder(new Font.Builder(c.getAssets(), "fonts/anek-devanagari-devanagari-" + w + ".ttf").build()).build();
            FontFamily b = new FontFamily.Builder(new Font.Builder(c.getAssets(), "fonts/anek-devanagari-latin-" + w + ".ttf").build()).build();
            return new Typeface.CustomFallbackBuilder(a).addCustomFallback(b).setSystemFallback("sans-serif").build();
        } catch (Throwable e) { return def; }
    }

    private static Typeface one(Context c, String f, Typeface def) {
        try { return new Typeface.CustomFallbackBuilder(new FontFamily.Builder(new Font.Builder(c.getAssets(), f).build()).build()).setSystemFallback("sans-serif").build(); } catch (Throwable e) { return def; }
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
        t.setBackground(new Cut(dp(c, 11), bg));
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
        v.setOnTouchListener((x, e) -> { x.setAlpha(e.getAction() == MotionEvent.ACTION_DOWN || e.getAction() == MotionEvent.ACTION_MOVE ? .7f : 1f); return false; });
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
                LinearLayout.LayoutParams p = lp(0, ViewGroup.LayoutParams.MATCH_PARENT, 1);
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
        b.setBackground(round(nt, dp(c, 12)));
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

    // ---------- कटे किनारों वाला बटन ----------
    static final class Cut extends Drawable {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Path path = new Path();
        private final float cut;
        Cut(float cut, int color) { this.cut = cut; p.setColor(color); }
        @Override protected void onBoundsChange(android.graphics.Rect b) {
            path.reset();
            path.moveTo(b.left, b.top);
            path.lineTo(b.right - cut, b.top);
            path.lineTo(b.right, b.top + cut);
            path.lineTo(b.right, b.bottom);
            path.lineTo(b.left + cut, b.bottom);
            path.lineTo(b.left, b.bottom - cut);
            path.close();
        }
        @Override public void draw(Canvas c) { c.drawPath(path, p); }
        @Override public void setAlpha(int a) { p.setAlpha(a); }
        @Override public void setColorFilter(ColorFilter f) { p.setColorFilter(f); }
        @Override public int getOpacity() { return PixelFormat.TRANSLUCENT; }
    }

    // ---------- षट्कोण फ़ोटो ----------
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
                for (int i = 0; i < 3; i++) { float q = (k + i / 3f) % 1f; r.setAlpha((int) (230 * (1 - q))); c.drawCircle(getWidth() / 2f, getHeight() / 2f, s * (.5f + .4f * q), r); }
                postInvalidateDelayed(33);
            }
            path.reset();
            path.moveTo(x + s * .25f, y + s * .03f); path.lineTo(x + s * .75f, y + s * .03f); path.lineTo(x + s, y + s * .5f); path.lineTo(x + s * .75f, y + s * .97f); path.lineTo(x + s * .25f, y + s * .97f); path.lineTo(x, y + s * .5f); path.close();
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
