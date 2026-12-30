package in.alfaacademy.aiwriter;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.widget.FrameLayout;
import android.widget.LinearLayout;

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
        Panel p = new Panel(this, this, getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE ? 170 : 304);
        GradientDrawable g = Ui.box(this, Ui.BG, 0, 0);
        float r = Ui.dp(this, 22); g.setCornerRadii(new float[]{r, r, r, r, 0, 0, 0, 0});
        p.setBackground(g);
        View bar = new View(this); bar.setBackground(Ui.box(this, Ui.EDGE, 0, 2));
        LinearLayout.LayoutParams bp = Ui.lp(Ui.dp(this, 38), Ui.dp(this, 4), 0); bp.gravity = Gravity.CENTER_HORIZONTAL; bp.bottomMargin = Ui.dp(this, 8);
        p.addView(bar, 0, bp);
        int side = Ui.dp(this, 14), foot = Ui.dp(this, 12);
        p.setPadding(side, Ui.dp(this, 10), side, foot);
        FrameLayout f = new FrameLayout(this);
        f.setOnClickListener(v -> finish());
        p.setClickable(true);
        f.addView(p, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        f.setOnApplyWindowInsetsListener((v, w) -> {
            p.setPadding(side, p.getPaddingTop(), side, foot + (Build.VERSION.SDK_INT >= 30 ? w.getInsets(WindowInsets.Type.systemBars()).bottom : w.getSystemWindowInsetBottom()));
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
    @Override public boolean typing() { return false; }
    @Override public void back() { finish(); }
    @Override public void app(boolean pay) { startActivity(new Intent(this, MainActivity.class).putExtra("pay", pay).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); finish(); }
}
