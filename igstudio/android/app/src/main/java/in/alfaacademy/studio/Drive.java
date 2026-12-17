package in.alfaacademy.studio;

import android.content.Context;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

/** Drive v3 के छोटे सहायक (Java की ओर से: अपलोड, फ़ाइल-डाउनलोड, JSON पढ़ना)। */
final class Drive {
    static final String API = "https://www.googleapis.com/drive/v3/files";
    static final String UP = "https://www.googleapis.com/upload/drive/v3/files";

    private Drive() {}

    static final class HttpErr extends Exception {
        final int code;
        HttpErr(int code, String body) { super("HTTP " + code + ": " + body); this.code = code; }
    }

    static String read(InputStream in) throws Exception {
        if (in == null) return "";
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        byte[] buf = new byte[16384];
        int n;
        while ((n = in.read(buf)) > 0) b.write(buf, 0, n);
        in.close();
        return b.toString("UTF-8");
    }

    static HttpURLConnection open(String url, String method, String tok) throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(url).openConnection();
        h.setRequestMethod(method);
        h.setConnectTimeout(30000);
        h.setReadTimeout(120000);
        h.setRequestProperty("Authorization", "Bearer " + tok);
        return h;
    }

    /** resumable सत्र शुरू करो; लौटाता है upload-URL (एक हफ़्ते तक चलता है)। */
    static String startSession(String tok, String name, String parent, String mime, long size) throws Exception {
        HttpURLConnection h = open(UP + "?uploadType=resumable&fields=id,name,size,md5Checksum", "POST", tok);
        h.setDoOutput(true);
        h.setRequestProperty("Content-Type", "application/json; charset=UTF-8");
        h.setRequestProperty("X-Upload-Content-Type", mime);
        h.setRequestProperty("X-Upload-Content-Length", String.valueOf(size));
        JSONObject m = new JSONObject();
        m.put("name", name);
        m.put("parents", new org.json.JSONArray().put(parent));
        try (OutputStream o = h.getOutputStream()) { o.write(m.toString().getBytes(StandardCharsets.UTF_8)); }
        int code = h.getResponseCode();
        if (code != 200) throw new HttpErr(code, read(h.getErrorStream()));
        String loc = h.getHeaderField("Location");
        h.disconnect();
        return loc;
    }

    /** सर्वर के पास कितने byte पहुँचे? -1 = पूरा हो चुका (तब result में फ़ाइल-JSON)। */
    static long queryOffset(String session, long size, JSONObject[] result) throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(session).openConnection();
        h.setRequestMethod("PUT");
        h.setConnectTimeout(30000);
        h.setReadTimeout(60000);
        h.setDoOutput(true);
        h.setFixedLengthStreamingMode(0);
        h.setRequestProperty("Content-Range", "bytes */" + size);
        h.getOutputStream().close();
        int code = h.getResponseCode();
        if (code == 200 || code == 201) { result[0] = new JSONObject(read(h.getInputStream())); return -1; }
        if (code == 308) {
            String r = h.getHeaderField("Range");
            h.disconnect();
            return r == null ? 0 : Long.parseLong(r.substring(r.indexOf('-') + 1)) + 1;
        }
        throw new HttpErr(code, read(h.getErrorStream()));
    }

    /** एक टुकड़ा भेजो। लौटाता है नया offset, या -1 (पूरा) + result। */
    static long putChunk(String session, InputStream in, long off, int len, long size, JSONObject[] result) throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(session).openConnection();
        h.setRequestMethod("PUT");
        h.setConnectTimeout(30000);
        h.setReadTimeout(300000);
        h.setDoOutput(true);
        h.setFixedLengthStreamingMode(len);
        h.setRequestProperty("Content-Range", "bytes " + off + "-" + (off + len - 1) + "/" + size);
        try (OutputStream o = h.getOutputStream()) {
            byte[] buf = new byte[65536];
            int left = len;
            while (left > 0) {
                int n = in.read(buf, 0, Math.min(buf.length, left));
                if (n < 0) throw new Exception("फ़ाइल बीच में ख़त्म");
                o.write(buf, 0, n);
                left -= n;
            }
        }
        int code = h.getResponseCode();
        if (code == 200 || code == 201) { result[0] = new JSONObject(read(h.getInputStream())); return -1; }
        if (code == 308) {
            String r = h.getHeaderField("Range");
            h.disconnect();
            return r == null ? 0 : Long.parseLong(r.substring(r.indexOf('-') + 1)) + 1;
        }
        throw new HttpErr(code, read(h.getErrorStream()));
    }

    /** छोटी JSON फ़ाइल बनाओ (multipart, एक कॉल)। */
    static JSONObject createJson(String tok, String parent, String name, String json) throws Exception {
        String b = "alfa" + System.currentTimeMillis();
        JSONObject m = new JSONObject();
        m.put("name", name);
        m.put("parents", new org.json.JSONArray().put(parent));
        m.put("mimeType", "application/json");
        String body = "--" + b + "\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n" + m + "\r\n--" + b
                + "\r\nContent-Type: application/json\r\n\r\n" + json + "\r\n--" + b + "--";
        HttpURLConnection h = open(UP + "?uploadType=multipart&fields=id", "POST", tok);
        h.setDoOutput(true);
        h.setRequestProperty("Content-Type", "multipart/related; boundary=" + b);
        try (OutputStream o = h.getOutputStream()) { o.write(body.getBytes(StandardCharsets.UTF_8)); }
        int code = h.getResponseCode();
        if (code != 200) throw new HttpErr(code, read(h.getErrorStream()));
        return new JSONObject(read(h.getInputStream()));
    }

    static String getText(String tok, String fileId) throws Exception {
        HttpURLConnection h = open(API + "/" + fileId + "?alt=media", "GET", tok);
        int code = h.getResponseCode();
        if (code != 200) throw new HttpErr(code, read(h.getErrorStream()));
        return read(h.getInputStream());
    }

    static void download(String tok, String fileId, File dest) throws Exception {
        HttpURLConnection h = open(API + "/" + fileId + "?alt=media", "GET", tok);
        h.setReadTimeout(300000);
        int code = h.getResponseCode();
        if (code != 200) throw new HttpErr(code, read(h.getErrorStream()));
        File tmp = new File(dest.getPath() + ".part");
        try (InputStream in = h.getInputStream(); FileOutputStream o = new FileOutputStream(tmp)) {
            byte[] buf = new byte[65536];
            int n;
            while ((n = in.read(buf)) > 0) o.write(buf, 0, n);
        }
        if (!tmp.renameTo(dest)) throw new Exception("cache में नहीं रखा गया");
    }

    static String token(Context c) throws Exception {
        String email = c.getSharedPreferences(Uploads.CFG, Context.MODE_PRIVATE).getString("email", "");
        if (email.isEmpty()) throw new Exception("NO_ACCOUNT");
        return Auth.token(c, email);
    }
}
