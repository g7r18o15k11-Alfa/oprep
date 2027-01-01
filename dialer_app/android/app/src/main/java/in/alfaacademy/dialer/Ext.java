package in.alfaacademy.dialer;

import android.Manifest;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.media.AudioManager;
import android.os.Handler;
import android.os.Looper;
import android.provider.CallLog;
import android.telephony.TelephonyManager;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * बाहरी कॉल: फ़ोन का अपना डायलर डिफ़ॉल्ट है (रिकॉर्डिंग उसी की), ALFA फ़ोन केवल ऊपर कार्ड दिखाता है।
 * ख़बर दो रास्तों से आती है और अकेला कोई एक भी काफ़ी है: (1) फ़ोन की स्थिति (PhoneReceiver), (2) कॉलर ID की भूमिका (ScreenService)।
 * यह कॉल को कभी उठाता, काटता या बदलता नहीं। सब कुछ :call प्रक्रिया के मुख्य thread पर।
 */
final class Ext {
    static final int IDLE = 0, RING = 1, TALK = 2;

    static int st;                       // अभी की कॉल
    static String num = "", other = "";  // other: इसी बीच आई या लगाई दूसरी कॉल
    static boolean in, dismissed = true, mini = true, opened, away;
    static long began, start, ended;     // start: बात कब से (आने वाली कॉल में ही पक्का पता होता है)
    static long talkMs;                  // कॉल-सूची से; 0 = अभी पता नहीं, -1 = बात नहीं हुई
    static String why = "", hist = "", line = "";       // line: इस कॉल में लिखा नोट जैसा भंडार में गया
    static Who who = new Who();

    private static boolean seen, hush, sos;
    private static int zero, gen;
    private static final Handler h = new Handler(Looper.getMainLooper());
    private static final ExecutorService io = Executors.newSingleThreadExecutor();

    private Ext() {}

    static boolean on() { return st != IDLE; }
    static boolean shown(Context c) { return !dismissed && !away && !num.isEmpty() && !sos && !(st == RING && hush) && PopService.overlay(c); }
    static boolean up() { return ExtWin.one != null; }

    /** ALFA फ़ोन ख़ुद कॉल संभाल रहा हो तो यह हिस्सा चुप रहे, वरना दो-दो कार्ड आएँगे */
    private static boolean ours(Context c) { return Calls.svc != null || Tel.isDefault(c) && !App.safe(c); }

    // ================= ख़बरें =================
    static void phone(Context c, String s, String n) {
        if (ours(c)) { if (st != IDLE) quit(c); return; }
        String k = n == null ? "" : n.trim();
        if (TelephonyManager.EXTRA_STATE_IDLE.equals(s)) { if (st != IDLE) end(c); return; }
        boolean ring = TelephonyManager.EXTRA_STATE_RINGING.equals(s);
        if (st == IDLE) { begin(c, ring, k); seen = true; }
        else if (ring && st == TALK && seen) { if (!same(k)) second(c, k, false); }
        else {
            seen = true;
            if (num.isEmpty() && !k.isEmpty()) number(c, k);
            if (!ring && st == RING) talk(c);
        }
        render(c);
    }

    /** कॉलर ID: Android घंटी से पहले बताता है, इसलिए seen अभी नहीं */
    static void screen(Context c, boolean incoming, String n) {
        if (ours(c)) return;
        String k = n == null ? "" : n.trim();
        if (st == IDLE) begin(c, incoming, k);
        else if (num.isEmpty()) { if (!k.isEmpty()) number(c, k); }
        else if (!same(k) && !k.isEmpty()) second(c, k, !incoming);
        render(c);
    }

    private static boolean same(String k) { return k.isEmpty() || Db.key(k).equals(Db.key(num)); }

    private static void begin(Context c, boolean incoming, String n) {
        gen++;
        in = incoming;
        st = incoming ? RING : TALK;
        began = System.currentTimeMillis();
        start = ended = talkMs = 0;
        zero = 0;
        seen = opened = away = false;
        dismissed = false;
        mini = true;
        why = other = "";
        try { Ui.load(c); } catch (Exception ignored) {}
        number(c, n);
        h.removeCallbacksAndMessages(null);
        h.postDelayed(new Poll(c), 500);
    }

    private static void number(Context c, String n) {
        if (ExtWin.one != null) ExtWin.one.rest();            // अधूरा लिखा नोट पुराने नंबर पर ही सहेजा जाए
        num = n;
        line = hist = "";
        who = new Who();
        who.num = n;
        who.key = Db.key(n);
        who.name = Who.pretty(n);
        sos = !n.isEmpty() && Tel.emergency(c, n);
        hush = in && ScreenService.hush(c, n);
        look(c);
    }

    /** दूसरी कॉल: आई हुई कॉल पर कार्ड पहली का ही रहे (उठाई या नहीं, यह फ़ोन पक्का नहीं बताता); ख़ुद लगाई हो तो नई का */
    private static void second(Context c, String k, boolean mine) {
        if (k.isEmpty() || Tel.emergency(c, k)) return;
        if (mine) { String o = num; in = false; start = 0; number(c, k); other = o; }
        else if (dismissed) { String o = num; start = 0; number(c, k); other = o; dismissed = false; mini = true; }       // पहली का कार्ड हटा चुके थे: नई कॉल अपना कार्ड लाए
        else other = k;
    }

