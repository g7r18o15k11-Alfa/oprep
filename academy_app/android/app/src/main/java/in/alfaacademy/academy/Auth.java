package in.alfaacademy.academy;

import android.accounts.Account;
import android.content.Context;

import com.google.android.gms.auth.GoogleAuthUtil;

/**
 * Google खाते से OAuth access-token, फ़ोन के अपने खाते से (Google Play services)। ऐप में कोई client-secret/API-key नहीं;
 * Google Cloud का "Android" OAuth client package-नाम + signing-key SHA-1 से इस ऐप को पहचानता है।
 */
final class Auth {
    private static final String S = "https://www.googleapis.com/auth/";
    /** Sheets (साझा सूची, हिसाब) + इस ऐप-समूह की बनाई Drive फ़ाइलें (फ़ोटो, बैकअप) + ईमेल पहचान। */
    private static final String MAIN = "oauth2:" + S + "spreadsheets " + S + "drive.file " + S + "userinfo.email";
    /** केवल रसीद की फ़ोटो पढ़ने के लिए; तभी माँगा जाता है जब निदेशक यह सुविधा चालू करें। */
    private static final String READ = "oauth2:" + S + "drive.readonly";

    private Auth() {}

    /** background thread से ही बुलाएँ। UserRecoverableAuthException = पहली बार अनुमति-स्क्रीन चाहिए। */
    static String token(Context c, String email, boolean read) throws Exception {
        return GoogleAuthUtil.getToken(c, new Account(email, "com.google"), read ? READ : MAIN);
    }

    static void clear(Context c, String token) {
        try { GoogleAuthUtil.clearToken(c, token); } catch (Exception ignored) {}
    }
}
