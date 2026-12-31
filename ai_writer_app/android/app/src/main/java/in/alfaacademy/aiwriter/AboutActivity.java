package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageInfo;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

/** "ऐप के बारे में": संस्करण और build असली APK से; नीचे की सूची हर नए संस्करण में बदलें। */
public class AboutActivity extends Activity {
    private static final String V = "0.5.0", DAY = "31 दिसंबर 2026";      // यह ब्योरा इसी संस्करण का है; APK अलग निकला तो "नया" नहीं दिखता
    private static final String[] NEW = {
        "तैरता बटन: हर ऐप के ऊपर, छूने पर Writer और Mic",
        "Mic: बोलकर साफ़ हिंदी या English लिखना (\"ALFA बोलो\" अब इसी में)",
        "अपनी Gemini चाबी से Writer और Mic, महीने की एक ख़र्च-सीमा के साथ",
        "कीबोर्ड में ऊपर Writer और Mic के टैब"};
    private static final String[][] FEAT = {
        {"तैरता बटन", "हर ऐप के किनारे पर, खींचकर कहीं भी", "छूने पर दो विकल्प: Writer और Mic", "✕ पर छोड़कर, सूचना से या ऐप से बंद", "फ़ोन दोबारा चालू होने पर अपने-आप लौटता है"},
        {"बोलकर लिखना (Mic)", "हिंदी, English या मिला-जुला; हकलाना और ग़लत सुने शब्द ठीक करके", "\"मेरे शब्द\": अपने नाम और ख़ास शब्द सही लिखे जाएँ", "लिखकर अपने-आप पिछले कीबोर्ड पर वापस", "इंटरनेट टूटे तो बोली हुई बात 10 मिनट बची रहती है"},
        {"अपनी चाबी और ख़र्च", "निजी और मुफ़्त, दो चाबियाँ; कौन-सी चालू है, हमेशा दिखता है", "Writer और Mic दोनों की महीने की एक सीमा"},
        {"लिखना", "दूसरे ऐप के टेक्स्ट बॉक्स में, AI Writer कीबोर्ड से", "लिखो, सुधारो, बेहतर करो, जवाब दो", "औपचारिक, विनम्र या दोस्ताना ढंग", "छोटा करो, बड़ा करो, हैशटैग", "हिंदी और English में अनुवाद"},
        {"भाषा", "हिंदी, English, Hinglish या अपने-आप"},
        {"जवाब आने पर", "एक बटन से बॉक्स में लगाना, या कॉपी", "फिर से लिखवाना, और \"पहले जैसा\" से पुराना पाठ वापस"},
        {"और रास्ते", "पाठ चुनकर छोटे मेन्यू से, कीबोर्ड बदले बिना", "किसी ऐप से पाठ \"शेयर\" करके"},
        {"आपकी जानकारी", "बिना बटन दबाए आपका लिखा कहीं नहीं भेजा जाता", "पासवर्ड वाले बॉक्स में कुछ नहीं पढ़ता", "\"मेरी जानकारी\" फ़ोन में रहती है; \"लिखो\", \"जवाब दो\" और \"औपचारिक\" में साथ जाती है"}};

    static PackageInfo apk(Context c) { try { return c.getPackageManager().getPackageInfo(c.getPackageName(), 0); } catch (Exception e) { return new PackageInfo(); } }
    static String version(Context c) { String v = apk(c).versionName; return v == null ? "" : v; }
    @SuppressWarnings("deprecation")
    private static long build(Context c) { PackageInfo p = apk(c); return Build.VERSION.SDK_INT >= 28 ? p.getLongVersionCode() : p.versionCode; }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        String v = version(this);
        boolean same = v.equals(V);
        LinearLayout page = Ui.page(this);
        LinearLayout bar = Ui.row(this);
        TextView back = Ui.button(this, "‹", false, this::finish);
        back.setTextSize(22); back.setContentDescription("वापस");
        bar.addView(back, Ui.lp(Ui.dp(this, 48), Ui.dp(this, 48), 0));
        TextView h = Ui.text(this, "ऐप के बारे में", 20, Ui.INK, true);
        h.setPadding(Ui.dp(this, 12), 0, 0, 0);
        bar.addView(h, Ui.lp(0, -2, 1));
        page.addView(bar);

        LinearLayout top = Ui.row(this), name = Ui.col(this);
        name.addView(Ui.text(this, "AI Writer", 20, Ui.INK, true));
        name.addView(Ui.text(this, "ALFA ACADEMY\nबिल्ड " + build(this) + (same ? "  •  " + DAY : ""), 13.5f, Ui.SOFT, false));
        top.addView(name, Ui.lp(0, -2, 1));
        TextView n = Ui.text(this, v, 32, Ui.MAIN, true);
        n.setGravity(Gravity.END); n.setContentDescription("संस्करण " + v);
        top.addView(n);
        page.addView(top, Ui.fill(this, 14));
        View line = new View(this); line.setBackgroundColor(Ui.MAIN);
        LinearLayout.LayoutParams lp = Ui.fill(this, 10); lp.height = Ui.dp(this, 2);
        page.addView(line, lp);

        if (same) { head(page, "इस संस्करण में नया"); for (String s : NEW) item(page, s); }
        head(page, "इस ऐप में क्या-क्या है");
        for (String[] f : FEAT) {
            page.addView(Ui.text(this, f[0], 15, Ui.INK, true), Ui.fill(this, 8));
            for (int i = 1; i < f.length; i++) item(page, f[i]);
        }
    }
    private void head(LinearLayout l, String s) {
        TextView t = Ui.text(this, s, 17, Ui.MAIN, true);
        if (Build.VERSION.SDK_INT >= 28) t.setAccessibilityHeading(true);
        l.addView(t, Ui.fill(this, 16));
    }
    private void item(LinearLayout l, String s) {
        LinearLayout r = new LinearLayout(this);
        r.addView(Ui.text(this, "•", 15, Ui.MAIN, true), Ui.lp(Ui.dp(this, 16), -2, 0));
        r.addView(Ui.text(this, s, 15, Ui.INK, false), Ui.lp(0, -2, 1));
        l.addView(r, Ui.fill(this, 3));
    }
}
