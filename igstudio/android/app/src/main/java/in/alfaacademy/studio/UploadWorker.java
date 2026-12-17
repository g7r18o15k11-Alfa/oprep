package in.alfaacademy.studio;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.net.Uri;
import android.os.Build;

import androidx.annotation.NonNull;
import androidx.work.ForegroundInfo;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

import com.google.android.gms.auth.UserRecoverableAuthException;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.FileInputStream;
import java.io.InputStream;
import java.security.MessageDigest;

/**
 * कतार की हर चीज़ Drive INBOX में: पहले मूल फ़ाइल (resumable, 8 MB टुकड़े, बीच से फिर शुरू),
 * md5 मिलान, फिर <id>.app.json (सबसे आख़िर में = "अपलोड पूरा" का निशान)। foreground सूचना में प्रगति।
 */
public class UploadWorker extends Worker {
    static final String CHANNEL = "uploads";
    private static final int NID = 7101;
    private static final int CHUNK = 8 * 1024 * 1024;   // 256 KB का गुणज

    public UploadWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    static void ensureChannel(Context c) {
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm.getNotificationChannel(CHANNEL) == null) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "अपलोड", NotificationManager.IMPORTANCE_LOW);
            ch.setDescription("वीडियो/फ़ोटो Drive पर जाने की प्रगति");
            nm.createNotificationChannel(ch);
        }
    }

    private ForegroundInfo fg(String text, int pct) {
        Context c = getApplicationContext();
        ensureChannel(c);
        PendingIntent pi = PendingIntent.getActivity(c, 0, new Intent(c, MainActivity.class).putExtra("tab", "add"),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification n = new Notification.Builder(c, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_sys_upload)
                .setContentTitle("ALFA Studio · अपलोड")
                .setContentText(text)
                .setProgress(100, Math.max(0, pct), pct < 0)
                .setOngoing(true)
                .setContentIntent(pi)
                .build();
        return Build.VERSION.SDK_INT >= 34
                ? new ForegroundInfo(NID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
                : new ForegroundInfo(NID, n);
    }

    private void progress(String text, int pct) {
        try { setForegroundAsync(fg(text, pct)); } catch (Exception ignored) {}
    }

    @NonNull
    @Override
    public Result doWork() {
        Context c = getApplicationContext();
        SharedPreferences cfg = c.getSharedPreferences(Uploads.CFG, Context.MODE_PRIVATE);
        String inbox = cfg.getString("inbox", "");
        if (inbox.isEmpty() || cfg.getString("email", "").isEmpty()) return Result.success();
        progress("तैयारी…", -1);
        boolean again = false;
        while (!isStopped()) {
            JSONObject it = next(c);
            if (it == null) break;
            String id = it.optString("id");
            try {
                upload(c, it, inbox);
            } catch (UserRecoverableAuthException ure) {
                mark(c, id, "QUEUED", "ऐप खोलकर Google अनुमति दें");
                return Result.failure();
            } catch (Drive.HttpErr he) {
                int tries = it.optInt("tries", 0) + 1;
                boolean fatal = he.code == 400 || he.code == 403 && String.valueOf(he.getMessage()).contains("storageQuota");
                if (he.code == 404 || he.code == 410) { clearSession(c, id); again = true; continue; }   // सत्र ख़त्म → नया
                if (he.code == 401) { try { Auth.clear(c, Drive.token(c)); } catch (Exception ignored) {} }
                markTry(c, id, fatal || tries >= 6 ? "FAILED" : "QUEUED", tries, short_(he.getMessage()));
                if (!fatal && tries < 6) { again = true; break; }
            } catch (java.io.IOException ioe) {
                markTry(c, id, "QUEUED", it.optInt("tries", 0) + 1, "नेट टूटा, फिर कोशिश होगी");
                again = true;
                break;
            } catch (Exception e) {
                int tries = it.optInt("tries", 0) + 1;
                markTry(c, id, tries >= 4 ? "FAILED" : "QUEUED", tries, short_(e.getMessage()));
                if (tries < 4) { again = true; break; }
            }
        }
        Uploads.prune(c);
        return again ? Result.retry() : Result.success();
    }

    private static String short_(String s) { if (s == null) return "त्रुटि"; return s.length() > 160 ? s.substring(0, 160) : s; }

    private JSONObject next(Context c) {
        JSONArray a = Uploads.all(c);
        for (int i = 0; i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            String s = o.optString("state");
            if ("QUEUED".equals(s) || "UPLOADING".equals(s)) return o;
        }
        return null;
    }

    private void mark(Context c, String id, String state, String err) {
        try { Uploads.patch(c, id, new JSONObject().put("state", state).put("error", err)); } catch (Exception ignored) {}
    }

    private void markTry(Context c, String id, String state, int tries, String err) {
        try { Uploads.patch(c, id, new JSONObject().put("state", state).put("error", err).put("tries", tries)); } catch (Exception ignored) {}
    }

    private void clearSession(Context c, String id) {
        try { Uploads.patch(c, id, new JSONObject().put("session", "").put("sent", 0)); } catch (Exception ignored) {}
    }

    private InputStream open(Context c, String uri) throws Exception {
        if (uri.startsWith("file:")) return new FileInputStream(uri.substring(5));
        ContentResolver cr = c.getContentResolver();
        InputStream in = cr.openInputStream(Uri.parse(uri));
        if (in == null) throw new Exception("फ़ाइल नहीं खुली (गैलरी से हटा दी?)");
        return in;
    }

    private String md5(Context c, String uri) throws Exception {
        MessageDigest d = MessageDigest.getInstance("MD5");
        try (InputStream in = open(c, uri)) {
            byte[] buf = new byte[1 << 16];
            int n;
            while ((n = in.read(buf)) > 0) d.update(buf, 0, n);
        }
        StringBuilder sb = new StringBuilder();
        for (byte b : d.digest()) sb.append(String.format("%02x", b));
        return sb.toString();
    }

    private void upload(Context c, JSONObject it, String inbox) throws Exception {
        String id = it.optString("id"), uri = it.optString("uri"), label = it.optString("label");
        long size = it.optLong("size");
        String tok = Drive.token(c);
        Uploads.patch(c, id, new JSONObject().put("state", "UPLOADING").put("error", ""));
        String fileId = it.optString("file_id", "");
        if (fileId.isEmpty()) {
            String md5 = it.optString("md5", "");
            if (md5.isEmpty()) {
                progress(label + " · जाँच…", -1);
                md5 = md5(c, uri);
                Uploads.patch(c, id, new JSONObject().put("md5", md5));
            }
            String session = it.optString("session", "");
            if (session.isEmpty()) {
                session = Drive.startSession(tok, id + "." + it.optString("ext", "mp4"), inbox, it.optString("mime", "video/mp4"), size);
                Uploads.patch(c, id, new JSONObject().put("session", session).put("sent", 0));
            }
            JSONObject[] res = new JSONObject[1];
            long off = Drive.queryOffset(session, size, res);
            while (off >= 0 && !isStopped()) {
                int len = (int) Math.min(CHUNK, size - off);
                try (InputStream in = open(c, uri)) {
                    long skipped = 0;
                    while (skipped < off) { long k = in.skip(off - skipped); if (k <= 0) throw new Exception("skip विफल"); skipped += k; }
                    off = Drive.putChunk(session, in, off, len, size, res);
                }
                long sent = off < 0 ? size : off;
                Uploads.patch(c, id, new JSONObject().put("sent", sent));
                progress(label + " · " + (sent * 100 / Math.max(1, size)) + "%", (int) (sent * 100 / Math.max(1, size)));
            }
            if (isStopped()) return;
            JSONObject f = res[0];
            if (f == null) throw new Exception("अपलोड का जवाब नहीं मिला");
            String got = f.optString("md5Checksum", "");
            if (!got.isEmpty() && !got.equalsIgnoreCase(md5)) {
                Uploads.patch(c, id, new JSONObject().put("session", "").put("sent", 0).put("md5", ""));
                throw new Exception("md5 मेल नहीं खाया, दोबारा भेजेंगे");
            }
            fileId = f.getString("id");
            Uploads.patch(c, id, new JSONObject().put("file_id", fileId).put("session", ""));
        }
        // मेटा-फ़ाइल सबसे आख़िर में
        JSONObject cur = Uploads.get(c, id);
        String md5Final = cur != null ? cur.optString("md5") : it.optString("md5");
        JSONObject m = new JSONObject();
        m.put("schema", 1).put("id", id).put("kind", it.optString("kind", "VIDEO")).put("file_id", fileId).put("label", label)
                .put("added_at", it.optString("added_at")).put("size", size).put("md5", md5Final)
                .put("duration_s", it.optDouble("duration_s", 0)).put("width", it.optInt("width")).put("height", it.optInt("height"))
                .put("note", it.optString("note")).put("want_date", it.optString("want_date")).put("want_time", it.optString("want_time"))
                .put("category", it.optString("category"));
        Drive.createJson(tok, inbox, id + ".app.json", m.toString());
        Uploads.patch(c, id, new JSONObject().put("state", "DONE").put("done_ms", System.currentTimeMillis()).put("error", ""));
        JSONObject done = Uploads.get(c, id);
        if (done != null) Uploads.dropLocal(done);
    }
}
