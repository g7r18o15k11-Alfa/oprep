package in.alfaacademy.studio;

import android.content.Context;
import android.content.SharedPreferences;

import androidx.work.BackoffPolicy;
import androidx.work.Constraints;
import androidx.work.ExistingWorkPolicy;
import androidx.work.NetworkType;
import androidx.work.OneTimeWorkRequest;
import androidx.work.WorkManager;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.util.concurrent.TimeUnit;

/**
 * अपलोड-कतार (फ़ोन पर)। हर चीज़: {id, uri, kind, mime, ext, size, label, note, category, want_date, want_time,
 * duration_s, width, height, added_at, state QUEUED|UPLOADING|DONE|FAILED, sent, session, file_id, md5, error, tries}
 * ऐप बंद हो, फ़ोन restart हो, नेट जाए — WorkManager फिर वहीं से शुरू करता है (resumable सत्र + offset)।
 */
final class Uploads {
    static final String CFG = "cfg";
    private static final String Q = "uploads";
    private static final String WORK = "alfa_studio_upload";

    private Uploads() {}

    static synchronized JSONArray all(Context c) {
        try { return new JSONArray(c.getSharedPreferences(Q, Context.MODE_PRIVATE).getString("q", "[]")); }
        catch (Exception e) { return new JSONArray(); }
    }

    static synchronized void save(Context c, JSONArray a) {
        c.getSharedPreferences(Q, Context.MODE_PRIVATE).edit().putString("q", a.toString()).commit();
    }

    static synchronized JSONObject get(Context c, String id) {
        JSONArray a = all(c);
        for (int i = 0; i < a.length(); i++) if (id.equals(a.optJSONObject(i).optString("id"))) return a.optJSONObject(i);
        return null;
    }

    /** एक चीज़ के कुछ खेत बदलो (बाकी वैसे ही)। */
    static synchronized void patch(Context c, String id, JSONObject fields) {
        JSONArray a = all(c);
        try {
            for (int i = 0; i < a.length(); i++) {
                JSONObject o = a.getJSONObject(i);
                if (!id.equals(o.optString("id"))) continue;
                java.util.Iterator<String> k = fields.keys();
                while (k.hasNext()) { String key = k.next(); o.put(key, fields.get(key)); }
            }
        } catch (Exception ignored) {}
        save(c, a);
    }

    static synchronized int add(Context c, JSONArray items) {
        JSONArray a = all(c);
        SharedPreferences p = c.getSharedPreferences(CFG, Context.MODE_PRIVATE);
        int nv = p.getInt("n_video", 0), np = p.getInt("n_photo", 0), added = 0;
        java.util.Set<String> have = new java.util.HashSet<>();
        for (int i = 0; i < a.length(); i++) have.add(a.optJSONObject(i).optString("uri"));
        try {
            for (int i = 0; i < items.length(); i++) {
                JSONObject o = items.getJSONObject(i);
                if (have.contains(o.optString("uri"))) continue;          // एक ही फ़ाइल दो बार नहीं
                boolean photo = "PHOTO".equals(o.optString("kind"));
                o.put("label", photo ? "photo_" + (++np) : "clip_" + (++nv));   // फ़ोन का असली नाम कभी Drive पर नहीं
                o.put("id", mediaId(i));
                o.put("state", "QUEUED");
                o.put("sent", 0);
                o.put("tries", 0);
                o.put("added_at", nowIso());
                a.put(o);
                added++;
            }
        } catch (Exception ignored) {}
        p.edit().putInt("n_video", nv).putInt("n_photo", np).apply();
        save(c, a);
        return added;
    }

    static String mediaId(int salt) {
        java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("yyyyMMdd-HHmmss", java.util.Locale.US);
        f.setTimeZone(java.util.TimeZone.getTimeZone("Asia/Kolkata"));
        String r = Integer.toString((int) (Math.random() * 1296) + salt * 7, 36);
        if (r.length() < 2) r = "0" + r;
        return "M-" + f.format(new java.util.Date()) + "-" + r.substring(r.length() - 2);
    }

    static String nowIso() {
        java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'+05:30'", java.util.Locale.US);
        f.setTimeZone(java.util.TimeZone.getTimeZone("Asia/Kolkata"));
        return f.format(new java.util.Date());
    }

    static synchronized void remove(Context c, String id) {
        JSONArray a = all(c), b = new JSONArray();
        for (int i = 0; i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            if (id.equals(o.optString("id")) && !"UPLOADING".equals(o.optString("state"))) { dropLocal(o); continue; }
            b.put(o);
        }
        save(c, b);
    }

    /** पूरे हो चुके 3 दिन से पुराने हटाओ (सूची हल्की रहे)। */
    static synchronized void prune(Context c) {
        JSONArray a = all(c), b = new JSONArray();
        long cut = System.currentTimeMillis() - 3L * 86400_000L;
        for (int i = 0; i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            if ("DONE".equals(o.optString("state")) && o.optLong("done_ms", 0) < cut) continue;
            b.put(o);
        }
        save(c, b);
    }

    static void dropLocal(JSONObject o) {
        String u = o.optString("uri");
        if (u.startsWith("file:")) new File(u.substring(5)).delete();   // शेयर से आई अस्थायी प्रति
    }

    static synchronized void retryFailed(Context c) {
        JSONArray a = all(c);
        try {
            for (int i = 0; i < a.length(); i++) {
                JSONObject o = a.getJSONObject(i);
                if ("FAILED".equals(o.optString("state"))) { o.put("state", "QUEUED"); o.put("tries", 0); o.put("error", ""); }
            }
        } catch (Exception ignored) {}
        save(c, a);
        kick(c);
    }

    static void kick(Context c) {
        boolean wifi = c.getSharedPreferences(CFG, Context.MODE_PRIVATE).getBoolean("wifiOnly", false);
        OneTimeWorkRequest r = new OneTimeWorkRequest.Builder(UploadWorker.class)
                .setConstraints(new Constraints.Builder()
                        .setRequiredNetworkType(wifi ? NetworkType.UNMETERED : NetworkType.CONNECTED).build())
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
                .build();
        WorkManager.getInstance(c).enqueueUniqueWork(WORK, ExistingWorkPolicy.KEEP, r);
    }
}
