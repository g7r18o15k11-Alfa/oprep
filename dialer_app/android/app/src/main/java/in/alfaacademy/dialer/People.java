package in.alfaacademy.dialer;

import android.accounts.Account;
import android.accounts.AccountManager;
import android.content.ContentProviderOperation;
import android.content.ContentProviderResult;
import android.content.ContentResolver;
import android.content.ContentUris;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.OperationApplicationException;
import android.content.res.Resources;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.media.Ringtone;
import android.media.RingtoneManager;
import android.net.Uri;
import android.provider.ContactsContract;
import android.provider.ContactsContract.AggregationExceptions;
import android.provider.ContactsContract.CommonDataKinds.Email;
import android.provider.ContactsContract.CommonDataKinds.Event;
import android.provider.ContactsContract.CommonDataKinds.GroupMembership;
import android.provider.ContactsContract.CommonDataKinds.Nickname;
import android.provider.ContactsContract.CommonDataKinds.Note;
import android.provider.ContactsContract.CommonDataKinds.Organization;
import android.provider.ContactsContract.CommonDataKinds.Phone;
import android.provider.ContactsContract.CommonDataKinds.Photo;
import android.provider.ContactsContract.CommonDataKinds.Relation;
import android.provider.ContactsContract.CommonDataKinds.StructuredName;
import android.provider.ContactsContract.CommonDataKinds.StructuredPostal;
import android.provider.ContactsContract.CommonDataKinds.Website;
import android.provider.ContactsContract.Contacts;
import android.provider.ContactsContract.Data;
import android.provider.ContactsContract.Groups;
import android.provider.ContactsContract.RawContacts;
import android.util.Base64;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * फ़ोन के असली कॉन्टैक्ट: पूरा पढ़ना, बदलना, तस्वीर, ग्रुप, रिंगटोन, हटाना।
 * नियम: पन्ना केवल वही पंक्तियाँ भेजता है जो सचमुच बदलीं, और हर पंक्ति में केवल वही खाने लिखे जाते हैं जो उसमें हैं।
 * जो जानकारी पन्ने पर नहीं दिखती (IM, SIP, दूसरे ऐप की पंक्तियाँ, देश, डाकघर …) उसे यह कोड छूता ही नहीं।
 */
final class People {
    private People() {}

    /** पन्ने का छोटा नाम → {mimetype, फिर खाने: पन्ने का नाम, कॉलम, …}; type वाले में t और l अलग से */
    private static final String[][] K = {
            {"phone", Phone.CONTENT_ITEM_TYPE, "v", Phone.NUMBER},
            {"email", Email.CONTENT_ITEM_TYPE, "v", Email.ADDRESS},
            {"addr", StructuredPostal.CONTENT_ITEM_TYPE, "v", StructuredPostal.STREET, "city", StructuredPostal.CITY, "st", StructuredPostal.REGION, "pin", StructuredPostal.POSTCODE},
            {"org", Organization.CONTENT_ITEM_TYPE, "v", Organization.COMPANY, "title", Organization.TITLE, "dept", Organization.DEPARTMENT},
            {"date", Event.CONTENT_ITEM_TYPE, "v", Event.START_DATE},
            {"web", Website.CONTENT_ITEM_TYPE, "v", Website.URL},
            {"nick", Nickname.CONTENT_ITEM_TYPE, "v", Nickname.NAME},
            {"rel", Relation.CONTENT_ITEM_TYPE, "v", Relation.NAME},
            {"note", Note.CONTENT_ITEM_TYPE, "v", Note.NOTE},
            {"name", StructuredName.CONTENT_ITEM_TYPE, "pre", StructuredName.PREFIX, "giv", StructuredName.GIVEN_NAME, "mid", StructuredName.MIDDLE_NAME, "fam", StructuredName.FAMILY_NAME, "suf", StructuredName.SUFFIX}};
    private static final Set<String> TYPED = new HashSet<>(java.util.Arrays.asList("phone", "email", "addr", "date", "rel"));

    private static String[] kind(String k) { for (String[] a : K) if (a[0].equals(k)) return a; return null; }
    private static String nz(String s) { return s == null ? "" : s; }

    /** जिस खाते में हम लिख सकते हैं। WhatsApp, Telegram, SIM जैसी पंक्तियाँ उनके अपने ऐप की हैं */
    static boolean editable(String type) {
        if (type == null || type.isEmpty()) return true;
        String t = type.toLowerCase(Locale.ROOT);
        if (t.contains("sim")) return false;
        return t.equals("com.google") || t.equals("com.xiaomi") || t.equals("com.osp.app.signin") || t.contains("local") || t.contains("exchange") || t.contains("outlook") || t.contains("davdroid") || t.matches(".*[._]phone");
    }