    static void swap(Context c) {
        String o = num;
        if (other.isEmpty()) return;
        number(c, other);
        other = o;
        render(c);
    }

    private static void talk(Context c) { st = TALK; if (in) start = System.currentTimeMillis(); }

    private static void end(Context c) {
        boolean missed = in && st == RING;
        st = IDLE;
        ended = System.currentTimeMillis();
        if (missed && !opened) dismissed = true;            // छूटी या काटी कॉल पर्दे पर कुछ न छोड़े; कार्ड खोल रखा था तो रहे
        if (num.isEmpty() || sos) dismissed = true;
        render(c);
        PopService.poke(c);                                  // कॉल के कारण रुका शेड्यूल का बॉक्स अब आए
        for (int w : new int[]{1200, 3500, 8000}) h.postDelayed(new Log(c, gen), w);
    }

    /** कॉल सच में हुई ही नहीं, या ALFA फ़ोन ख़ुद संभालने लगा */
    private static void quit(Context c) { st = IDLE; dismissed = true; render(c); }

    // ================= हर आधे सेकंड की पहरेदारी =================
    private static final class Poll implements Runnable {
        private final Context c;
        Poll(Context c) { this.c = c; }
        @Override public void run() {
            if (st == IDLE) return;
            try { step(c); } catch (Exception e) { android.util.Log.e("alfa", "poll", e); }
            if (st != IDLE) h.postDelayed(this, 500);
        }
    }

