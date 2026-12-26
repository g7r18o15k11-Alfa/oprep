package in.alfaacademy.dialer;

import android.content.Context;

import java.util.Calendar;

/** भाषा: साइड पैनल से चुनी हुई (हिंदी / English)। */
final class L {
    static boolean en;
    private static final String[] MH = "जनवरी फ़रवरी मार्च अप्रैल मई जून जुलाई अगस्त सितंबर अक्टूबर नवंबर दिसंबर".split(" ");
    private static final String[] ME = "January February March April May June July August September October November December".split(" ");

    private L() {}

    static void load(Context c) { en = "en".equals(Db.kv(c, "lang", "hi")); }
    static String t(String hi, String e) { return en ? e : hi; }

    static String day(long at) {
        Calendar a = Calendar.getInstance(), n = Calendar.getInstance();
        a.setTimeInMillis(at);
        if (same(a, n)) return t("आज", "Today");
        n.add(Calendar.DATE, 1);
        if (same(a, n)) return t("कल", "Tomorrow");
        return a.get(Calendar.DATE) + " " + (en ? ME : MH)[a.get(Calendar.MONTH)];
    }

    static boolean same(Calendar a, Calendar b) { return a.get(Calendar.YEAR) == b.get(Calendar.YEAR) && a.get(Calendar.DAY_OF_YEAR) == b.get(Calendar.DAY_OF_YEAR); }

    /** "आज शाम 6 बजे" */
    static String when(long at) {
        Calendar a = Calendar.getInstance();
        a.setTimeInMillis(at);
        int h = a.get(Calendar.HOUR_OF_DAY), m = a.get(Calendar.MINUTE), k = h % 12 == 0 ? 12 : h % 12;
        String mm = m == 0 ? "" : ":" + (m < 10 ? "0" : "") + m;
        if (en) return day(at) + ", " + k + mm + (h < 12 ? " am" : " pm");
        return day(at) + " " + (h < 4 ? "रात" : h < 12 ? "सुबह" : h < 16 ? "दोपहर" : h < 19 ? "शाम" : "रात") + " " + k + mm + " बजे";
    }

    static String clock(long ms) {
        long s = Math.max(0, ms / 1000), h = s / 3600;
        return (h > 0 ? h + ":" : "") + String.format(java.util.Locale.US, "%02d:%02d", s / 60 % 60, s % 60);
    }
}
