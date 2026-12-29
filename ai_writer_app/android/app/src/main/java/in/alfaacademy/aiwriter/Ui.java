package in.alfaacademy.aiwriter;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

/** एक जैसी दिखने वाली छोटी चीज़ें */
final class Ui {
    static final int INK = 0xFF1D1A33, SOFT = 0xFF625D7D, MAIN = 0xFF5B3DF5, PALE = 0xFFECE8FF, LINE = 0xFFDCD8EE, BG = 0xFFF5F4FB, WHITE = 0xFFFFFFFF, GREEN = 0xFF11804A, RED = 0xFFB3261E;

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
    static TextView button(Context c, CharSequence s, boolean main, Runnable r) {
        TextView t = text(c, s, 14.5f, main ? WHITE : MAIN, true);
        t.setGravity(Gravity.CENTER); t.setMinHeight(dp(c, 46)); t.setPadding(dp(c, 10), dp(c, 6), dp(c, 10), dp(c, 6));
        t.setBackground(new RippleDrawable(ColorStateList.valueOf(0x33000000), box(c, main ? MAIN : PALE, 0, 12), null));
        t.setClickable(true); t.setFocusable(true);
        t.setAccessibilityDelegate(new View.AccessibilityDelegate() {
            @Override public void onInitializeAccessibilityNodeInfo(View v, android.view.accessibility.AccessibilityNodeInfo i) { super.onInitializeAccessibilityNodeInfo(v, i); i.setClassName("android.widget.Button"); }
        });
        t.setOnClickListener(v -> r.run());
        return t;
    }
    static LinearLayout col(Context c) { LinearLayout l = new LinearLayout(c); l.setOrientation(LinearLayout.VERTICAL); return l; }
    static LinearLayout row(Context c) { LinearLayout l = new LinearLayout(c); l.setGravity(Gravity.CENTER_VERTICAL); return l; }
    static LinearLayout.LayoutParams lp(int w, int h, float weight) { return new LinearLayout.LayoutParams(w, h, weight); }
    static LinearLayout.LayoutParams fill(Context c, int top) { LinearLayout.LayoutParams p = lp(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 0); p.topMargin = dp(c, top); return p; }
    static LinearLayout.LayoutParams part(Context c, int left) { LinearLayout.LayoutParams p = lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1); p.leftMargin = dp(c, left); return p; }
    static void copy(Context c, String s) { c.getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("AI Writer", s)); }
    private Ui() {}
}
