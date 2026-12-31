package in.alfaacademy.aiwriter;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;
import java.io.FileInputStream;

/** केवल जाँच वाले बिल्ड में: नक़ली सर्वर और नक़ली Google का पता, माइक की जगह PCM फ़ाइल, चाबी/खपत डालना; और हमारे पैनल व तैरते बटन के टुकड़ों की सूची (uiautomator इन्हें हर Android पर नहीं पढ़ता) */
public class TestRx extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        try {
            if (i.hasExtra("base")) P.of(c).edit().putString("test_base", i.getStringExtra("base")).commit();
            if (i.hasExtra("gem")) Gem.base = i.getStringExtra("gem");
            if (i.hasExtra("pcm")) { String f = i.getStringExtra("pcm"); Rec.fake = f.equals("mic") ? null : () -> { try { return new FileInputStream(c.getExternalFilesDir(null) + "/" + f); } catch (Exception e) { throw new RuntimeException(e); } }; }
            for (String k : new String[]{K.OWN, K.FREE}) if (i.hasExtra(k)) K.setKey(c, k, i.getStringExtra(k).equals("-") ? "" : i.getStringExtra(k));
            if (i.hasExtra("clip")) Ui.copy(c, i.getStringExtra("clip"));
            if (i.hasExtra("which")) K.put(c, "which", i.getStringExtra("which"));
            if (i.hasExtra("rs")) K.of(c).edit().putFloat(K.month() + "_rs", Float.parseFloat(i.getStringExtra("rs"))).commit();
            for (String k : new String[]{"auto", "home", "hush", "wr"}) if (i.hasExtra(k)) K.of(c).edit().putBoolean(k, i.getStringExtra(k).equals("1")).commit();
            if (i.hasExtra("dump")) {
                StringBuilder s = new StringBuilder(); Panel p = Panel.last.get(); Pad q = Pad.last.get();
                for (View v : new View[]{p, q}) if (v != null && v.isShown() && v.isAttachedToWindow() && v.getWindowVisibility() == View.VISIBLE) walk(v, s);
                if (Bub.live != null) for (View v : Bub.live.all()) if (v != null && v.isShown()) walk(v, s);
                setResultData(s.toString()); return;
            }
            setResultData("rs=" + K.spent(c) + " free=" + K.of(c).getInt(K.freeDay(), 0) + " n=" + K.of(c).getInt(K.month() + "_n", 0) + " bub=" + (Bub.live != null) + " can=" + android.provider.Settings.canDrawOverlays(c) + " on=" + K.on(c, "bub", false) + " why=" + Bub.why + " own=" + K.key(c, K.OWN) + " khula=" + K.of(c).getAll().toString().contains("AIzaTEST"));
        } catch (Exception e) { setResultData("ERR " + e); }
    }
    private static void walk(View v, StringBuilder s) {
        if (v.getVisibility() != View.VISIBLE) return;
        int[] a = new int[2]; v.getLocationOnScreen(a);
        if (v instanceof TextView || v.getContentDescription() != null) s.append(v instanceof TextView t ? t.getText().toString().replace('\n', ' ') : "").append('~').append(v.getContentDescription() == null ? "" : v.getContentDescription())
            .append('~').append(a[0]).append(',').append(a[1]).append(',').append(a[0] + v.getWidth()).append(',').append(a[1] + v.getHeight()).append('|');
        if (v instanceof ViewGroup g) for (int k = 0; k < g.getChildCount(); k++) walk(g.getChildAt(k), s);
    }
}
