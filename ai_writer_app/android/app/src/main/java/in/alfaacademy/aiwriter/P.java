package in.alfaacademy.aiwriter;

import android.content.Context;
import android.content.SharedPreferences;
import android.provider.Settings;
import java.security.MessageDigest;

/** फ़ोन में रखी छोटी चीज़ें। छात्र का लिखा पाठ यहाँ कभी नहीं रखा जाता। */
final class P {
    static SharedPreferences of(Context c) { return c.getSharedPreferences("aiw", Context.MODE_PRIVATE); }
    static String get(Context c, String k) { return of(c).getString(k, ""); }
    static void put(Context c, String k, String v) { of(c).edit().putString(k, v).apply(); }
    static boolean agreed(Context c) { return "1".equals(get(c, "agree")); }

    /** फ़ोन की पहचान: ANDROID_ID का sha256। ऐप दोबारा डालने पर वही रहती है, इसलिए ख़रीदा Pro नहीं जाता। */
    static String did(Context c) {
        try {
            String a = Settings.Secure.getString(c.getContentResolver(), Settings.Secure.ANDROID_ID);
            byte[] h = MessageDigest.getInstance("SHA-256").digest(("aiw1|" + a).getBytes("UTF-8"));
            StringBuilder s = new StringBuilder();
            for (byte b : h) s.append(String.format("%02x", b));
            return s.toString();
        } catch (Exception e) { throw new RuntimeException(e); }
    }
    private P() {}
}
