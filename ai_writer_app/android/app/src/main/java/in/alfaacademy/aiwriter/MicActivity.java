package in.alfaacademy.aiwriter;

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
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;
import java.util.Locale;

/** माइक और अपनी चाबी: अनुमति, चाबियाँ और ख़र्च-सीमा (Writer और Mic दोनों की एक), मेरे शब्द, ढंग। */
public class MicActivity extends Activity {
    private LinearLayout page, caps;
    private static final java.util.regex.Pattern KEY = java.util.regex.Pattern.compile("[A-Za-z0-9._-]{20,200}");
    private TextView step1, use;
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
        LinearLayout r = Ui.row(this);
        TextView v = Ui.button(this, "‹", false, this::finish); v.setTextSize(22); v.setContentDescription("वापस"); r.addView(v, Ui.lp(Ui.dp(this, 48), Ui.dp(this, 48), 0));
        TextView n = Ui.text(this, "माइक और अपनी चाबी", 20, Ui.INK, true); n.setPadding(Ui.dp(this, 12), 0, 0, 0); r.addView(n, Ui.lp(0, -2, 1)); page.addView(r);

        LinearLayout a = card("माइक");
        step1 = Ui.button(this, "", true, () -> requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1)); a.addView(step1, Ui.fill(this, 8));
        a.addView(note("माइक केवल तब चलता है जब आप Mic चुनें। आवाज़ फ़ोन में सहेजी नहीं जाती और हमारे सर्वर पर नहीं जाती, सीधे Google के AI तक जाती है।"), Ui.fill(this, 6));

        LinearLayout k = card("चाबियाँ और ख़र्च");
        k.addView(note("\"चाबी बनाएँ\" छूने पर Google का पन्ना खुलेगा। वहाँ Create API key से चाबी बनाकर कॉपी करें, लौटकर \"चिपकाएँ\" छू दें, बस। चाबी इसी फ़ोन में बंद ताले में रहती है। जिस पर ✓ है, Mic और Writer उसी से चलते हैं।"), Ui.fill(this, 6));
        key(k, 0, K.OWN, "🔒 निजी चाबी (पैसे वाली)", "Default Gemini Project की चाबी। Google इस सामग्री को अपने सुधार में नहीं लेता।");
        key(k, 1, K.FREE, "मुफ़्त चाबी", "Google इस सामग्री को देख और इस्तेमाल कर सकता है। निजी बात, नाम, नंबर इससे न बोलें, न लिखवाएँ।");
        use = Ui.text(this, "", 15, Ui.INK, true); k.addView(use, Ui.fill(this, 8));
        k.addView(note("निजी चाबी की महीने की एक ही सीमा, Mic और Writer दोनों मिलाकर। पूरी होते ही दोनों रुक जाएँगे:"), Ui.fill(this, 8));
        caps = Ui.row(this); k.addView(caps, Ui.fill(this, 6));
        k.addView(note("यह ऐप का अपना हिसाब है (टैक्स सहित अंदाज़ा)। असली बिल Google का है।"), Ui.fill(this, 6));

        LinearLayout w = card("मेरे शब्द");
        w.addView(note("हर पंक्ति में एक सही शब्द। फ़ोन उसे ग़लत लिखता हो तो = के बाद वह ग़लत रूप भी लिखें। जैसे: ALFA Academy = अल्फा कहने वाला"), Ui.fill(this, 6));
        EditText ws = box("एक पंक्ति में एक शब्द", 6, 4000); ws.setContentDescription("मेरे शब्द"); ws.setText(K.get(this, "words", Core.WORDS)); w.addView(ws, Ui.fill(this, 8));
        LinearLayout wr = Ui.row(this);
        wr.addView(Ui.button(this, "शुरू वाली सूची", false, () -> ws.setText(Core.WORDS)), Ui.part(this, 0));
        wr.addView(Ui.button(this, "शब्द सहेजें", true, () -> { K.put(this, "words", ws.getText().toString().trim()); toast("शब्द सहेज लिए।"); }), Ui.part(this, 8)); w.addView(wr, Ui.fill(this, 8));

        LinearLayout d = card("ढंग");
        toggle(d, "auto", true, "Mic चुनते ही सुनना शुरू करे");
        toggle(d, "home", true, "लिखकर अपने-आप पिछले कीबोर्ड (Gboard) पर लौटे");
        toggle(d, "hush", false, "ढाई सेकंड चुप रहने पर अपने-आप लिख दे");
        toggle(d, "wr", true, "Writer भी इसी चाबी से चले (बंद करने पर AI Writer के सर्वर और उसकी रोज़ की गिनती से)");
    }
    private void web(String u) { try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(u))); } catch (Exception e) { toast("फ़ोन में ब्राउज़र नहीं मिला।"); } }
    /** कॉपी की हुई चाबी एक ही छूने में: उठाओ, परखो, सहेजो। केवल बटन छूने पर clipboard पढ़ा जाता है। */
    private void paste(int i, String which, EditText e) {
        android.content.ClipData d = getSystemService(android.content.ClipboardManager.class).getPrimaryClip();
        CharSequence t = d == null || d.getItemCount() == 0 ? null : d.getItemAt(0).coerceToText(this); String k = t == null ? "" : t.toString().replaceAll("\\s", "");
        if (!KEY.matcher(k).matches()) { toast("कॉपी की हुई चाबी नहीं मिली। Google के पन्ने पर चाबी के पास कॉपी वाला निशान छुएँ, फिर यहाँ लौटें।"); return; }
        e.setText(k); save(i, which, e);
    }
    private void toggle(LinearLayout l, String k, boolean d, String s) {
        Switch w = new Switch(this); w.setText(s); w.setTextSize(15); w.setTextColor(Ui.INK); w.setMinHeight(Ui.dp(this, 52)); w.setChecked(K.on(this, k, d));
        w.setOnCheckedChangeListener((v, on) -> K.of(this).edit().putBoolean(k, on).apply()); l.addView(w, Ui.fill(this, 4));
    }

    private void key(LinearLayout l, int i, String which, String name, String about) {
        LinearLayout r = Ui.row(this);
        r.addView(Ui.text(this, name, 15.5f, which.equals(K.OWN) ? Ui.MAIN : Ui.ORANGE, true), Ui.lp(0, -2, 1));
        pick[i] = Ui.button(this, "", false, () -> { K.put(this, "which", which); refresh(); }); r.addView(pick[i]); l.addView(r, Ui.fill(this, 14));
        l.addView(note(about), Ui.fill(this, 2));
        state[i] = Ui.text(this, "", 14, Ui.INK, true); l.addView(state[i], Ui.fill(this, 4));
        EditText e = new EditText(this); int p = Ui.dp(this, 12);
        e.setHint("या चाबी यहाँ लिखें"); e.setContentDescription(which.equals(K.OWN) ? "निजी चाबी का बॉक्स" : "मुफ़्त चाबी का बॉक्स"); e.setTextSize(15); e.setHintTextColor(0xFF7A8C90); e.setPadding(p, p, p, p); e.setBackground(Ui.box(this, Ui.BG, Ui.LINE, 12));
        e.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD); e.setImportantForAutofill(android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        String kind = which.equals(K.OWN) ? "निजी चाबी" : "मुफ़्त चाबी"; LinearLayout q2 = Ui.row(this);
        TextView make = Ui.button(this, "1. चाबी बनाएँ ›", false, () -> web("https://aistudio.google.com/apikey")), paste = Ui.button(this, "2. चिपकाएँ", true, () -> paste(i, which, e));
        make.setContentDescription(kind + " बनाएँ"); paste.setContentDescription(kind + " चिपकाएँ"); q2.addView(make, Ui.part(this, 0)); q2.addView(paste, Ui.part(this, 8)); l.addView(q2, Ui.fill(this, 8));
        LinearLayout a = Ui.row(this); a.addView(e, Ui.lp(0, -2, 1));
        TextView s = Ui.button(this, "सहेजें", true, () -> save(i, which, e)); s.setContentDescription(which.equals(K.OWN) ? "निजी चाबी सहेजें" : "मुफ़्त चाबी सहेजें");
        e.setImeOptions(android.view.inputmethod.EditorInfo.IME_ACTION_DONE); e.setOnEditorActionListener((v, q, x) -> { if (q == android.view.inputmethod.EditorInfo.IME_ACTION_DONE) save(i, which, e); return false; });
        LinearLayout.LayoutParams lp = Ui.lp(Ui.dp(this, 84), -2, 0); lp.leftMargin = Ui.dp(this, 8); a.addView(s, lp); l.addView(a, Ui.fill(this, 6));
    }
    private void save(int i, String which, EditText e) {
        String k = e.getText().toString().replaceAll("\\s", ""), other = K.key(this, which.equals(K.OWN) ? K.FREE : K.OWN);
        if (k.isEmpty()) {
            if (!K.key(this, which).isEmpty()) new android.app.AlertDialog.Builder(this).setMessage("यह चाबी इस फ़ोन से हटा दें?").setPositiveButton("हटाएँ", (d, x) -> put(which, "")).setNegativeButton("रहने दें", null).show();
            return;
        }
        if (!KEY.matcher(k).matches()) { toast("यह चाबी जैसी नहीं लगती। पूरी चाबी चिपकाएँ।"); return; }
        if (k.equals(other)) { toast("यही चाबी दूसरी जगह डली है। दोनों जगह अलग चाबी चाहिए।"); return; }
        state[i].setText("Google से पूछ रहा हूँ…"); state[i].setTextColor(Ui.SOFT);
        Gem.check(k, err -> {
            if (isDestroyed()) return;
            if ("badkey".equals(err)) { refresh(); state[i].setText("Google ने यह चाबी नहीं मानी, इसलिए नहीं सहेजी।"); state[i].setTextColor(Ui.RED); return; }
            put(which, k); e.setText(""); wipe(k);
            if (err != null) { state[i].setText(state[i].getText() + " (अभी परखी नहीं जा सकी)"); state[i].setTextColor(Ui.ORANGE); }
        });
    }
    /** चाबी सहेजते ही कॉपी की हुई प्रति मिटाना, ताकि ग़लती से कहीं और न चिपक जाए; कुछ और कॉपी हो तो वह रहे */
    private void wipe(String k) {
        android.content.ClipboardManager m = getSystemService(android.content.ClipboardManager.class); android.content.ClipData d = m.getPrimaryClip();
        if (android.os.Build.VERSION.SDK_INT >= 28 && d != null && d.getItemCount() > 0 && String.valueOf(d.getItemAt(0).getText()).replaceAll("\\s", "").equals(k)) m.clearPrimaryClip();
    }
    private void put(String which, String k) { try { K.setKey(this, which, k); } catch (Exception x) { toast("फ़ोन चाबी सहेज नहीं पाया।"); } refresh(); }

    private void refresh() {
        boolean mic = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED;
        step(step1, mic, "माइक की अनुमति दें", "✓ माइक की अनुमति है");
        String now = K.get(this, "which", K.OWN); String[] w = {K.OWN, K.FREE};
        for (int i = 0; i < 2; i++) {
            String k = K.key(this, w[i]);
            state[i].setText(k.isEmpty() ? "अभी नहीं डली" : "✓ डली है, आख़िरी अक्षर …" + k.substring(k.length() - 4)); state[i].setTextColor(k.isEmpty() ? Ui.SOFT : Ui.GREEN);
            boolean s = now.equals(w[i]); pick[i].setText(s ? "✓ यही चलेगी" : "इसे चलाएँ"); pick[i].setContentDescription((i == 0 ? "निजी चाबी: " : "मुफ़्त चाबी: ") + (s ? "यही चलेगी" : "इसे चलाएँ"));
        }
        String m = K.month(); int n = K.of(this).getInt(m + "_n", 0);
        use.setText(String.format(Locale.US, "इस महीने: ₹%.2f / ₹%d  •  %d बार, %.0f मिनट\nमुफ़्त चाबी से आज: %d बार", K.spent(this), K.cap(this), n, K.of(this).getFloat(m + "_sec", 0) / 60, K.of(this).getInt(K.freeDay(), 0)));
        caps.removeAllViews();
        for (int c : new int[]{50, 100, 200, 500}) { TextView b = Ui.button(this, "₹" + c, c == K.cap(this), () -> { K.of(this).edit().putInt("cap", c).commit(); refresh(); }); b.setSelected(c == K.cap(this)); caps.addView(b, Ui.part(this, c == 50 ? 0 : 6)); }
    }
    private void step(TextView t, boolean ok, String no, String yes) {
        t.setText(ok ? yes : no); t.setTextColor(ok ? Ui.GREEN : Ui.WHITE); t.setBackground(Ui.box(this, ok ? 0xFFE3F5EA : Ui.MAIN, 0, 12));
    }
}
