package in.alfaacademy.dialer;

import android.telecom.Call;
import android.telecom.CallAudioState;
import android.telecom.TelecomManager;
import android.telecom.VideoProfile;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CopyOnWriteArrayList;

/** चालू कॉलों की साझा स्थिति (केवल :call प्रक्रिया, केवल मुख्य thread)। */
final class Calls {
    interface Watch { void onCalls(); }

    static CallService svc;
    static final List<Call> list = new ArrayList<>();
    static final Map<Call, Who> who = new HashMap<>();
    static final CopyOnWriteArrayList<Watch> watch = new CopyOnWriteArrayList<>();
    static CallAudioState audio;

    /** आख़िरी कॉल, ताकि कटने के बाद भी पॉपअप में दिखे */
    static Who last;
    static long lastStart, lastMs;
    static String lastWhy = "";

    private Calls() {}

    static void changed() { for (Watch w : watch) try { w.onCalls(); } catch (Exception e) { android.util.Log.e("alfa", "watch", e); } }

    @SuppressWarnings("deprecation")
    static int st(Call c) { return c == null ? Call.STATE_DISCONNECTED : c.getState(); }

    static Call ringing() { for (Call c : list) if (st(c) == Call.STATE_RINGING) return c; return null; }

    static Call by(int... s) { for (int x : s) for (Call c : list) if (c.getParent() == null && st(c) == x) return c; return null; }

    /** पर्दे पर जो कॉल मुख्य है (घंटी छोड़कर) */
    static Call main() {
        return by(Call.STATE_SELECT_PHONE_ACCOUNT, Call.STATE_CONNECTING, Call.STATE_DIALING, Call.STATE_PULLING_CALL, Call.STATE_ACTIVE, Call.STATE_HOLDING, Call.STATE_DISCONNECTING, Call.STATE_NEW);
    }

    static Call other(Call c) { for (Call x : list) if (x != c && x.getParent() == null && (st(x) == Call.STATE_HOLDING || st(x) == Call.STATE_ACTIVE)) return x; return null; }

    static String num(Call c) {
        try {
            Call.Details d = c.getDetails();
            if (d.getHandlePresentation() != TelecomManager.PRESENTATION_ALLOWED && d.getHandlePresentation() != 0 || d.getHandle() == null) return "";
            return android.net.Uri.decode(d.getHandle().getSchemeSpecificPart());
        } catch (Exception e) { return ""; }
    }

    static String net(Call c) {
        try {
            Call.Details d = c.getDetails();
            return d.getCallerDisplayNamePresentation() == TelecomManager.PRESENTATION_ALLOWED && d.getCallerDisplayName() != null ? d.getCallerDisplayName().trim() : "";
        } catch (Exception e) { return ""; }
    }

    static Who who(Call c) {
        Who w = who.get(c);
        if (w == null) { w = new Who(); w.num = num(c); w.key = Db.key(w.num); w.net = net(c); w.name = c.getDetails().hasProperty(Call.Details.PROPERTY_CONFERENCE) ? L.t("कॉन्फ़्रेंस कॉल", "Conference call") : w.key.isEmpty() ? L.t("छिपा हुआ नंबर", "Hidden number") : Who.pretty(w.num); }
        return w;
    }

    static long started(Call c) { try { return c.getDetails().getConnectTimeMillis(); } catch (Exception e) { return 0; } }

    static void answer(Call c) { if (c != null) c.answer(VideoProfile.STATE_AUDIO_ONLY); }
    static void end(Call c) { if (c == null) return; if (st(c) == Call.STATE_RINGING) c.reject(false, null); else c.disconnect(); }

    static boolean muted() { return audio != null && audio.isMuted(); }
    static boolean speaker() { return audio != null && audio.getRoute() == CallAudioState.ROUTE_SPEAKER; }
}
