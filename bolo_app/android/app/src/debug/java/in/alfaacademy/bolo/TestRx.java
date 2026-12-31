package in.alfaacademy.bolo;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;
import java.io.FileInputStream;

/** केवल जाँच वाले बिल्ड में: नक़ली सर्वर का पता, माइक की जगह PCM फ़ाइल, चाबी/खपत डालना; Android 10 के लिए पैनल के बटनों की सूची (वहाँ uiautomator कीबोर्ड नहीं पढ़ता) */
public class TestRx extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        try {
            if (i.hasExtra("base")) Gem.base = i.getStringExtra("base");
            if (i.hasExtra("pcm")) { String f = i.getStringExtra("pcm"); Rec.fake = f.equals("mic") ? null : () -> { try { return new FileInputStream(c.getExternalFilesDir(null) + "/" + f); } catch (Exception e) { throw new RuntimeException(e); } }; }
            for (String k : new String[]{P.OWN, P.FREE}) if (i.hasExtra(k)) P.setKey(c, k, i.getStringExtra(k).equals("-") ? "" : i.getStringExtra(k));
            if (i.hasExtra("rs")) P.of(c).edit().putFloat(P.month() + "_rs", Float.parseFloat(i.getStringExtra("rs"))).commit();
            for (String k : new String[]{"auto", "home", "hush"}) if (i.hasExtra(k)) P.of(c).edit().putBoolean(k, i.getStringExtra(k).equals("1")).commit();
            if (i.hasExtra("dump")) {
                StringBuilder s = new StringBuilder(); Pad p = Pad.last.get();
                if (p != null && p.isAttachedToWindow() && p.getWindowVisibility() == View.VISIBLE) walk(p, s);
                setResultData(s.toString()); return;
            }
            setResultData("rs=" + P.spent(c) + " free=" + P.of(c).getInt(P.freeDay(), 0) + " n=" + P.of(c).getInt(P.month() + "_n", 0) + " own=" + P.key(c, P.OWN) + " khula=" + P.of(c).getAll().toString().contains("AIzaTEST"));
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
