package in.alfaacademy.bolo;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Base64;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import org.json.JSONObject;

/** Google Gemini से सीधी बात। चाबी केवल header में जाती है; पता, log या गड़बड़ी के संदेश में कभी नहीं। */
final class Gem {
    static String base = "https://generativelanguage.googleapis.com/v1beta/models/";
    interface Cb { void done(String text, boolean raw, String err); }       // raw = साफ़ नहीं हो पाया, सुना हुआ ही है
    private static final Handler UI = new Handler(Looper.getMainLooper());

    /** एक ही चाबी से: निजी चाबी न चले तो भी मुफ़्त चाबी पर अपने-आप कभी नहीं जाता। */
    static void write(Context c, String which, Rec.Clip a, Cb cb) {
        new Thread(() -> {
            Object[] r;
            try { r = go(c, which, a); } catch (Exception e) { r = no("app"); }
            Object[] x = r; UI.post(() -> cb.done((String) x[0], (boolean) x[1], (String) x[2]));
        }, "bolo-net").start();
    }
    private static Object[] no(String e) { return new Object[]{null, false, e}; }

    private static Object[] go(Context c, String which, Rec.Clip a) throws Exception {
        String key = P.key(c, which), words = P.get(c, "words", Core.WORDS), err = "busy", heard = null;
        if (key.isEmpty()) return no("nokey");
        boolean own = which.equals(P.OWN);
        if (own && P.spent(c) + Core.guess(a.sec) > P.cap(c)) return no("cap");
        // 1. सुनना
        String body = Core.hear(words, Base64.encodeToString(a.aac, Base64.NO_WRAP)).toString();
        for (Object[] m : Core.EAR) {
            Object[] r = http("POST", base + m[0] + ":generateContent", key, body, 60000);
            int code = (int) r[0];
            if (code == 200) {
                JSONObject j = new JSONObject((String) r[1]);
                P.spend(c, which, Core.rs(m, j.optJSONObject("usageMetadata")), a.sec);
                heard = Core.heard(j);
                if (heard == null) return no("partial");
                break;
            }
            if (code == -1) return no("net");                                                                  // भेजा ही नहीं जा सका
            if (code == -2) { P.spend(c, which, Core.guess(a.sec), a.sec); return no("slow"); }                 // भेज दिया, जवाब नहीं आया: ख़र्च लगा मानो
            err = fail(code, (String) r[1], own);
            if (!err.equals("busy") && !err.equals("model") && !err.equals("day")) return no(err);
        }
        if (heard == null) return no(err);
        if (heard.isEmpty() || Core.tiny(heard)) return new Object[]{heard, false, null};
        // 2. साफ़ करना। यह न हो पाए तो भी बोला हुआ खोता नहीं: सुना हुआ ही लगता है।
        long end = SystemClock.elapsedRealtime() + 12000;
        body = Core.clean(words, heard).toString();
        for (Object[] m : Core.PEN) {
            int left = (int) (end - SystemClock.elapsedRealtime());
            if (left < 1500 || own && P.spent(c) >= P.cap(c)) break;
            Object[] r = http("POST", base + m[0] + ":generateContent", key, body, Math.min(left, 9000 + heard.length() * 4));
            if ((int) r[0] == 200) {
                JSONObject j = new JSONObject((String) r[1]);
                P.add(c, which, Core.rs(m, j.optJSONObject("usageMetadata")));
                String t = Core.cleaned(j, heard);
                return new Object[]{t == null ? heard : t, t == null, null};
            }
            if ((int) r[0] == -2) P.add(c, which, .03);
        }
        return new Object[]{heard, true, null};
    }

    static String fail(int code, String s, boolean own) {
        if (code == 429) return own && s.contains("free_tier") ? "isfree" : s.contains("per day") || s.contains("PerDay") ? "day" : "busy";
        if (code == 402 || s.contains("prepay") || s.contains("BILLING_DISABLED")) return "money";
        if (code == 404) return "model";
        if (code >= 500) return "busy";
        return code == 401 || code == 403 || s.contains("API_KEY_INVALID") || s.contains("API key") ? "badkey" : "app";
    }

    /** चाबी चलती है? मुफ़्त वाला छोटा सवाल, कोई पाठ नहीं बनता। null = ठीक */
    static void check(String key, java.util.function.Consumer<String> cb) {
        new Thread(() -> { Object[] r = http("GET", base + Core.EAR[0][0], key, null, 20000); int k = (int) r[0]; String e = k == 200 ? null : k < 0 ? "net" : fail(k, (String) r[1], false); UI.post(() -> cb.accept(e)); }).start();
    }

    /** {code, जवाब}; -1 = जुड़ा नहीं, -2 = भेजने के बाद टूटा */
    private static Object[] http(String how, String url, String key, String body, int wait) {
        HttpURLConnection h = null; boolean sent = false;
        try {
            h = (HttpURLConnection) new URL(url).openConnection();
            h.setRequestMethod(how); h.setConnectTimeout(Math.min(wait, 12000)); h.setReadTimeout(wait); h.setInstanceFollowRedirects(false); h.setUseCaches(false);
            h.setRequestProperty("x-goog-api-key", key);
            if (body != null) {
                byte[] b = body.getBytes("UTF-8");
                h.setDoOutput(true); h.setRequestProperty("Content-Type", "application/json"); h.setFixedLengthStreamingMode(b.length);
                h.getOutputStream().write(b); h.getOutputStream().close(); sent = true;
            }
            int code = h.getResponseCode();
            InputStream in = code < 400 ? h.getInputStream() : h.getErrorStream();
            String s = in == null ? "" : new String(in.readAllBytes(), "UTF-8");
            return new Object[]{code, s};
        } catch (Exception e) { return new Object[]{sent ? -2 : -1, ""}; }
        finally { if (h != null) h.disconnect(); }
    }

    static String say(String e) {
        return switch (e) {
            case "nokey" -> "यह चाबी अभी ऐप में नहीं डली है।";
            case "cap" -> "इस महीने की ख़र्च-सीमा पूरी हो गई। सीमा ऐप में बढ़ सकती है।";
            case "net" -> "इंटरनेट नहीं मिला। आपकी आवाज़ बची हुई है।";
            case "slow" -> "जवाब आने से पहले इंटरनेट टूट गया। आपकी आवाज़ बची हुई है।";
            case "busy" -> "Google अभी व्यस्त है। थोड़ा रुककर फिर भेजें, आवाज़ बची हुई है।";
            case "day" -> "मुफ़्त चाबी की आज की गिनती पूरी हो गई।";
            case "isfree" -> "\"निजी\" जगह पर जो चाबी डली है, वह मुफ़्त project की है। पैसे वाली चाबी डालें।";
            case "money" -> "Google खाते का बैलेंस ख़त्म है।";
            case "badkey" -> "Google ने चाबी नहीं मानी। ऐप में चाबी दोबारा डालें।";
            case "partial" -> "जवाब अधूरा आया। फिर भेजें, या छोटे हिस्सों में बोलें।";
            case "model" -> "Google ने ये AI मॉडल बंद कर दिए हैं। ऐप का नया संस्करण चाहिए।";
            default -> "कुछ गड़बड़ हुई। फिर कोशिश करें।";
        };
    }
    private Gem() {}
}
