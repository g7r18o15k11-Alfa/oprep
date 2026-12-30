package in.alfaacademy.aiwriter;

import android.content.Intent;
import android.content.res.Configuration;
import android.inputmethodservice.InputMethodService;
import android.os.Build;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowInsets;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.ExtractedText;
import android.view.inputmethod.ExtractedTextRequest;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputMethodManager;
import android.widget.FrameLayout;

/** कीबोर्ड वाला रूप। Android इसे ख़ुद चलाता है: Recent से ऐप हटाने या बैटरी-सेवर से यह बंद नहीं होता। */
public class WriterIme extends InputMethodService implements Panel.Host {
    private static final int MAX = 20000;
    private Panel panel;
    private String field = "";

    @Override public View onCreateInputView() {
        boolean wide = getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE;
        panel = new Panel(this, this, wide ? 150 : 270);
        int bottom = panel.getPaddingBottom();
        panel.setOnApplyWindowInsetsListener((v, i) -> {
            int b = Build.VERSION.SDK_INT >= 30 ? i.getInsets(WindowInsets.Type.navigationBars()).bottom : i.getSystemWindowInsetBottom();
            v.setPadding(v.getPaddingLeft(), v.getPaddingTop(), v.getPaddingRight(), bottom + b);
            return i;
        });
        field = "";
        FrameLayout all = new FrameLayout(this);
        all.addView(panel, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        return all;
    }

    /** खिड़की पूरी ऊँचाई की, पैनल उसके नीचे (Gboard भी ऐसा ही है)। छोटी खिड़की को Android 15, Gboard से आते समय, कभी-कभी स्क्रीन के ऊपर बना देता है और बटन नहीं दबते ("ALFA बोलो" की जाँच में मिला)। */
    private void tall() {
        Window w = getWindow() == null ? null : getWindow().getWindow();
        if (w == null) return;
        if (w.getAttributes().height != -1) w.setLayout(-1, -1);
        View a = w.findViewById(android.R.id.inputArea);
        if (a == null || panel == null || panel.getParent() == null) return;
        full(a); full((View) panel.getParent());
    }
    private static void full(View v) {
        ViewGroup.LayoutParams p = v.getLayoutParams();
        if (p != null && p.height != -1) { p.height = -1; v.setLayoutParams(p); }
    }
    @Override public void setInputView(View v) { super.setInputView(v); tall(); }
    @Override public void updateFullscreenMode() { super.updateFullscreenMode(); tall(); }
    @Override public void onComputeInsets(Insets o) {
        super.onComputeInsets(o);
        if (panel == null || !panel.isShown() || panel.getHeight() == 0) return;
        int[] at = new int[2];
        panel.getLocationInWindow(at);
        o.contentTopInsets = o.visibleTopInsets = at[1];          // ऊपर की ख़ाली जगह ऐप की ही रहे: दिखे भी, छुए भी
        o.touchableInsets = Insets.TOUCHABLE_INSETS_REGION;
        o.touchableRegion.set(0, at[1], panel.getWidth(), at[1] + panel.getHeight());
    }

    @Override public boolean onEvaluateFullscreenMode() { return false; }

    @Override public void onStartInputView(EditorInfo e, boolean again) {
        super.onStartInputView(e, again);
        String f = e.packageName + "|" + e.fieldId + "|" + e.inputType;
        if (panel != null && !f.equals(field)) panel.open();   // उसी बॉक्स पर लौटे तो बना हुआ जवाब बना रहे
        field = f;
        panel.requestApplyInsets();
    }

    private boolean secret() {
        EditorInfo e = getCurrentInputEditorInfo();
        if (e == null) return true;
        int k = e.inputType & InputType.TYPE_MASK_CLASS, v = e.inputType & InputType.TYPE_MASK_VARIATION;
        return k == InputType.TYPE_CLASS_TEXT && (v == InputType.TYPE_TEXT_VARIATION_PASSWORD || v == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD || v == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD)
            || k == InputType.TYPE_CLASS_NUMBER && v == InputType.TYPE_NUMBER_VARIATION_PASSWORD;
    }

    private ExtractedText all(InputConnection c) {
        ExtractedTextRequest r = new ExtractedTextRequest();
        r.hintMaxChars = MAX; r.hintMaxLines = 2000;
        ExtractedText t = c.getExtractedText(r, 0);
        return t == null || t.text == null || t.partialStartOffset >= 0 ? null : t;
    }

    @Override public String read() {
        if (secret()) return null;
        InputConnection c = getCurrentInputConnection();
        if (c == null) return "";
        CharSequence s = c.getSelectedText(0);
        if (s != null && s.length() > 0) return s.toString();
        ExtractedText t = all(c);
        if (t != null) return t.text.toString();
        CharSequence a = c.getTextBeforeCursor(MAX, 0), b = c.getTextAfterCursor(MAX, 0);
        return (a == null ? "" : a.toString()) + (b == null ? "" : b);
    }

    @Override public boolean put(String from, String to) {
        InputConnection c = getCurrentInputConnection();
        if (c == null || secret() || !from.equals(read())) return false;
        c.beginBatchEdit();
        try {
            c.finishComposingText();
            CharSequence s = c.getSelectedText(0);
            if (s == null || s.length() == 0) {
                ExtractedText t = all(c);
                if (t != null) c.setSelection(t.startOffset, t.startOffset + t.text.length());
                else {
                    CharSequence a = c.getTextBeforeCursor(MAX, 0), b = c.getTextAfterCursor(MAX, 0);
                    c.deleteSurroundingText(a == null ? 0 : a.length(), b == null ? 0 : b.length());
                }
            }
            return c.commitText(to, 1);
        } finally { c.endBatchEdit(); }
    }

    @Override public boolean canPut() { return true; }

    @Override public void back() {
        boolean ok = Build.VERSION.SDK_INT >= 28 && switchToPreviousInputMethod();
        if (!ok) getSystemService(InputMethodManager.class).showInputMethodPicker();
    }

    @Override public void app(boolean pay) {
        requestHideSelf(0);
        startActivity(new Intent(this, MainActivity.class).putExtra("pay", pay).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
    }
}
