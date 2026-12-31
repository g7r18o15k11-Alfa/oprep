package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.Intent;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.WindowInsets;
import android.widget.FrameLayout;

/** पाठ चुनकर "AI Writer" दबाने पर, या किसी ऐप से पाठ "शेयर" करने पर। कीबोर्ड चालू किए बिना भी चलता है। */
public class TextActivity extends Activity implements Panel.Host {
    private String text = "";
    private boolean canPut;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Intent i = getIntent();
        boolean picked = Intent.ACTION_PROCESS_TEXT.equals(i.getAction());
        CharSequence t = i.getCharSequenceExtra(picked ? Intent.EXTRA_PROCESS_TEXT : Intent.EXTRA_TEXT);
        text = t == null ? "" : t.toString();
        canPut = picked && !i.getBooleanExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, false);
        Panel p = new Panel(this, this, 290);
        p.setBackground(Ui.box(this, Ui.BG, 0, 16));
        FrameLayout f = new FrameLayout(this);
        f.setOnClickListener(v -> finish());
        p.setClickable(true);
        f.addView(p, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        f.setOnApplyWindowInsetsListener((v, w) -> {
            v.setPadding(0, 0, 0, Build.VERSION.SDK_INT >= 30 ? w.getInsets(WindowInsets.Type.systemBars()).bottom : w.getSystemWindowInsetBottom());
            return w;
        });
        setContentView(f);
        getWindow().setLayout(-1, -1);
        p.open();
    }
    @Override public String read() { return text; }
    @Override public boolean put(String from, String to) {
        setResult(RESULT_OK, new Intent().putExtra(Intent.EXTRA_PROCESS_TEXT, to));
        finish();
        return true;
    }
    @Override public boolean canPut() { return canPut; }
    @Override public void back() { finish(); }
    @Override public Runnable tabs() { return null; }
    @Override public void app(String page) { startActivity((page.equals("mic") ? new Intent(this, MicActivity.class) : new Intent(this, MainActivity.class).putExtra("pay", page.equals("pay"))).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); finish(); }
}
