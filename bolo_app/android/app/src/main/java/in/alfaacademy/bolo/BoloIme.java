package in.alfaacademy.bolo;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.inputmethodservice.InputMethodService;
import android.os.Build;
import android.os.SystemClock;
import android.text.InputType;
import android.view.HapticFeedbackConstants;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowInsets;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.FrameLayout;

/** बोलने वाला कीबोर्ड: आया → सुना → साफ़ पाठ बॉक्स में → पिछला कीबोर्ड वापस। पैनल छिपते ही माइक बंद। */
public class BoloIme extends InputMethodService {
    enum At { IDLE, REC, WAIT, DONE, ASK, FAIL }      // ASK = पाठ तैयार है, पर बॉक्स बदल गया
    At at = At.IDLE;
    String err = "", text = "", which = P.OWN;        // which: इसी बार की चाबी; पैनल दोबारा खुलने पर तय वाली
    boolean raw, silenced, spoke, unsure; private boolean homing; double sec, level;
    Rec.Clip clip;                                     // न लिखी जा सकी आवाज़, केवल RAM में; लिखते ही या 10 मिनट में ख़त्म
    private Pad pad; private Rec rec; private int turn, field, sentTo; private boolean first = true, shown; private long born; private String put = "";
    private final android.os.Handler ui = new android.os.Handler(android.os.Looper.getMainLooper());

    @Override public void onCreate() { super.onCreate(); born = SystemClock.elapsedRealtime(); which = P.get(this, "which", P.OWN); }

