package in.alfaacademy.papergen;

import android.accounts.Account;
import android.content.Context;

import com.google.android.gms.auth.GoogleAuthUtil;

/**
 * v2.4: साझा "ALFA छात्र" शीट के लिए OAuth access-token, फ़ोन के अपने Google खाते से (Google Play services)।
 * ऐप में कोई client-secret/API-key नहीं; Google Cloud का "Android" OAuth client package-नाम + signing-key SHA-1 से ऐप को पहचानता है।
 */
final class Auth {
    /** Sheets + केवल इस ऐप की बनाई Drive फ़ाइलें (छात्र की फ़ोटो) + ईमेल पहचान */
    static final String SCOPES = "oauth2:https://www.googleapis.com/auth/spreadsheets https://www.googleapis.com/auth/drive.file https://www.googleapis.com/auth/userinfo.email";

    /** v2.8: "समझाने वाली PPT" उतारने के लिए केवल पढ़ने की अनुमति। अलग माँगी जाती है, ताकि जिसे PPT नहीं चाहिए उससे न पूछी जाए */
    static final String DRIVE = "oauth2:https://www.googleapis.com/auth/drive.readonly";

    /** v2.9: बने पेपर और नतीजों का सिंक: केवल इस ऐप की छिपी जगह (appDataFolder)। इससे खाते की बाकी Drive नहीं खुलती */
    static final String DATA = "oauth2:https://www.googleapis.com/auth/drive.appdata";

    private Auth() {}

    static String data(Context c, String email) throws Exception {
        return GoogleAuthUtil.getToken(c, new Account(email, "com.google"), DATA);
    }

    static String drive(Context c, String email) throws Exception {
        return GoogleAuthUtil.getToken(c, new Account(email, "com.google"), DRIVE);
    }

    /** background thread से ही बुलाएँ। UserRecoverableAuthException = पहली बार अनुमति-स्क्रीन चाहिए। */
    static String token(Context c, String email) throws Exception {
        return GoogleAuthUtil.getToken(c, new Account(email, "com.google"), SCOPES);
    }

    static void clear(Context c, String token) {
        try { GoogleAuthUtil.clearToken(c, token); } catch (Exception ignored) {}
    }
}
