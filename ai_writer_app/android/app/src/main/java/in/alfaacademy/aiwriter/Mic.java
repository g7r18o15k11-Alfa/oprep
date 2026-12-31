package in.alfaacademy.aiwriter;

import android.Manifest;
import android.content.pm.PackageManager;
import android.os.Handler;
import android.os.Looper;
import android.text.InputType;
import android.view.HapticFeedbackConstants;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;

/** Mic की हालत: सुना → साफ़ पाठ बॉक्स में → पिछला कीबोर्ड वापस। पैनल छिपते ही माइक बंद। ("ALFA बोलो" 0.1.0 से) */
final class Mic {
    enum At { IDLE, REC, WAIT, DONE, ASK, FAIL }      // ASK = पाठ तैयार है, पर बॉक्स बदल गया
    At at = At.IDLE;
    String err = "", text = "", which;                // which: इसी बार की चाबी; पैनल दोबारा खुलने पर तय वाली
    boolean raw, silenced, spoke, unsure; private boolean homing; double sec, level;
    Rec.Clip clip;                                     // न लिखी जा सकी आवाज़, केवल RAM में; लिखते ही या 10 मिनट में ख़त्म
    Pad pad;
    private final WriterIme ime; private Rec rec; private int turn, field, sentTo; private boolean shown; private String put = "";
    private final Handler ui = new Handler(Looper.getMainLooper());

    Mic(WriterIme i) { ime = i; which = K.get(i, "which", K.OWN); }

    void input() { field++; }
    /** पैनल दिखा; want = तैरते बटन से Mic चुनकर आए, तो सुनना शुरू */
    void view(boolean want) {
        shown = true;
        ui.removeCallbacks(hidden); if (at == At.REC && ime.secret()) hidden.run();
        if (clip != null && !clip.fresh()) { clip = null; if (at == At.FAIL) at = At.IDLE; }
        if (at == At.DONE && !homing) at = At.IDLE;                               // homing: ऐप ने बॉक्स दोबारा जोड़ा हो तब भी लौटना बाकी है
        if (want && (at == At.IDLE || at == At.FAIL && clip == null)) begin(); else draw();
    }
    /** Mic चुना गया: तैयार हो और "चुनते ही सुने" चालू हो तो सीधे सुनना */
    void begin() { if (ready() == null && K.on(ime, "auto", true)) start(); else { at = At.IDLE; draw(); } }
    void gone() {
        shown = false;
        if (at == At.REC) ui.postDelayed(hidden, 600);                          // कीबोर्ड चुनते समय Android पैनल को पल भर हटाकर लौटाता है; सच में हटा हो तभी रुके
        which = K.get(ime, "which", K.OWN);
    }
    private final Runnable hidden = () -> { if (at == At.REC) { err = "hidden"; at = At.FAIL; rec.stop(); draw(); } };      // आवाज़ बची रहती है, भेजी नहीं जाती
    void over() { ui.removeCallbacks(hidden); turn++; if (rec != null) rec.cancel(); clip = null; }

    /** बोलने से पहले क्या बाकी है; null = सब तैयार */
    String ready() {
        if (ime.secret()) return "secret";
        if (ime.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return "mic";
        if (K.key(ime, which).isEmpty()) return "nokey";
        return which.equals(K.OWN) && K.spent(ime) >= K.cap(ime) ? "cap" : null;
    }
    void draw() { if (pad != null) pad.draw(); }

    void start() {
        String no = ready();
        if (no != null) { at = At.IDLE; draw(); return; }
        turn++; clip = null; text = ""; err = ""; sec = level = 0; spoke = silenced = false; at = At.REC;
        if (pad != null) pad.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
        int mine = turn; boolean hush = K.on(ime, "hush", false);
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
        Gem.write(ime, which, c, (t, r, e) -> {
            if (mine != turn) return;
            if (e != null) { err = e; at = At.FAIL; draw(); return; }
            clip = null;
            if (t.isEmpty()) { err = "nothing"; at = At.FAIL; draw(); return; }
            text = t; raw = r;
            if (!shown || field != sentTo || ime.secret() || !insert()) { at = At.ASK; draw(); return; }
            after();
        });
    }
    private void after() {
        at = At.DONE;
        unsure = false; homing = K.on(ime, "home", true) && !raw;
        if (homing) settle(turn, 0); else draw();
    }
    /** पाठ सच में बॉक्स में दिख जाए तभी कीबोर्ड बदले: तुरंत बदलने पर Android लगाया हुआ पाठ गिरा सकता है। न दिखे तो पैनल पर रहे, ताकि कॉपी हो सके। */
    private void settle(int mine, int n) {
        if (mine != turn || at != At.DONE) { homing = false; return; }
        if (!shown) { homing = false; ime.back(); return; }
        InputConnection c = ime.getCurrentInputConnection(); String tail = put.substring(Math.max(0, put.length() - 40));
        if (c != null && tail.contentEquals(String.valueOf(c.getTextBeforeCursor(tail.length(), 0)))) { homing = false; ime.back(); return; }
        if (n >= 12) { homing = false; unsure = true; draw(); return; }
        ui.postDelayed(() -> settle(mine, n + 1), 100);
    }
    void insertHere() { if (!ime.secret() && insert()) after(); }

    private boolean insert() {
        InputConnection c = ime.getCurrentInputConnection(); EditorInfo e = ime.getCurrentInputEditorInfo();
        if (c == null || e == null) return false;
        boolean many = (e.inputType & InputType.TYPE_MASK_CLASS) == InputType.TYPE_NULL || (e.inputType & (InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_IME_MULTI_LINE)) != 0;
        put = Core.fit(c.getTextBeforeCursor(1, 0), c.getTextAfterCursor(1, 0), text, many);
        return c.commitText(put, 1);
    }
    /** अभी-अभी लगाया पाठ हटाना, अगर वह वहीं है */
    boolean undo() {
        InputConnection c = ime.getCurrentInputConnection();
        if (c == null || put.isEmpty() || !put.contentEquals(String.valueOf(c.getTextBeforeCursor(put.length(), 0)))) return false;
        c.deleteSurroundingText(put.length(), 0); put = ""; return true;
    }
}
