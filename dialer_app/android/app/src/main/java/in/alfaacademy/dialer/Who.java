package in.alfaacademy.dialer;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.provider.ContactsContract;

import org.json.JSONArray;

import java.io.File;
import java.io.InputStream;

/** नंबर से व्यक्ति: पहले अकादमी की सूची, फिर फ़ोन के कॉन्टैक्ट। */
final class Who {
    String num = "", key = "", name = "", kind = "", info = "", photoKey = "", net = "", batch = "";
    boolean hostel;
    boolean known, sheet;               // sheet: कॉल अकादमी के रोजनामचा में जाती है
    String[][] card = new String[0][];
    Bitmap photo;

    static File photoFile(Context c, String key) {
        File d = new File(c.getFilesDir(), "photo");
        if (!d.exists()) d.mkdirs();
        return new File(d, key.replaceAll("[^A-Za-z0-9_-]", "_") + ".jpg");
    }

    /** background thread से; कॉल का पर्दा इसका इंतज़ार नहीं करता */
    static Who find(Context c, String number, String netName) {
        Who w = new Who();
        w.num = number == null ? "" : number;
        w.key = Db.key(number);
        w.net = netName == null ? "" : netName;
        if (w.key.isEmpty()) { w.name = L.t("छिपा हुआ नंबर", "Hidden number"); return w; }
        String metaKind = "", metaName = "";
        try (Cursor q = Db.db(c).rawQuery("SELECT kind,name FROM meta WHERE num=?", new String[]{w.key})) {
            if (q.moveToFirst()) { metaKind = q.isNull(0) ? "" : q.getString(0); metaName = q.isNull(1) ? "" : q.getString(1); }
        } catch (Exception ignored) {}
        try (Cursor q = Db.db(c).rawQuery("SELECT name,kind," + (L.en ? "info_en,card_en" : "info,card") + ",photo," + (L.en ? "batch_en" : "batch") + ",hostel FROM idx WHERE num=?", new String[]{w.key})) {
            if (q.moveToFirst()) {
                w.known = true;
                w.name = q.getString(0);
                w.kind = q.getString(1);
                w.info = q.getString(2);
                JSONArray a = new JSONArray(q.getString(3));
                w.card = new String[a.length()][];
                for (int i = 0; i < a.length(); i++) w.card[i] = new String[]{a.getJSONArray(i).getString(0), a.getJSONArray(i).getString(1)};
                w.photoKey = q.getString(4);
                w.batch = q.isNull(5) ? "" : q.getString(5);
                w.hostel = "1".equals(q.getString(6));
                if (w.photoKey != null && !w.photoKey.isEmpty()) w.photo = BitmapFactory.decodeFile(photoFile(c, w.photoKey).getPath());
            }
        } catch (Exception ignored) {}
        if (c.checkSelfPermission(Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED && (!w.known || w.photo == null)) {
            Uri u = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(w.num));
            try (Cursor q = c.getContentResolver().query(u, new String[]{ContactsContract.PhoneLookup.DISPLAY_NAME, ContactsContract.PhoneLookup.PHOTO_URI}, null, null, null)) {
                if (q != null && q.moveToFirst()) {
                    if (!w.known) { w.known = true; w.name = q.getString(0); }
                    if (w.photo == null && q.getString(1) != null) try (InputStream in = c.getContentResolver().openInputStream(Uri.parse(q.getString(1)))) { w.photo = BitmapFactory.decodeStream(in); }
                }
            } catch (Exception ignored) {}
        }
        if (!w.known && !metaName.isEmpty()) { w.known = true; w.name = metaName; }
        w.sheet = !w.kind.isEmpty() && !metaKind.equals("निजी");
        if (metaKind.equals("निजी")) { w.kind = metaKind; w.info = ""; w.card = new String[0][]; w.batch = ""; w.hostel = false; }     // हाथ से चुना "निजी" सबसे ऊपर
        else if (w.kind.isEmpty()) w.kind = metaKind;
        if (w.info.isEmpty()) w.info = w.known ? kindT(w.kind) : L.t("सहेजा हुआ नहीं", "Not saved");
        if (w.card.length == 0 && !w.known) {
            w.card = w.net.isEmpty() ? new String[][]{{L.t("हमारी सूची में", "In our list"), L.t("नहीं है", "No")}}
                    : new String[][]{{L.t("नेटवर्क पर दर्ज नाम", "Name on network"), w.net}, {L.t("हमारी सूची में", "In our list"), L.t("नहीं है", "No")}};
        }
        if (w.name == null || w.name.isEmpty()) w.name = pretty(w.num);
        return w;
    }

    static String kindT(String k) {
        if (k == null || k.isEmpty() || !L.en) return k == null ? "" : k;
        switch (k) {
            case "छात्र": return "Student";
            case "नया छात्र": return "Enquiry";
            case "अभिभावक": return "Guardian";
            case "सप्लायर": return "Supplier";
            case "निजी": return "Personal";
            default: return k;
        }
    }

    static String pretty(String n) {
        String k = Db.key(n), d = n == null ? "" : n.replaceAll("\\D", "");
        if (d.length() > 10 && !d.matches("(0?91|0091)[6-9]\\d{9}|0[7-9]\\d{9}")) return n.trim();      // विदेशी या लैंडलाइन: पूरा जैसा है वैसा
        return k.matches("[2-9]\\d{9}") ? k.substring(0, 5) + " " + k.substring(5) : n == null ? "" : n;
    }

    String title() { return known ? name : net.isEmpty() ? (key.isEmpty() ? name : L.t("अनजान नंबर", "Unknown number")) : net; }

    int color() {
        switch (kind) {
            case "छात्र": return 0xff7a1f5c;
            case "अभिभावक": return 0xff17586f;
            case "सप्लायर": return 0xff8a4b08;
            case "निजी": return 0xff3d4a8a;
            case "नया छात्र": return 0xff0f6b45;
            default: return 0xff5c5560;
        }
    }

    String initial() { return known && !name.isEmpty() && !Character.isDigit(name.charAt(0)) && name.charAt(0) != '+' ? first(name) : "?"; }

    /** पहला पूरा अक्षर मात्रा सहित ("जाँ", "प्रि"), पन्ने जैसा */
    private static String first(String s) {
        android.icu.text.BreakIterator b = android.icu.text.BreakIterator.getCharacterInstance(new java.util.Locale("hi"));
        b.setText(s);
        int e = b.next();
        return s.substring(0, e > 0 && e <= 6 ? e : 1).toUpperCase();
    }
}
