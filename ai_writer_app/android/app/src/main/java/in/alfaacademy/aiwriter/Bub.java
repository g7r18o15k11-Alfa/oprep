package in.alfaacademy.aiwriter;

import android.animation.ValueAnimator;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.content.res.Configuration;
import android.graphics.PixelFormat;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.SystemClock;
import android.provider.Settings;
import android.view.Gravity;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewConfiguration;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

/** हर ऐप के ऊपर तैरता बटन: छूने पर 1. Writer 2. Mic। ख़ुद न कुछ सुनता है, न पढ़ता है; चुनने पर केवल हमारा कीबोर्ड सामने लाता है,
 *  और बाकी काम (पढ़ना, सुनना, लगाना) कीबोर्ड करता है। Accessibility जान-बूझकर नहीं: भारत में Play Protect वेबसाइट से आए ऐसे ऐप को रोकता है। */
public class Bub extends Service {
    static Bub live;
    private static String want; private static long since;           // बटन से चुना गया काम, जो कीबोर्ड दिखते ही शुरू होगा
    private static boolean ours;                                     // हमारा कीबोर्ड सामने है: तब बटन की ज़रूरत नहीं
    private static final int NOTE = 7;

    static boolean wanted(Context c) { return K.on(c, "bub", false) && Settings.canDrawOverlays(c); }
    /** चालू होना चाहिए पर नहीं है (फ़ोन या ऐप बंद होकर लौटा) तो फिर चलाओ */
    static void ensure(Context c) {
        if (live != null || !wanted(c)) return;
        try { c.startForegroundService(new Intent(c, Bub.class)); } catch (Exception ignored) {}      // Android ने अभी रोका: ऐप या कीबोर्ड अगली बार खुलते ही चलेगा
    }
    static void set(Context c, boolean on) {
        K.of(c).edit().putBoolean("bub", on).commit();
        if (on) ensure(c); else c.stopService(new Intent(c, Bub.class));
    }
    static void t(String s) { android.util.Log.i("ALFAT", s + " want=" + want); }
    static boolean wants() { return want != null && SystemClock.elapsedRealtime() - since < 60000; }
    static String take() { t("take"); String w = wants() ? want : null; want = null; if (live != null) live.unprobe(); return w; }
    static void shade(boolean o) { ours = o; if (live != null) live.look(); }

    private final Handler ui = new Handler(Looper.getMainLooper());
    private WindowManager wm; private InputMethodManager im;
    private View bub, menu, probe; private TextView bin; private WindowManager.LayoutParams at; private ValueAnimator slide;

    @Override public IBinder onBind(Intent i) { return null; }
    @Override public void onCreate() {
        super.onCreate();
        wm = getSystemService(WindowManager.class); im = getSystemService(InputMethodManager.class);
        NotificationChannel ch = new NotificationChannel("bub", "तैरता बटन", NotificationManager.IMPORTANCE_LOW); ch.setShowBadge(false);
        getSystemService(NotificationManager.class).createNotificationChannel(ch);
        int f = PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT;
        Notification n = new Notification.Builder(this, "bub").setSmallIcon(R.drawable.ic_star).setContentTitle("AI Writer का बटन चालू है").setContentText("बटन छूकर Writer या Mic चुनें").setOngoing(true).setShowWhen(false)
            .setContentIntent(PendingIntent.getActivity(this, 1, new Intent(this, MainActivity.class), f))
            .addAction(new Notification.Action.Builder(null, "बटन बंद करें", PendingIntent.getService(this, 2, new Intent(this, Bub.class).setAction("off"), f)).build()).build();
        if (Build.VERSION.SDK_INT >= 34) startForeground(NOTE, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE); else startForeground(NOTE, n);
        if (!wanted(this)) { stopSelf(); return; }
        live = this; bubble();
        getContentResolver().registerContentObserver(Settings.Secure.getUriFor(Settings.Secure.DEFAULT_INPUT_METHOD), false, turned);
    }
    @Override public int onStartCommand(Intent i, int f, int id) {
        if (i != null && "off".equals(i.getAction())) { off(); return START_NOT_STICKY; }
        return live == this ? START_STICKY : START_NOT_STICKY;
    }
    /** हमारा कीबोर्ड चुन लिया गया: अदृश्य खिड़की तुरंत हटे ताकि ध्यान (focus) वापस लिखने वाले बॉक्स पर जाए। Android 10 सूची बंद होने पर यह खिड़की को बताता ही नहीं। */
    private final android.database.ContentObserver turned = new android.database.ContentObserver(new Handler(Looper.getMainLooper())) {
        @Override public void onChange(boolean self) { t("turned probe=" + (probe != null) + " chosen=" + chosen()); if (probe != null && chosen()) { unprobe(); later(1800); } }
    };
    @Override public void onDestroy() {
        getContentResolver().unregisterContentObserver(turned);
        if (live == this) live = null;
        ui.removeCallbacksAndMessages(null); if (slide != null) slide.cancel();
        close(); unprobe(); drop(bin); drop(bub); super.onDestroy();
    }
    @Override public void onConfigurationChanged(Configuration c) { super.onConfigurationChanged(c); close(); if (bub != null) bub.post(this::rest); }
    private void off() { K.of(this).edit().putBoolean("bub", false).commit(); Toast.makeText(this, "बटन बंद किया। फिर चालू करना हो तो AI Writer ऐप खोलें।", Toast.LENGTH_LONG).show(); stopSelf(); }
    private void drop(View v) { if (v != null) try { wm.removeViewImmediate(v); } catch (Exception ignored) {} }
    private int dp(float v) { return Ui.dp(this, v); }

