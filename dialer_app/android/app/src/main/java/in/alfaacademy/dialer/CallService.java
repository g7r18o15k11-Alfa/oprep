package in.alfaacademy.dialer;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Person;
import android.content.Context;
import android.content.Intent;
import android.graphics.drawable.Icon;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.telecom.Call;
import android.telecom.CallAudioState;
import android.telecom.DisconnectCause;
import android.telecom.InCallService;

import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * फ़ोन की कॉलें यहीं आती हैं। नियम: सबसे पहले सूचना (उठाएँ/काटें), फिर पर्दा; नाम-नोट पीछे से आते हैं,
 * ताकि भंडार अटके तब भी कॉल उठाई और काटी जा सके।
 */
@SuppressWarnings("deprecation")
public class CallService extends InCallService {
    static final int NID = 1;
    private final Handler h = new Handler(Looper.getMainLooper());
    private static final ExecutorService io = Executors.newSingleThreadExecutor();
    private final Set<Call> quiet = new HashSet<>(), wasRing = new HashSet<>(), answered = new HashSet<>(), mine = new HashSet<>(), popped = new HashSet<>();

    @Override
    public IBinder onBind(Intent i) {
        if (App.safe(this)) return null;           // दो बार गिर चुका: फ़ोन का मूल डायलर संभाले
        Calls.svc = this;
        return super.onBind(i);
    }

    @Override
    public boolean onUnbind(Intent i) {
        Calls.svc = null;
        lockWatch(false);
        Calls.list.clear();
        Calls.who.clear();
        cancel();
        Calls.changed();
        return super.onUnbind(i);
    }

    private final Call.Callback cb = new Call.Callback() {
        @Override public void onStateChanged(Call c, int s) {
            if (s == Call.STATE_ACTIVE) { answered.add(c); pop(c); }
            if (s == Call.STATE_DIALING) pop(c);
            if (s == Call.STATE_DISCONNECTED) remember(c);
            refresh();
        }
        @Override public void onDetailsChanged(Call c, Call.Details d) {
            Who w = Calls.who.get(c);
            if (w != null && (!Db.key(Calls.num(c)).equals(w.key) || !Calls.net(c).equals(w.net))) look(c);
            refresh();
        }
        @Override public void onParentChanged(Call c, Call p) { refresh(); }
        @Override public void onChildrenChanged(Call c, java.util.List<Call> l) { refresh(); }
        @Override public void onPostDialWait(Call c, String rest) { c.postDialContinue(true); }
    };

    @Override
    public void onCallAdded(Call c) {
        Calls.svc = this;
        Calls.list.add(c);
        c.registerCallback(cb);
        boolean ring = Calls.st(c) == Call.STATE_RINGING;
        if (ring) wasRing.add(c); else mine.add(c);
        try { Ui.load(this); } catch (Exception ignored) {}
        if (ring) try { if (ScreenService.hush(this, Calls.num(c))) quiet.add(c); } catch (Exception ignored) {}
        refresh();
        if (!quiet.contains(c)) show();
        if (Calls.st(c) == Call.STATE_DIALING || Calls.st(c) == Call.STATE_ACTIVE) pop(c);
        look(c);
    }

    @Override
    public void onCallRemoved(Call c) {
        c.unregisterCallback(cb);
        remember(c);
        Calls.list.remove(c);
        Calls.who.remove(c);
        if (quiet.remove(c) && !answered.contains(c)) { DisconnectCause d = c.getDetails().getDisconnectCause(); if (d != null && d.getCode() == DisconnectCause.MISSED) { final Context a = getApplicationContext(); final String n = Calls.num(c); io.execute(() -> Tel.classNote(a, n)); } }
        wasRing.remove(c); answered.remove(c); mine.remove(c); popped.remove(c);
        refresh();
    }

