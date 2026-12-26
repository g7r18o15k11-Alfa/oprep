// "इस पन्ने की English है या नहीं" — भाषा-बटनों (हिं | EN) के लिए एक ही सूचना।
// निदेशक (24 दिसं 2026): English दबाने पर भी पाठ हिंदी में रहता था। नियम: English न हो तो EN धुंधला, दबाने पर
// साफ़ "English उपलब्ध नहीं" (भाषा नहीं बदलती); English हो तो सामान्य बटन।
import 'package:material_ui/material_ui.dart';

import 'common.dart';

class EnMissing extends InheritedWidget {
  const EnMissing({super.key, required this.missing, required super.child});
  final bool missing;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<EnMissing>()?.missing ?? false;

  /// EN वाला आधा कितना दिखे (धुंधला पर पढ़ने लायक)
  static const double dim = .38;

  @override
  bool updateShouldNotify(EnMissing old) => old.missing != missing;
}

/// हिं | EN दबाया: English है → अदला-बदली; नहीं है → हिंदी में हों तो केवल संदेश, English में हों तो हिंदी
void toggleContentLang(BuildContext context, {required bool enMissing}) {
  final st = AppScope.read(context);
  if (enMissing && st.lang == 'hi') {
    toast(context, st.s.t('en_missing'));
  } else {
    st.setLang(st.lang == 'hi' ? 'en' : 'hi');
  }
}