    // ---------- बटन ----------
    /** ALT_FOCUSABLE_IM: खिड़की कीबोर्ड के ऊपर की जगह में ही रहे, उसके नीचे न दबे */
    private WindowManager.LayoutParams box(int w, int h, int more) {
        WindowManager.LayoutParams p = new WindowManager.LayoutParams(w, h, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, more | WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_ALT_FOCUSABLE_IM, PixelFormat.TRANSLUCENT);
        p.gravity = Gravity.TOP | Gravity.LEFT; p.softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE; p.setTitle("AI Writer बटन");
        if (Build.VERSION.SDK_INT >= 30) p.setFitInsetsTypes(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
        return p;
    }
    private View face(String name) {
        GradientDrawable g = new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{0xFF7B61FF, 0xFF4A2BE0}); g.setShape(GradientDrawable.OVAL); g.setStroke(dp(2.5f), Ui.WHITE);
        ImageView v = new ImageView(this); v.setImageResource(R.drawable.ic_star); v.setScaleType(ImageView.ScaleType.CENTER); v.setBackground(g); v.setElevation(dp(5)); v.setContentDescription(name); v.setClickable(true);
        return v;
    }
    private int[] room() {      // खिड़की की खुली जगह (status और nav bar छोड़कर)
        if (Build.VERSION.SDK_INT >= 30) {
            android.view.WindowMetrics m = wm.getCurrentWindowMetrics(); android.graphics.Insets i = m.getWindowInsets().getInsetsIgnoringVisibility(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            return new int[]{m.getBounds().width() - i.left - i.right, m.getBounds().height() - i.top - i.bottom};
        }
        android.graphics.Point p = new android.graphics.Point(); wm.getDefaultDisplay().getSize(p); return new int[]{p.x, p.y - dp(24)};
    }
    private int size() { return dp(66); }
    private void bubble() {
        FrameLayout f = new FrameLayout(this); FrameLayout.LayoutParams in = new FrameLayout.LayoutParams(dp(54), dp(54), Gravity.CENTER);
        View v = face("AI Writer बटन: Writer या Mic"); f.addView(v, in);
        v.setOnClickListener(x -> open()); v.setOnTouchListener(new Drag());
        at = box(size(), size(), 0); bub = f; place();
        try { wm.addView(f, at); } catch (Exception e) { bub = null; stopSelf(); return; }
        look();
    }
    private void place() { int[] r = room(); at.x = K.on(this, "left", false) ? 0 : r[0] - size(); at.y = Math.round(Math.max(0, Math.min(1, K.of(this).getFloat("high", .36f))) * (r[1] - size())); }
    private void rest() { if (bub == null) return; place(); move(); }
    private void move() { if (bub != null) try { wm.updateViewLayout(bub, at); } catch (Exception ignored) {} }
    private void look() { if (bub != null) bub.setVisibility(ours || menu != null ? View.GONE : View.VISIBLE); }

    /** खींचकर कहीं भी, छोड़ते ही पास वाले किनारे पर; नीचे ✕ पर छोड़ें तो बंद */
    private final class Drag implements View.OnTouchListener {
        private float sx, sy; private int x, y; private boolean drag, over;
        @Override public boolean onTouch(View v, MotionEvent e) {
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN -> { if (slide != null) slide.cancel(); sx = e.getRawX(); sy = e.getRawY(); x = at.x; y = at.y; drag = over = false; return false; }
                case MotionEvent.ACTION_MOVE -> {
                    float dx = e.getRawX() - sx, dy = e.getRawY() - sy;
                    if (!drag && Math.hypot(dx, dy) < ViewConfiguration.get(Bub.this).getScaledTouchSlop() * 1.5) return false;
                    if (!drag) { drag = true; v.setPressed(false); bin(true); }
                    int[] r = room(); at.x = clamp(x + dx, r[0] - size()); at.y = clamp(y + dy, r[1] - size()); move();
                    boolean o = at.y > r[1] - size() - dp(74) && Math.abs(at.x + size() / 2 - r[0] / 2) < dp(70);
                    if (o != over) { over = o; v.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP); if (bin != null) { bin.setBackground(Ui.box(Bub.this, o ? Ui.RED : 0xE61D1A33, 0, 28)); } }
                    return true;
                }
                case MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    if (!drag) return false;
                    bin(false);
                    if (over && e.getActionMasked() == MotionEvent.ACTION_UP) { off(); return true; }
                    int[] r = room(); boolean left = at.x + size() / 2 < r[0] / 2;
                    K.of(Bub.this).edit().putBoolean("left", left).putFloat("high", at.y / (float) Math.max(1, r[1] - size())).apply();
                    slide = ValueAnimator.ofInt(at.x, left ? 0 : r[0] - size()).setDuration(160); slide.addUpdateListener(a -> { at.x = (int) a.getAnimatedValue(); move(); }); slide.start();
                    return true;
                }
            }
            return false;
        }
        private int clamp(float v, int max) { return Math.max(0, Math.min(max, Math.round(v))); }
    }
    private void bin(boolean on) {
        drop(bin); bin = null; if (!on) return;
        bin = Ui.text(this, "✕  बटन हटाएँ", 16, Ui.WHITE, true); bin.setGravity(Gravity.CENTER); bin.setBackground(Ui.box(this, 0xE61D1A33, 0, 28));
        WindowManager.LayoutParams p = box(dp(180), dp(56), WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE); p.gravity = Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL; p.y = dp(18);
        try { wm.addView(bin, p); } catch (Exception e) { bin = null; }
    }

    // ---------- दो विकल्प ----------
    private void open() {
        if (menu != null) { close(); return; }
        FrameLayout f = new FrameLayout(this); f.setBackgroundColor(0x551D1A33); f.setOnClickListener(v -> close()); f.setContentDescription("बंद करें");
        boolean left = K.on(this, "left", false); LinearLayout l = Ui.col(this);
        l.addView(pill("1. Writer", R.drawable.ic_pen, Ui.MAIN, "writer")); LinearLayout.LayoutParams lp = Ui.lp(-2, -2, 0); lp.topMargin = dp(12); l.addView(pill("2. Mic", R.drawable.ic_mic, Ui.TEAL, "mic"), lp);
        View b = face("विकल्प बंद करें"); b.setOnClickListener(v -> close());
        f.addView(b, new FrameLayout.LayoutParams(dp(54), dp(54), Gravity.TOP | (left ? Gravity.LEFT : Gravity.RIGHT)));
        FrameLayout.LayoutParams q = new FrameLayout.LayoutParams(-2, -2, Gravity.TOP | (left ? Gravity.LEFT : Gravity.RIGHT)); if (left) q.leftMargin = dp(72); else q.rightMargin = dp(72); f.addView(l, q);
        f.addOnLayoutChangeListener((v, a, t, r, d, e, g, h, i) -> {      // कीबोर्ड खुला हो तो जगह छोटी: दोनों विकल्प उसी में रहें
            int h2 = d - t, by = Math.max(0, Math.min(at.y, h2 - size())) + dp(6), ly = Math.max(dp(8), Math.min(by + dp(27) - l.getMeasuredHeight() / 2, h2 - l.getMeasuredHeight() - dp(8)));
            b.setTranslationX(left ? dp(6) : -dp(6)); b.setTranslationY(by); l.setTranslationY(ly);
        });
        menu = f;
        try { wm.addView(f, box(-1, -1, 0)); } catch (Exception e) { menu = null; }
        look();
    }
    private View pill(String s, int icon, int color, String what) {
        LinearLayout r = Ui.row(this); r.setMinimumWidth(dp(176)); r.setMinimumHeight(dp(58)); r.setPadding(dp(8), 0, dp(20), 0); r.setElevation(dp(6));
        r.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x22000000), Ui.box(this, Ui.WHITE, 0, 29), null));
        ImageView i = new ImageView(this); i.setImageResource(icon); i.setScaleType(ImageView.ScaleType.CENTER_INSIDE); i.setPadding(dp(9), dp(9), dp(9), dp(9)); i.setBackground(Ui.box(this, color, 0, 21)); r.addView(i, Ui.lp(dp(42), dp(42), 0));
        LinearLayout.LayoutParams lp = Ui.lp(-2, -2, 0); lp.leftMargin = dp(12); r.addView(Ui.text(this, s, 19, Ui.INK, true), lp);
        r.setContentDescription(s); r.setClickable(true); r.setFocusable(true); r.setOnClickListener(v -> { v.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP); close(); go(what); });
        return r;
    }
    private void close() { View m = menu; menu = null; drop(m); look(); }

    // ---------- बटन से कीबोर्ड तक ----------
    private String mine() { for (InputMethodInfo i : im.getEnabledInputMethodList()) if (i.getPackageName().equals(getPackageName())) return i.getId(); return null; }
    private boolean chosen() { return String.valueOf(Settings.Secure.getString(getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD)).startsWith(getPackageName() + "/"); }
    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }

    private void go(String what) {
        String id = mine();
        if (id == null) { toast("पहले AI Writer का कीबोर्ड चालू करें।"); startActivity(new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); return; }
        t("go " + what); want = what; since = SystemClock.elapsedRealtime();
        WriterIme w = WriterIme.live;
        if (chosen()) {
            if (w != null && w.isInputViewShown()) w.mode(take().equals("mic")); else if (w != null && w.boxed()) w.rise();
            later(900); return;
        }
        // PC से एक बार यह अनुमति दी हो (adb pm grant … WRITE_SECURE_SETTINGS) तो सूची के बिना सीधे
        if (checkSelfPermission("android.permission.WRITE_SECURE_SETTINGS") == PackageManager.PERMISSION_GRANTED)
            try { Settings.Secure.putString(getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD, id); later(2500); return; } catch (Exception ignored) {}
        pick();
    }
    /** कीबोर्ड हमारा है पर सामने नहीं आया: कोई लिखने वाला बॉक्स चुना ही नहीं है */
    private void later(int ms) { ui.postDelayed(() -> { if (wants() && chosen() && (WriterIme.live == null || !WriterIme.live.isInputViewShown() || !WriterIme.live.boxed())) toast("अब उस बॉक्स को छुएँ जिसमें लिखना है।"); }, ms); }

    /** Android कीबोर्ड की सूची केवल उसी को दिखाने देता है जिसकी खिड़की पर ध्यान (focus) हो: इसलिए पल भर की एक अदृश्य खिड़की */
    private void pick() {
        unprobe();
        int[] tries = {0}; boolean[] shown = {false};
        View v = new View(this) {
            @Override public void onWindowFocusChanged(boolean f) {
                super.onWindowFocusChanged(f);
                t("probe focus " + f + " mine=" + (probe == this) + " tries=" + tries[0]);
                if (probe != this) return;
                if (f && !shown[0]) list(this, tries, shown); else if (!f && tries[0] > 0) shown[0] = true; else if (f) ui.postDelayed(() -> { if (probe == this) { unprobe(); settled(); } }, 60);
            }
        };
        WindowManager.LayoutParams p = new WindowManager.LayoutParams(1, 1, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL, PixelFormat.TRANSLUCENT);
        p.gravity = Gravity.TOP | Gravity.LEFT; p.softInputMode = WindowManager.LayoutParams.SOFT_INPUT_STATE_UNCHANGED; p.setTitle("AI Writer चुनना");
        probe = v;
        try { wm.addView(v, p); } catch (Exception e) { probe = null; return; }
        ui.postDelayed(() -> { if (probe == v) unprobe(); }, 45000);
    }
    /** सूची बंद हुई। Android 10 चुना हुआ कीबोर्ड पल भर बाद दर्ज करता है, इसलिए ज़रा रुककर ही मानें कि कुछ नहीं चुना */
    private void settled() { long mine = since; ui.postDelayed(() -> { t("settled chosen=" + chosen()); if (since == mine && !chosen()) want = null; }, 2000); later(1800); }
    private void list(View v, int[] tries, boolean[] shown) {
        if (probe != v || shown[0] || !v.hasWindowFocus() || tries[0] >= 5) return;
        tries[0]++; im.showInputMethodPicker(); ui.postDelayed(() -> list(v, tries, shown), 500);
    }
    View[] all() { return new View[]{bub, menu, bin}; }              // केवल जाँच वाले बिल्ड के लिए
    private void unprobe() { View v = probe; probe = null; drop(v); }
}
