package in.alfaacademy.academy;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.security.KeyStore;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/**
 * फ़ोन में रखा डेटा: Android Keystore की AES-256-GCM चाबी से एन्क्रिप्ट। फ़ाइल = 12 byte IV + ciphertext।
 * हर लिखाई पर पिछली प्रति .bak में रहती है; नई न खुले तो वही मिलती है। दोनों न खुलें तो BAD लौटता है,
 * ताकि ऐप "डेटा नहीं है" समझकर नया शुरू न कर दे।
 */
final class CryptoStore {
    private static final String ALIAS = "alfa_academy_store_v1", DIR = "secure";
    static final String BAD = "!BAD";

    private CryptoStore() {}

    private static SecretKey key() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if (ks.containsAlias(ALIAS)) return ((KeyStore.SecretKeyEntry) ks.getEntry(ALIAS, null)).getSecretKey();
        KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256).build());
        return g.generateKey();
    }

    private static File dir(Context c) { File d = new File(c.getFilesDir(), DIR); if (!d.exists()) d.mkdirs(); return d; }
    private static String safe(String n) { return n.replaceAll("[^A-Za-z0-9_\\-]", "_"); }

    static synchronized boolean put(Context c, String name, String value) {
        File f = new File(dir(c), safe(name) + ".bin"), bak = new File(dir(c), safe(name) + ".bak"), tmp = new File(dir(c), safe(name) + ".tmp");
        if (value == null) { bak.delete(); return !f.exists() || f.delete(); }
        try {
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            ci.init(Cipher.ENCRYPT_MODE, key());
            byte[] iv = ci.getIV(), ct = ci.doFinal(value.getBytes(StandardCharsets.UTF_8));
            try (FileOutputStream o = new FileOutputStream(tmp)) { o.write(iv); o.write(ct); o.getFD().sync(); }
            if (f.exists()) { bak.delete(); f.renameTo(bak); }
            return tmp.renameTo(f);
        } catch (Exception e) { return false; }
    }

    private static String read(File f) throws Exception {
        byte[] all = Files.readAllBytes(f.toPath());
        if (all.length < 13) throw new Exception("short");
        Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
        ci.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, all, 0, 12));
        return new String(ci.doFinal(all, 12, all.length - 12), StandardCharsets.UTF_8);
    }

    static synchronized String get(Context c, String name) {
        File f = new File(dir(c), safe(name) + ".bin"), bak = new File(dir(c), safe(name) + ".bak");
        if (!f.exists() && !bak.exists()) return null;
        for (File x : new File[]{f, bak}) if (x.exists()) try { return read(x); } catch (Exception ignored) {}
        return BAD;
    }

    /** prefix से शुरू होने वाले नाम, "," से जुड़े */
    static synchronized String keys(Context c, String prefix) {
        StringBuilder b = new StringBuilder();
        String[] l = dir(c).list();
        if (l != null) for (String n : l) if (n.startsWith(prefix) && n.endsWith(".bin")) b.append(b.length() > 0 ? "," : "").append(n, 0, n.length() - 4);
        return b.toString();
    }
}
