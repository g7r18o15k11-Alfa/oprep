package in.alfaacademy.aiwriter;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.security.KeyStore;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** फ़ोन में रखी छोटी चीज़ें। बोली हुई आवाज़ या लिखा पाठ यहाँ कभी नहीं रखा जाता; चाबियाँ Android Keystore से बंद। AI Writer के हक़ और गिनती वाला P अलग है। */
final class K {
    static final String OWN = "own", FREE = "free";
    static SharedPreferences of(Context c) { return c.getSharedPreferences("mic", Context.MODE_PRIVATE); }
    static String get(Context c, String k, String d) { return of(c).getString(k, d); }
    static void put(Context c, String k, String v) { of(c).edit().putString(k, v).apply(); }
    static boolean on(Context c, String k, boolean d) { return of(c).getBoolean(k, d); }

    private static SecretKey lock() throws Exception {
        KeyStore s = KeyStore.getInstance("AndroidKeyStore"); s.load(null);
        if (s.getKey("mic", null) instanceof SecretKey k) return k;
        KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder("mic", KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return g.generateKey();
    }
    static void setKey(Context c, String which, String key) throws Exception {
        if (key.isEmpty()) { of(c).edit().remove("k_" + which).commit(); return; }
        Cipher x = Cipher.getInstance("AES/GCM/NoPadding"); x.init(Cipher.ENCRYPT_MODE, lock());
        of(c).edit().putString("k_" + which, Base64.encodeToString(x.getIV(), 2) + ":" + Base64.encodeToString(x.doFinal(key.getBytes("UTF-8")), 2)).commit();
    }
    static String key(Context c, String which) {
        String[] v = get(c, "k_" + which, "").split(":");
        if (v.length != 2) return "";
        try {
            Cipher x = Cipher.getInstance("AES/GCM/NoPadding"); x.init(Cipher.DECRYPT_MODE, lock(), new GCMParameterSpec(128, Base64.decode(v[0], 2)));
            return new String(x.doFinal(Base64.decode(v[1], 2)), "UTF-8");
        } catch (Exception e) { return ""; }
    }

    // खपत: निजी चाबी महीने के हिसाब से रुपये; मुफ़्त चाबी दिन के हिसाब से गिनती (Google का दिन अमेरिका के पश्चिमी समय पर बदलता है)
    static String day(String fmt, String zone) { SimpleDateFormat f = new SimpleDateFormat(fmt, Locale.US); f.setTimeZone(TimeZone.getTimeZone(zone)); return f.format(new Date()); }
    static String month() { return "m" + day("yyyyMM", "Asia/Kolkata"); }
    static String freeDay() { return "f" + day("yyyyMMdd", "America/Los_Angeles"); }
    static float spent(Context c) { return of(c).getFloat(month() + "_rs", 0); }
    static int cap(Context c) { return of(c).getInt("cap", 100); }
    static synchronized void spend(Context c, String which, double rs, double sec) {
        String m = month(); SharedPreferences p = of(c); SharedPreferences.Editor e = p.edit();
        if (which.equals(OWN)) e.putFloat(m + "_rs", p.getFloat(m + "_rs", 0) + (float) rs).putFloat(m + "_sec", p.getFloat(m + "_sec", 0) + (float) sec).putInt(m + "_n", p.getInt(m + "_n", 0) + 1);
        else { for (String k : p.getAll().keySet()) if (k.matches("f\\d{8}") && !k.equals(freeDay())) e.remove(k); e.putInt(freeDay(), p.getInt(freeDay(), 0) + 1); }
        e.commit();
    }
    /** उसी बार का बाकी ख़र्च (साफ़ करना) */
    static synchronized void add(Context c, String which, double rs) { if (which.equals(OWN)) of(c).edit().putFloat(month() + "_rs", spent(c) + (float) rs).commit(); }
    private K() {}
}
