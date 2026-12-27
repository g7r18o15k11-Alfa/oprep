package in.alfaacademy.dialer;

import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * दोनों प्रक्रियाओं (पर्दा और कॉल) का साझा भंडार; केवल इसी फ़ोन की ऐप-निजी जगह में।
 * हर व्यक्ति 10 अंक के नंबर से पहचाना जाता है। sch = शेड्यूल, idx = साझा छात्र-सूची से बनी पहचान।
 */
final class Db extends SQLiteOpenHelper {
    private static Db one;

    private Db(Context c) { super(c.getApplicationContext(), "alfa.db", null, 3); }

    static synchronized SQLiteDatabase db(Context c) {
        if (one == null) one = new Db(c);
        return one.getWritableDatabase();
    }

    @Override
    public void onCreate(SQLiteDatabase d) {
        d.execSQL("CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)");
        d.execSQL("CREATE TABLE idx(num TEXT PRIMARY KEY, name TEXT, kind TEXT, info TEXT, info_en TEXT, card TEXT, card_en TEXT, photo TEXT, dob TEXT, batch TEXT, batch_en TEXT, hostel TEXT)");
        d.execSQL("CREATE TABLE note(num TEXT PRIMARY KEY, txt TEXT, at INTEGER)");
        d.execSQL("CREATE TABLE meta(num TEXT PRIMARY KEY, kind TEXT, fav INTEGER DEFAULT 0, fee TEXT, name TEXT, at INTEGER)");
        d.execSQL("CREATE TABLE sch(num TEXT PRIMARY KEY, name TEXT, at INTEGER, orig INTEGER, tel TEXT)");
        d.execSQL("CREATE TABLE done(num TEXT, day TEXT, PRIMARY KEY(num, day))");
    }

    @Override
    public void onUpgrade(SQLiteDatabase d, int a, int b) {
        if (a < 2) d.execSQL("ALTER TABLE sch ADD COLUMN tel TEXT");
        if (a < 3) for (String k : new String[]{"batch", "batch_en", "hostel"}) d.execSQL("ALTER TABLE idx ADD COLUMN " + k + " TEXT");      // पुरानी पहचान बनी रहे, ऐप खुलते ही भर जाता है
    }

    // ---------- नंबर ----------
    static String key(String n) {
        if (n == null) return "";
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < n.length(); i++) {
            char ch = n.charAt(i);
            if (ch >= '०' && ch <= '९') ch = (char) ('0' + ch - '०');
            if ((ch >= '0' && ch <= '9') || ch == '*' || ch == '#') b.append(ch);
        }
        String s = b.toString();
        return s.length() >= 10 && s.indexOf('*') < 0 && s.indexOf('#') < 0 ? s.substring(s.length() - 10) : s;
    }

    static boolean mobile(String n) { return key(n).matches("[6-9]\\d{9}"); }

    // ---------- kv ----------
    static String kv(Context c, String k, String def) {
        try (Cursor q = db(c).rawQuery("SELECT v FROM kv WHERE k=?", new String[]{k})) { return q.moveToFirst() && !q.isNull(0) ? q.getString(0) : def; }
        catch (Exception e) { return def; }
    }

    static void kvSet(Context c, String k, String v) {
        ContentValues x = new ContentValues();
        x.put("k", k);
        x.put("v", v);
        db(c).replaceOrThrow("kv", null, x);
    }

    // ---------- नोट, प्रकार, शेड्यूल ----------
    static String note(Context c, String num) {
        try (Cursor q = db(c).rawQuery("SELECT txt FROM note WHERE num=?", new String[]{key(num)})) { return q.moveToFirst() ? q.getString(0) : ""; }
        catch (Exception e) { return ""; }
    }

    static void noteSet(Context c, String num, String txt) {
        String k = key(num);
        if (k.isEmpty()) return;
        if (txt == null || txt.trim().isEmpty()) { db(c).delete("note", "num=?", new String[]{k}); return; }
        ContentValues x = new ContentValues();
        x.put("num", k);
        x.put("txt", txt);
        x.put("at", System.currentTimeMillis());
        db(c).replaceOrThrow("note", null, x);
    }

    static void meta(Context c, String num, String col, Object v) {
        String k = key(num);
        if (k.isEmpty()) return;
        SQLiteDatabase d = db(c);
        d.execSQL("INSERT OR IGNORE INTO meta(num) VALUES(?)", new Object[]{k});
        ContentValues x = new ContentValues();
        if (v instanceof Integer) x.put(col, (Integer) v); else x.put(col, v == null ? null : String.valueOf(v));
        x.put("at", System.currentTimeMillis());
        d.update("meta", x, "num=?", new String[]{k});
    }

    static boolean fav(Context c, String num) {
        try (Cursor q = db(c).rawQuery("SELECT fav FROM meta WHERE num=?", new String[]{key(num)})) { return q.moveToFirst() && q.getInt(0) == 1; }
        catch (Exception e) { return false; }
    }

    /** num: पहचान के 10 अंक; tel: कॉल के लिए पूरा नंबर (+977…, 06456…) */
    static void schSet(Context c, String num, String name, long at) {
        ContentValues x = new ContentValues();
        x.put("num", key(num));
        x.put("tel", num.trim());
        x.put("name", name);
        x.put("at", at);
        x.put("orig", at);
        db(c).replaceOrThrow("sch", null, x);
    }

    static void schDel(Context c, String num) { db(c).delete("sch", "num=?", new String[]{key(num)}); }

    static void doneSet(Context c, String num, String day, boolean on) {
        if (on) db(c).execSQL("INSERT OR REPLACE INTO done VALUES(?,?)", new Object[]{key(num), day});
        else db(c).delete("done", "num=? AND day=?", new String[]{key(num), day});
    }

    static String today() { return new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(new java.util.Date()); }

    static JSONArray rows(Context c, String sql, String... a) throws Exception {
        JSONArray out = new JSONArray();
        try (Cursor q = db(c).rawQuery(sql, a)) {
            while (q.moveToNext()) {
                JSONObject o = new JSONObject();
                for (int i = 0; i < q.getColumnCount(); i++) if (!q.isNull(i)) o.put(q.getColumnName(i), q.getType(i) == Cursor.FIELD_TYPE_INTEGER ? q.getLong(i) : q.getString(i));
                out.put(o);
            }
        }
        return out;
    }

    static final String[] IDX = {"num", "name", "kind", "info", "info_en", "card", "card_en", "photo", "dob", "batch", "batch_en", "hostel"};

    /** पूरी पहचान-सूची एक साथ बदलना (अधूरी कभी न रहे) */
    static void idxPut(Context c, JSONArray a) throws Exception {
        SQLiteDatabase d = db(c);
        d.beginTransaction();
        try {
            d.delete("idx", null, null);
            for (int i = 0; i < a.length(); i++) {
                JSONObject o = a.getJSONObject(i);
                ContentValues x = new ContentValues();
                for (String k : IDX) x.put(k, o.optString(k, ""));
                x.put("num", key(o.getString("num")));
                d.insertWithOnConflict("idx", null, x, SQLiteDatabase.CONFLICT_IGNORE);
            }
            d.setTransactionSuccessful();
        } finally { d.endTransaction(); }
    }
}
