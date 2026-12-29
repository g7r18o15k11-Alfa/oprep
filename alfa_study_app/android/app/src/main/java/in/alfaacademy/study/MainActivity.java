package in.alfaacademy.study;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.Uri;
import android.os.Bundle;
import android.os.CancellationSignal;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialException;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import com.razorpay.Checkout;
import com.razorpay.PaymentData;
import com.razorpay.PaymentResultWithDataListener;

import org.json.JSONObject;

/** वेबसाइट की दुकान, रीडर और क्लास एक ऐप में। ऐप में कोई चाबी, दाम या ताला नहीं: किताब किसकी है, यह सर्वर बताता है। */
public class MainActivity extends Activity implements PaymentResultWithDataListener {
    static final String[] PATHS = {"/books.html", "/my-books.html", "/class.html"};
    static final String[] NAMES = {"किताबें", "मेरी किताबें", "क्लास"};
    static final int[] ICONS = {R.drawable.t_books, R.drawable.t_mine, R.drawable.t_class};
    static final int INK = 0xFF1B1F2A, MUT = 0xFF5F6673, RED = 0xFFC62828;

    FrameLayout stage;
    LinearLayout bar, off;
    WebView web;
    boolean failed;
    String want = BuildConfig.HOME + PATHS[0];
    long backAt;
    ConnectivityManager.NetworkCallback net;

