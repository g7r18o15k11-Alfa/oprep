package in.alfaacademy.dialer;

import android.Manifest;
import android.app.role.RoleManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.telecom.PhoneAccount;
import android.telecom.PhoneAccountHandle;
import android.telecom.TelecomManager;
import android.telephony.SmsManager;
import android.telephony.SubscriptionInfo;
import android.telephony.SubscriptionManager;
import android.telephony.TelephonyManager;

import java.util.ArrayList;
import java.util.List;

/** कॉल लगाना, SIM, SMS और बाहर के ऐप। */
final class Tel {
    private Tel() {}

    static boolean isDefault(Context c) {
        RoleManager r = c.getSystemService(RoleManager.class);
        return r != null && r.isRoleAvailable(RoleManager.ROLE_DIALER) && r.isRoleHeld(RoleManager.ROLE_DIALER);
    }

    static boolean emergency(Context c, String n) {
        try { if (c.getSystemService(TelephonyManager.class).isEmergencyNumber(n)) return true; } catch (Exception ignored) {}
        return n != null && n.matches("112|100|101|102|108|1098|181|911");
    }

    static List<PhoneAccountHandle> sims(Context c) {
        List<PhoneAccountHandle> out = new ArrayList<>();
        try {
            TelecomManager t = c.getSystemService(TelecomManager.class);
            for (PhoneAccountHandle h : t.getCallCapablePhoneAccounts()) {
                PhoneAccount a = t.getPhoneAccount(h);
                if (a != null && a.isEnabled()) out.add(h);
            }
        } catch (SecurityException ignored) {}
        return out;
    }

    static String simName(Context c, PhoneAccountHandle h) {
        try {
            PhoneAccount a = c.getSystemService(TelecomManager.class).getPhoneAccount(h);
            return a == null || a.getLabel() == null ? "" : a.getLabel().toString();
        } catch (Exception e) { return ""; }
    }

    /** sim: 1, 2 … ; 0 = फ़ोन की अपनी सेटिंग। लौटाता है: कॉल दी गई या नहीं */
    static boolean place(Context c, String number, int sim) {
        if (number == null || number.trim().isEmpty()) return false;
        Uri u = Uri.fromParts("tel", number.trim(), null);
        if (c.checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED && !(emergency(c, number.trim()) && !isDefault(c))) {
            try {
                Bundle b = new Bundle();
                if (emergency(c, number.trim())) c.sendBroadcast(new Intent(c, ActReceiver.class).setAction("mini"));
                else {
                    List<PhoneAccountHandle> l = sims(c);
                    if (sim >= 1 && sim <= l.size() && l.size() > 1) b.putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, l.get(sim - 1));
                }
                c.getSystemService(TelecomManager.class).placeCall(u, b);
                return true;
            } catch (Exception ignored) {}
        }
        return start(c, sysDial(c, u));
    }

    /** फ़ोन का मूल डायलर, नंबर भरा हुआ */
    static Intent sysDial(Context c, Uri u) {
        Intent i = new Intent(Intent.ACTION_DIAL, u);
        String p = null;
        try { p = c.getSystemService(TelecomManager.class).getSystemDialerPackage(); } catch (Exception ignored) {}
        if (p != null && !p.equals(c.getPackageName())) i.setPackage(p);
        return i;
    }

    static boolean start(Context c, Intent i) {
        try { i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); c.startActivity(i); return true; } catch (Exception e) { return false; }
    }

    static boolean has(Context c, String pkg) { try { c.getPackageManager().getPackageInfo(pkg, 0); return true; } catch (Exception e) { return false; } }

    /** अंतरराष्ट्रीय रूप: 10 अंक का भारतीय मोबाइल → 91… ; पहले से + वाला वैसा ही */
    static String intl(String n) {
        String d = n == null ? "" : n.replaceAll("\\D", "");
        if (n != null && n.trim().startsWith("+")) return d;
        if (d.length() == 11 && d.charAt(0) == '0') d = d.substring(1);
        return d.length() == 10 ? "91" + d : d;
    }

    static boolean whatsapp(Context c, String n, String text) {
        Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/" + intl(n) + (text == null || text.isEmpty() ? "" : "?text=" + Uri.encode(text))));
        for (String p : new String[]{"com.whatsapp", "com.whatsapp.w4b"}) if (has(c, p)) { i.setPackage(p); if (start(c, i)) return true; }
        i.setPackage(null);
        return start(c, i);
    }

    static boolean telegram(Context c, String n) {
        if (start(c, new Intent(Intent.ACTION_VIEW, Uri.parse("tg://resolve?phone=" + intl(n))))) return true;
        return start(c, new Intent(Intent.ACTION_VIEW, Uri.parse("https://t.me/+" + intl(n))));
    }

    static boolean sms(Context c, String n, String text) {
        Intent i = new Intent(Intent.ACTION_SENDTO, Uri.fromParts("smsto", n, null));
        if (text != null && !text.isEmpty()) i.putExtra("sms_body", text);
        return start(c, i);
    }

    /** क्लास मोड का अपने-आप जवाब; एक नंबर को घंटे में एक ही बार */
    static void autoSms(Context c, String n) {
        try {
            if (!Db.mobile(n) || c.checkSelfPermission(Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) return;
            String k = "autosms:" + Db.key(n);
            long now = System.currentTimeMillis();
            if (now - Long.parseLong(Db.kv(c, k, "0")) < 3_600_000L) return;
            Db.kvSet(c, k, "" + now);
            int id = SubscriptionManager.getDefaultSmsSubscriptionId();
            if (id == SubscriptionManager.INVALID_SUBSCRIPTION_ID) {
                List<SubscriptionInfo> l = c.getSystemService(SubscriptionManager.class).getActiveSubscriptionInfoList();
                if (l != null && !l.isEmpty()) id = l.get(0).getSubscriptionId();
            }
            SmsManager m = SmsManager.getSmsManagerForSubscriptionId(id);
            String t = Db.kv(c, "tpl_class", "नमस्ते, अभी क्लास में हूँ। थोड़ी देर में फ़ोन करता हूँ। ALFA Academy");
            m.sendMultipartTextMessage("+" + intl(n), null, m.divideMessage(t), null, null);
        } catch (Exception ignored) {}
    }
}
