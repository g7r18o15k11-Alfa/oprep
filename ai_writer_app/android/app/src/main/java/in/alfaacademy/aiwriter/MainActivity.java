package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.text.InputFilter;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;

/** एक ही पन्ना: चालू करना, आज़माना, Pro, मेरी जानकारी, मदद। */
public class MainActivity extends Activity {
    static final String PRIVACY = "https://www.alfaacademy.in/ai-writer-privacy.html", REFUND = "https://www.alfaacademy.in/refund-policy.html";
    private LinearLayout page;
    private ScrollView scroll;
    private View payCard;
    private TextView plan, payNote, step1;
    private LinearLayout plans, pays;
    private boolean seen;
    private long pollTill;
    private final Runnable poll = this::poll;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        page = Ui.col(this);
        int p = Ui.dp(this, 16);
        page.setPadding(p, Ui.dp(this, 12), p, Ui.dp(this, 24));
        scroll = new ScrollView(this);
        scroll.setBackgroundColor(Ui.BG); scroll.addView(page);
        scroll.setOnApplyWindowInsetsListener((v, i) -> {
            if (Build.VERSION.SDK_INT >= 30) {
                android.graphics.Insets s = i.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.ime() | WindowInsets.Type.displayCutout());
                v.setPadding(s.left, s.top, s.right, s.bottom);
            } else v.setPadding(0, i.getSystemWindowInsetTop(), 0, i.getSystemWindowInsetBottom());
            return i;
        });
        if (Build.VERSION.SDK_INT >= 35) getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        setContentView(scroll);
        if (P.agreed(this)) home(); else agree();
    }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); }

    @Override protected void onResume() {
        super.onResume();
        seen = true;
        if (P.agreed(this)) refresh();
    }
    @Override protected void onPause() { super.onPause(); seen = false; Api.UI.removeCallbacks(poll); }

    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }
    private void web(String u) { try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(u))); } catch (Exception e) { toast("फ़ोन में ब्राउज़र नहीं मिला।"); } }
    private void title() {
        LinearLayout r = Ui.row(this);
        r.addView(Ui.text(this, "✨ AI Writer", 24, Ui.INK, true), Ui.lp(0, -2, 1));
        r.addView(Ui.text(this, "ALFA ACADEMY\nसंस्करण " + version(), 11.5f, Ui.SOFT, false));
        page.addView(r);
    }
    private String version() { try { return getPackageManager().getPackageInfo(getPackageName(), 0).versionName; } catch (Exception e) { return ""; } }
    private LinearLayout card(String head) {
        LinearLayout l = Ui.col(this);
        int p = Ui.dp(this, 14);
        l.setPadding(p, p, p, p); l.setBackground(Ui.box(this, Ui.WHITE, Ui.LINE, 16));
        if (head != null) l.addView(Ui.text(this, head, 17, Ui.INK, true));
        page.addView(l, Ui.fill(this, 12));
        return l;
    }

    // ---------- पहली बार ----------
    private void agree() {
        page.removeAllViews(); title();
        LinearLayout l = card("शुरू करने से पहले");
        l.addView(Ui.text(this, "• आप जिस पाठ पर बटन दबाते हैं, केवल वही पाठ हमारे सर्वर से होकर Google के AI (Gemini) तक जाता है और जवाब लौटता है।\n"
            + "• बिना बटन दबाए कुछ नहीं भेजा जाता। पासवर्ड वाले बॉक्स में ऐप कुछ नहीं पढ़ता।\n"
            + "• आपका पाठ हम सहेजते नहीं। रोज़ की गिनती और भुगतान के लिए केवल फ़ोन की एक बदली हुई पहचान रखते हैं।\n"
            + "• AI से ग़लती हो सकती है। भेजने से पहले एक बार पढ़ लें।", 14.5f, Ui.INK, false), Ui.fill(this, 8));
        CheckBox k = new CheckBox(this);
        k.setText("मेरी उम्र 18 साल या उससे ज़्यादा है और मुझे ऊपर की बातें मंज़ूर हैं।"); k.setTextSize(14.5f); k.setTextColor(Ui.INK);
        l.addView(k, Ui.fill(this, 10));
        TextView go = Ui.button(this, "शुरू करें", true, () -> { P.put(this, "agree", "1"); home(); refresh(); });
        go.setEnabled(false); go.setAlpha(.4f);
        k.setOnCheckedChangeListener((v, on) -> { go.setEnabled(on); go.setAlpha(on ? 1 : .4f); });
        l.addView(go, Ui.fill(this, 10));
        l.addView(link("निजता नीति पढ़ें", PRIVACY), Ui.fill(this, 4));
    }
    private TextView link(String s, String u) {
        TextView t = Ui.text(this, s, 14, Ui.MAIN, true);
        t.setMinHeight(Ui.dp(this, 40)); t.setGravity(Gravity.CENTER_VERTICAL); t.setOnClickListener(v -> web(u));
        return t;
    }

    // ---------- मुख्य पन्ना ----------
    private void home() {
        page.removeAllViews(); title();
        plan = Ui.text(this, "", 14.5f, Ui.MAIN, true);
        plan.setPadding(Ui.dp(this, 14), Ui.dp(this, 10), Ui.dp(this, 14), Ui.dp(this, 10)); plan.setBackground(Ui.box(this, Ui.PALE, 0, 12));
        page.addView(plan, Ui.fill(this, 10));

        LinearLayout l = card("कैसे चलाएँ");
        step1 = Ui.button(this, "", true, () -> startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)));
        l.addView(Ui.text(this, "1. कीबोर्ड की सूची में \"AI Writer\" चालू करें। फ़ोन एक सामान्य चेतावनी दिखाएगा, जो हर नए कीबोर्ड पर आती है।", 14, Ui.SOFT, false), Ui.fill(this, 6));
        l.addView(step1, Ui.fill(this, 8));
        l.addView(Ui.text(this, "2. किसी भी ऐप में अपने कीबोर्ड से लिखें, फिर नीचे का ⌨ निशान दबाकर \"AI Writer\" चुनें। यहीं आज़माएँ:", 14, Ui.SOFT, false), Ui.fill(this, 12));
        EditText t = box("जैसे: सर को 2 दिन की छुट्टी का आवेदन", 3, 1500);
        t.setContentDescription("आज़माने का बॉक्स");
        l.addView(t, Ui.fill(this, 8));
        l.addView(Ui.button(this, "⌨ कीबोर्ड बदलें", false, () -> { t.requestFocus(); InputMethodManager m = getSystemService(InputMethodManager.class); m.showSoftInput(t, 0); m.showInputMethodPicker(); }), Ui.fill(this, 8));
        l.addView(Ui.text(this, "दूसरा रास्ता: पाठ को दबाकर चुनें और छोटे मेन्यू में \"AI Writer\" दबाएँ। इसमें कीबोर्ड बदलना नहीं पड़ता।", 13.5f, Ui.SOFT, false), Ui.fill(this, 10));

        LinearLayout q = card("AI Writer Pro");
        payCard = q;
        payNote = Ui.text(this, "", 14, Ui.SOFT, false);
        q.addView(payNote, Ui.fill(this, 6));
        plans = Ui.row(this); q.addView(plans, Ui.fill(this, 10));
        q.addView(Ui.text(this, "एक बार का भुगतान, अपने-आप दोबारा नहीं कटता। बचे हुए दिन नई अवधि में जुड़ जाते हैं।", 12.5f, Ui.SOFT, false), Ui.fill(this, 8));
        pays = Ui.col(this); q.addView(pays, Ui.fill(this, 4));

        LinearLayout m = card("मेरी जानकारी");
        m.addView(Ui.text(this, "नाम, पता, कक्षा जैसी बातें एक बार लिख दें। \"लिखो\", \"जवाब दो\" और \"औपचारिक\" में AI इन्हें अपने-आप लगाएगा। यह केवल आपके फ़ोन में रहती है।", 13.5f, Ui.SOFT, false), Ui.fill(this, 6));
        EditText me = box("नाम: …\nपता: …", 3, 1000);
        me.setContentDescription("मेरी जानकारी"); me.setText(P.get(this, "about"));
        m.addView(me, Ui.fill(this, 8));
        m.addView(Ui.button(this, "सहेजें", false, () -> { P.put(this, "about", me.getText().toString().trim()); toast("सहेज लिया।"); }), Ui.fill(this, 8));

        LinearLayout h = card("मदद");
        h.addView(Ui.button(this, "WhatsApp पर लिखें", false, () -> web("https://wa.me/919955150786?text=" + Uri.encode("AI Writer " + version() + ", ऐप-ID " + id() + ": "))), Ui.fill(this, 8));
        LinearLayout r = Ui.row(this);
        r.addView(link("निजता नीति", PRIVACY), Ui.part(this, 0)); r.addView(link("रिफ़ंड नीति", REFUND), Ui.part(this, 8));
        h.addView(r, Ui.fill(this, 4));
        paint();
    }
    private String id() { JSONObject m = Api.me(this); String s = m == null ? "" : m.optString("app_id"); return s.length() == 8 ? s.substring(0, 4) + "-" + s.substring(4) : "…"; }
    private EditText box(String hint, int lines, int max) {
        EditText e = new EditText(this);
        e.setHint(hint); e.setTextSize(15); e.setTextColor(Ui.INK); e.setHintTextColor(0xFF8B87A3); e.setMinLines(lines); e.setMaxLines(7); e.setGravity(Gravity.TOP);
        e.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        e.setFilters(new InputFilter[]{new InputFilter.LengthFilter(max)});
        int p = Ui.dp(this, 12); e.setPadding(p, p, p, p); e.setBackground(Ui.box(this, Ui.BG, Ui.LINE, 12));
        return e;
    }

    private void refresh() {
        boolean on = false;
        for (InputMethodInfo i : getSystemService(InputMethodManager.class).getEnabledInputMethodList()) on |= i.getPackageName().equals(getPackageName());
        step1.setText(on ? "✓ AI Writer कीबोर्ड चालू है" : "कीबोर्ड चालू करें");
        step1.setTextColor(on ? Ui.GREEN : Ui.WHITE);
        step1.setBackground(Ui.box(this, on ? 0xFFE3F5EA : Ui.MAIN, 0, 12));
        if (getIntent().getBooleanExtra("pay", false)) { getIntent().removeExtra("pay"); scroll.post(() -> scroll.smoothScrollTo(0, payCard.getTop())); }
        if (System.currentTimeMillis() < pollTill) poll(); else ask();
    }
    private void ask() {
        Api.call(this, "/status", new JSONObject(), j -> {
            if (isDestroyed()) return;
            if (j.optBoolean("now_paid")) { pollTill = 0; toast("भुगतान मिल गया। Pro चालू है।"); }
            if (j.has("pays")) list(j.optJSONArray("pays"));
            paint();
            if (j.has("error") && Api.me(this) == null) plan.setText(Api.say(j.optString("error"), j));
            if (seen && System.currentTimeMillis() < pollTill) { payNote.setText("भुगतान की पुष्टि देख रहे हैं… पैसा कट गया हो तो चिंता न करें, Pro अपने-आप खुलेगा।"); Api.UI.removeCallbacks(poll); Api.UI.postDelayed(poll, 5000); }
        });
    }
    private void poll() { if (seen) ask(); }

    private static String day(String d) { return d.length() < 10 ? d : d.substring(8, 10) + "-" + d.substring(5, 7) + "-" + d.substring(0, 4); }

    private void paint() {
        JSONObject m = Api.me(this);
        plans.removeAllViews();
        if (m == null) { plan.setText("जुड़ रहा है…"); payNote.setText("दाम देखने के लिए इंटरनेट चाहिए।"); return; }
        String pool = m.optString("pool");
        plan.setText((pool.equals("pro") ? "Pro चालू, " + day(m.optString("till")) + " तक" : pool.equals("free") ? "मुफ़्त, " + day(m.optString("till")) + " तक" : "मुफ़्त 30 दिन पूरे हुए") + (pool.equals("over") ? "" : "   •   " + Api.left(m)));
        boolean pro = pool.equals("pro");
        payNote.setText((pro ? "✓ Pro चालू है, " + day(m.optString("till")) + " तक। " : "") + "रोज़ " + m.optInt("per_day") + " बार AI से लिखवाएँ, और लंबे पाठ पर भी।");
        payNote.setTextColor(pro ? Ui.GREEN : Ui.SOFT);
        JSONArray a = Api.plans(m);
        for (int i = 0; a != null && i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            plans.addView(Ui.button(this, "₹" + o.optInt("rs") + "\n" + o.optString("name"), i == a.length() - 1, () -> buy(o.optString("id"), o.optInt("rs"))), Ui.part(this, i == 0 ? 0 : 8));
        }
    }
    private void list(JSONArray a) {
        pays.removeAllViews();
        for (int i = 0; a != null && i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            pays.addView(Ui.text(this, (o.optString("state").equals("refunded") ? "↩ पैसा लौटा: ₹" : "✓ ₹") + o.optInt("rs") + ", " + o.optString("name") + ", " + day(o.optString("at")) + "\n" + o.optString("pay"), 12.5f, Ui.SOFT, false), Ui.fill(this, 6));
        }
    }
    private boolean buying;
    private void buy(String id, int rs) {
        if (buying) return;
        buying = true;
        payNote.setText("भुगतान का पन्ना खुल रहा है…");
        JSONObject b = new JSONObject();
        try { b.put("plan", id); } catch (Exception ignored) {}
        Api.call(this, "/order", b, j -> {
            buying = false;
            if (isDestroyed()) return;
            paint();
            if (!j.optBoolean("ok")) { toast(Api.say(j.optString("error"), j)); return; }
            if (j.optInt("rs") != rs) { toast("दाम बदल गया है: ₹" + j.optInt("rs") + "। दोबारा देखकर दबाएँ।"); ask(); return; }   // दिखा और कटा दाम हमेशा एक
            pollTill = System.currentTimeMillis() + 10 * 60000;
            web(j.optString("url"));
        });
    }
}
