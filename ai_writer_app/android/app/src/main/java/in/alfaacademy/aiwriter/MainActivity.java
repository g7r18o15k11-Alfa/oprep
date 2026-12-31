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

/** एक ही पन्ना: चालू करना (कीबोर्ड, तैरता बटन, माइक), आज़माना, Pro, मेरी जानकारी, मदद। */
public class MainActivity extends Activity {
    static final String PRIVACY = "https://www.alfaacademy.in/ai-writer-privacy.html", REFUND = "https://www.alfaacademy.in/refund-policy.html";
    private LinearLayout page;
    private ScrollView scroll;
    private View payCard;
    private TextView plan, payNote, step1, step2, step3, help2;
    private LinearLayout plans, pays;
    private boolean seen, asked;
    private long pollTill;
    private final Runnable poll = this::poll;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        page = Ui.page(this);
        scroll = (ScrollView) page.getParent();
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
        LinearLayout n = Ui.col(this);
        n.addView(Ui.text(this, "✨ AI Writer", 24, Ui.INK, true)); n.addView(Ui.text(this, "ALFA ACADEMY", 11.5f, Ui.SOFT, false));
        r.addView(n, Ui.lp(0, -2, 1));
        TextView v = Ui.text(this, "संस्करण " + version() + "  ›", 13, Ui.MAIN, true);
        v.setGravity(Gravity.CENTER); v.setMinHeight(Ui.dp(this, 48)); v.setPadding(Ui.dp(this, 12), 0, 0, 0);
        v.setContentDescription("संस्करण " + version() + ", ऐप के बारे में");
        v.setOnClickListener(x -> startActivity(new Intent(this, AboutActivity.class)));
        r.addView(v);
        page.addView(r);
    }
    private String version() { return AboutActivity.version(this); }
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
        l.addView(Ui.text(this, "• आप जिस पाठ पर बटन दबाते हैं, केवल वही पाठ हमारे सर्वर से होकर Google के AI (Gemini) तक जाता है और जवाब लौटता है। \"मेरी जानकारी\" भरी हो तो वह केवल \"लिखो\", \"जवाब दो\" और \"औपचारिक\" में साथ जाती है।\n"
            + "• बिना बटन दबाए कुछ नहीं भेजा जाता। पासवर्ड वाले बॉक्स में ऐप कुछ नहीं पढ़ता। तैरता बटन ख़ुद न सुनता है, न पढ़ता है।\n"
            + "• माइक केवल तब चलता है जब आप Mic चुनें। Mic, और अपनी चाबी डली हो तो Writer भी, हमारे सर्वर से नहीं गुज़रता: सीधे Google के AI तक जाता है। आवाज़ फ़ोन में सहेजी नहीं जाती।\n"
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

        LinearLayout l = card("चालू करना");
        step1 = Ui.button(this, "", true, () -> startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)));
        l.addView(Ui.text(this, "1. कीबोर्ड की सूची में \"AI Writer\" चालू करें। फ़ोन एक सामान्य चेतावनी दिखाएगा, जो हर नए कीबोर्ड पर आती है।", 14, Ui.SOFT, false), Ui.fill(this, 6));
        l.addView(step1, Ui.fill(this, 8));
        help2 = Ui.text(this, "", 14, Ui.SOFT, false); l.addView(help2, Ui.fill(this, 12));
        step2 = Ui.button(this, "", true, this::button); l.addView(step2, Ui.fill(this, 8));
        if (Build.MANUFACTURER.matches("(?i)xiaomi|poco|redmi")) l.addView(Ui.button(this, "POCO/Redmi: Autostart चालू करें ›", false, this::auto), Ui.fill(this, 8));
        l.addView(Ui.text(this, "3. बोलकर लिखने के लिए माइक की अनुमति और अपनी Gemini चाबी:", 14, Ui.SOFT, false), Ui.fill(this, 12));
        step3 = Ui.button(this, "", true, () -> startActivity(new Intent(this, MicActivity.class))); l.addView(step3, Ui.fill(this, 8));

        l = card("कैसे चलाएँ");
        l.addView(Ui.text(this, "किसी ऐप में लिखने वाले बॉक्स को छुएँ, फिर तैरता बटन दबाकर Writer या Mic चुनें। फ़ोन कीबोर्ड की सूची दिखाए तो उसमें \"AI Writer\" छुएँ। यहीं आज़माएँ:", 14, Ui.SOFT, false), Ui.fill(this, 6));
        EditText t = box("जैसे: सर को 2 दिन की छुट्टी का आवेदन", 3, 1500);
        t.setContentDescription("आज़माने का बॉक्स");
        l.addView(t, Ui.fill(this, 8));
        l.addView(Ui.button(this, "⌨ कीबोर्ड बदलें", false, () -> { t.requestFocus(); InputMethodManager m = getSystemService(InputMethodManager.class); m.showSoftInput(t, 0); m.showInputMethodPicker(); }), Ui.fill(this, 8));
        l.addView(Ui.text(this, "बटन के बिना: नीचे का ⌨ निशान दबाकर \"AI Writer\" चुनें। या पाठ को दबाकर चुनें और छोटे मेन्यू में \"AI Writer\" दबाएँ, इसमें कीबोर्ड बदलना नहीं पड़ता।", 13.5f, Ui.SOFT, false), Ui.fill(this, 10));

        LinearLayout q = card("AI Writer Pro");
        payCard = q;
        payNote = Ui.text(this, "", 14, Ui.SOFT, false);
        q.addView(payNote, Ui.fill(this, 6));
        plans = Ui.row(this); q.addView(plans, Ui.fill(this, 10));
        q.addView(Ui.text(this, "एक बार का भुगतान, अपने-आप दोबारा नहीं कटता। बचे हुए दिन नई अवधि में जुड़ जाते हैं।", 12.5f, Ui.SOFT, false), Ui.fill(this, 8));
        pays = Ui.col(this); q.addView(pays, Ui.fill(this, 4));

        LinearLayout m = card("मेरी जानकारी");
        m.addView(Ui.text(this, "नाम, पता, कक्षा जैसी बातें एक बार लिख दें। \"लिखो\", \"जवाब दो\" और \"औपचारिक\" में AI इन्हें अपने-आप लगाएगा। यह आपके फ़ोन में रहती है और केवल इन्हीं तीन कामों में आपके पाठ के साथ भेजी जाती है।", 13.5f, Ui.SOFT, false), Ui.fill(this, 6));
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

    /** Android की "दूसरे ऐप के ऊपर दिखना" अनुमति, फिर बटन */
    private void button() {
        if (Bub.wanted(this)) { Bub.set(this, false); refresh(); return; }
        if (Settings.canDrawOverlays(this)) { Bub.set(this, true); refresh(); return; }
        asked = true; K.of(this).edit().putBoolean("bub", true).commit();
        toast("सूची में AI Writer चालू करें, फिर लौट आएँ।");
        try { startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + getPackageName()))); } catch (Exception e) { startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)); }
    }
    private void auto() {
        try { startActivity(new Intent().setClassName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")); }
        catch (Exception e) { startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()))); }
    }
    private void step(TextView t, boolean ok, String no, String yes) { t.setText(ok ? yes : no); t.setTextColor(ok ? Ui.GREEN : Ui.WHITE); t.setBackground(Ui.box(this, ok ? 0xFFE3F5EA : Ui.MAIN, 0, 12)); }

    private void refresh() {
        Bub.ensure(this);
        boolean bub = Bub.wanted(this), over = Settings.canDrawOverlays(this);
        step(step2, bub, "तैरता बटन चालू करें", "✓ तैरता बटन चालू है (छूकर बंद करें)");
        help2.setText(asked && !over ? "2. अनुमति नहीं मिली। वहाँ बटन दबा हुआ (धुँधला) था तो: फ़ोन की Settings › Apps › AI Writer › ऊपर ⋮ › \"Allow restricted settings\" दबाएँ, फिर दोबारा कोशिश करें।"
            : "2. हर ऐप के ऊपर एक छोटा बटन, जिसे छूने पर Writer और Mic खुलते हैं। खींचकर कहीं भी रखें; हटाना हो तो नीचे ✕ पर छोड़ें।");
        help2.setTextColor(asked && !over ? Ui.RED : Ui.SOFT);
        boolean mic = checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) == android.content.pm.PackageManager.PERMISSION_GRANTED, key = !K.key(this, K.get(this, "which", K.OWN)).isEmpty();
        step(step3, mic && key, !mic ? "माइक और अपनी चाबी ›" : "अपनी चाबी डालें ›", "✓ माइक और चाबी तैयार ›");
        // बटन चालू हो तो ऐप Recent में न दिखे: वहाँ से हटाने पर POCO/Redmi बटन को भी बंद कर देता है। भुगतान के बीच में रहे, ताकि ब्राउज़र से लौट सकें।
        for (android.app.ActivityManager.AppTask t : getSystemService(android.app.ActivityManager.class).getAppTasks()) t.setExcludeFromRecents(bub && System.currentTimeMillis() >= pollTill);
        boolean on = false;
        for (InputMethodInfo i : getSystemService(InputMethodManager.class).getEnabledInputMethodList()) on |= i.getPackageName().equals(getPackageName());
        step(step1, on, "कीबोर्ड चालू करें", "✓ AI Writer कीबोर्ड चालू है");
        if (getIntent().getBooleanExtra("pay", false)) { getIntent().removeExtra("pay"); scroll.post(() -> scroll.smoothScrollTo(0, payCard.getTop())); }
        if (System.currentTimeMillis() < pollTill) poll(); else ask();
    }
    private void ask() {
        Api.call(this, "/status", new JSONObject(), j -> {
            if (isDestroyed()) return;
            if (j.optBoolean("now_paid")) { pollTill = 0; toast("भुगतान मिल गया। Pro चालू है।"); }
            if (j.has("pays")) list(j.optJSONArray("pays"));
            paint();
            if (j.has("error") && Api.me(this) == null && !Own.on(this)) plan.setText(Api.say(j.optString("error"), j));
            if (seen && System.currentTimeMillis() < pollTill) { payNote.setText("भुगतान की पुष्टि देख रहे हैं… पैसा कट गया हो तो चिंता न करें, Pro अपने-आप खुलेगा।"); Api.UI.removeCallbacks(poll); Api.UI.postDelayed(poll, 5000); }
        });
    }
    private void poll() { if (seen) ask(); }

    private static String day(String d) { return d.length() < 10 ? d : d.substring(8, 10) + "-" + d.substring(5, 7) + "-" + d.substring(0, 4); }

    private void paint() {
        JSONObject m = Api.me(this);
        plans.removeAllViews();
        String own = Own.on(this) ? String.format(java.util.Locale.US, "Writer और Mic आपकी अपनी चाबी पर" + (K.get(this, "which", K.OWN).equals(K.OWN) ? "  •  इस महीने ₹%.2f / ₹%d" : " (मुफ़्त वाली)"), K.spent(this), K.cap(this)) : null;
        if (m == null) { plan.setText(own != null ? own : "जुड़ रहा है…"); payNote.setText("दाम देखने के लिए इंटरनेट चाहिए।"); return; }
        String pool = m.optString("pool");
        plan.setText((pool.equals("pro") ? "Pro चालू, " + day(m.optString("till")) + " तक" : pool.equals("free") ? "मुफ़्त, " + day(m.optString("till")) + " तक" : "मुफ़्त 30 दिन पूरे हुए") + (pool.equals("over") ? "" : "   •   " + Api.left(m)));
        if (own != null) plan.setText(own);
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
            for (android.app.ActivityManager.AppTask t : getSystemService(android.app.ActivityManager.class).getAppTasks()) t.setExcludeFromRecents(false);
            web(j.optString("url"));
        });
    }
}
