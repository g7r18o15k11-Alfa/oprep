package in.alfaacademy.dialer;

import android.os.Handler;
import android.os.Looper;
import android.telecom.Connection;
import android.telecom.ConnectionRequest;
import android.telecom.ConnectionService;
import android.telecom.DisconnectCause;
import android.telecom.PhoneAccountHandle;
import android.telecom.TelecomManager;

/** दूसरी SIM की नक़ल: emulator में एक ही SIM होती है। */
public class TestConn extends ConnectionService {
    static final java.util.List<C> all = new java.util.ArrayList<>();
    /** सामने वाले ने काटी */
    static void end() { for (C c : new java.util.ArrayList<>(all)) { c.setDisconnected(new DisconnectCause(DisconnectCause.REMOTE)); c.destroy(); } all.clear(); }

    static class C extends Connection {
        C(ConnectionRequest r) { setAddress(r.getAddress(), TelecomManager.PRESENTATION_ALLOWED); setConnectionCapabilities(CAPABILITY_HOLD | CAPABILITY_SUPPORT_HOLD | CAPABILITY_MUTE); setAudioModeIsVoip(true); all.add(this); }
        @Override public void onDisconnect() { setDisconnected(new DisconnectCause(DisconnectCause.LOCAL)); destroy(); all.remove(this); }
        @Override public void onReject() { setDisconnected(new DisconnectCause(DisconnectCause.REJECTED)); destroy(); all.remove(this); }
        @Override public void onAnswer() { setActive(); }
        @Override public void onHold() { setOnHold(); }
        @Override public void onUnhold() { setActive(); }
    }

    @Override public Connection onCreateOutgoingConnection(PhoneAccountHandle h, ConnectionRequest r) { C c = new C(r); c.setDialing(); new Handler(Looper.getMainLooper()).postDelayed(() -> { if (c.getState() == Connection.STATE_DIALING) c.setActive(); }, 2500); return c; }
    @Override public Connection onCreateIncomingConnection(PhoneAccountHandle h, ConnectionRequest r) { C c = new C(r); c.setRinging(); return c; }
}