    private static String accLabel(String type, String name) {
        if (type == null || type.isEmpty() || type.toLowerCase(Locale.ROOT).matches(".*(local|[._]phone).*")) return L.t("केवल इस फ़ोन में", "This phone only");
        if (type.equals("com.google")) return "Google, " + name;
        if (type.equals("com.xiaomi")) return "Xiaomi, " + name;
        if (type.toLowerCase(Locale.ROOT).contains("sim")) return "SIM";
        if (type.contains("whatsapp")) return "WhatsApp";
        return name == null ? type : name;
    }

    private static JSONObject acc(String type, String name) throws Exception { return new JSONObject().put("t", nz(type)).put("n", nz(name)).put("l", accLabel(type, name)); }

    /** नया नाम किन खातों में सहेजा जा सकता है */
    static JSONArray accounts(Context c) throws Exception {
        Map<String, JSONObject> m = new LinkedHashMap<>();
        try { for (Account a : AccountManager.get(c).getAccounts()) if (editable(a.type)) m.put(a.type + "|" + a.name, acc(a.type, a.name)); } catch (Exception ignored) {}
        try (Cursor q = c.getContentResolver().query(RawContacts.CONTENT_URI, new String[]{RawContacts.ACCOUNT_TYPE, RawContacts.ACCOUNT_NAME}, RawContacts.DELETED + "=0 AND " + RawContacts.ACCOUNT_TYPE + " IS NOT NULL", null, null)) {
            while (q != null && q.moveToNext()) if (editable(q.getString(0)) && !m.containsKey(q.getString(0) + "|" + q.getString(1))) m.put(q.getString(0) + "|" + q.getString(1), acc(q.getString(0), q.getString(1)));
        }
        JSONArray out = new JSONArray();
        boolean phone = false;
        for (JSONObject o : m.values()) { out.put(o); if (o.getString("l").equals(accLabel(null, null))) phone = true; }
        if (!phone) out.put(acc(null, null));
        return out;
    }

    /** खाते के अपने बनाए ग्रुप; "My Contacts" और "Starred" जैसे अपने-आप वाले नहीं दिखाते, उन्हें छूते भी नहीं */
    static JSONArray groups(Context c, String type, String name) throws Exception {
        JSONArray out = new JSONArray();
        boolean loc = type == null || type.isEmpty();
        try (Cursor q = c.getContentResolver().query(Groups.CONTENT_URI, new String[]{Groups._ID, Groups.TITLE, Groups.AUTO_ADD, Groups.FAVORITES, Groups.GROUP_IS_READ_ONLY},
                Groups.DELETED + "=0 AND " + (loc ? Groups.ACCOUNT_TYPE + " IS NULL" : Groups.ACCOUNT_TYPE + "=? AND " + Groups.ACCOUNT_NAME + "=?"), loc ? null : new String[]{type, name}, Groups.TITLE)) {
            while (q != null && q.moveToNext()) {
                if (q.getInt(2) != 0 || q.getInt(3) != 0 || q.getString(1) == null) continue;
                out.put(new JSONObject().put("id", q.getLong(0)).put("n", q.getString(1).replaceFirst("^System Group: ", "")));
            }
        }
        return out;
    }

    private static final class Raw { long id; String type, name; boolean ed; }

    private static List<Raw> raws(Context c, long cid) {
        List<Raw> l = new ArrayList<>();
        try (Cursor q = c.getContentResolver().query(RawContacts.CONTENT_URI, new String[]{RawContacts._ID, RawContacts.ACCOUNT_TYPE, RawContacts.ACCOUNT_NAME}, RawContacts.CONTACT_ID + "=? AND " + RawContacts.DELETED + "=0", new String[]{"" + cid}, RawContacts._ID)) {
            while (q != null && q.moveToNext()) { Raw r = new Raw(); r.id = q.getLong(0); r.type = q.getString(1); r.name = q.getString(2); r.ed = editable(r.type); l.add(r); }
        }
        return l;
    }

