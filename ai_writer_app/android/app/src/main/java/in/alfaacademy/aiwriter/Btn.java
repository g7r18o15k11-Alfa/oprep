package in.alfaacademy.aiwriter;

import android.animation.AnimatorSet;
import android.animation.ObjectAnimator;
import android.animation.StateListAnimator;
import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Canvas;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.text.Layout;
import android.view.Gravity;
import android.view.View;
import android.view.accessibility.AccessibilityNodeInfo;
import android.widget.TextView;

/** पूरे ऐप का एक ही बटन: निशान और नाम साथ-साथ बीच में, दबाने पर हल्का दबता है, बंद हो तो फीका। नया बटन हमेशा इसी से बने। */
final class Btn extends TextView {
    static final int MAIN = 0, SOFT = 1, LINE = 2, LINK = 3, OK = 4;   // मुख्य काम, साथ का काम, सूची का काम, पढ़ने की कड़ी, पूरा हुआ
    private Drawable icon;
    private int size, gap, tint;
    private float radius = 14;
    private boolean start;

    Btn(Context c, int icon, CharSequence s, int kind, Runnable r) {
        super(c);
        setTextSize(14.5f); setLineSpacing(0, 1.12f); setTypeface(Typeface.create("sans-serif-medium", Typeface.BOLD));
        setGravity(Gravity.CENTER); setMinHeight(Ui.dp(c, 48));
        size = Ui.dp(c, 18);
        look(icon, s, kind);
        setOnClickListener(v -> r.run());
        StateListAnimator a = new StateListAnimator();
        a.addState(new int[]{android.R.attr.state_pressed}, scale(.97f, 70));
        a.addState(new int[]{}, scale(1, 120));
        setStateListAnimator(a);
        setAccessibilityDelegate(new View.AccessibilityDelegate() {
            @Override public void onInitializeAccessibilityNodeInfo(View v, AccessibilityNodeInfo i) { super.onInitializeAccessibilityNodeInfo(v, i); i.setClassName("android.widget.Button"); }
        });
    }
    private AnimatorSet scale(float f, int ms) {
        AnimatorSet s = new AnimatorSet();
        s.playTogether(ObjectAnimator.ofFloat(this, View.SCALE_X, f), ObjectAnimator.ofFloat(this, View.SCALE_Y, f));
        s.setDuration(ms);
        return s;
    }

    /** रूप, निशान और नाम एक साथ बदलना; icon = 0 यानी बिना निशान */
    Btn look(int res, CharSequence s, int kind) {
        Context c = getContext();
        int ink = kind == MAIN ? Ui.WHITE : kind == LINE ? Ui.INK : kind == OK ? Ui.GREEN : Ui.MAIN;
        icon = res == 0 ? null : c.getDrawable(res).mutate();
        setText(s); setTextColor(ink); tint(kind == LINE ? Ui.MAIN : ink);
        GradientDrawable g = kind == MAIN ? Ui.glow(c, radius) : Ui.box(c, kind == SOFT ? Ui.PALE : kind == OK ? Ui.PALE_GREEN : kind == LINE ? Ui.WHITE : 0, kind == LINE ? Ui.LINE : 0, radius);
        setBackground(new RippleDrawable(ColorStateList.valueOf(kind == MAIN ? 0x40FFFFFF : 0x245B3DF5), g, Ui.box(c, Ui.WHITE, 0, radius)));
        setElevation(kind == MAIN ? Ui.dp(c, 2) : 0);
        pad(10);
        return this;
    }
    Btn tint(int color) { tint = color; if (icon != null) icon.setTint(color); return this; }
    Btn say(CharSequence s) { setContentDescription(s); return this; }
    /** एक पंक्ति का पतला बटन: भाषा, "वापस" जैसे */
    Btn slim(float height, float sp) { setMinHeight(Ui.dp(getContext(), height)); setTextSize(sp); size = Ui.dp(getContext(), sp + 2); pad(12); return this; }
    Btn round(float r) {
        radius = r;
        RippleDrawable b = (RippleDrawable) getBackground();
        for (int i = 0; i < b.getNumberOfLayers(); i++) ((GradientDrawable) b.getDrawable(i)).setCornerRadius(Ui.dp(getContext(), r));
        return this;
    }
    /** तंग खाने में, या फ़ोन के बड़े अक्षरों पर, नाम कटे नहीं बल्कि थोड़ा छोटा हो */
    Btn fit() { setMaxLines(1); setAutoSizeTextTypeUniformWithConfiguration(9, Math.max(10, Math.round(getTextSize() / getResources().getDisplayMetrics().scaledDensity)), 1, android.util.TypedValue.COMPLEX_UNIT_SP); pad(6); return this; }
    Btn tall() { setMinHeight(Ui.dp(getContext(), 68)); return this; }
    Btn wide() { pad(18); return this; }
    Btn left() { start = true; setGravity(Gravity.CENTER_VERTICAL | Gravity.START); pad(0); return this; }

    private void pad(int side) {
        int p = Ui.dp(getContext(), side), v = Ui.dp(getContext(), 6);
        gap = icon == null || getText().length() == 0 ? 0 : Ui.dp(getContext(), 6);
        setPadding(p + (gap > 0 ? size + gap : 0), v, p, v);
    }
    @Override public void setEnabled(boolean on) { super.setEnabled(on); setAlpha(on ? 1 : .42f); }

    @Override protected void onDraw(Canvas c) {
        super.onDraw(c);
        if (icon == null) return;
        int x;
        if (gap == 0) x = (getWidth() - size) / 2;
        else if (start) x = getPaddingLeft() - gap - size;
        else {
            Layout l = getLayout();
            float w = 0;
            for (int i = 0; l != null && i < l.getLineCount(); i++) w = Math.max(w, l.getLineWidth(i));
            x = Math.round(getPaddingLeft() + (getWidth() - getPaddingLeft() - getPaddingRight() - w) / 2) - gap - size;
        }
        int y = (getHeight() - size) / 2;
        icon.setBounds(x, y, x + size, y + size);
        icon.draw(c);
    }
}
