package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.graphics.Rect;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** एक जैसी दिखने वाली छोटी चीज़ें */
final class Ui {
    static final int INK = 0xFF1D1A33, SOFT = 0xFF625D7D, MAIN = 0xFF5B3DF5, PALE = 0xFFECE8FF, LINE = 0xFFDCD8EE, BG = 0xFFF5F4FB, WHITE = 0xFFFFFFFF, GREEN = 0xFF0E7241, RED = 0xFFB3261E,
        HINT = 0xFF716D8C, EDGE = 0xFFC9C3E6, RING = 0xFFDCD4FF, PALE_GREEN = 0xFFE3F5EA, AMBER = 0xFF8A5300, PALE_AMBER = 0xFFFFF3DC, PALE_RED = 0xFFFDECEA;

    static int dp(Context c, float v) { return Math.round(v * c.getResources().getDisplayMetrics().density); }
    static GradientDrawable box(Context c, int fill, int line, float r) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(fill); g.setCornerRadius(dp(c, r));
        if (line != 0) g.setStroke(dp(c, 1), line);
        return g;
    }
    static TextView text(Context c, CharSequence s, float sp, int color, boolean bold) {
        TextView t = new TextView(c);
        t.setText(s); t.setTextSize(sp); t.setTextColor(color); t.setLineSpacing(0, 1.12f);
        if (bold) t.setTypeface(Typeface.create("sans-serif-medium", Typeface.BOLD));
        return t;
    }
    static GradientDrawable glow(Context c, float r) {
        GradientDrawable g = new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{0xFF7253FF, 0xFF4B2CE0});
        g.setCornerRadius(dp(c, r));
        return g;
    }
    /** रंगीन पट्टी: बाईं ओर निशान, फिर बात */
    static TextView note(Context c, int icon, CharSequence s, int ink, int fill) {
        TextView t = text(c, s, 13.5f, ink, false);
        strip(t, icon, ink, fill, fill == WHITE ? LINE : 0);
        return t;
    }
    static void strip(TextView t, int icon, int ink, int fill, int line) {
        Context c = t.getContext();
        Drawable d = c.getDrawable(icon).mutate();
        d.setTint(ink); d.setBounds(0, 0, dp(c, 18), dp(c, 18));
        t.setCompoundDrawablesRelative(d, null, null, null); t.setCompoundDrawablePadding(dp(c, 8));
        t.setTextColor(ink); t.setGravity(Gravity.CENTER_VERTICAL); t.setBackground(box(c, fill, line, 12));
        t.setPadding(dp(c, 11), dp(c, 7), dp(c, 11), dp(c, 7));
    }
    /** हल्के गोल खाने में निशान */
    static ImageView badge(Context c, int icon, int ink, int fill, float size) {
        ImageView v = new ImageView(c);
        Drawable d = c.getDrawable(icon).mutate(); d.setTint(ink);
        int p = dp(c, size * .24f);
        v.setImageDrawable(d); v.setPadding(p, p, p, p); v.setBackground(box(c, fill, 0, size * .32f));
        v.setLayoutParams(lp(dp(c, size), dp(c, size), 0));
        return v;
    }
    static ImageView logo(Context c, float size) {
        ImageView v = new ImageView(c);
        v.setImageResource(R.mipmap.ic_launcher); v.setLayoutParams(lp(dp(c, size), dp(c, size), 0));
        return v;
    }
    /** पूरे पन्ने का ढाँचा (scroll + status/nav bar और कीबोर्ड की जगह); लौटा खाना ScrollView के अंदर है। */
    static LinearLayout page(Activity a) {
        LinearLayout page = col(a);
        int p = dp(a, 16);
        page.setPadding(p, dp(a, 12), p, dp(a, 24));
        page.setFocusableInTouchMode(true);   // पन्ना खुलते ही बॉक्स अपने-आप चुना न जाए
        ScrollView scroll = new ScrollView(a);
        scroll.addView(page);
        FrameLayout root = new FrameLayout(a);   // किनारे की जगह इस पर, ताकि कीबोर्ड खुलने पर scroll सच में छोटा हो
        root.setBackgroundColor(BG); root.addView(scroll, -1, -1);
        scroll.addOnLayoutChangeListener((v, l, t, r, b, ol, ot, or, ob) -> {
            if (b - t < ob - ot) v.post(() -> {   // पूरा बॉक्स दिखे, आधा नहीं
                View f = a.getCurrentFocus();
                if (f instanceof EditText) f.requestRectangleOnScreen(new Rect(0, -dp(a, 28), f.getWidth(), f.getHeight() + dp(a, 12)), true);
            });
        });
        root.setOnApplyWindowInsetsListener((v, i) -> {
            if (Build.VERSION.SDK_INT >= 30) {
                android.graphics.Insets s = i.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.ime() | WindowInsets.Type.displayCutout());
                v.setPadding(s.left, s.top, s.right, s.bottom);
            } else v.setPadding(0, i.getSystemWindowInsetTop(), 0, i.getSystemWindowInsetBottom());
            return i;
        });
        a.getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        a.setContentView(root);
        return page;
    }
    /** पन्ने का सफ़ेद खाना: ऊपर निशान और शीर्षक */
    static LinearLayout card(LinearLayout page, int icon, String head) {
        Context c = page.getContext();
        LinearLayout l = col(c), h = row(c);
        int p = dp(c, 16);
        l.setPadding(p, p, p, p); l.setBackground(box(c, WHITE, LINE, 18));
        h.addView(badge(c, icon, MAIN, PALE, 34));
        TextView t = text(c, head, 17, INK, true); t.setPadding(dp(c, 10), 0, 0, 0);
        if (Build.VERSION.SDK_INT >= 28) t.setAccessibilityHeading(true);
        h.addView(t, lp(0, -2, 1));
        l.addView(h); page.addView(l, fill(c, 12));
        return l;
    }
    static LinearLayout col(Context c) { LinearLayout l = new LinearLayout(c); l.setOrientation(LinearLayout.VERTICAL); return l; }
    static LinearLayout row(Context c) { LinearLayout l = new LinearLayout(c); l.setGravity(Gravity.CENTER_VERTICAL); return l; }
    static LinearLayout.LayoutParams lp(int w, int h, float weight) { return new LinearLayout.LayoutParams(w, h, weight); }
    static LinearLayout.LayoutParams fill(Context c, int top) { LinearLayout.LayoutParams p = lp(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 0); p.topMargin = dp(c, top); return p; }
    static LinearLayout.LayoutParams part(Context c, int left) { LinearLayout.LayoutParams p = lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1); p.leftMargin = dp(c, left); return p; }
    static void copy(Context c, String s) { c.getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("AI Writer", s)); }
    private Ui() {}
}
