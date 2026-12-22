package in.alfaacademy.studio;

import android.accounts.Account;
import android.content.Context;

import com.google.android.gms.auth.GoogleAuthUtil;

/**
 * Google खाते से OAuth access-token (फ़ोन का अपना Google खाता, Google Play services)।
 * ऐप में कोई client-secret/API-key नहीं; Google Cloud का "Android" OAuth client package + SHA-1 से ऐप पहचानता है।
 * scope "drive": VM की लिखी फ़ाइलें (index, preview) पढ़ने और INBOX/actions में लिखने के लिए
 * (drive.file केवल ऐप की अपनी बनाई फ़ाइलें दिखाता है, इसलिए काफ़ी नहीं)। OAuth Testing mode, tester = निदेशक।
 */
final class Auth {
    static final String SCOPES = "oauth2:https://www.googleapis.com/auth/drive https://www.googleapis.com/auth/userinfo.email";

    private Auth() {}

    /** background thread से ही। UserRecoverableAuthException = पहली बार अनुमति-स्क्रीन चाहिए। */
    static String token(Context c, String email) throws Exception {
        return GoogleAuthUtil.getToken(c, new Account(email, "com.google"), SCOPES);
    }

    static void clear(Context c, String token) {
        try { GoogleAuthUtil.clearToken(c, token); } catch (Exception ignored) {}
    }
}