    /** जिस पंक्ति से फ़ोन नाम दिखाता है वह पहले, फिर Google, फिर कोई भी जिसमें लिख सकते हैं */
    private static Raw main(Context c, long cid, List<Raw> l) {
        long nm = -1;
        try (Cursor q = c.getContentResolver().query(ContentUris.withAppendedId(Contacts.CONTENT_URI, cid), new String[]{Contacts.NAME_RAW_CONTACT_ID}, null, null, null)) { if (q != null && q.moveToFirst()) nm = q.getLong(0); }
        Raw g = null, any = null;
        for (Raw r : l) { if (!r.ed) continue; if (r.id == nm) return r; if (g == null && "com.google".equals(r.type)) g = r; if (any == null) any = r; }
        return g != null ? g : any;
    }

    private static String same(String k, String[] a, JSONObject o) {
        if (k.equals("phone")) return Db.key(o.optString("v"));
        StringBuilder s = new StringBuilder();
        for (int i = 2; i < a.length; i += 2) s.append(o.optString(a[i]).trim().toLowerCase(Locale.ROOT)).append('|');
        return s.toString();
    }

    private static CharSequence typeName(Resources r, String k, int t, String l) {
        switch (k) {
            case "phone": return Phone.getTypeLabel(r, t, l);
            case "email": return Email.getTypeLabel(r, t, l);
            case "addr": return StructuredPostal.getTypeLabel(r, t, l);
            case "date": return Event.getTypeLabel(r, t, l);
            default: return Relation.getTypeLabel(r, t, l);
        }
    }

    static JSONObject get(Context c, long cid) throws Exception {
        ContentResolver cr = c.getContentResolver();
        JSONObject o = new JSONObject();
        String ring = null;
        try (Cursor q = cr.query(ContentUris.withAppendedId(Contacts.CONTENT_URI, cid), new String[]{Contacts.DISPLAY_NAME_PRIMARY, Contacts.STARRED, Contacts.CUSTOM_RINGTONE}, null, null, null)) {
            if (q == null || !q.moveToFirst()) throw new Exception(L.t("यह कॉन्टैक्ट अब फ़ोन में नहीं है", "This contact is no longer on the phone"));
            o.put("full", nz(q.getString(0))).put("star", q.getInt(1));
            ring = q.getString(2);
        }
        o.put("ring", ring == null ? "def" : ring.isEmpty() ? "sil" : ring).put("ringN", ring == null || ring.isEmpty() ? "" : tone(c, ring));
        List<Raw> l = raws(c, cid);
        Raw m = main(c, cid, l);
        Map<Long, Raw> by = new LinkedHashMap<>();
        for (Raw r : l) by.put(r.id, r);
        o.put("cid", cid).put("raw", m == null ? 0 : m.id).put("acc", m == null ? JSONObject.NULL : acc(m.type, m.name)).put("n", l.size());
        for (String[] a : K) o.put(a[0], new JSONArray());
        JSONArray gr = new JSONArray();
        Map<String, JSONObject> seen = new LinkedHashMap<>();
        // पहले मुख्य खाते की पंक्तियाँ, फिर बाकी जिनमें लिख सकते हैं, अंत में केवल पढ़ी जाने वाली
        for (int pass = 0; pass < 3; pass++) try (Cursor q = cr.query(Data.CONTENT_URI, null, Data.CONTACT_ID + "=?", new String[]{"" + cid}, Data._ID)) {
            int id = q.getColumnIndex(Data._ID), rw = q.getColumnIndex(Data.RAW_CONTACT_ID), mt = q.getColumnIndex(Data.MIMETYPE);
            while (q.moveToNext()) {
                Raw r = by.get(q.getLong(rw));
                if (r == null || pass != (m != null && r.id == m.id ? 0 : r.ed ? 1 : 2)) continue;
                String mime = q.getString(mt);
                if (pass == 0 && GroupMembership.CONTENT_ITEM_TYPE.equals(mime)) { gr.put(q.getLong(q.getColumnIndex(GroupMembership.GROUP_ROW_ID))); continue; }
                for (String[] a : K) {
                    if (!a[1].equals(mime)) continue;
                    JSONObject x = new JSONObject();
                    boolean any = false;
                    for (int i = 2; i < a.length; i += 2) { String v = nz(q.getString(q.getColumnIndex(a[i + 1]))); x.put(a[i], v); any |= !v.isEmpty(); }
                    if (a[0].equals("addr") && !any) { String v = nz(q.getString(q.getColumnIndex(StructuredPostal.FORMATTED_ADDRESS))); x.put("v", v); any = !v.isEmpty(); }
                    if (!any) continue;
                    if (a[0].equals("name")) x.put("full", nz(q.getString(q.getColumnIndex(StructuredName.DISPLAY_NAME))));
                    if (TYPED.contains(a[0])) {
                        int t = q.getInt(q.getColumnIndex(Data.DATA2));
                        String lb = q.getString(q.getColumnIndex(Data.DATA3));
                        x.put("t", t).put("l", nz(lb)).put("tl", String.valueOf(typeName(c.getResources(), a[0], t, lb)));
                    }
                    String sk = a[0] + "|" + same(a[0], a, x);
                    JSONObject old = seen.get(sk);
                    boolean mine = pass < 2;
                    if (old != null) { if (mine) old.getJSONArray("ids").put(q.getLong(id)); continue; }      // वही बात दो खातों में: एक ही पंक्ति दिखे, बदले दोनों में
                    if (!mine && m != null && !a[0].equals("phone")) continue;
                    x.put("ids", mine ? new JSONArray().put(q.getLong(id)) : new JSONArray());
                    if (!mine && m != null) x.put("ro", accLabel(r.type, r.name));
                    seen.put(sk, x);
                    o.getJSONArray(a[0]).put(x);
                }
            }
        }
        o.put("gr", gr).put("G", m == null ? new JSONArray() : groups(c, m.type, m.name));
        o.put("photo", photo(c, cid, 480));
        return o;
    }

