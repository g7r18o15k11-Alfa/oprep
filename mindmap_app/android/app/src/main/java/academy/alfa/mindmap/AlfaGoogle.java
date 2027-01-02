package academy.alfa.mindmap;

import android.accounts.Account;
import android.accounts.AccountManager;
import android.app.Activity;
import android.content.Intent;
import android.webkit.JavascriptInterface;
import android.webkit.WebView;

import com.google.android.gms.auth.GoogleAuthException;
import com.google.android.gms.auth.GoogleAuthUtil;
import com.google.android.gms.auth.UserRecoverableAuthException;
import com.google.android.gms.common.AccountPicker;

import org.json.JSONObject;

import java.io.IOException;
import java.util.Collections;

/**
 * ALFA साझा सिंक, WebView ऐप का Google वाला हिस्सा (web/alfa_google.js इसे बुलाता है)।
 * MainActivity में: g = new AlfaGoogle(this, web); web.addJavascriptInterface(g, "AlfaG");
 * onActivityResult की पहली पंक्ति: if (g.onResult(req, res, data)) return;
 * build.gradle: implementation 'com.google.android.gms:play-services-auth:21.2.0' · manifest: INTERNET
 * चाबी केवल इस ऐप की छिपी जगह की है; छात्र की बाकी Drive इससे नहीं खुलती।
 * WebView में केवल अपना पन्ना (appassets) ही खुले; बाहर का पन्ना खुला तो उसे भी यह पुल मिल जाएगा।
 */
final class AlfaGoogle {
    private static final String SCOPE = "oauth2:https://www.googleapis.com/auth/drive.appdata";
    private static final int PICK = 7313, ALLOW = 7314;
    private final Activity a;
    private final WebView web;
    private String pickId, allowId, allowEmail;

    AlfaGoogle(Activity a, WebView web) { this.a = a; this.web = web; }

    private void send(String id, boolean ok, String v) {
        if (id == null) return;
        a.runOnUiThread(() -> web.evaluateJavascript("window.alfaGoogleDone&&alfaGoogleDone(" + JSONObject.quote(id) + "," + ok + "," + JSONObject.quote(v == null ? "" : v) + ")", null));
    }

    @JavascriptInterface
    public void pick(String id) {
        a.runOnUiThread(() -> {
            send(pickId, true, "");
            pickId = id;
            try {
                a.startActivityForResult(AccountPicker.newChooseAccountIntent(new AccountPicker.AccountChooserOptions.Builder()
                        .setAllowableAccountsTypes(Collections.singletonList("com.google")).setAlwaysShowAccountPicker(true).build()), PICK);
            } catch (Exception e) { pickId = null; send(id, false, "LOGIN"); }
        });
    }

    @JavascriptInterface
    public void token(String id, String email, boolean ask, String drop) {
        new Thread(() -> {
            try {
                if (!drop.isEmpty()) try { GoogleAuthUtil.clearToken(a.getApplicationContext(), drop); } catch (Exception ignored) { }
                send(id, true, GoogleAuthUtil.getToken(a.getApplicationContext(), new Account(email, "com.google"), SCOPE));
            } catch (UserRecoverableAuthException e) {
                final Intent i = e.getIntent();
                if (!ask || i == null) { send(id, false, "LOGIN"); return; }
                a.runOnUiThread(() -> {
                    send(allowId, false, "LOGIN");
                    allowId = id; allowEmail = email;
                    try { a.startActivityForResult(i, ALLOW); } catch (Exception x) { allowId = null; send(id, false, "LOGIN"); }
                });
            } catch (IOException e) { send(id, false, "OFFLINE"); }
            catch (GoogleAuthException e) {
                String m = String.valueOf(e.getMessage());                     // ऐप Google Cloud में दर्ज नहीं (package या SHA-1 अलग)
                send(id, false, m.contains("UNREGISTERED") || m.equals("UNKNOWN") || m.contains("INVALID_AUDIENCE") ? "SETUP" : "LOGIN");
            } catch (Exception e) { send(id, false, "LOGIN"); }
        }).start();
    }

    boolean onResult(int req, int res, Intent data) {
        if (req == PICK) {
            String n = res == Activity.RESULT_OK && data != null ? data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME) : "", id = pickId;
            pickId = null; send(id, true, n); return true;
        }
        if (req == ALLOW) {
            String id = allowId, e = allowEmail; allowId = null;
            if (id != null) { if (res == Activity.RESULT_OK) token(id, e, false, ""); else send(id, false, "DENIED"); }
            return true;
        }
        return false;
    }
}
