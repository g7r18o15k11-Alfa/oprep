package in.alfaacademy.dialer;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.speech.RecognizerIntent;
import android.view.Gravity;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.Toast;

import java.util.ArrayList;

/** नोट का पूरा पन्ना, कॉल के पॉपअप और शेड्यूल के बॉक्स से खुलता है। */
public class NoteActivity extends Activity {
    private EditText e;
    private String num;

    static void open(Context c, String num, String name) { Tel.start(c, new Intent(c, NoteActivity.class).putExtra("num", num).putExtra("name", name).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)); }

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        Ui.load(this);
        num = getIntent().getStringExtra("num");
        getWindow().setStatusBarColor(Ui.sf);
        getWindow().setNavigationBarColor(Ui.sf);
        if (Ui.aci == 0xffffffff) getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);     // हल्के रूप में ऊपर के चिह्न गहरे दिखें
        LinearLayout p = Ui.col(this);
        p.setBackgroundColor(Ui.sf);
        p.setPadding(Ui.dp(this, 14), Ui.dp(this, PopService.overlay(this) && !PopService.dismissed ? 76 : 8), Ui.dp(this, 14), Ui.dp(this, 14));   // ऊपर छोटा पॉपअप टिका है
        LinearLayout h = Ui.row(this);
        h.addView(Ui.line(this, getIntent().getStringExtra("name") + ": " + L.t("नोट", "Note"), 22, Ui.ink, true), Ui.lp(0, -2, 1));
        Ui.Icon x = new Ui.Icon(this, Ui.Icon.CLOSE, Ui.ink);
        x.setContentDescription(L.t("वापस", "Back"));
        Ui.press(x, v -> onBackPressed());
        h.addView(x, Ui.lp(Ui.dp(this, 46), Ui.dp(this, 46), 0));
        p.addView(h);
        e = new EditText(this);
        e.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 18 * Ui.z * getResources().getDisplayMetrics().density);
        e.setTypeface(Ui.reg);
        e.setTextColor(Ui.nti);
        e.setHintTextColor(Ui.nti & 0x99ffffff);
        e.setHint(L.t("जैसे: सोमवार को पिता के साथ आएँगे", "e.g. Coming on Monday with father"));
        e.setGravity(Gravity.TOP | Gravity.START);
        e.setBackground(Ui.round(Ui.nt, Ui.dp(this, 20)));
        int d = Ui.dp(this, 15);
        e.setPadding(d, d, d, d);
        e.setInputType(android.text.InputType.TYPE_CLASS_TEXT | android.text.InputType.TYPE_TEXT_FLAG_MULTI_LINE | android.text.InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        String old = b != null ? b.getString("t") : Db.note(this, num);
        String pre = stamp(this);
        e.setText(b != null ? old : pre + (old.isEmpty() ? "" : "\n" + old));
        if (b == null) e.setSelection(pre.length());
        p.addView(e, Ui.lp(-1, 0, 1));
        if (Who.find(this, num, "").sheet) Ui.add(p, Ui.text(this, L.t("कॉल के बाद नोट की पहली पंक्ति अकादमी के रोजनामचा में भी जाती है।", "After a call, the first line of this note also goes to the academy diary."), 14, Ui.mut, false), 6);
        View say = Ui.btn(this, Ui.P_SAY, L.t("बोलकर लिखें", "Speak"), Ui.soft(Ui.VIO), Ui.softInk(Ui.VIO), 16, 52, v -> speak()), save = Ui.btn(this, Ui.P_OK, L.t("सहेजें", "Save"), Ui.ac, Ui.aci, 18, 52, v -> { save(); Toast.makeText(this, L.t("नोट सहेजा", "Note saved"), Toast.LENGTH_SHORT).show(); finish(); });
        Ui.add(p, Ui.grid(this, 2, 8, say, save), 10);
        setContentView(p);
        e.requestFocus();
        getWindow().setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_STATE_VISIBLE | android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
    }

    /** "26 दिसंबर: " */
    static String stamp(Context c) {
        java.util.Calendar k = java.util.Calendar.getInstance();
        String[] mh = "जनवरी फ़रवरी मार्च अप्रैल मई जून जुलाई अगस्त सितंबर अक्टूबर नवंबर दिसंबर".split(" "), me = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split(" ");
        return k.get(java.util.Calendar.DATE) + " " + (L.en ? me : mh)[k.get(java.util.Calendar.MONTH)] + ": ";
    }

    private void save() {
        String t = e.getText().toString(), pre = stamp(this);
        if (t.equals(pre.trim()) || t.startsWith(pre + "\n") || t.equals(pre)) t = t.substring(Math.min(t.length(), pre.length())).trim();    // केवल तारीख़ लिखी रह गई
        Db.noteSet(this, num, t.trim());
        PopService.noteStamp++;
        PopService.poke(this);
        Calls.changed();
    }

    @Override protected void onStop() { super.onStop(); Ext.back(this); }
    @Override public void onBackPressed() { save(); super.onBackPressed(); }
    @Override protected void onSaveInstanceState(Bundle b) { super.onSaveInstanceState(b); b.putString("t", e.getText().toString()); }

    private void speak() {
        try { startActivityForResult(new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE, "hi-IN"), 1); }
        catch (Exception x) { Toast.makeText(this, L.t("फ़ोन में आवाज़ से लिखने की सुविधा नहीं मिली", "Speech input not available"), Toast.LENGTH_LONG).show(); }
    }

    @Override
    protected void onActivityResult(int r, int res, Intent d) {
        super.onActivityResult(r, res, d);
        ArrayList<String> l = d == null ? null : d.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
        if (l != null && !l.isEmpty()) e.getText().insert(Math.max(0, e.getSelectionStart()), l.get(0) + " ");
    }
}
