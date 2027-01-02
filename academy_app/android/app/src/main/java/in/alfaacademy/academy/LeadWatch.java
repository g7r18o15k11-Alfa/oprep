package in.alfaacademy.academy;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/**
 * नई पूछताछ की सूचना: आधे घंटे वाला काम WhatsApp की पूछताछ वाले टैब का केवल तारीख़ वाला खाना पढ़कर पंक्तियाँ गिनता है।
 * नाम, नंबर या संदेश न पढ़े जाते हैं, न सूचना में आते हैं। पन्ना इसे केवल मालिक के खाते पर चालू करता है; कोच रूप में पता ही मिट जाता है।
 */
final class LeadWatch {
    private static final String PREFS = "leadwatch";

    private LeadWatch() {}

    static synchronized void set(Context c, String json) {
        SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        try {
            JSONObject o = new JSONObject(json == null || json.isEmpty() ? "{}" : json);
            String id = o.optString("id"), email = o.optString("email");
            if (id.isEmpty() || email.isEmpty()) { if (!p.getAll().isEmpty()) p.edit().clear().apply(); return; }
            p.edit().putString("id", id).putString("email", email).putInt("n", o.optInt("n")).apply();
        } catch (Exception e) { p.edit().clear().apply(); }
    }

    /** background thread। अनुमति माँगने वाली स्क्रीन कभी नहीं खोलता; न पढ़ सके तो चुप रहता है और अगली बार देखता है */
    static void check(Context c, NotificationManager nm) {
        SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String id = p.getString("id", ""), email = p.getString("email", "");
        if (id.isEmpty() || email.isEmpty()) return;
        HttpURLConnection h = null;
        try {
            String tok = Auth.token(c, email, false);
            h = (HttpURLConnection) new URL("https://sheets.googleapis.com/v4/spreadsheets/" + Uri.encode(id) + "/values/" + Uri.encode("'Untitled'!A1:A") + "?majorDimension=COLUMNS").openConnection();
            h.setConnectTimeout(20000); h.setReadTimeout(20000);
            h.setRequestProperty("Authorization", "Bearer " + tok);
            if (h.getResponseCode() == 401) { Auth.clear(c, tok); return; }
            if (h.getResponseCode() != 200) return;
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            try (InputStream i = h.getInputStream()) { byte[] k = new byte[16384]; int n; while ((n = i.read(k)) > 0) b.write(k, 0, n); }
            JSONArray v = new JSONObject(b.toString("UTF-8")).optJSONArray("values");
            int now = v == null || v.length() == 0 ? 0 : v.getJSONArray(0).length();
            synchronized (LeadWatch.class) {
                if (!id.equals(p.getString("id", ""))) return;   // पढ़ते-पढ़ते कोच रूप चालू हुआ
                int was = p.getInt("n", 0);
                if (now == was) return;
                p.edit().putInt("n", now).apply();
                if (was == 0 || now < was) return;
                PendingIntent pi = PendingIntent.getActivity(c, 1, new Intent(c, MainActivity.class).setAction(MainActivity.ACT_LEADS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
                nm.notify("leads".hashCode(), new Notification.Builder(c, AlertWorker.CHANNEL).setSmallIcon(android.R.drawable.ic_menu_call)
                        .setContentTitle("ALFA अकादमी").setContentText((now - was) + " नई पूछताछ आई है। देखिए और फ़ोन कीजिए।").setContentIntent(pi).setAutoCancel(true).build());
            }
        } catch (Exception ignored) {
        } finally { if (h != null) h.disconnect(); }
    }
}
