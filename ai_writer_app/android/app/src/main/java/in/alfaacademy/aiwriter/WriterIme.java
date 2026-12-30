package in.alfaacademy.aiwriter;

import android.content.Intent;
import android.content.res.Configuration;
import android.inputmethodservice.InputMethodService;
import android.os.Build;
import android.text.InputType;
import android.view.View;
import android.view.WindowInsets;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.ExtractedText;
import android.view.inputmethod.ExtractedTextRequest;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputMethodManager;

/** कीबोर्ड वाला रूप। Android इसे ख़ुद चलाता है: Recent से ऐप हटाने या बैटरी-सेवर से यह बंद नहीं होता। */
public class WriterIme extends InputMethodService implements Panel.Host {
    private static final int MAX = 20000;
    private Panel panel;
    private String field = "";

    @Override public View onCreateInputView() {
        boolean wide = getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE;
        panel = new Panel(this, this, wide ? 150 : 296);
        int bottom = panel.getPaddingBottom();
        panel.setOnApplyWindowInsetsListener((v, i) -> {
            int b = Build.VERSION.SDK_INT >= 30 ? i.getInsets(WindowInsets.Type.navigationBars()).bottom : i.getSystemWindowInsetBottom();
            v.setPadding(v.getPaddingLeft(), v.getPaddingTop(), v.getPaddingRight(), bottom + b);
            return i;
        });
        field = "";
        View d = getWindow().getWindow().getDecorView();   // नीचे के सिस्टम-निशान गहरे, ताकि हल्के रंग पर दिखें
        d.setSystemUiVisibility(d.getSystemUiVisibility() | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        getWindow().getWindow().setNavigationBarColor(Ui.BG);
        return panel;
    }

    @Override public boolean onEvaluateFullscreenMode() { return false; }

    @Override public void onStartInputView(EditorInfo e, boolean again) {
        super.onStartInputView(e, again);
        String f = e.packageName + "|" + e.fieldId + "|" + e.inputType;
        if (panel != null && !f.equals(field)) panel.open();   // उसी बॉक्स पर लौटे तो बना हुआ जवाब बना रहे
        field = f;
        panel.requestApplyInsets();
    }

    @Override public void onUpdateSelection(int a, int b, int c, int d, int e, int f) { super.onUpdateSelection(a, b, c, d, e, f); if (panel != null) panel.typed(); }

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
    @Override public boolean typing() { return true; }

    @Override public void back() {
        boolean ok = Build.VERSION.SDK_INT >= 28 && switchToPreviousInputMethod();
        if (!ok) getSystemService(InputMethodManager.class).showInputMethodPicker();
    }

    @Override public void app(boolean pay) {
        requestHideSelf(0);
        startActivity(new Intent(this, MainActivity.class).putExtra("pay", pay).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
    }
}
