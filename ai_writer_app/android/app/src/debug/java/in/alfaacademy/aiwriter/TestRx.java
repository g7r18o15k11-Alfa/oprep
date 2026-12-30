package in.alfaacademy.aiwriter;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;

/** केवल जाँच वाले बिल्ड में: नक़ली सर्वर का पता; और पुराने Android (10) के लिए कीबोर्ड-पैनल के बटनों की सूची, क्योंकि वहाँ uiautomator कीबोर्ड नहीं पढ़ता */
public class TestRx extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        if (i.hasExtra("dump")) {
            StringBuilder s = new StringBuilder();
            Panel p = Panel.last.get();
            if (p != null && p.isAttachedToWindow() && p.getWindowVisibility() == View.VISIBLE) walk(p, s);
            setResultData(s.toString());
            return;
        }
        P.of(c).edit().putString("test_base", i.getStringExtra("base")).commit();
    }
    private static void walk(View v, StringBuilder s) {
        if (v.getVisibility() != View.VISIBLE) return;
        int[] a = new int[2]; v.getLocationOnScreen(a);
        if (v instanceof TextView) s.append(((TextView) v).getText().toString().replace('\n', ' ')).append('~').append(v.getContentDescription() == null ? "" : v.getContentDescription())
            .append('~').append(a[0]).append(',').append(a[1]).append(',').append(a[0] + v.getWidth()).append(',').append(a[1] + v.getHeight()).append('|');
        if (v instanceof ViewGroup) for (int k = 0; k < ((ViewGroup) v).getChildCount(); k++) walk(((ViewGroup) v).getChildAt(k), s);
    }
}
