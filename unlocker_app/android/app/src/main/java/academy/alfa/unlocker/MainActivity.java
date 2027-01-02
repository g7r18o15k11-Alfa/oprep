package academy.alfa.unlocker;

import android.app.Activity;
import android.app.KeyguardManager;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import androidx.webkit.WebViewAssetLoader;

/**
 * ALFA अनलॉकर (केवल निदेशक के फ़ोन में): छात्र का ऐप-ID + अवधि → प्रीमियम-कोड → WhatsApp।
 * UI और सभी ऐप की गुप्त चाबियाँ assets/www में (बिल्ड के बाद डाली जाती हैं)। ऐप खुलते ही और
 * 1 मिनट बाहर रहने के बाद फ़ोन का फ़िंगरप्रिंट/PIN माँगता है; फ़ोन पर लॉक ही न हो तो UI अपना PIN माँगता है।
 */
public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final int RC_LOCK = 31;
    private static final long LOCK_AFTER_MS = 60_000L;
    private WebView web;
    private boolean askingLock = false, unlocked = false;
    private long pausedAt = 0;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        web = new WebView(this);
        web.setBackgroundColor(Color.parseColor("#040A1C"));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setVisibility(View.INVISIBLE);
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);

        final WebViewAssetLoader loader = new WebViewAssetLoader.Builder()
                .setDomain(HOST)
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
                .build();
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return loader.shouldInterceptRequest(r.getUrl()); }
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl();
                if (HOST.equals(u.getHost())) return false;
                openExternal(u.toString());
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");
        web.loadUrl("https://" + HOST + "/assets/www/index.html");
    }

    private boolean deviceSecure() { KeyguardManager k = getSystemService(KeyguardManager.class); return k != null && k.isDeviceSecure(); }

    @Override
    protected void onResume() {
        super.onResume();
        boolean need = !askingLock && deviceSecure() && (!unlocked || (pausedAt > 0 && System.currentTimeMillis() - pausedAt > LOCK_AFTER_MS));
        if (need) askLock();
        else if (!askingLock) web.setVisibility(View.VISIBLE);
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (!askingLock) pausedAt = System.currentTimeMillis();
    }

    private void askLock() {
        KeyguardManager k = getSystemService(KeyguardManager.class);
        Intent i = k.createConfirmDeviceCredentialIntent("ALFA अनलॉकर", "खोलने के लिए फ़िंगरप्रिंट या PIN");
        if (i == null) { unlocked = true; web.setVisibility(View.VISIBLE); return; }
        askingLock = true;
        web.setVisibility(View.INVISIBLE);
        startActivityForResult(i, RC_LOCK);
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req != RC_LOCK) return;
        askingLock = false;
        if (res == RESULT_OK) { unlocked = true; pausedAt = 0; web.setVisibility(View.VISIBLE); }
        else finish();
    }

    private void openExternal(String url) {
        try {
            Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            askingLock = false; pausedAt = System.currentTimeMillis();
            startActivity(i);
        } catch (ActivityNotFoundException e) {
            Toast.makeText(this, "यह लिंक खोलने वाला ऐप नहीं मिला", Toast.LENGTH_SHORT).show();
        }
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        web.evaluateJavascript("(window.alfaBack&&window.alfaBack())?'1':'0'", v -> {
            if (v == null || !v.contains("1")) MainActivity.super.onBackPressed();
        });
    }

    private class Bridge {
        @JavascriptInterface
        public void openUrl(String url) { runOnUiThread(() -> openExternal(url)); }

        @JavascriptInterface
        public boolean deviceLock() { return deviceSecure(); }

        @JavascriptInterface
        public void share(String text) {
            runOnUiThread(() -> {
                Intent i = new Intent(Intent.ACTION_SEND);
                i.setType("text/plain");
                i.putExtra(Intent.EXTRA_TEXT, text);
                startActivity(Intent.createChooser(i, "भेजें"));
            });
        }
    }
}
