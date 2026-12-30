package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageInfo;
import android.os.Build;
import android.os.Bundle;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

/** "ऐप के बारे में": संस्करण और build असली APK से; नीचे की सूची हर नए संस्करण में बदलें। */
public class AboutActivity extends Activity {
    private static final String V = "0.4.0", DAY = "30 दिसंबर 2026";      // यह ब्योरा इसी संस्करण का है; APK अलग निकला तो "नया" नहीं दिखता
    private static final String[] NEW = {
        "तैरते बटन की जगह कीबोर्ड वाला पैनल",
        "चुने हुए पाठ पर सीधे छोटे मेन्यू से AI",
        "Pro का भुगतान ऐप से ही, Razorpay पर",
        "\"मेरी जानकारी\": नाम-पता एक बार लिखें, आवेदन में अपने-आप लगे"};
    private static final String[][] FEAT = {
        {"लिखना", "दूसरे ऐप के टेक्स्ट बॉक्स में, AI Writer कीबोर्ड से", "लिखो, सुधारो, बेहतर करो, जवाब दो", "औपचारिक, विनम्र या दोस्ताना ढंग", "छोटा करो, बड़ा करो, हैशटैग", "हिंदी और English में अनुवाद"},
        {"भाषा", "हिंदी, English, Hinglish या अपने-आप"},
        {"जवाब आने पर", "एक बटन से बॉक्स में लगाना, या कॉपी", "फिर से लिखवाना, और \"पहले जैसा\" से पुराना पाठ वापस"},
        {"और रास्ते", "पाठ चुनकर छोटे मेन्यू से, कीबोर्ड बदले बिना", "किसी ऐप से पाठ \"शेयर\" करके"},
        {"आपकी जानकारी", "बिना बटन दबाए आपका लिखा कहीं नहीं भेजा जाता", "पासवर्ड वाले बॉक्स में कुछ नहीं पढ़ता", "\"मेरी जानकारी\" फ़ोन में रहती है; \"लिखो\", \"जवाब दो\" और \"औपचारिक\" में साथ जाती है"}};
    private static final int[] ICON = {R.drawable.i_write, R.drawable.i_hi, R.drawable.i_copy, R.drawable.i_open, R.drawable.i_shield};   // FEAT के क्रम में

    static PackageInfo apk(Context c) { try { return c.getPackageManager().getPackageInfo(c.getPackageName(), 0); } catch (Exception e) { return new PackageInfo(); } }
    static String version(Context c) { String v = apk(c).versionName; return v == null ? "" : v; }
    @SuppressWarnings("deprecation")
    private static long build(Context c) { PackageInfo p = apk(c); return Build.VERSION.SDK_INT >= 28 ? p.getLongVersionCode() : p.versionCode; }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        String v = version(this);
        boolean same = v.equals(V);
        LinearLayout page = Ui.page(this), bar = Ui.row(this);
        bar.addView(new Btn(this, R.drawable.i_back, "", Btn.SOFT, this::finish).say("वापस"), Ui.lp(Ui.dp(this, 48), Ui.dp(this, 48), 0));
        TextView h = Ui.text(this, "ऐप के बारे में", 20, Ui.INK, true);
        h.setPadding(Ui.dp(this, 12), 0, 0, 0);
        bar.addView(h, Ui.lp(0, -2, 1));
        page.addView(bar);

        LinearLayout top = Ui.row(this), name = Ui.col(this);
        int p = Ui.dp(this, 16);
        top.setPadding(p, p, p, p); top.setBackground(Ui.glow(this, 18));
        top.addView(Ui.badge(this, R.drawable.i_rewrite, Ui.WHITE, 0x33FFFFFF, 48));
        name.setPadding(Ui.dp(this, 12), 0, Ui.dp(this, 8), 0);
        name.addView(Ui.text(this, "AI Writer", 19, Ui.WHITE, true));
        name.addView(Ui.text(this, "ALFA ACADEMY\nबिल्ड " + build(this) + (same ? "  •  " + DAY : ""), 12.5f, 0xFFE9E4FF, false));
        top.addView(name, Ui.lp(0, -2, 1));
        TextView n = Ui.text(this, v, 26, Ui.WHITE, true);
        n.setContentDescription("संस्करण " + v);
        top.addView(n);
        page.addView(top, Ui.fill(this, 14));

        if (same) { LinearLayout l = Ui.card(page, R.drawable.i_spark, "इस संस्करण में नया"); for (String s : NEW) item(l, R.drawable.i_ok, s); }
        LinearLayout l = Ui.card(page, R.drawable.i_text, "इस ऐप में क्या-क्या है");
        for (int k = 0; k < FEAT.length; k++) {
            LinearLayout r = Ui.row(this);
            r.addView(Ui.badge(this, ICON[k], Ui.MAIN, Ui.PALE, 28));
            TextView t = Ui.text(this, FEAT[k][0], 15, Ui.INK, true); t.setPadding(Ui.dp(this, 10), 0, 0, 0);
            r.addView(t, Ui.lp(0, -2, 1));
            l.addView(r, Ui.fill(this, 14));
            for (int i = 1; i < FEAT[k].length; i++) item(l, R.drawable.i_ok, FEAT[k][i]);
        }
    }
    private void item(LinearLayout l, int icon, String s) {
        LinearLayout r = new LinearLayout(this);
        ImageView m = new ImageView(this);
        m.setImageResource(icon); m.setColorFilter(Ui.GREEN);
        LinearLayout.LayoutParams lp = Ui.lp(Ui.dp(this, 14), Ui.dp(this, 14), 0);
        lp.topMargin = Ui.dp(this, 5); lp.setMarginStart(Ui.dp(this, 7)); lp.setMarginEnd(Ui.dp(this, 17));
        r.addView(m, lp);
        r.addView(Ui.text(this, s, 14.5f, Ui.INK, false), Ui.lp(0, -2, 1));
        l.addView(r, Ui.fill(this, 6));
    }
}
