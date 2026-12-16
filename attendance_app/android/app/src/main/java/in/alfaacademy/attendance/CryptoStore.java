package in.alfaacademy.attendance;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/**
 * हाज़िरी-डेटा का लोकल कैश (फ़ोन नंबर आदि) — Android Keystore की AES-256-GCM चाबी से एन्क्रिप्ट।
 * चाबी फ़ोन के Keystore से बाहर नहीं निकलती; फ़ाइल = 12 byte IV + ciphertext।
 */
final class CryptoStore {
    private static final String ALIAS = "alfa_att_store_v1";
    private static final String DIR = "secure";

    private CryptoStore() {}

    private static SecretKey key() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if (ks.containsAlias(ALIAS)) {
            return ((KeyStore.SecretKeyEntry) ks.getEntry(ALIAS, null)).getSecretKey();
        }
        KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(ALIAS,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build());
        return g.generateKey();
    }

    private static File file(Context c, String name) {
        String safe = name.replaceAll("[^A-Za-z0-9_\\-]", "_");
        File d = new File(c.getFilesDir(), DIR);
        if (!d.exists()) d.mkdirs();
        return new File(d, safe + ".bin");
    }

    static synchronized boolean put(Context c, String name, String value) {
        File f = file(c, name);
        if (value == null) { f.delete(); return true; }
        try {
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            ci.init(Cipher.ENCRYPT_MODE, key());
            byte[] iv = ci.getIV();
            byte[] ct = ci.doFinal(value.getBytes(StandardCharsets.UTF_8));
            File tmp = new File(f.getPath() + ".tmp");
            try (FileOutputStream o = new FileOutputStream(tmp)) {
                o.write(iv);
                o.write(ct);
                o.getFD().sync();
            }
            return tmp.renameTo(f);
        } catch (Exception e) {
            return false;
        }
    }

    static synchronized String get(Context c, String name) {
        File f = file(c, name);
        if (!f.exists()) return null;
        try (InputStream in = new FileInputStream(f)) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] buf = new byte[16384];
            int n;
            while ((n = in.read(buf)) > 0) b.write(buf, 0, n);
            byte[] all = b.toByteArray();
            if (all.length < 13) return null;
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            byte[] iv = new byte[12];
            System.arraycopy(all, 0, iv, 0, 12);
            ci.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, iv));
            byte[] pt = ci.doFinal(all, 12, all.length - 12);
            return new String(pt, StandardCharsets.UTF_8);
        } catch (Exception e) {
            return null;
        }
    }
}
