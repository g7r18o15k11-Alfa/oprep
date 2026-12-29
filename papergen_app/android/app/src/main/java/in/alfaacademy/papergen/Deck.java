package in.alfaacademy.papergen;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.security.MessageDigest;

/** v2.8: Drive से आती PPT को रखना। पूरी और सही (आकार + md5) होने पर ही असली नाम मिलता है; Android पर निर्भर नहीं, इसलिए अलग से जाँची जाती है। */
final class Deck {
    static final class Err extends Exception { Err(String m) { super(m); } }
    interface Tick { boolean at(long done); }          // false = रोक दो

    private Deck() {}

    static long save(InputStream in, File out, String md5, long all, Tick tick) throws Exception {
        File tmp = new File(out.getParentFile(), "part"); long n = 0, last = 0; boolean done = false;
        try {
            MessageDigest h = MessageDigest.getInstance("MD5"); byte[] b = new byte[65536]; int k;
            try (InputStream i = in; OutputStream o = new FileOutputStream(tmp)) {
                while ((k = i.read(b)) > 0) {
                    o.write(b, 0, k); h.update(b, 0, k); n += k; if (n > all) throw new Err("CHANGED");
                    boolean say = n - last > 300000; if (say) last = n;
                    if (!tick.at(say ? n : -1)) throw new Err("STOP");
                }
            }
            if (n < all) throw new Err("SHORT");
            StringBuilder s = new StringBuilder(); for (byte x : h.digest()) s.append(String.format("%02x", x));
            if (!s.toString().equals(md5)) throw new Err("CHANGED");
            if (!tmp.renameTo(out)) throw new Exception("फ़ाइल नहीं रखी जा सकी");
            done = true; return n;
        } finally { if (!done) tmp.delete(); }
    }

    static void wipe(File f) { File[] l = f.listFiles(); if (l != null) for (File x : l) wipe(x); f.delete(); }

    /** उसी PPT के पुराने रूप हटाना; नया रखने के बाद ही */
    static void keepOnly(File idDir, String md5) { File[] l = idDir.listFiles(); if (l != null) for (File x : l) if (!x.getName().equals(md5)) wipe(x); }
}
