package in.alfaacademy.aiwriter;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.os.Handler;
import android.os.Looper;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONArray;
import org.json.JSONObject;

/** हमारे सर्वर से बात। सर्वर का पता Drive की एक स्थिर फ़ाइल से; गुप्त चाबी कोई नहीं। */
final class Api {
    private static final String WHERE = "https://drive.google.com/uc?export=download&id=1sCDwrBw-ufLe0fUyNZuy3aK8kd3jCnyT";
    private static final ExecutorService EX = Executors.newFixedThreadPool(3);
    static final Handler UI = new Handler(Looper.getMainLooper());
    interface Cb { void on(JSONObject j); }

    /** जवाब हमेशा आता है: ठीक हो तो "ok", वरना "error" (नेट न हो तो "net") */
    static void call(Context c0, String path, JSONObject body, Cb cb) {
        Context c = c0.getApplicationContext();
        EX.execute(() -> {
            JSONObject r = null;
            for (int i = 0; i < 2 && r == null; i++) {
                String base = base(c, i > 0);
                if (base.isEmpty()) continue;
                r = post(base + path, body, P.did(c));
            }
            if (r == null) r = err("net");
            try { JSONObject me = r.has("pool") ? r : r.optJSONObject("me"); if (me != null) P.put(c, "me", me.toString()); } catch (Exception ignored) {}
            JSONObject out = r;
            UI.post(() -> cb.on(out));
        });
    }

    static JSONObject me(Context c) { try { return new JSONObject(P.get(c, "me")); } catch (Exception e) { return null; } }
    static JSONObject err(String e) { try { return new JSONObject().put("error", e); } catch (Exception x) { return new JSONObject(); } }

    private static String base(Context c, boolean fresh) {
        if ((c.getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0 && !P.get(c, "test_base").isEmpty()) return P.get(c, "test_base");
        String b = P.get(c, "base");
        if (!fresh && !b.isEmpty()) return b;
        try {
            HttpURLConnection h = (HttpURLConnection) new URL(WHERE).openConnection();
            h.setConnectTimeout(10000); h.setReadTimeout(10000);
            String n = new JSONObject(read(h.getInputStream())).optString("base");
            if (n.startsWith("https://")) { P.put(c, "base", n); return n; }
        } catch (Exception ignored) {}
        return b;
    }

    /** null = इस पते से हमारे सर्वर का जवाब नहीं आया (नेट, या पता बदल गया) */
    private static JSONObject post(String url, JSONObject body, String did) {
        HttpURLConnection h = null;
        try {
            h = (HttpURLConnection) new URL(url).openConnection();
            h.setConnectTimeout(12000); h.setReadTimeout(75000);
            h.setRequestMethod("POST"); h.setDoOutput(true);
            h.setRequestProperty("Content-Type", "application/json; charset=utf-8");
            h.setRequestProperty("X-Did", did);
            h.getOutputStream().write(body.toString().getBytes("UTF-8"));
            int s = h.getResponseCode();
            JSONObject j = new JSONObject(read(s < 400 ? h.getInputStream() : h.getErrorStream()));
            return j.has("ok") || j.has("error") ? j : null;
        } catch (Exception e) { return null; } finally { if (h != null) h.disconnect(); }
    }

    private static String read(InputStream in) throws Exception {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] b = new byte[8192];
        for (int n; (n = in.read(b)) > 0 && o.size() < 500000; ) o.write(b, 0, n);
        return o.toString("UTF-8");
    }

    static String say(String e, JSONObject j) {
        switch (e) {
            case "net": return "सर्वर से बात नहीं हुई। इंटरनेट देखकर दोबारा कोशिश करें।";
            case "trial_over": return "मुफ़्त 30 दिन पूरे हो गए। आगे के लिए Pro लें।";
            case "day_over": return "आज की गिनती पूरी हो गई। कल फिर मिलेगी।";
            case "free_full": return "आज मुफ़्त वाली जगह भर गई है। कल फिर कोशिश करें।";
            case "too_long": return "पाठ बहुत लंबा है। छोटा हिस्सा चुनकर दोबारा करें" + (j != null && j.has("chars") ? " (" + j.optInt("chars") + " अक्षर तक)।" : "।");
            case "blocked": return "इस पाठ पर AI ने जवाब नहीं दिया। शब्द बदलकर देखें।";
            case "slow_down": case "busy": return "ज़रा रुककर दोबारा दबाएँ।";
            case "pay_off": return "भुगतान अभी बंद है। थोड़ी देर बाद कोशिश करें।";
            case "razorpay_down": return "भुगतान का पन्ना नहीं खुला। पैसा नहीं कटा, दोबारा कोशिश करें।";
            default: return "अभी काम नहीं हुआ। थोड़ी देर बाद कोशिश करें। गिनती नहीं कटी।";
        }
    }

    static String left(JSONObject m) {
        if (m == null) return "";
        if ("over".equals(m.optString("pool"))) return "मुफ़्त समय पूरा";
        return "आज " + Math.max(0, m.optInt("left")) + "/" + m.optInt("limit") + " बाकी";
    }
    static JSONArray plans(JSONObject m) { return m == null ? null : m.optJSONArray("plans"); }
    private Api() {}
}
