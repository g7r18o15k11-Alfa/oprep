package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.os.Bundle;
import android.text.InputType;
import android.webkit.WebView;
import android.widget.EditText;
import android.widget.LinearLayout;

/** केवल जाँच वाले बिल्ड में, अलग task में: "दूसरा ऐप" जिसमें सादा, पासवर्ड और वेब का बॉक्स है */
public class TestActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout l = Ui.col(this);
        l.setPadding(0, 150, 0, 0);
        EditText a = new EditText(this), p = new EditText(this);
        a.setContentDescription("PLAIN"); a.setMaxLines(3);
        p.setContentDescription("SECRET"); p.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        WebView w = new WebView(this);
        w.setContentDescription("WEB");
        w.loadData("<body style='margin:0'><textarea aria-label='WEBBOX' style='width:100%;height:120px;font-size:20px'></textarea>", "text/html", "utf-8");
        l.addView(a); l.addView(p); l.addView(w, new LinearLayout.LayoutParams(-1, 400));
        setContentView(l);
    }
}
