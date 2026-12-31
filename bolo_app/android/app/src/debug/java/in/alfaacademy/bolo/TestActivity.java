package in.alfaacademy.bolo;

import android.app.Activity;
import android.os.Bundle;
import android.text.InputType;
import android.webkit.WebView;
import android.widget.EditText;
import android.widget.LinearLayout;

/** केवल जाँच वाले बिल्ड में: "दूसरा ऐप" जिसमें लंबा, एक पंक्ति वाला, पासवर्ड और वेब का बॉक्स है */
public class TestActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout l = Ui.col(this); l.setPadding(0, 150, 0, 0);
        l.addView(box("PLAIN", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE)); l.addView(box("LINE", InputType.TYPE_CLASS_TEXT)); l.addView(box("SECRET", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD));
        WebView w = new WebView(this); w.setContentDescription("WEB");
        w.loadData("<body style='margin:0'><textarea aria-label='WEBBOX' style='width:100%;height:120px;font-size:20px'></textarea>", "text/html", "utf-8");
        l.addView(w, new LinearLayout.LayoutParams(-1, 400)); setContentView(l);
    }
    private EditText box(String n, int type) { EditText e = new EditText(this); e.setContentDescription(n); e.setInputType(type); return e; }
}
