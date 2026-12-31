import 'plain.dart';
import 'package:material_ui/material_ui.dart';

import 'duo.dart';

/// गेम-रूप के रंग (C के ऊपर)। हर पट्टी-रंग का एक काम।
class G {
  static const bg = Duo(0xFF07090F, 0xFFF3ECDA, 0xFFFFFFFF);
  /// पूरे पन्ने की पृष्ठभूमि: लाइट में भी गहरी (पट्टियाँ हल्की)। [bg] = हल्की सतह/रंग मिलाने का आधार
  static const page = Duo(0xFF07090F, 0xFF07090F, 0xFFFFFFFF);
  static const s1 = Duo(0xFF11162A, 0xFFFFFDF6, 0xFFFFFFFF);
  static const s2 = Duo(0xFF1A2140, 0xFFF4EBD3, 0xFFF3F6FA);
  static const line = Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFD5DCE6);
  static const muted = Duo(0xFF9AA4C7, 0xFF4F5874, 0xFF56657A);

  /// मुख्य अक्षर / हल्के अक्षर (packages के लिए)
  static const text = Duo(0xFFEFF2FF, 0xFF14192E, 0xFF17212F);
  static const faint = Duo(0xFF7A84A8, 0xFF626A86, 0xFF66758A);

  /// कार्ड का भराव (ऊपर→नीचे)
  static const cardGrad = [Duo(0xFF151A33, 0xFFFFFFFF), Duo(0xFF0D1122, 0xFFFFF9E9, 0xFFFFFFFF)];

  static const gold1 = Duo(0xFFFFE27A, 0xFF7F5200, 0xFF1457B8);
  static const gold2 = Duo(0xFFFFB300, 0xFFA26A00, 0xFF1457B8);
  static const gold3 = Duo(0xFFE07B00, 0xFFA85A00, 0xFF123F86);
  static const goldLip = Duo(0xFFA85A00, 0xFFA85A00, 0xFF123F86);
  static const onGold = Duo(0xFF2A1700, 0xFF2A1700, 0xFFFFFFFF);
  static const goldGrad = [goldA, goldB, goldC];

  /// शीर्षक की भरी पट्टी: डार्क/लाइट में सुनहरी, सफ़ेद में हरी (वहाँ नीला केवल बटन और चुनी हुई चीज़ का)। ऊपर [onGold] अक्षर
  static const headA = Duo(0xFFFFE27A, 0xFFFFE27A, 0xFF157A3C), headB = Duo(0xFFFFB300, 0xFFFFB300, 0xFF157A3C), headC = Duo(0xFFE07B00, 0xFFE07B00, 0xFF157A3C);
  static const headGrad = [headA, headB, headC];
  static const headLip = Duo(0xFFA85A00, 0xFFA85A00, 0xFF0F7036);

  /// भुगतान के पन्ने का पक्का (दोनों थीम में एक ही) सुनहरा रूप
  static const fixGold = Duo(0xFFFFB300, 0xFFA26A00), fixLip = Color(0xFFA85A00), fixInk = Color(0xFF2A1700), fixGreen = Duo(0xFF2ECC71, 0xFF14753B); // plain-ok
  static const fixGrad = [Color(0xFFFFE27A), Color(0xFFFFB300), Color(0xFFE07B00)]; // plain-ok

  /// सुनहरा *भराव* (बटन, चुना हुआ): दोनों थीम में चमकीला, ऊपर [onGold] अक्षर। अक्षर/किनार/आइकन के लिए [gold1], [gold2]
  static const goldA = Duo(0xFFFFE27A, 0xFFFFE27A, 0xFF1457B8), goldB = Duo(0xFFFFB300, 0xFFFFB300, 0xFF1457B8), goldC = Duo(0xFFE07B00, 0xFFE07B00, 0xFF1457B8);

  /// पन्ने/कार्ड पर सबसे तेज़ अक्षर: डार्क में सफ़ेद, लाइट में स्याही। रंगीन भराव पर हमेशा सफ़ेद चाहिए तो Colors.white
  static const hi = Duo(0xFFFFFFFF, 0xFF14192E, 0xFF17212F);
  static const hi70 = Duo(0xB3FFFFFF, 0xB314192E, 0xB317212F), hi38 = Duo(0x62FFFFFF, 0x6214192E, 0x6217212F), hi24 = Duo(0x3DFFFFFF, 0x3D14192E, 0x3D17212F);

  // 7 पट्टी-रंग (मिशन/सूची) — क्रम से
  static const red = Duo(0xFFFF4D4D, 0xFFC93030, 0xFFC62828);
  static const orange = Duo(0xFFFF9F1A, 0xFFB04F00, 0xFF1457B8);
  static const green = Duo(0xFF2ECC71, 0xFF14753B, 0xFF157A3C);
  static const cyan = Duo(0xFF22C1E8, 0xFF0A6F89, 0xFF1457B8);
  static const blue = Duo(0xFF4D7CFF, 0xFF2F5BD6, 0xFF1457B8);
  static const violet = Duo(0xFFB86BFF, 0xFF8238C8, 0xFF1457B8);
  static const amber = Duo(0xFFFFC933, 0xFF8A5E00, 0xFF1457B8);
  /// लाइट में लाल/हरा केवल अर्थ के लिए (ग़लत/सही), इसलिए सजावटी क्रम-रंग वहाँ सब नीले: [strip]
  static const strips = [red, orange, green, cyan, blue, violet, amber];
  static Color strip(int i) => Plain.on ? blue : strips[i % strips.length];

  // सामग्री-प्रकार का एक रंग
  static const notes = Duo(0xFF1F9D55, 0xFF1A7F46, 0xFF157A3C);
  /// "नोट्स पढ़ें" बटन: सफ़ेद में नीला, ताकि ठीक ऊपर के हरे शीर्षक में न मिले
  static const notesGo = Duo(0xFF1F9D55, 0xFF1A7F46, 0xFF1457B8);
  static const oneLiner = Duo(0xFFD97706, 0xFFB35A00, 0xFF1457B8);
  static const mcq = Duo(0xFF2563EB, 0xFF2563EB, 0xFF1457B8);
  static const pyq = Duo(0xFF9333EA, 0xFF9333EA, 0xFF1457B8);
  static const ca = Duo(0xFF0EA5E9, 0xFF0A79B0, 0xFF1457B8);

  // ख़तरा/ग़लती
  static const danger1 = Duo(0xFFFF6B6B, 0xFFCF2E2E, 0xFFC62828);
  static const danger2 = Duo(0xFFD91F2C, 0xFFD91F2C, 0xFFC62828);
  static const dangerLip = Duo(0xFF7D0C15, 0xFF7D0C15, 0xFFC62828);

  // स्पेशल
  static const special1 = Duo(0xFF9B35FF, 0xFF7D22DA, 0xFF1457B8);
  static const special2 = Duo(0xFFFF3DAE, 0xFFC2187A, 0xFF1457B8);

  /// रंगीन अक्षर/आइकन को पन्ने पर और साफ़ करना: डार्क में सफ़ेद की ओर, लाइट में स्याही की ओर
  static Color lift(Color c, [double t = .3]) => Plain.on ? c : Color.lerp(c, hi, Duo.light ? t * .5 : t)!;

  /// बदलता रंग (रैंक, विषय, छात्र का चुना) जब *अक्षर* बने: लाइट के क्रीम पन्ने पर भी साफ़ पढ़ा जाए (कम से कम 4.8:1)
  static Color readable(Color c) {
    if (!Duo.light) return c;
    if (Plain.on) return Plain.snap(c);
    const paper = Color(0xFFF3ECDA); // plain-ok: पुराना लाइट
    final p = paper.computeLuminance() + .05;
    var out = c;
    for (var t = .1; t <= 1 && p / (out.computeLuminance() + .05) < 4.8; t += .1) {
      out = Color.lerp(c, const Color(0xFF14192E), t)!; // plain-ok: पुराना लाइट
    }
    return out;
  }

  /// भरे हुए रंग [fill] पर अक्षर/आइकन: डार्क में [dark] जैसा था, लाइट में सफ़ेद या स्याही, जो ज़्यादा साफ़ हो
  static Color onFill(Color fill, [Color dark = const Duo(0xFF06101F, 0xFF06101F, 0xFFFFFFFF)]) {
    if (!Duo.light) return dark;
    final l = fill.computeLuminance() + .05;
    return 1.05 / l >= l / .06 ? const Color(0xFFFFFFFF) : const Duo(0xFF14192E, 0xFF14192E, 0xFF17212F);
  }

  /// छोटे डिब्बे/चिप का हल्का भराव: लाइट (सुनहरी) में क्रीम पर मिलाकर ठोस (पन्ना गहरा है), बाकी थीम में पारदर्शी
  static Color soft(Color c, double a) => Duo.golden ? Color.alphaBlend(c.withValues(alpha: a), const Duo(0xFFFFFDF6, 0xFFFFFDF6, 0xFFFFFFFF)) : c.withValues(alpha: a);

  /// [lift] का वह रूप जो सीधे पन्ने पर पड़े अक्षर के लिए है (लाइट में पन्ना गहरा है, इसलिए सफ़ेद की ओर)
  static Color liftPg(Color c, [double t = .3]) => Duo.golden ? Color.lerp(c.pg, const Color(0xFFFFFFFF), t)! : lift(c, t);

  /// रंग का गहरा रूप (पट्टी की पृष्ठभूमि में मिलाने को)
  static Color deep(Color c, [double k = .35]) =>
      Plain.on
          ? Plain.pale(c)
          : Duo.light
          ? Color.lerp(c, const Color(0xFFFFFDF6), 1 - k * .5)! // plain-ok: पुराना लाइट
          : Color.lerp(c, const Color(0xFF0B0F1E), 1 - k)!; // plain-ok: डार्क
}