    private void remember(Call c) {
        if (c.getParent() != null || !(answered.contains(c) || mine.contains(c))) return;
        Call m = Calls.main();
        if (m != null && m != c) {                    // दूसरी कॉल अभी चालू या होल्ड है: पॉपअप, नोट और संदेश उसी के रहें
            Calls.last = Calls.who(m);
            Calls.lastStart = Calls.started(m);
            Calls.lastMs = 0;
            Calls.lastWhy = "";
            return;
        }
        Calls.last = Calls.who(c);
        Calls.lastStart = Calls.started(c);
        if (Calls.st(c) == Call.STATE_DISCONNECTED && Calls.lastMs == 0) {
            Calls.lastMs = Calls.lastStart > 0 ? System.currentTimeMillis() - Calls.lastStart : -1;
            DisconnectCause d = c.getDetails().getDisconnectCause();
            Calls.lastWhy = d == null || Calls.lastStart > 0 ? "" : d.getCode() == DisconnectCause.BUSY ? L.t("लाइन व्यस्त है", "Line busy") : d.getCode() == DisconnectCause.ERROR && d.getLabel() != null ? d.getLabel().toString() : "";
        }
    }

    private void look(Call c) {
        final String n = Calls.num(c), net = Calls.net(c);
        final Context a = getApplicationContext();
        if (c.getDetails().hasProperty(Call.Details.PROPERTY_CONFERENCE)) return;     // कॉन्फ़्रेंस का कोई एक नंबर नहीं
        io.execute(() -> {
            Who w;
            try { w = Who.find(a, n, net); } catch (Throwable e) { return; }
            final Who x = w;
            h.post(() -> { if (Calls.list.contains(c)) { Calls.who.put(c, x); if (Calls.last != null && Calls.last.key.equals(x.key)) Calls.last = x; refresh(); } });
        });
    }

    private void pop(Call c) {
        if (c.getParent() != null) return;
        Calls.last = Calls.who(c);
        Calls.lastMs = 0;
        Calls.lastWhy = "";
        if (popped.add(c)) PopService.call(getApplicationContext()); else PopService.keep(getApplicationContext());      // इसी कॉल में हटाया या छोटा किया हो तो वैसा ही रहे
    }

    private void show() {
        try { startActivity(new Intent(this, CallActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_USER_ACTION)); } catch (Exception ignored) {}
    }

    @Override public void onBringToForeground(boolean pad) { show(); }
    @Override public void onCallAudioStateChanged(CallAudioState s) { Calls.audio = s; refresh(); }

    void route(int r) { try { setAudioRoute(r); } catch (Exception ignored) {} }
    /** सूचना का स्पीकर बटन: बंद करने पर आवाज़ वहीं लौटे जहाँ फ़ोन रखता है (ब्लूटूथ हो तो उसी पर) */
    void speaker(boolean on) { route(on ? CallAudioState.ROUTE_SPEAKER : Calls.audio != null && (Calls.audio.getSupportedRouteMask() & CallAudioState.ROUTE_BLUETOOTH) != 0 ? CallAudioState.ROUTE_BLUETOOTH : CallAudioState.ROUTE_WIRED_OR_EARPIECE); }
    void mute(boolean m) { try { setMuted(m); } catch (Exception ignored) {} }

    /** कॉल का पर्दा सामने आया या हटा: सामने हो तो ऊपर वाली उछलती सूचना न दिखे */
    void renote() { try { note(); } catch (Exception e) { android.util.Log.e("alfa", "note", e); } }

    /** लॉक लगने और खुलने पर सूचना का रूप बदलता है: लॉक पर बटन सीधे दिखें */
    private final android.content.BroadcastReceiver lockRx = new android.content.BroadcastReceiver() { @Override public void onReceive(Context c, Intent i) { renote(); h.postDelayed(CallService.this::renote, 1200); } };
    private boolean lockOn;
    private void lockWatch(boolean on) {
        if (on == lockOn) return;
        lockOn = on;
        android.content.IntentFilter f = new android.content.IntentFilter(Intent.ACTION_SCREEN_OFF);
        f.addAction(Intent.ACTION_SCREEN_ON);
        f.addAction(Intent.ACTION_USER_PRESENT);
        try { if (on) registerReceiver(lockRx, f); else unregisterReceiver(lockRx); } catch (RuntimeException e) { android.util.Log.e("alfa", "lock", e); }
    }

    private void refresh() {
        lockWatch(!Calls.list.isEmpty());
        try { note(); } catch (Exception e) { android.util.Log.e("alfa", "note", e); }
        Calls.changed();
    }

    private void cancel() { try { getSystemService(NotificationManager.class).cancel(NID); } catch (Exception ignored) {} }

    private String shown = "";

