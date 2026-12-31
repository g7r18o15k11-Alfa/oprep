package in.alfaacademy.aiwriter;

import android.os.Bundle;
import android.view.WindowManager;

/** केवल जाँच वाले बिल्ड में: चाबी वाला पन्ना, जिसका चित्र लिया जा सके */
public class ShotActivity extends MicActivity {
    @Override protected void onCreate(Bundle b) { super.onCreate(b); getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE); }
}