    @Override public View onCreateInputView() {
        pad = new Pad(this, getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE);
        int bottom = pad.getPaddingBottom();
        pad.setOnApplyWindowInsetsListener((v, i) -> {
            int b = Build.VERSION.SDK_INT >= 30 ? i.getInsets(WindowInsets.Type.navigationBars()).bottom : i.getSystemWindowInsetBottom();
            v.setPadding(v.getPaddingLeft(), v.getPaddingTop(), v.getPaddingRight(), bottom + b);
            return i;
        });
        FrameLayout all = new FrameLayout(this); all.addView(pad, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        return all;
    }
    /** खिड़की पूरी ऊँचाई की, पैनल उसके नीचे (Gboard भी ऐसा ही है)। छोटी खिड़की पर Android 15, Gboard से आते समय, पैनल को कभी-कभी स्क्रीन के ऊपर बना देता था और बटन दबते नहीं थे। */
    private void tall() {
        Window w = getWindow() == null ? null : getWindow().getWindow(); if (w == null) return;
        if (w.getAttributes().height != -1) w.setLayout(-1, -1);
        View a = w.findViewById(android.R.id.inputArea); if (a == null || pad == null || pad.getParent() == null) return;
        ViewGroup.LayoutParams p = a.getLayoutParams(), q = ((View) pad.getParent()).getLayoutParams();
        if (p != null && p.height != -1) { p.height = -1; a.setLayoutParams(p); }
        if (q != null && q.height != -1) { q.height = -1; ((View) pad.getParent()).setLayoutParams(q); }
    }
    @Override public void setInputView(View v) { super.setInputView(v); tall(); }
    @Override public void updateFullscreenMode() { super.updateFullscreenMode(); tall(); }
    @Override public void onComputeInsets(Insets o) {
        super.onComputeInsets(o);
        if (pad == null || !pad.isShown() || pad.getHeight() == 0) return;
        int[] at = new int[2]; pad.getLocationInWindow(at);
        o.contentTopInsets = o.visibleTopInsets = at[1];                       // ऊपर की ख़ाली जगह ऐप की ही रहे: दिखे भी, छुए भी
        o.touchableInsets = Insets.TOUCHABLE_INSETS_REGION; o.touchableRegion.set(0, at[1], pad.getWidth(), at[1] + pad.getHeight());
    }
    @Override public boolean onEvaluateFullscreenMode() { return false; }

    @Override public void onStartInput(EditorInfo e, boolean again) { super.onStartInput(e, again); if (!again) field++; }

    @Override public void onStartInputView(EditorInfo e, boolean again) {
        super.onStartInputView(e, again);
        shown = true; pad.requestApplyInsets();
        ui.removeCallbacks(hidden); if (at == At.REC && secret()) hidden.run();
        if (clip != null && !clip.fresh()) { clip = null; if (at == At.FAIL) at = At.IDLE; }
        if (at == At.DONE && !homing) at = At.IDLE;                               // homing: ऐप ने बॉक्स दोबारा जोड़ा हो तब भी लौटना बाकी है
        boolean now = first && SystemClock.elapsedRealtime() - born < 4000;      // अभी-अभी चुना गया कीबोर्ड; फ़ोन चालू होने के बाद का पहला बॉक्स नहीं
        first = false;
        if (now && at == At.IDLE && ready() == null && P.on(this, "auto", true)) start(); else draw();
    }
    @Override public void onFinishInputView(boolean done) {
        super.onFinishInputView(done);
        shown = false;
        if (at == At.REC) ui.postDelayed(hidden, 600);                          // कीबोर्ड चुनते समय Android पैनल को पल भर हटाकर लौटाता है; सच में हटा हो तभी रुके
        which = P.get(this, "which", P.OWN);
    }
    private final Runnable hidden = () -> { if (at == At.REC) { err = "hidden"; at = At.FAIL; rec.stop(); draw(); } };      // आवाज़ बची रहती है, भेजी नहीं जाती
    @Override public void onDestroy() { ui.removeCallbacks(hidden); turn++; if (rec != null) rec.cancel(); clip = null; super.onDestroy(); }

    boolean secret() {
        EditorInfo e = getCurrentInputEditorInfo();
        if (e == null) return true;
        int k = e.inputType & InputType.TYPE_MASK_CLASS, v = e.inputType & InputType.TYPE_MASK_VARIATION;
        return k == InputType.TYPE_CLASS_TEXT && (v == InputType.TYPE_TEXT_VARIATION_PASSWORD || v == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD || v == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD)
            || k == InputType.TYPE_CLASS_NUMBER && v == InputType.TYPE_NUMBER_VARIATION_PASSWORD;
    }
    /** बोलने से पहले क्या बाकी है; null = सब तैयार */
    String ready() {
        if (secret()) return "secret";
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return "mic";
        if (P.key(this, which).isEmpty()) return "nokey";
        return which.equals(P.OWN) && P.spent(this) >= P.cap(this) ? "cap" : null;
    }
    void draw() { if (pad != null) pad.draw(); }

    void start() {
        String no = ready();
        if (no != null) { at = At.IDLE; draw(); return; }
        turn++; clip = null; text = ""; err = ""; sec = level = 0; spoke = silenced = false; at = At.REC;
        if (pad != null) pad.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
        int mine = turn; boolean hush = P.on(this, "hush", false);
        rec = new Rec(new Rec.Cb() {
            @Override public void tick(double s, double l, double quiet, boolean sp, boolean mute) {
                if (mine != turn || at != At.REC) return;
                sec = s; level = l; spoke = sp; silenced = mute;
                if (pad != null) pad.live();
                if (hush && sp && quiet > 2.5) stop();
            }
            @Override public void end(Rec.Clip c, String e) {
                if (mine != turn) return;
                if (e != null) { err = "micbusy"; at = At.FAIL; draw(); return; }
                clip = c;
                if (at == At.FAIL) { draw(); return; }                            // पैनल छिप गया था: पूछकर ही भेजेंगे
                if (c.voiced == 0) { err = silenced ? "micbusy" : "quiet"; at = At.FAIL; draw(); return; }
                send();
            }
        });
        draw();
    }
    void stop() { if (at == At.REC) { at = At.WAIT; rec.stop(); draw(); } }
    void cancel() { turn++; if (at == At.REC) rec.cancel(); clip = null; text = ""; at = At.IDLE; draw(); }

    void send() {
        if (clip == null) { cancel(); return; }
        int mine = ++turn; Rec.Clip c = clip; at = At.WAIT; sentTo = field; draw();
        Gem.write(this, which, c, (t, r, e) -> {
            if (mine != turn) return;
            if (e != null) { err = e; at = At.FAIL; draw(); return; }
            clip = null;
            if (t.isEmpty()) { err = "nothing"; at = At.FAIL; draw(); return; }
            text = t; raw = r;
            if (!shown || field != sentTo || secret() || !insert()) { at = At.ASK; draw(); return; }
            after();
        });
    }
    private void after() {
        at = At.DONE;
        unsure = false; homing = P.on(this, "home", true) && !raw;
        if (homing) settle(turn, 0); else draw();
    }
    /** पाठ सच में बॉक्स में दिख जाए तभी कीबोर्ड बदले: तुरंत बदलने पर Android लगाया हुआ पाठ गिरा सकता है। न दिखे तो पैनल पर रहे, ताकि कॉपी हो सके। */
    private void settle(int mine, int n) {
        if (mine != turn || at != At.DONE) { homing = false; return; }
        if (!shown) { homing = false; back(); return; }
        InputConnection c = getCurrentInputConnection(); String tail = put.substring(Math.max(0, put.length() - 40));
        if (c != null && tail.contentEquals(String.valueOf(c.getTextBeforeCursor(tail.length(), 0)))) { homing = false; back(); return; }
        if (n >= 12) { homing = false; unsure = true; draw(); return; }
        ui.postDelayed(() -> settle(mine, n + 1), 100);
    }
    void insertHere() { if (!secret() && insert()) after(); }

    private boolean insert() {
        InputConnection c = getCurrentInputConnection(); EditorInfo e = getCurrentInputEditorInfo();
        if (c == null || e == null) return false;
        boolean many = (e.inputType & InputType.TYPE_MASK_CLASS) == InputType.TYPE_NULL || (e.inputType & (InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_IME_MULTI_LINE)) != 0;
        put = Core.fit(c.getTextBeforeCursor(1, 0), c.getTextAfterCursor(1, 0), text, many);
        return c.commitText(put, 1);
    }
    /** अभी-अभी लगाया पाठ हटाना, अगर वह वहीं है */
    boolean undo() {
        InputConnection c = getCurrentInputConnection();
        if (c == null || put.isEmpty() || !put.contentEquals(String.valueOf(c.getTextBeforeCursor(put.length(), 0)))) return false;
        c.deleteSurroundingText(put.length(), 0); put = ""; return true;
    }
    /** पिछला कीबोर्ड; Android को वह याद न हो तो चालू कीबोर्डों में से Gboard या पहला लिखने वाला; वह भी न हो तभी सूची */
    void back() {
        if (switchToPreviousInputMethod()) return;
        InputMethodManager m = getSystemService(InputMethodManager.class); String id = null;
        for (InputMethodInfo i : m.getEnabledInputMethodList()) {
            boolean types = i.getSubtypeCount() == 0;
            for (int k = 0; k < i.getSubtypeCount(); k++) types |= "keyboard".equals(i.getSubtypeAt(k).getMode());
            if (types && !i.getPackageName().equals(getPackageName()) && (id == null || i.getPackageName().equals("com.google.android.inputmethod.latin"))) id = i.getId();
        }
        if (id == null) m.showInputMethodPicker(); else switchInputMethod(id);
    }
    void app() { requestHideSelf(0); startActivity(new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); }
}