    int dp(float n) { return Math.round(n * getResources().getDisplayMetrics().density); }

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.WHITE);
        stage = new FrameLayout(this);
        root.addView(stage, new LinearLayout.LayoutParams(-1, 0, 1));
        root.addView(bar = tabs(), new LinearLayout.LayoutParams(-1, dp(58)));
        // Android 15 पर पन्ना किनारे तक जाता है: ऊपर घड़ी और नीचे इशारे वाली पट्टी की जगह छोड़ें, कीबोर्ड पर भी
        root.setOnApplyWindowInsetsListener((v, in) -> {
            if (android.os.Build.VERSION.SDK_INT >= 30) {
                android.graphics.Insets i = in.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                v.setPadding(i.left, i.top, i.right, i.bottom);
                return WindowInsets.CONSUMED;
            }
            v.setPadding(in.getSystemWindowInsetLeft(), in.getSystemWindowInsetTop(), in.getSystemWindowInsetRight(), in.getSystemWindowInsetBottom());
            return in.consumeSystemWindowInsets();
        });
        setContentView(root);
        makeWeb();
        off = offline();
        stage.addView(off, new FrameLayout.LayoutParams(-1, -1));
        if (b == null || web.restoreState(b) == null) web.loadUrl(want);
        Checkout.preload(getApplicationContext());
        net = new ConnectivityManager.NetworkCallback() {   // इंटरनेट लौटते ही पन्ना अपने-आप खुले
            @Override
            public void onAvailable(Network n) { stage.postDelayed(() -> { if (web != null && off.getVisibility() == View.VISIBLE) again(); }, 1200); }
        };
        getSystemService(ConnectivityManager.class).registerDefaultNetworkCallback(net);
    }

    LinearLayout tabs() {
        LinearLayout l = new LinearLayout(this);
        l.setBackgroundColor(Color.WHITE);
        l.setElevation(dp(8));
        for (int i = 0; i < PATHS.length; i++) {
            final int k = i;
            LinearLayout t = new LinearLayout(this);
            t.setOrientation(LinearLayout.VERTICAL);
            t.setGravity(Gravity.CENTER);
            t.setContentDescription(NAMES[i]);
            ImageView im = new ImageView(this);
            im.setImageResource(ICONS[i]);
            t.addView(im, new LinearLayout.LayoutParams(dp(24), dp(24)));
            TextView x = new TextView(this);
            x.setText(NAMES[i]);
            x.setTextSize(13);
            x.setMaxLines(1);
            t.addView(x, new LinearLayout.LayoutParams(-2, -2));
            t.setOnClickListener(v -> open(BuildConfig.HOME + PATHS[k]));
            l.addView(t, new LinearLayout.LayoutParams(0, -1, 1));
        }
        return l;
    }

    void light(String path) {
        bar.setVisibility(path.startsWith("/read") ? View.GONE : View.VISIBLE);   // पढ़ते समय पूरा पर्दा किताब का
        int on = path.startsWith("/my-books") ? 1 : path.startsWith("/class") ? 2 : path.startsWith("/book") ? 0 : -1;
        for (int i = 0; i < PATHS.length; i++) {
            LinearLayout t = (LinearLayout) bar.getChildAt(i);
            t.setSelected(i == on);
            ((ImageView) t.getChildAt(0)).setImageTintList(ColorStateList.valueOf(i == on ? RED : MUT));
            ((TextView) t.getChildAt(1)).setTextColor(i == on ? RED : INK);
        }
    }

    LinearLayout offline() {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setGravity(Gravity.CENTER);
        l.setBackgroundColor(Color.WHITE);
        l.setPadding(dp(28), 0, dp(28), 0);
        l.setClickable(true);
        TextView h = new TextView(this);
        h.setText("इंटरनेट नहीं मिला");
        h.setTextSize(21);
        h.setTextColor(INK);
        h.setTypeface(h.getTypeface(), android.graphics.Typeface.BOLD);
        l.addView(h, new LinearLayout.LayoutParams(-2, -2));
        TextView p = new TextView(this);
        p.setText("मोबाइल डेटा या Wi-Fi देखकर फिर कोशिश कीजिए।");
        p.setTextSize(16);
        p.setTextColor(MUT);
        p.setGravity(Gravity.CENTER);
        p.setPadding(0, dp(8), 0, dp(20));
        l.addView(p, new LinearLayout.LayoutParams(-2, -2));
        Button b = new Button(this);
        b.setText("फिर कोशिश करें");
        b.setTextSize(16);
        b.setTextColor(Color.WHITE);
        android.graphics.drawable.GradientDrawable g = new android.graphics.drawable.GradientDrawable();
        g.setColor(RED);
        g.setCornerRadius(dp(8));
        b.setBackground(g);
        b.setStateListAnimator(null);
        b.setPadding(dp(24), 0, dp(24), 0);
        b.setOnClickListener(v -> again());
        l.addView(b, new LinearLayout.LayoutParams(-2, dp(48)));
        l.setVisibility(View.GONE);
        return l;
    }

    void again() { failed = false; web.loadUrl(want); }

    void open(String u) { want = u; failed = false; web.loadUrl(u); }

    static boolean ours(String url) {
        if (url == null) return false;
        Uri a = Uri.parse(url), h = Uri.parse(BuildConfig.HOME);
        return h.getScheme().equals(a.getScheme()) && a.getUserInfo() == null && a.getPort() == h.getPort()
                && (h.getHost().equals(a.getHost()) || "alfaacademy.in".equals(a.getHost()));
    }

    @SuppressLint({"SetJavaScriptEnabled", "AddJavascriptInterface"})
    void makeWeb() {
        web = new WebView(this);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        s.setGeolocationEnabled(false);
        s.setUserAgentString(s.getUserAgentString() + " ALFAStudy/" + BuildConfig.VERSION_NAME);
        WebView.setWebContentsDebuggingEnabled(BuildConfig.DEBUG);
        web.setBackgroundColor(Color.WHITE);
        web.setLongClickable(false);
        web.setHapticFeedbackEnabled(false);
        web.setOnLongClickListener(v -> true);                       // चित्र सहेजने का मेनू नहीं
        web.setDownloadListener((u, a, d, m, n) -> { });             // ऐप से कोई फ़ाइल बाहर नहीं
        web.addJavascriptInterface(new Bridge(), "AlfaApp");
        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                String u = r.getUrl().toString();
                if (ours(u)) return false;
                if (r.isForMainFrame() && r.hasGesture()) outside(r.getUrl());
                return true;
            }

            @Override
            public void onPageStarted(WebView v, String u, Bitmap f) {
                if (!ours(u)) return;
                want = u;
                String p = Uri.parse(u).getPath();
                light(p == null ? "/" : p);
            }

            @Override
            public void onPageFinished(WebView v, String u) { off.setVisibility(failed ? View.VISIBLE : View.GONE); }

            @Override
            public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) {
                if (r.isForMainFrame()) { failed = true; off.setVisibility(View.VISIBLE); }
            }

            @Override
            public void onReceivedHttpError(WebView v, WebResourceRequest r, WebResourceResponse e) {
                if (r.isForMainFrame() && e.getStatusCode() >= 500) { failed = true; off.setVisibility(View.VISIBLE); }
            }

            @Override
            public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {   // कम मेमोरी वाले फ़ोन पर ऐप न गिरे
                stage.removeView(v);
                v.destroy();
                makeWeb();
                web.loadUrl(want);
                return true;
            }
        });
        stage.addView(web, 0, new FrameLayout.LayoutParams(-1, -1));
    }

    void outside(Uri u) {
        String s = String.valueOf(u.getScheme());
        if (!s.matches("https|http|tel|mailto|whatsapp|tg")) return;
        try { startActivity(new Intent(s.equals("tel") ? Intent.ACTION_DIAL : Intent.ACTION_VIEW, u)); }
        catch (Exception e) { say("इसे खोलने वाला ऐप इस फ़ोन में नहीं मिला।"); }
    }

    void say(String t) { android.widget.Toast.makeText(this, t, android.widget.Toast.LENGTH_LONG).show(); }

    void js(String fn, String arg) {
        runOnUiThread(() -> { if (web != null && ours(web.getUrl())) web.evaluateJavascript("window." + fn + "&&window." + fn + "(" + arg + ")", null); });
    }

    /** केवल हमारे पन्ने से आई पुकार मानी जाती है */
    class Bridge {
        void safe(Runnable r) { runOnUiThread(() -> { if (web != null && ours(web.getUrl())) r.run(); }); }

        @JavascriptInterface
        public void login(String clientId) { safe(() -> google(clientId)); }

        @JavascriptInterface
        public void pay(String options) { safe(() -> razorpay(options)); }

        @JavascriptInterface
        public String version() { return BuildConfig.VERSION_NAME; }
    }

    void google(String clientId) {
        GetCredentialRequest q = new GetCredentialRequest.Builder().addCredentialOption(new GetSignInWithGoogleOption.Builder(clientId).build()).build();
        CredentialManager.create(this).getCredentialAsync(this, q, new CancellationSignal(), getMainExecutor(),
                new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                    @Override
                    public void onResult(GetCredentialResponse r) {
                        Credential c = r.getCredential();
                        if (c instanceof CustomCredential && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(c.getType()))
                            js("alfaLogin", JSONObject.quote(GoogleIdTokenCredential.createFrom(c.getData()).getIdToken()));
                        else js("alfaLogin", "''");
                    }

                    @Override
                    public void onError(GetCredentialException e) {
                        if (!(e instanceof androidx.credentials.exceptions.GetCredentialCancellationException)) say("Google लॉगिन नहीं खुला। Play Services अपडेट करके फिर कोशिश कीजिए।");
                        js("alfaLogin", "''");
                    }
                });
    }

    void razorpay(String options) {
        try {
            JSONObject o = new JSONObject(options);
            Checkout c = new Checkout();
            c.setKeyID(o.getString("key"));
            c.open(this, o);
        } catch (Exception e) { js("alfaPaid", "false"); }
    }

    // यहाँ का "हो गया" केवल पन्ने को जाँचने का इशारा है; किताब सर्वर तभी खोलता है जब Razorpay ख़ुद पैसा पक्का बताए।
    @Override
    public void onPaymentSuccess(String id, PaymentData d) { js("alfaPaid", "true"); }

    @Override
    public void onPaymentError(int code, String why, PaymentData d) { js("alfaPaid", "false"); }

    @Override
    public void onBackPressed() {
        String p = web.getUrl() == null ? "" : String.valueOf(Uri.parse(web.getUrl()).getPath());
        if (p.equals(PATHS[0]) || !web.canGoBack()) {
            if (!p.equals(PATHS[0]) && !p.isEmpty()) { open(BuildConfig.HOME + PATHS[0]); return; }
            if (System.currentTimeMillis() - backAt < 2500) { finish(); return; }
            backAt = System.currentTimeMillis();
            say("ऐप बंद करने के लिए एक बार और दबाइए");
        } else web.goBack();
    }

    @Override
    protected void onSaveInstanceState(Bundle b) { super.onSaveInstanceState(b); web.saveState(b); }

    @Override
    protected void onPause() { super.onPause(); android.webkit.CookieManager.getInstance().flush(); }

    @Override
    protected void onDestroy() { getSystemService(ConnectivityManager.class).unregisterNetworkCallback(net); if (web != null) { stage.removeView(web); web.destroy(); web = null; } super.onDestroy(); }
}