    static String tone(Context c, String uri) {
        try { Ringtone r = RingtoneManager.getRingtone(c, Uri.parse(uri)); return r == null ? "" : nz(r.getTitle(c)); } catch (Exception e) { return ""; }
    }

    /** बड़ी तस्वीर, चौड़ाई px तक */
    static String photo(Context c, long cid, int px) throws Exception {
        try (InputStream in = Contacts.openContactPhotoInputStream(c.getContentResolver(), ContentUris.withAppendedId(Contacts.CONTENT_URI, cid), true)) {
            if (in == null) return "";
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] x = new byte[16384];
            for (int n; (n = in.read(x)) > 0; ) b.write(x, 0, n);
            Bitmap p = BitmapFactory.decodeByteArray(b.toByteArray(), 0, b.size());
            if (p == null) return "";
            if (p.getWidth() > px) p = Bitmap.createScaledBitmap(p, px, Math.max(1, p.getHeight() * px / p.getWidth()), true);
            b.reset();
            p.compress(Bitmap.CompressFormat.JPEG, 88, b);
            return "data:image/jpeg;base64," + Base64.encodeToString(b.toByteArray(), Base64.NO_WRAP);
        }
    }

    // ---------- लिखना ----------
    private static void vals(ContentProviderOperation.Builder b, String[] a, JSONObject x) {
        for (int i = 2; i < a.length; i += 2) if (x.has(a[i])) { String v = x.optString(a[i]).trim(); b.withValue(a[i + 1], v.isEmpty() ? null : v); }
        if (TYPED.contains(a[0]) && x.has("t")) { int t = x.optInt("t"); b.withValue(Data.DATA2, t).withValue(Data.DATA3, t == 0 ? x.optString("l").trim() : null); }
    }

    /**
     * o: cid (0 = नया), raw, acc {t,n}, set: [{k, ids, del, खाने…}], gAdd/gDel/gNew, star, ring, photo ('' = हटाओ, base64 = लगाओ)
     * लौटाता है: सहेजने के बाद की contact id
     */
    static long put(Context c, JSONObject o) throws Exception {
        ContentResolver cr = c.getContentResolver();
        long cid = o.optLong("cid"), raw = o.optLong("raw");
        List<Raw> all = cid > 0 ? raws(c, cid) : new ArrayList<>();
        Set<Long> mine = new HashSet<>();
        for (Raw r : all) if (r.ed) mine.add(r.id);
        if (raw > 0 && !mine.contains(raw)) throw new Exception(moved());
        ArrayList<ContentProviderOperation> op = new ArrayList<>();
        JSONObject ac = o.optJSONObject("acc");
        String at = ac == null || ac.optString("t").isEmpty() ? null : ac.optString("t"), an = at == null ? null : ac.optString("n");
        boolean neu = raw <= 0, renamed = false;
        if (neu) {
            ContentProviderOperation.Builder b = ContentProviderOperation.newInsert(RawContacts.CONTENT_URI).withValue(RawContacts.ACCOUNT_TYPE, at).withValue(RawContacts.ACCOUNT_NAME, an);
            if (cid <= 0) { b.withValue(RawContacts.STARRED, o.optInt("star")); String r = o.optString("ring", "def"); if (!r.equals("def")) b.withValue(RawContacts.CUSTOM_RINGTONE, r.equals("sil") ? "" : r); }
            op.add(b.build());
        }
        // पंक्तियाँ सचमुच इसी कॉन्टैक्ट की हैं?
        Map<Long, String> have = new LinkedHashMap<>();
        if (cid > 0) try (Cursor q = cr.query(Data.CONTENT_URI, new String[]{Data._ID, Data.MIMETYPE, Data.RAW_CONTACT_ID}, Data.CONTACT_ID + "=?", new String[]{"" + cid}, null)) { while (q != null && q.moveToNext()) if (mine.contains(q.getLong(2))) have.put(q.getLong(0), q.getString(1)); }
        JSONArray set = o.optJSONArray("set");
        for (int i = 0; set != null && i < set.length(); i++) {
            JSONObject x = set.getJSONObject(i);
            String[] a = kind(x.getString("k"));
            if (a == null) continue;
            JSONArray ids = x.optJSONArray("ids");
            if (ids == null || ids.length() == 0) {
                if (x.optBoolean("del")) continue;
                ContentProviderOperation.Builder b = row(neu, raw).withValue(Data.MIMETYPE, a[1]);
                vals(b, a, x);
                op.add(b.build());
                continue;
            }
            for (int j = 0; j < ids.length(); j++) {
                long id = ids.getLong(j);
                if (!a[1].equals(have.get(id))) throw new Exception(moved());
                if (x.optBoolean("del")) { op.add(ContentProviderOperation.newDelete(Data.CONTENT_URI).withSelection(Data._ID + "=?", new String[]{"" + id}).withExpectedCount(1).build()); continue; }
                ContentProviderOperation.Builder b = ContentProviderOperation.newUpdate(Data.CONTENT_URI).withSelection(Data._ID + "=?", new String[]{"" + id}).withExpectedCount(1);
                vals(b, a, x);
                if (a[0].equals("name") && j == 0 && all.size() > 1) b.withValue(Data.IS_SUPER_PRIMARY, 1);       // WhatsApp वाली पंक्ति का पुराना नाम ऊपर न आए
                op.add(b.build());
                renamed |= a[0].equals("name");
            }
        }
        JSONArray g = o.optJSONArray("gDel");
        for (int i = 0; !neu && g != null && i < g.length(); i++) op.add(ContentProviderOperation.newDelete(Data.CONTENT_URI).withSelection(Data.RAW_CONTACT_ID + "=? AND " + Data.MIMETYPE + "=? AND " + GroupMembership.GROUP_ROW_ID + "=?", new String[]{"" + raw, GroupMembership.CONTENT_ITEM_TYPE, "" + g.getLong(i)}).build());
        g = o.optJSONArray("gAdd");
        for (int i = 0; g != null && i < g.length(); i++) op.add(row(neu, raw).withValue(Data.MIMETYPE, GroupMembership.CONTENT_ITEM_TYPE).withValue(GroupMembership.GROUP_ROW_ID, g.getLong(i)).build());
        g = o.optJSONArray("gNew");
        for (int i = 0; g != null && i < g.length(); i++) {
            int k = op.size();
            op.add(ContentProviderOperation.newInsert(Groups.CONTENT_URI).withValue(Groups.TITLE, g.getString(i)).withValue(Groups.GROUP_VISIBLE, 1).withValue(Groups.ACCOUNT_TYPE, at).withValue(Groups.ACCOUNT_NAME, an).build());
            op.add(row(neu, raw).withValue(Data.MIMETYPE, GroupMembership.CONTENT_ITEM_TYPE).withValueBackReference(GroupMembership.GROUP_ROW_ID, k).build());
        }
        if (o.has("photo")) photoOps(cr, op, o.getString("photo"), neu, raw, mine);
        if (cid > 0 && (o.has("star") || o.has("ring"))) {
            ContentProviderOperation.Builder b = ContentProviderOperation.newUpdate(ContentUris.withAppendedId(Contacts.CONTENT_URI, cid));
            if (o.has("star")) b.withValue(Contacts.STARRED, o.getInt("star"));
            if (o.has("ring")) { String r = o.getString("ring"); b.withValue(Contacts.CUSTOM_RINGTONE, r.equals("def") ? null : r.equals("sil") ? "" : r); }
            op.add(b.build());
        }
        // केवल SIM या दूसरे ऐप वाला कॉन्टैक्ट: अपनी नई पंक्ति उसी से जुड़ी रहे, दो अलग नाम न बनें
        // नाम बदलने पर भी यही: वरना Android WhatsApp वाली पंक्ति को पुराने नाम से अलग कॉन्टैक्ट बना देता है
        if (neu || renamed) for (Raw r : all) {
            if (!neu && r.id == raw) continue;
            ContentProviderOperation.Builder b = ContentProviderOperation.newUpdate(AggregationExceptions.CONTENT_URI).withValue(AggregationExceptions.TYPE, AggregationExceptions.TYPE_KEEP_TOGETHER).withValue(AggregationExceptions.RAW_CONTACT_ID2, r.id);
            op.add((neu ? b.withValueBackReference(AggregationExceptions.RAW_CONTACT_ID1, 0) : b.withValue(AggregationExceptions.RAW_CONTACT_ID1, raw)).build());
        }
        if (op.isEmpty()) return cid;
        ContentProviderResult[] res;
        try { res = cr.applyBatch(ContactsContract.AUTHORITY, op); } catch (OperationApplicationException e) { throw new Exception(moved()); }
        long id = neu ? ContentUris.parseId(res[0].uri) : raw;
        try (Cursor q = cr.query(ContentUris.withAppendedId(RawContacts.CONTENT_URI, id), new String[]{RawContacts.CONTACT_ID}, null, null, null)) { return q != null && q.moveToFirst() ? q.getLong(0) : cid; }
    }

    private static String moved() { return L.t("यह कॉन्टैक्ट इसी बीच कहीं और से बदला है। फिर से खोलकर बदलिए, कुछ सहेजा नहीं गया।", "This contact changed elsewhere meanwhile. Open it again; nothing was saved."); }

    private static ContentProviderOperation.Builder row(boolean neu, long raw) {
        ContentProviderOperation.Builder b = ContentProviderOperation.newInsert(Data.CONTENT_URI);
        return neu ? b.withValueBackReference(Data.RAW_CONTACT_ID, 0) : b.withValue(Data.RAW_CONTACT_ID, raw);
    }

    private static void photoOps(ContentResolver cr, ArrayList<ContentProviderOperation> op, String b64, boolean neu, long raw, Set<Long> mine) {
        List<Long> old = new ArrayList<>();
        long own = -1;
        for (long r : mine) try (Cursor q = cr.query(Data.CONTENT_URI, new String[]{Data._ID}, Data.RAW_CONTACT_ID + "=? AND " + Data.MIMETYPE + "=?", new String[]{"" + r, Photo.CONTENT_ITEM_TYPE}, null)) { while (q != null && q.moveToNext()) { if (r == raw && own < 0) own = q.getLong(0); old.add(q.getLong(0)); } }
        if (b64.isEmpty()) { for (long id : old) op.add(ContentProviderOperation.newDelete(Data.CONTENT_URI).withSelection(Data._ID + "=?", new String[]{"" + id}).build()); return; }
        byte[] p = Base64.decode(b64.substring(b64.indexOf(',') + 1), Base64.DEFAULT);
        ContentProviderOperation.Builder b = own > 0 ? ContentProviderOperation.newUpdate(Data.CONTENT_URI).withSelection(Data._ID + "=?", new String[]{"" + own}).withExpectedCount(1) : row(neu, raw).withValue(Data.MIMETYPE, Photo.CONTENT_ITEM_TYPE);
        op.add(b.withValue(Photo.PHOTO, p).withValue(Data.IS_SUPER_PRIMARY, 1).build());
    }

    static void star(Context c, long cid, boolean on) { ContentValues v = new ContentValues(); v.put(Contacts.STARRED, on ? 1 : 0); c.getContentResolver().update(ContentUris.withAppendedId(Contacts.CONTENT_URI, cid), v, null, null); }

    static int del(Context c, long cid) { return c.getContentResolver().delete(ContentUris.withAppendedId(Contacts.CONTENT_URI, cid), null, null); }

    static Intent share(Context c, long cid) {
        try (Cursor q = c.getContentResolver().query(ContentUris.withAppendedId(Contacts.CONTENT_URI, cid), new String[]{Contacts.LOOKUP_KEY}, null, null, null)) {
            if (q == null || !q.moveToFirst()) return null;
            return Intent.createChooser(new Intent(Intent.ACTION_SEND).setType(Contacts.CONTENT_VCARD_TYPE).putExtra(Intent.EXTRA_STREAM, Uri.withAppendedPath(Contacts.CONTENT_VCARD_URI, q.getString(0))).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION), L.t("कॉन्टैक्ट भेजें", "Share contact"));
        }
    }
}
