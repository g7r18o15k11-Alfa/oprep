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
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.FrameLayout;

/** कीबोर्ड वाला रूप: Writer और Mic, एक बार में एक। Android इसे ख़ुद चलाता है: Recent से ऐप हटाने या बैटरी-सेवर से यह बंद नहीं होता। */
public class WriterIme extends InputMethodService implements Panel.Host {
    private static final int MAX = 20000;
    static WriterIme live;                 // चलता हुआ कीबोर्ड; तैरता बटन इसी से पूछता है
    private Panel panel;
    private Mic mic;
    private boolean talk;                  // true = Mic वाला पैनल
    private String field = "";

    @Override public void onCreate() { super.onCreate(); live = this; Bub.t("ime create"); mic = new Mic(this); Bub.ensure(this); }
    @Override public void onDestroy() { Bub.t("ime destroy"); if (live == this) live = null; mic.over(); Bub.shade(false); super.onDestroy(); }

    @Override public View onCreateInputView() {
        boolean wide = getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE;
        panel = new Panel(this, this, wide ? 150 : 270);
        mic.pad = new Pad(this, mic, wide);
        field = "";
        FrameLayout all = new FrameLayout(this);
        for (View p : new View[]{panel, mic.pad}) {
            int bottom = p.getPaddingBottom();
            p.setOnApplyWindowInsetsListener((v, i) -> {
                int b = Build.VERSION.SDK_INT >= 30 ? i.getInsets(WindowInsets.Type.navigationBars()).bottom : i.getSystemWindowInsetBottom();
                v.setPadding(v.getPaddingLeft(), v.getPaddingTop(), v.getPaddingRight(), bottom + b);
                return i;
            });
            all.addView(p, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        }
        show();
        return all;
    }
    private void show() { panel.setVisibility(talk ? View.GONE : View.VISIBLE); mic.pad.setVisibility(talk ? View.VISIBLE : View.GONE); }
    private View now() { return talk ? mic.pad : panel; }
    /** Writer | Mic: ऊपर के टैब से या तैरते बटन से */
    void mode(boolean m) {
        Bub.t("mode " + m + " panel=" + (panel != null));
        boolean same = talk == m;
        talk = m;
        if (panel == null) return;
        show(); now().requestApplyInsets();
        if (m) mic.view(true); else if (!same) panel.open();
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
        View p = panel == null ? null : now();
        if (p == null || !p.isShown() || p.getHeight() == 0) return;
        int[] at = new int[2];
        p.getLocationInWindow(at);
        o.contentTopInsets = o.visibleTopInsets = at[1];          // ऊपर की ख़ाली जगह ऐप की ही रहे: दिखे भी, छुए भी
        o.touchableInsets = Insets.TOUCHABLE_INSETS_REGION;
        o.touchableRegion.set(0, at[1], p.getWidth(), at[1] + p.getHeight());
    }

    @Override public boolean onEvaluateFullscreenMode() { return false; }

    @Override public void onStartInput(EditorInfo e, boolean again) {
        super.onStartInput(e, again);
        Bub.t("startInput type=" + e.inputType + " " + e.packageName + " again=" + again);
        if (!again) mic.input();
        if (Bub.wants() && e.inputType != InputType.TYPE_NULL) Api.UI.postDelayed(this::rise, 200);
    }
    /** तैरते बटन से चुनने पर Android कभी-कभी कीबोर्ड बदलता है पर दिखाता नहीं; तब ख़ुद सामने आना */
    void rise() { if (live == this && Bub.wants() && !isInputViewShown() && Build.VERSION.SDK_INT >= 28) requestShowSelf(0); }
    /** बिना प्रकार वाला "बॉक्स": अक्सर तैरते बटन की अदृश्य खिड़की या home screen, जो पल भर में असली बॉक्स को जगह देती है। वही टिका रहे (जैसे टर्मिनल ऐप) तभी चुना काम यहीं खुले। */
    private void late() {
        EditorInfo e = getCurrentInputEditorInfo();
        if (live == this && isInputViewShown() && e != null && !boxed() && e.fieldId > 0 && !getPackageName().equals(e.packageName) && Bub.wants()) mode(Bub.take().equals("mic"));
    }
    boolean boxed() { EditorInfo e = getCurrentInputEditorInfo(); return e != null && e.inputType != InputType.TYPE_NULL; }

    @Override public void onStartInputView(EditorInfo e, boolean again) {
        super.onStartInputView(e, again);
        Bub.t("startView type=" + e.inputType + " " + e.packageName + " again=" + again + " boxed=" + boxed() + " talk=" + talk);
        Bub.shade(true);
        String want = boxed() ? Bub.take() : null;
        if (!boxed() && Bub.wants()) Api.UI.postDelayed(this::late, 900);
        String f = e.packageName + "|" + e.fieldId + "|" + e.inputType;
        if (panel != null && !f.equals(field)) panel.open();   // उसी बॉक्स पर लौटे तो बना हुआ जवाब बना रहे
        field = f;
        if (want != null) mode(want.equals("mic")); else if (talk) mic.view(false);
        now().requestApplyInsets();
    }
    @Override public void onFinishInputView(boolean done) { Bub.t("finishView " + done); super.onFinishInputView(done); mic.gone(); Bub.shade(false); }

    boolean secret() {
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

    /** पिछला कीबोर्ड; Android को वह याद न हो तो चालू कीबोर्डों में से Gboard या पहला लिखने वाला; वह भी न हो तभी सूची */
    @Override public void back() {
        if (Build.VERSION.SDK_INT >= 28 && switchToPreviousInputMethod()) return;
        InputMethodManager m = getSystemService(InputMethodManager.class); String id = null;
        for (InputMethodInfo i : m.getEnabledInputMethodList()) {
            boolean types = i.getSubtypeCount() == 0;
            for (int k = 0; k < i.getSubtypeCount(); k++) types |= "keyboard".equals(i.getSubtypeAt(k).getMode());
            if (types && !i.getPackageName().equals(getPackageName()) && (id == null || i.getPackageName().equals("com.google.android.inputmethod.latin"))) id = i.getId();
        }
        if (id == null) m.showInputMethodPicker(); else switchInputMethod(id);
    }

    @Override public Runnable tabs() { return () -> mode(true); }

    @Override public void app(String page) {
        requestHideSelf(0);
        startActivity((page.equals("mic") ? new Intent(this, MicActivity.class) : new Intent(this, MainActivity.class).putExtra("pay", page.equals("pay"))).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
    }
}
