package in.alfaacademy.leads;

import android.accounts.Account;
import android.content.Context;

import com.google.android.gms.auth.GoogleAuthUtil;

/**
 * Google खाते से OAuth access-token — फ़ोन के अपने Google खाते से (Google Play services)।
 * ऐप में कोई client-secret/API-key नहीं; Google Cloud का "Android" OAuth client
 * package-नाम + signing-key SHA-1 से इस ऐप को पहचानता है।
 */
final class Auth {
    /** केवल Sheets (पढ़ना/App_* टैब में लिखना) + ईमेल पहचान। Calendar फ़ोन के Calendar ऐप से (कोई scope नहीं)। */
    static final String SCOPES = "oauth2:https://www.googleapis.com/auth/spreadsheets https://www.googleapis.com/auth/userinfo.email";

    private Auth() {}

    /** background thread से ही बुलाएँ। UserRecoverableAuthException = पहली बार अनुमति-स्क्रीन चाहिए। */
    static String token(Context c, String email) throws Exception {
        return GoogleAuthUtil.getToken(c, new Account(email, "com.google"), SCOPES);
    }

    static void clear(Context c, String token) {
        try { GoogleAuthUtil.clearToken(c, token); } catch (Exception ignored) {}
    }
}
