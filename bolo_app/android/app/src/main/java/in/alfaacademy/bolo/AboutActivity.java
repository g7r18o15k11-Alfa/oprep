package in.alfaacademy.bolo;

import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageInfo;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;

/** "ऐप के बारे में": संस्करण और build असली APK से; ब्योरा assets/about.json से, जो निजी है और APK पर चाबी लगाते समय जुड़ता है (repo सार्वजनिक है)। */
public class AboutActivity extends Activity {
    static PackageInfo apk(Context c) { try { return c.getPackageManager().getPackageInfo(c.getPackageName(), 0); } catch (Exception e) { return new PackageInfo(); } }
    static String version(Context c) { String v = apk(c).versionName; return v == null ? "" : v; }
    @SuppressWarnings("deprecation")
    private static long build(Context c) { PackageInfo p = apk(c); return Build.VERSION.SDK_INT >= 28 ? p.getLongVersionCode() : p.versionCode; }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        String v = version(this);
        JSONObject j;
        try (java.io.InputStream in = getAssets().open("about.json")) { j = new JSONObject(new String(in.readAllBytes(), "UTF-8")); } catch (Exception e) { j = new JSONObject(); }
        boolean same = v.equals(j.optString("v"));                       // दूसरे संस्करण का ब्योरा हो तो "नया" नहीं दिखता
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
        name.addView(Ui.text(this, "ALFA बोलो", 20, Ui.INK, true));
        name.addView(Ui.text(this, "ALFA ACADEMY\nबिल्ड " + build(this) + (same ? "  •  " + j.optString("day") : ""), 13.5f, Ui.SOFT, false));
        top.addView(name, Ui.lp(0, -2, 1));
        TextView n = Ui.text(this, v, 32, Ui.MAIN, true);
        n.setGravity(Gravity.END); n.setContentDescription("संस्करण " + v);
        top.addView(n);
        page.addView(top, Ui.fill(this, 14));
        View line = new View(this); line.setBackgroundColor(Ui.MAIN);
        LinearLayout.LayoutParams lp = Ui.fill(this, 10); lp.height = Ui.dp(this, 2);
        page.addView(line, lp);

        if (same) { head(page, "इस संस्करण में नया"); list(page, j.optJSONArray("new"), 0); }
        JSONArray f = j.optJSONArray("feat");
        if (f != null) head(page, "इस ऐप में क्या-क्या है");
        for (int i = 0; f != null && i < f.length(); i++) { page.addView(Ui.text(this, f.optJSONArray(i).optString(0), 15, Ui.INK, true), Ui.fill(this, 8)); list(page, f.optJSONArray(i), 1); }
    }
    private void list(LinearLayout l, JSONArray a, int from) { for (int i = from; a != null && i < a.length(); i++) item(l, a.optString(i)); }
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
