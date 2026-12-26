import 'package:material_ui/material_ui.dart';

import 'duo.dart';

/// गेम-रूप के रंग (C के ऊपर)। हर पट्टी-रंग का एक काम।
class G {
  static const bg = Duo(0xFF07090F, 0xFFF3ECDA);
  static const s1 = Duo(0xFF11162A, 0xFFFFFDF6);
  static const s2 = Duo(0xFF1A2140, 0xFFF4EBD3);
  static const line = Duo(0xFF2F3A66, 0xFFCDBF95);
  static const muted = Duo(0xFF9AA4C7, 0xFF4F5874);

  /// मुख्य अक्षर / हल्के अक्षर (packages के लिए)
  static const text = Duo(0xFFEFF2FF, 0xFF14192E);
  static const faint = Duo(0xFF7A84A8, 0xFF626A86);

  /// कार्ड का भराव (ऊपर→नीचे)
  static const cardGrad = [Duo(0xFF151A33, 0xFFFFFFFF), Duo(0xFF0D1122, 0xFFFFF9E9)];

  static const gold1 = Duo(0xFFFFE27A, 0xFF7F5200);
  static const gold2 = Duo(0xFFFFB300, 0xFFA26A00);
  static const gold3 = Duo(0xFFE07B00, 0xFFA85A00);
  static const goldLip = Color(0xFFA85A00);
  static const onGold = Color(0xFF2A1700);
  static const goldGrad = [goldA, goldB, goldC];

  /// सुनहरा *भराव* (बटन, चुना हुआ): दोनों थीम में चमकीला, ऊपर [onGold] अक्षर। अक्षर/किनार/आइकन के लिए [gold1], [gold2]
  static const goldA = Color(0xFFFFE27A), goldB = Color(0xFFFFB300), goldC = Color(0xFFE07B00);

  /// पन्ने/कार्ड पर सबसे तेज़ अक्षर: डार्क में सफ़ेद, लाइट में स्याही। रंगीन भराव पर हमेशा सफ़ेद चाहिए तो Colors.white
  static const hi = Duo(0xFFFFFFFF, 0xFF14192E);
  static const hi70 = Duo(0xB3FFFFFF, 0xB314192E), hi38 = Duo(0x62FFFFFF, 0x6214192E), hi24 = Duo(0x3DFFFFFF, 0x3D14192E);

  // 7 पट्टी-रंग (मिशन/सूची) — क्रम से
  static const red = Duo(0xFFFF4D4D, 0xFFC93030);
  static const orange = Duo(0xFFFF9F1A, 0xFFB04F00);
  static const green = Duo(0xFF2ECC71, 0xFF14753B);
  static const cyan = Duo(0xFF22C1E8, 0xFF0A6F89);
  static const blue = Duo(0xFF4D7CFF, 0xFF2F5BD6);
  static const violet = Duo(0xFFB86BFF, 0xFF8238C8);
  static const amber = Duo(0xFFFFC933, 0xFF8A5E00);
  static const strips = [red, orange, green, cyan, blue, violet, amber];
  static Color strip(int i) => strips[i % strips.length];

  // सामग्री-प्रकार का एक रंग
  static const notes = Duo(0xFF1F9D55, 0xFF1A7F46);
  static const oneLiner = Duo(0xFFD97706, 0xFFB35A00);
  static const mcq = Color(0xFF2563EB);
  static const pyq = Color(0xFF9333EA);
  static const ca = Duo(0xFF0EA5E9, 0xFF0A79B0);

  // ख़तरा/ग़लती
  static const danger1 = Duo(0xFFFF6B6B, 0xFFCF2E2E);
  static const danger2 = Color(0xFFD91F2C);
  static const dangerLip = Color(0xFF7D0C15);

  // स्पेशल
  static const special1 = Duo(0xFF9B35FF, 0xFF7D22DA);
  static const special2 = Duo(0xFFFF3DAE, 0xFFC2187A);

  /// रंगीन अक्षर/आइकन को पन्ने पर और साफ़ करना: डार्क में सफ़ेद की ओर, लाइट में स्याही की ओर
  static Color lift(Color c, [double t = .3]) => Color.lerp(c, hi, Duo.light ? t * .5 : t)!;

  /// बदलता रंग (रैंक, विषय, छात्र का चुना) जब *अक्षर* बने: लाइट के क्रीम पन्ने पर भी साफ़ पढ़ा जाए (कम से कम 4.8:1)
  static Color readable(Color c) {
    if (!Duo.light) return c;
    const paper = Color(0xFFF3ECDA);
    final p = paper.computeLuminance() + .05;
    var out = c;
    for (var t = .1; t <= 1 && p / (out.computeLuminance() + .05) < 4.8; t += .1) {
      out = Color.lerp(c, const Color(0xFF14192E), t)!;
    }
    return out;
  }

  /// भरे हुए रंग [fill] पर अक्षर/आइकन: डार्क में [dark] जैसा था, लाइट में सफ़ेद या स्याही, जो ज़्यादा साफ़ हो
  static Color onFill(Color fill, [Color dark = const Color(0xFF06101F)]) {
    if (!Duo.light) return dark;
    final l = fill.computeLuminance() + .05;
    return 1.05 / l >= l / .06 ? const Color(0xFFFFFFFF) : const Color(0xFF14192E);
  }

  /// रंग का गहरा रूप (पट्टी की पृष्ठभूमि में मिलाने को)
  static Color deep(Color c, [double k = .35]) =>
      Duo.light ? Color.lerp(c, const Color(0xFFFFFDF6), 1 - k * .5)! : Color.lerp(c, const Color(0xFF0B0F1E), 1 - k)!;
}

