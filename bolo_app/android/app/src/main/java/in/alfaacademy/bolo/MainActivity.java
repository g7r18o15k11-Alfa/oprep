package in.alfaacademy.bolo;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.provider.Settings;
import android.text.InputFilter;
import android.text.InputType;
import android.view.Gravity;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;
import java.util.Locale;

/** एक ही पन्ना: चालू करना, आज़माना, चाबियाँ और ख़र्च, मेरे शब्द, ढंग। */
public class MainActivity extends Activity {
    private LinearLayout page, caps;
    private TextView step1, step2, use;
    private final TextView[] state = new TextView[2], pick = new TextView[2];

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);          // चाबी वाला पन्ना: स्क्रीनशॉट और Recent में न दिखे
        page = Ui.page(this); home();
    }
    @Override protected void onResume() { super.onResume(); refresh(); }
    @Override public void onRequestPermissionsResult(int q, String[] p, int[] g) {
        super.onRequestPermissionsResult(q, p, g);
        if (g.length > 0 && g[0] != PackageManager.PERMISSION_GRANTED && !shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO))
            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
        refresh();
    }
    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }
    private TextView note(String s) { return Ui.text(this, s, 14, Ui.SOFT, false); }
    private LinearLayout card(String head) {
        LinearLayout l = Ui.col(this); int p = Ui.dp(this, 14);
        l.setPadding(p, p, p, p); l.setBackground(Ui.box(this, Ui.WHITE, Ui.LINE, 16));
        l.addView(Ui.text(this, head, 17, Ui.INK, true)); page.addView(l, Ui.fill(this, 12)); return l;
    }
    private EditText box(String hint, int lines, int max) {
        EditText t = new EditText(this); int p = Ui.dp(this, 12);
        t.setHint(hint); t.setTextSize(16); t.setTextColor(Ui.INK); t.setHintTextColor(0xFF7A8C90); t.setPadding(p, p, p, p); t.setBackground(Ui.box(this, Ui.BG, Ui.LINE, 12));
        t.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS); t.setMinLines(lines); t.setGravity(Gravity.TOP);
        t.setFilters(new InputFilter[]{new InputFilter.LengthFilter(max)}); return t;
    }

    private void home() {
        LinearLayout r = Ui.row(this), n = Ui.col(this);
        n.addView(Ui.text(this, "ALFA बोलो", 24, Ui.INK, true)); n.addView(Ui.text(this, "ALFA ACADEMY", 11.5f, Ui.SOFT, false)); r.addView(n, Ui.lp(0, -2, 1));
        TextView v = Ui.text(this, "संस्करण " + AboutActivity.version(this) + "  ›", 13, Ui.MAIN, true);
        v.setGravity(Gravity.CENTER); v.setMinHeight(Ui.dp(this, 48)); v.setPadding(Ui.dp(this, 12), 0, 0, 0); v.setContentDescription("संस्करण " + AboutActivity.version(this) + ", ऐप के बारे में");
        v.setOnClickListener(x -> startActivity(new Intent(this, AboutActivity.class))); r.addView(v); page.addView(r);

        LinearLayout a = card("चालू करना");
        step1 = Ui.button(this, "", true, () -> requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1)); a.addView(step1, Ui.fill(this, 8));
        step2 = Ui.button(this, "", true, () -> startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS))); a.addView(step2, Ui.fill(this, 8));
        a.addView(note("फ़ोन कीबोर्ड पर एक सामान्य चेतावनी दिखाएगा, जो हर नए कीबोर्ड पर आती है।"), Ui.fill(this, 6));

        LinearLayout k = card("चाबियाँ और ख़र्च");
        k.addView(note("चाबी यहाँ एक बार चिपकाएँ। वह इसी फ़ोन में बंद ताले में रहती है। जिस चाबी पर ✓ है, कीबोर्ड उसी से खुलता है।"), Ui.fill(this, 6));
        key(k, 0, P.OWN, "🔒 निजी चाबी (पैसे वाली)", "Default Gemini Project की चाबी। Google इस सामग्री को अपने सुधार में नहीं लेता।");
        key(k, 1, P.FREE, "मुफ़्त चाबी", "Google इस सामग्री को देख और इस्तेमाल कर सकता है। निजी बात, नाम, नंबर इससे न बोलें।");
        k.addView(link("चाबी यहाँ बनती और मिलती है ›", "https://aistudio.google.com/api-keys"), Ui.fill(this, 6));
        use = Ui.text(this, "", 15, Ui.INK, true); k.addView(use, Ui.fill(this, 8));
        k.addView(note("निजी चाबी की महीने की सीमा। पूरी होते ही ऐप रुक जाएगा:"), Ui.fill(this, 8));
        caps = Ui.row(this); k.addView(caps, Ui.fill(this, 6));
        k.addView(note("यह ऐप का अपना हिसाब है (टैक्स सहित अंदाज़ा)। असली बिल Google का है।"), Ui.fill(this, 6));

        LinearLayout t = card("यहीं आज़माएँ");
        EditText e = box("इस बॉक्स में बोलकर देखें", 3, 20000); e.setContentDescription("आज़माने का बॉक्स"); t.addView(e, Ui.fill(this, 8));
        t.addView(Ui.button(this, "⌨ कीबोर्ड बदलें", false, () -> { e.requestFocus(); InputMethodManager m = getSystemService(InputMethodManager.class); m.showSoftInput(e, 0); m.showInputMethodPicker(); }), Ui.fill(this, 8));
        t.addView(note("Gboard से बोलने पर आने के लिए: नीचे कोने का ⌨ निशान दबाकर \"ALFA बोलो\" चुनें। चुनते ही सुनना शुरू हो जाता है।"), Ui.fill(this, 8));

        LinearLayout w = card("मेरे शब्द");
        w.addView(note("हर पंक्ति में एक सही शब्द। फ़ोन उसे ग़लत लिखता हो तो = के बाद वह ग़लत रूप भी लिखें। जैसे: ALFA Academy = अल्फा कहने वाला"), Ui.fill(this, 6));
        EditText ws = box("एक पंक्ति में एक शब्द", 6, 4000); ws.setContentDescription("मेरे शब्द"); ws.setText(P.get(this, "words", Core.WORDS)); w.addView(ws, Ui.fill(this, 8));
        LinearLayout wr = Ui.row(this);
        wr.addView(Ui.button(this, "शुरू वाली सूची", false, () -> ws.setText(Core.WORDS)), Ui.part(this, 0));
        wr.addView(Ui.button(this, "शब्द सहेजें", true, () -> { P.put(this, "words", ws.getText().toString().trim()); toast("शब्द सहेज लिए।"); }), Ui.part(this, 8)); w.addView(wr, Ui.fill(this, 8));

        LinearLayout d = card("ढंग");
        toggle(d, "auto", true, "कीबोर्ड चुनते ही सुनना शुरू करे");
        toggle(d, "home", true, "लिखकर अपने-आप पिछले कीबोर्ड (Gboard) पर लौटे");
        toggle(d, "hush", false, "ढाई सेकंड चुप रहने पर अपने-आप लिख दे");
    }
    private TextView link(String s, String u) {
        TextView t = Ui.text(this, s, 14.5f, Ui.MAIN, true); t.setMinHeight(Ui.dp(this, 44)); t.setGravity(Gravity.CENTER_VERTICAL);
        t.setOnClickListener(v -> { try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(u))); } catch (Exception e) { toast("फ़ोन में ब्राउज़र नहीं मिला।"); } }); return t;
    }
    private void toggle(LinearLayout l, String k, boolean d, String s) {
        Switch w = new Switch(this); w.setText(s); w.setTextSize(15); w.setTextColor(Ui.INK); w.setMinHeight(Ui.dp(this, 52)); w.setChecked(P.on(this, k, d));
        w.setOnCheckedChangeListener((v, on) -> P.of(this).edit().putBoolean(k, on).apply()); l.addView(w, Ui.fill(this, 4));
    }

    private void key(LinearLayout l, int i, String which, String name, String about) {
        LinearLayout r = Ui.row(this);
        r.addView(Ui.text(this, name, 15.5f, which.equals(P.OWN) ? Ui.MAIN : Ui.ORANGE, true), Ui.lp(0, -2, 1));
        pick[i] = Ui.button(this, "", false, () -> { P.put(this, "which", which); refresh(); }); r.addView(pick[i]); l.addView(r, Ui.fill(this, 14));
        l.addView(note(about), Ui.fill(this, 2));
        state[i] = Ui.text(this, "", 14, Ui.INK, true); l.addView(state[i], Ui.fill(this, 4));
        EditText e = new EditText(this); int p = Ui.dp(this, 12);
        e.setHint("चाबी यहाँ चिपकाएँ"); e.setContentDescription(which.equals(P.OWN) ? "निजी चाबी का बॉक्स" : "मुफ़्त चाबी का बॉक्स"); e.setTextSize(15); e.setHintTextColor(0xFF7A8C90); e.setPadding(p, p, p, p); e.setBackground(Ui.box(this, Ui.BG, Ui.LINE, 12));
        e.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD); e.setImportantForAutofill(android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        LinearLayout a = Ui.row(this); a.addView(e, Ui.lp(0, -2, 1));
        TextView s = Ui.button(this, "सहेजें", true, () -> save(i, which, e)); s.setContentDescription(which.equals(P.OWN) ? "निजी चाबी सहेजें" : "मुफ़्त चाबी सहेजें");
        e.setImeOptions(android.view.inputmethod.EditorInfo.IME_ACTION_DONE); e.setOnEditorActionListener((v, q, x) -> { if (q == android.view.inputmethod.EditorInfo.IME_ACTION_DONE) save(i, which, e); return false; });
        LinearLayout.LayoutParams lp = Ui.lp(Ui.dp(this, 84), -2, 0); lp.leftMargin = Ui.dp(this, 8); a.addView(s, lp); l.addView(a, Ui.fill(this, 6));
    }
    private void save(int i, String which, EditText e) {
        String k = e.getText().toString().replaceAll("\\s", ""), other = P.key(this, which.equals(P.OWN) ? P.FREE : P.OWN);
        if (k.isEmpty()) {
            if (!P.key(this, which).isEmpty()) new android.app.AlertDialog.Builder(this).setMessage("यह चाबी इस फ़ोन से हटा दें?").setPositiveButton("हटाएँ", (d, x) -> put(which, "")).setNegativeButton("रहने दें", null).show();
            return;
        }
        if (!k.matches("[A-Za-z0-9._-]{20,200}")) { toast("यह चाबी जैसी नहीं लगती। पूरी चाबी चिपकाएँ।"); return; }
        if (k.equals(other)) { toast("यही चाबी दूसरी जगह डली है। दोनों जगह अलग चाबी चाहिए।"); return; }
        state[i].setText("Google से पूछ रहा हूँ…"); state[i].setTextColor(Ui.SOFT);
        Gem.check(k, err -> {
            if (isDestroyed()) return;
            if ("badkey".equals(err)) { refresh(); state[i].setText("Google ने यह चाबी नहीं मानी, इसलिए नहीं सहेजी।"); state[i].setTextColor(Ui.RED); return; }
            put(which, k); e.setText("");
            if (err != null) { state[i].setText(state[i].getText() + " (अभी परखी नहीं जा सकी)"); state[i].setTextColor(Ui.ORANGE); }
        });
    }
    private void put(String which, String k) { try { P.setKey(this, which, k); } catch (Exception x) { toast("फ़ोन चाबी सहेज नहीं पाया।"); } refresh(); }

    private void refresh() {
        boolean mic = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED, on = false;
        for (InputMethodInfo i : getSystemService(InputMethodManager.class).getEnabledInputMethodList()) on |= i.getPackageName().equals(getPackageName());
        step(step1, mic, "1. माइक की अनुमति दें", "✓ माइक की अनुमति है"); step(step2, on, "2. कीबोर्ड चालू करें", "✓ कीबोर्ड चालू है");
        String now = P.get(this, "which", P.OWN); String[] w = {P.OWN, P.FREE};
        for (int i = 0; i < 2; i++) {
            String k = P.key(this, w[i]);
            state[i].setText(k.isEmpty() ? "अभी नहीं डली" : "✓ डली है, आख़िरी अक्षर …" + k.substring(k.length() - 4)); state[i].setTextColor(k.isEmpty() ? Ui.SOFT : Ui.GREEN);
            boolean s = now.equals(w[i]); pick[i].setText(s ? "✓ यही चलेगी" : "इसे चलाएँ"); pick[i].setContentDescription((i == 0 ? "निजी चाबी: " : "मुफ़्त चाबी: ") + (s ? "यही चलेगी" : "इसे चलाएँ"));
        }
        String m = P.month(); int n = P.of(this).getInt(m + "_n", 0);
        use.setText(String.format(Locale.US, "इस महीने: ₹%.2f / ₹%d  •  %d बार, %.0f मिनट\nमुफ़्त चाबी से आज: %d बार", P.spent(this), P.cap(this), n, P.of(this).getFloat(m + "_sec", 0) / 60, P.of(this).getInt(P.freeDay(), 0)));
        caps.removeAllViews();
        for (int c : new int[]{50, 100, 200, 500}) { TextView b = Ui.button(this, "₹" + c, c == P.cap(this), () -> { P.of(this).edit().putInt("cap", c).commit(); refresh(); }); b.setSelected(c == P.cap(this)); caps.addView(b, Ui.part(this, c == 50 ? 0 : 6)); }
    }
    private void step(TextView t, boolean ok, String no, String yes) {
        t.setText(ok ? yes : no); t.setTextColor(ok ? Ui.GREEN : Ui.WHITE); t.setBackground(Ui.box(this, ok ? Ui.PALE : Ui.MAIN, 0, 12));
    }
}