    private static boolean has(Context c, String p) { return c.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    @SuppressWarnings("deprecation")
    private static int now(Context c) {
        if (has(c, Manifest.permission.READ_PHONE_STATE)) try { return c.getSystemService(TelephonyManager.class).getCallState(); } catch (SecurityException ignored) {}
        int m = c.getSystemService(AudioManager.class).getMode();       // अनुमति न हो तो आवाज़ की स्थिति से अंदाज़
        return m == AudioManager.MODE_IN_CALL ? TelephonyManager.CALL_STATE_OFFHOOK : m == AudioManager.MODE_RINGTONE ? TelephonyManager.CALL_STATE_RINGING : TelephonyManager.CALL_STATE_IDLE;
    }

    private static void step(Context c) {
        if (ours(c)) { quit(c); return; }
        int k = now(c);
        if (k != TelephonyManager.CALL_STATE_IDLE) {
            seen = true;
            zero = 0;
            if (k == TelephonyManager.CALL_STATE_OFFHOOK && st == RING) talk(c);
        } else if (seen) { if (++zero >= 3) { end(c); return; } }       // "कॉल कटी" की ख़बर खो जाए तब भी कार्ड अटका न रहे
        else if (System.currentTimeMillis() - began > (has(c, Manifest.permission.READ_PHONE_STATE) ? 15_000 : 45_000)) { quit(c); return; }
        render(c);
    }

    // ================= नाम, गिनती, कॉल की लंबाई =================
    static void look(Context x) {
        final Context c = x.getApplicationContext();
        final String n = num;
        final int g = gen;
        final long till = began;
        if (Db.key(n).isEmpty()) return;
        io.execute(() -> {
            Who w = null;
            String s = "";
            try { w = Who.find(c, n, ""); } catch (Throwable ignored) {}
            try { s = count(c, n, till); } catch (Throwable ignored) {}
            final Who y = w;
            final String t = s;
            h.post(() -> { if (g != gen || !n.equals(num)) return; if (y != null) who = y; hist = t; render(c); });
        });
    }

    /** "12 बार बात, आख़िरी 28 दिसंबर दोपहर 3:40 बजे" */
    private static String count(Context c, String n, long till) {
        if (!has(c, Manifest.permission.READ_CALL_LOG)) return "";
        String k = Db.key(n);
        int all = 0, ok = 0;
        long at = 0;
        try (Cursor q = c.getContentResolver().query(CallLog.Calls.CONTENT_URI, new String[]{CallLog.Calls.NUMBER, CallLog.Calls.DATE, CallLog.Calls.DURATION}, CallLog.Calls.NUMBER + " LIKE ? AND " + CallLog.Calls.DATE + "<?", new String[]{"%" + k.substring(Math.max(0, k.length() - 5)), "" + (till - 2000)}, CallLog.Calls.DATE + " DESC")) {
            while (q != null && q.moveToNext()) {
                if (!k.equals(Db.key(q.getString(0)))) continue;
                all++;
                if (q.getLong(2) > 0) ok++;
                if (at == 0 || ok == 1 && q.getLong(2) > 0) at = q.getLong(1);
            }
        }
        if (all == 0) return L.t("पहली बार बात", "First call");
        if (ok == 0) return L.t(all + " कॉल, बात अभी तक नहीं हुई", all + (all == 1 ? " call" : " calls") + ", never spoke");
        return L.t(ok + " बार बात, आख़िरी " + ago(at), "Spoke " + ok + (ok == 1 ? " time" : " times") + ", last " + ago(at));
    }

    private static String ago(long at) {
        java.util.Calendar a = java.util.Calendar.getInstance(), y = java.util.Calendar.getInstance();
        a.setTimeInMillis(at);
        y.add(java.util.Calendar.DATE, -1);
        String s = L.when(at);
        return L.same(a, y) ? L.t("कल", "yesterday") + s.substring(L.day(at).length()) : s;
    }

    private static final class Log implements Runnable {
        private final Context c;
        private final int g;
        Log(Context c, int g) { this.c = c; this.g = g; }
        @Override public void run() {
            if (g != gen || st != IDLE || talkMs != 0 || num.isEmpty() || !has(c, Manifest.permission.READ_CALL_LOG)) return;
            final String n = num;
            final long from = began - 5000;
            io.execute(() -> {
                try (Cursor q = c.getContentResolver().query(CallLog.Calls.CONTENT_URI, new String[]{CallLog.Calls.NUMBER, CallLog.Calls.DURATION, CallLog.Calls.TYPE}, CallLog.Calls.DATE + ">?", new String[]{"" + from}, CallLog.Calls.DATE + " DESC")) {
                    while (q != null && q.moveToNext()) {
                        if (!Db.key(n).equals(Db.key(q.getString(0)))) continue;
                        final long d = q.getLong(1);
                        final int t = q.getInt(2);
                        h.post(() -> {
                            if (g != gen || !n.equals(num) || st != IDLE) return;
                            talkMs = d > 0 ? d * 1000 : -1;
                            why = d > 0 ? "" : t == CallLog.Calls.MISSED_TYPE ? L.t("छूटी कॉल", "Missed call") : t == CallLog.Calls.REJECTED_TYPE ? L.t("काटी हुई कॉल", "Declined") : L.t("बात नहीं हुई", "No answer");
                            render(c);
                        });
                        return;
                    }
                } catch (Exception ignored) {}
            });
        }
    }

    /** पट्टी और कार्ड पर नाम के नीचे की स्थिति */
    static String state() {
        if (st == RING) return L.t("कॉल आ रही है", "Incoming");
        if (st == TALK) return start > 0 ? L.clock(System.currentTimeMillis() - start) : L.t("कॉल चालू", "On call");      // जाने वाली कॉल कब उठी, यह फ़ोन नहीं बताता; झूठी घड़ी नहीं
        return talkMs > 0 ? L.t("बात हुई ", "Talked ") + L.clock(talkMs) : talkMs < 0 ? why : L.t("कॉल ख़त्म", "Call ended");
    }

    // ================= नोट =================
    /** लिखते ही सहेजना। line वही पंक्ति है जो पहले गई; बीच में किसी और पन्ने से नोट बदला हो तो वह बदला हुआ भी बचा रहे */
    static void note(Context c, String txt) {
        String t = txt.trim(), cur = Db.note(c, num), rest = cur;
        if (!line.isEmpty() && (cur.equals(line) || cur.startsWith(line + "\n"))) rest = cur.length() > line.length() ? cur.substring(line.length() + 1) : "";
        String l = t.isEmpty() ? "" : NoteActivity.stamp(c) + t;
        if (l.equals(line)) return;
        Db.noteSet(c, num, l.isEmpty() ? rest : rest.isEmpty() ? l : l + "\n" + rest);
        line = l;
    }

    /** खाने में दिखने वाला, यानी तारीख़ के बिना */
    static String typed(Context c) { String s = NoteActivity.stamp(c); return line.startsWith(s) ? line.substring(s.length()) : ""; }

    // ================= कार्ड =================
    static void open(Context c) { if (num.isEmpty()) return; dismissed = away = false; mini = false; opened = true; render(c); }
    static void drop(Context c) { dismissed = true; render(c); }
    /** कार्ड से ऐप का पन्ना खुला: पन्ना बंद होने तक कार्ड उसके ऊपर न रहे */
    static void leave(Context c, Intent i) { mini = true; away = true; if (!Tel.start(c, i)) away = false; render(c); }
    static void back(Context c) { if (num.isEmpty() || dismissed) return; if (away) line = ""; away = false; look(c); render(c); h.postDelayed(() -> look(c), 1200); }       // पहचान की सूची पीछे से लिखी जाती है, इसलिए थोड़ी देर में एक बार और
    /** कॉल के बीच ALFA फ़ोन खोलना: खिसकाकर हटाया हुआ कार्ड लौट आए */
    static void again(Context c) { if (st != IDLE && dismissed && !num.isEmpty()) { dismissed = false; mini = true; render(c); } }

    static void render(Context x) {
        Context c = x.getApplicationContext();
        if (ExtWin.one == null) { if (!shown(c)) return; ExtWin.one = new ExtWin(c); PopService.hold(c); }
        ExtWin.one.render();
    }
}
