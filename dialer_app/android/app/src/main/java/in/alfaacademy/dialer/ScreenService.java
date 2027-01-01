package in.alfaacademy.dialer;

import android.content.Context;
import android.telecom.Call;
import android.telecom.CallScreeningService;

/** कॉलर ID की भूमिका: हर कॉल की शुरुआत में नंबर यहाँ आता है (कार्ड के लिए)। क्लास मोड: केवल पसंदीदा नंबर बजें। कॉल कभी अपने-आप नहीं कटती, केवल घंटी चुप रहती है। */
public class ScreenService extends CallScreeningService {
    static boolean hush(Context c, String num) { return "1".equals(Db.kv(c, "cls", "0")) && !Db.fav(c, num); }

    @Override
    public void onScreenCall(Call.Details d) {
        CallResponse.Builder b = new CallResponse.Builder();
        try {
            if (d.getCallDirection() == Call.Details.DIRECTION_INCOMING && hush(this, d.getHandle() == null ? "" : d.getHandle().getSchemeSpecificPart())) b.setSilenceCall(true);
        } catch (Exception ignored) {}
        respondToCall(d, b.build());                     // पहले जवाब, ताकि घंटी एक पल भी न रुके
        try {
            boolean open = d.getHandle() != null && "tel".equals(d.getHandle().getScheme());
            Ext.screen(getApplicationContext(), d.getCallDirection() == Call.Details.DIRECTION_INCOMING, open ? d.getHandle().getSchemeSpecificPart() : "");
        } catch (Exception e) { android.util.Log.e("alfa", "screen", e); }
    }
}