    private void note() {
        Call r = Calls.ringing(), m = Calls.main(), c = r != null ? r : m;
        if (c == null) { shown = ""; cancel(); return; }
        Who w = Calls.who(c);
        boolean lock = Ui.locked(this), q = quiet.contains(c), pop = r != null && !q && !CallActivity.visible;
        String sig = (r != null ? "R" : "C") + System.identityHashCode(c) + w.title() + Calls.st(c) + q + pop + Calls.started(c) + Calls.speaker() + Calls.muted() + L.en + lock;
        if (sig.equals(shown)) return;
        if (r != null && !shown.isEmpty()) cancel();       // चैनल बदले तो नई सूचना बने
        shown = sig;
        PendingIntent open = PendingIntent.getActivity(this, 1, new Intent(this, CallActivity.class).setAction("open").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        PendingIntent no = act("end", 2), yes = PendingIntent.getActivity(this, 3, new Intent(this, CallActivity.class).setAction("answer").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification.Builder b = new Notification.Builder(this, pop ? App.CH_RING : App.CH_LIVE).setSmallIcon(R.drawable.ic_call).setOngoing(true).setGroup("live").setContentIntent(open).setCategory(Notification.CATEGORY_CALL).setVisibility(Notification.VISIBILITY_PUBLIC);
        NotificationManager nm = getSystemService(NotificationManager.class);
        String t = w.title();
        if (r != null) {
            b.setContentTitle(t).setContentText(q ? L.t("क्लास मोड: घंटी बंद है", "Class mode: silent") : L.t("कॉल आ रही है", "Incoming call"));
            if (pop) b.setFullScreenIntent(open, true);
            if (Build.VERSION.SDK_INT >= 31 && pop) b.setStyle(Notification.CallStyle.forIncomingCall(new Person.Builder().setName(t).setImportant(true).build(), no, yes));
            else {
                b.addAction(new Notification.Action.Builder(null, L.t("काटें", "Decline"), no).build());
                b.addAction(new Notification.Action.Builder(null, L.t("उठाएँ", "Answer"), yes).build());
            }
        } else {
            long s = Calls.started(c);
            b.setContentTitle(t).setContentText(s > 0 ? L.t("कॉल चालू है", "On call") : L.t("कॉल लग रही है", "Calling"));
            if (s > 0) b.setWhen(s).setUsesChronometer(true).setShowWhen(true);
            boolean sp = Calls.speaker(), mu = Calls.muted();
            Notification.Action a1 = new Notification.Action.Builder(Icon.createWithResource(this, sp ? R.drawable.ic_spk_on : R.drawable.ic_spk), sp ? L.t("स्पीकर चालू", "Speaker on") : L.t("स्पीकर", "Speaker"), act("spk", 7)).build(),
                    a2 = new Notification.Action.Builder(Icon.createWithResource(this, mu ? R.drawable.ic_mic_off : R.drawable.ic_mic), mu ? L.t("म्यूट चालू", "Muted") : L.t("म्यूट", "Mute"), act("mute", 8)).build();
            if (s > 0) b.setContentText(L.t("कॉल चालू है", "On call") + (sp ? L.t(", स्पीकर चालू", ", speaker on") : "") + (mu ? L.t(", म्यूट", ", muted") : ""));
            if (Build.VERSION.SDK_INT >= 31 && !lock) {                         // यही ढंग Android 14 पर भी सरकाने से नहीं हटता; काटें का बटन फ़ोन ख़ुद लगाता है
                b.setFullScreenIntent(open, false).setStyle(Notification.CallStyle.forOngoingCall(new Person.Builder().setName(t).setImportant(true).build(), no)).addAction(a1).addAction(a2);
                try { nm.notify(NID, b.build()); return; }
                catch (RuntimeException e) { android.util.Log.e("alfa", "callstyle", e); b.setFullScreenIntent(null, false).setActions(); }
            }
            // लॉक स्क्रीन पर, और Android 10-11 पर हर जगह: सूचना सिमटी हो, तब भी तीनों बटन दिखें
            b.addAction(new Notification.Action.Builder(Icon.createWithResource(this, R.drawable.ic_end), L.t("काटें", "End"), no).build()).addAction(a1).addAction(a2).setStyle(new Notification.MediaStyle().setShowActionsInCompactView(0, 1, 2));
        }
        nm.notify(NID, b.build());
    }

    private PendingIntent act(String a, int rc) { return PendingIntent.getBroadcast(this, rc, new Intent(this, ActReceiver.class).setAction(a), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT); }
}
