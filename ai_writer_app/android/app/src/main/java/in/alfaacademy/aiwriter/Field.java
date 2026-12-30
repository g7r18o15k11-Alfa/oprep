package in.alfaacademy.aiwriter;

import android.content.Context;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.LayerDrawable;
import android.graphics.drawable.StateListDrawable;
import android.text.Editable;
import android.text.InputFilter;
import android.text.InputType;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

/** लिखने का बॉक्स: ऊपर नाम, लिखते समय चमकता किनारा, नीचे गिनती और "साफ़ करें" (ग़लती से दबे तो वापस भी)। */
final class Field extends LinearLayout {
    final EditText edit;
    private final TextView count;
    private final Btn clear;
    private final int max;
    private String old;
    private boolean mine, undo;
    Runnable changed = () -> {};

    Field(Context c, String name, String hint, int lines, int max) {
        super(c);
        this.max = max;
        setOrientation(VERTICAL);
        TextView label = Ui.text(c, name, 13.5f, Ui.INK, true);
        addView(label);
        edit = new EditText(c);
        label.setOnClickListener(v -> { edit.requestFocus(); c.getSystemService(android.view.inputmethod.InputMethodManager.class).showSoftInput(edit, 0); });
        edit.setContentDescription(name); edit.setHint(hint);
        edit.setTextSize(16); edit.setLineSpacing(0, 1.18f); edit.setTextColor(Ui.INK); edit.setHintTextColor(Ui.HINT);
        edit.setMinLines(lines); edit.setMaxLines(7); edit.setGravity(Gravity.TOP);
        edit.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        edit.setFilters(new InputFilter[]{new InputFilter.LengthFilter(max)});
        StateListDrawable s = new StateListDrawable();
        s.addState(new int[]{android.R.attr.state_focused}, ring(c, Ui.RING, Ui.WHITE, Ui.MAIN));
        s.addState(new int[]{}, ring(c, 0, Ui.BG, Ui.EDGE));
        s.setEnterFadeDuration(120); s.setExitFadeDuration(120);
        edit.setBackground(s);
        int p = Ui.dp(c, 15); edit.setPadding(p, p, p, p);          // background के बाद: वरना उसका padding लग जाता है
        edit.setOnTouchListener((v, e) -> {                          // लंबा पाठ बॉक्स के अंदर ही सरके, पूरा पन्ना नहीं
            if (v.hasFocus() && (v.canScrollVertically(1) || v.canScrollVertically(-1))) v.getParent().requestDisallowInterceptTouchEvent(e.getActionMasked() != MotionEvent.ACTION_UP && e.getActionMasked() != MotionEvent.ACTION_CANCEL);
            return false;
        });
        LayoutParams lp = Ui.fill(c, 3); lp.leftMargin = lp.rightMargin = -Ui.dp(c, 3);   // चमक के 3dp बाहर, ताकि किनारा बाक़ी चीज़ों की सीध में रहे
        addView(edit, lp);
        LinearLayout foot = Ui.row(c);
        foot.setMinimumHeight(Ui.dp(c, 40));
        count = Ui.text(c, "", 12.5f, Ui.SOFT, false);
        foot.addView(count, Ui.lp(0, -2, 1));
        clear = new Btn(c, R.drawable.i_erase, "साफ़ करें", Btn.LINK, this::wipe).slim(40, 13);
        foot.addView(clear);
        addView(foot, Ui.fill(c, 0));
        edit.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence t, int a, int b, int d) {}
            @Override public void onTextChanged(CharSequence t, int a, int b, int d) {}
            @Override public void afterTextChanged(Editable t) { if (!mine) old = null; paint(); changed.run(); }
        });
        paint();
    }

    private static Drawable ring(Context c, int glow, int fill, int line) {
        android.graphics.drawable.GradientDrawable in = Ui.box(c, fill, 0, 14);
        in.setStroke(Ui.dp(c, 1.5f), line);
        LayerDrawable l = new LayerDrawable(new Drawable[]{Ui.box(c, glow, 0, 17), in});
        int d = Ui.dp(c, 3); l.setLayerInset(1, d, d, d, d);
        return l;
    }

    String text() { return edit.getText().toString(); }

    private void wipe() {
        String back = old, now = text();
        mine = true;
        old = back == null ? now : null;
        edit.setText(back == null ? "" : back);
        edit.setSelection(edit.length());
        mine = false;
        paint();
    }
    private void paint() {
        int n = edit.length();
        count.setText(n >= max ? "सीमा पूरी: " + n + "/" + max + " अक्षर" : n + "/" + max + " अक्षर");
        count.setTextColor(n >= max ? Ui.RED : Ui.SOFT);
        clear.setVisibility(n > 0 || old != null ? View.VISIBLE : View.INVISIBLE);
        if (undo == (old != null)) return;
        undo = old != null;
        clear.look(undo ? R.drawable.i_undo : R.drawable.i_erase, undo ? "मिटा पाठ लौटाएँ" : "साफ़ करें", Btn.LINK);
    }
}
