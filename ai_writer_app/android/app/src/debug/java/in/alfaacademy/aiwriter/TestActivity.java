package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.Intent;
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
        EditText a = new EditText(this), n = new EditText(this), p = new EditText(this);
        n.setContentDescription("LINE"); n.setInputType(InputType.TYPE_CLASS_TEXT);
        a.setContentDescription("PLAIN"); a.setMaxLines(3);
        p.setContentDescription("SECRET"); p.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        WebView w = new WebView(this);
        w.setContentDescription("WEB");
        w.loadData("<body style='margin:0'><textarea aria-label='WEBBOX' style='width:100%;height:120px;font-size:20px'></textarea>", "text/html", "utf-8");
        l.addView(a); l.addView(n); l.addView(p); l.addView(w, new LinearLayout.LayoutParams(-1, 400));
        setContentView(l);
        box = a;
        String pick = getIntent().getStringExtra("pick");   // चुने पाठ वाला रास्ता, जैसा दूसरा ऐप करता है
        if (pick != null && b == null) {
            a.setText(pick);
            startActivityForResult(new Intent(Intent.ACTION_PROCESS_TEXT).setType("text/plain").setPackage(getPackageName()).putExtra(Intent.EXTRA_PROCESS_TEXT, pick), 1);
        }
    }
    private EditText box;
    @Override protected void onActivityResult(int q, int r, Intent d) { if (r == RESULT_OK && d != null) box.setText(d.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)); }
}
