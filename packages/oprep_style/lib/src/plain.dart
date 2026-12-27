import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'duo.dart';

/// सफ़ेद थीम (सादे रूप) की पूरी रंग-सूची और नाप। स्रोत: अकादमी ऐप v1.0.4 का पास हुआ सफ़ेद रूप।
abstract final class Plain {
  static const white = Color(0xFFFFFFFF);
  static const grey = Color(0xFFF3F6FA);
  static const line = Color(0xFFD5DCE6);
  static const edge = Color(0xFFB9C4D3);
  static const ink = Color(0xFF17212F);
  static const muted = Color(0xFF56657A);
  static const faint = Color(0xFF66758A);
  static const blue = Color(0xFF1457B8);
  static const navy = Color(0xFF123F86);
  static const tint = Color(0xFFE6EEFA);
  static const tint2 = Color(0xFFDBE7F8);
  static const green = Color(0xFF157A3C);
  static const greenInk = Color(0xFF0F7036);
  static const greenTint = Color(0xFFE6F4EB);
  static const red = Color(0xFFC62828);
  static const redInk = Color(0xFFC02020);
  static const redTint = Color(0xFFFDEBEA);

  /// पट्टी, बटन (छोटा / पूरी चौड़ाई), शीर्षक-पट्टी, हेडिंग, नीचे के टैब, कोने
  static const double strip = 34, btn = 28, btnWide = 30, bar = 38, head = 24, nav = 48, corner = 6;

  static bool get on => Duo.light && Duo.simple;

  /// शीर्षक के अक्षर: सफ़ेद थीम में कभी नीले नहीं (निदेशक, 27 दिसं: "बाकी भी तो ब्लू में ही है"); हरे, और
  /// ग़लती/बाकी वाले ([bad]) लाल। बाकी दोनों थीम में [c] जैसा का तैसा। भरी पट्टी के लिए [G.headGrad]
  static Color title(Color c, {bool bad = false}) => !on ? c : (bad ? red : green);

  /// पट्टी/पंक्ति की ऊँचाई: डार्क में [v] जैसी की तैसी, लाइट में पतली (निदेशक: "हमेशा मुझे स्ट्रिप और बटन की हाइट कम चाहिए")।
  /// छूने की जगह [OpGesture] / [TouchSlop] से 44 ही रहती है। MCQ के विकल्प और पढ़ने का पाठ इससे नहीं गुज़रते।
  static double h(double v) => !on || v < 36 || v > 50 ? v : (v >= 44 ? 36 : (v >= 38 ? 34 : 32));

  /// बटन/चिप की दिखने वाली ऊँचाई: लाइट में ज़्यादा से ज़्यादा 28
  static double b(double v) => on && v > btn ? btn : v;

  /// दो चीज़ों के बीच की ख़ाली जगह: लाइट में कम
  static double gap(double v) => !on || v < 5 ? v : (v >= 10 ? v * .6 : 4);

  static final _emoji = RegExp('[\u{1F000}-\u{1FAFF}\u{2600}-\u{2604}\u{2607}-\u{262F}\u{2631}-\u{2712}\u{23E9}-\u{23FA}\u{231A}\u{231B}]\u{FE0F}? ?', unicode: true);

  /// लाइट में रंगीन इमोजी नहीं (सूची से बाहर के रंग); ⭐ की जगह सादा ★
  static String words(String s) => !on || s.isEmpty ? s : s.replaceAll('⭐', '★').replaceAll(_emoji, '').trimRight();

  /// लाइट में हर कटे/तिरछे/गोल आकार का एक ही रूप
  static Path box(Rect r) => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(math.min(corner, r.shortestSide / 4))));

  /// उसी अर्थ का हल्का भराव: लाल → हल्का लाल, हरा → हल्का हरा, बाकी → हल्का नीला
  static Color pale(Color c) {
    final s = snap(c);
    return s == red || s == redTint ? redTint : (s == green || s == greenTint ? greenTint : tint);
  }

  /// केवल पहचान का रंग (खेल का ट्रैक, विषय): लाइट में सब नीले, क्योंकि हरा = सही और लाल = ग़लत
  static Color id(Color c) => on ? blue.withValues(alpha: c.a) : c;

  /// साथ-साथ दिखने वाले [i]-वें हिस्से का रंग (वाक्य के हिस्से, चार्ट की श्रेणियाँ): लाइट में नीला, काला, स्लेटी, गहरा नीला, हल्का नीला
  static Color tone(int i, Color c) => on ? const [blue, ink, Color(0xFF7D8CA1), navy, Color(0xFF7FA3DA)][i % 5].withValues(alpha: c.a) : c;

  /// कोई भी रंग → सूची का उसी अर्थ वाला रंग (रैंक, विषय, छात्र का चुना रंग जो चलते समय बनता है)
  static Color snap(Color c) {
    if (!on) return c;
    final h = HSLColor.fromColor(c.withValues(alpha: 1));
    final Color o;
    if (h.saturation < .12) {
      o = h.lightness > .9 ? white : (h.lightness > .6 ? edge : (h.lightness > .25 ? muted : ink));
    } else {
      final isRed = h.hue >= 350 || h.hue <= 14, isGreen = h.hue >= 95 && h.hue <= 160;
      if (h.lightness > .85) {
        o = isRed ? redTint : (isGreen ? greenTint : tint);
      } else {
        o = isRed ? red : (isGreen ? green : blue);
      }
    }
    return o.withValues(alpha: c.a);
  }
}

/// ढाल की जगह एक रंग। किनारे पर मिटती परत (एक सिरा पारदर्शी) वैसी ही रहती है: वह सजावट नहीं, सूची का कटना छिपाती है।
List<Color> _flat(List<Color> c) {
  if (Duo.golden) return _onCream(c);
  if (!Plain.on || c.length < 2) return c;
  final a = c.first.a, z = c.last.a;
  if ((a < .06) != (z < .06)) return c;
  final one = c.length == 2 ? c.last : c[c.length ~/ 2];
  return List.filled(c.length, one);
}

/// लाइट (सुनहरी) थीम की पृष्ठभूमि गहरी है। जो हल्की पट्टी थोड़ी पारदर्शी है वह गहरे पर मटमैली दिखती; इसलिए उसके रंग
/// क्रीम सतह पर मिलाकर ठोस किए जाते हैं। पूरी पारदर्शी आभा, छाया और किनारे पर मिटती परत वैसी ही रहती है।
List<Color> _onCream(List<Color> c) {
  var lo = 1.0;
  Color top = c.first;
  for (final x in c) {
    if (x.a < lo) lo = x.a;
    if (x.a > top.a) top = x;
  }
  if (lo > .995 || lo < .045 || top.a < .7 || top.computeLuminance() < .55) return c;
  return [for (final x in c) Color.alphaBlend(x, const Color(0xFFFFFDF6))];
}

class OpLinear extends LinearGradient {
  const OpLinear({super.begin, super.end, required super.colors, super.stops, super.tileMode, super.transform});
  @override
  List<Color> get colors => _flat(super.colors);
}

class OpRadial extends RadialGradient {
  const OpRadial({super.center, super.radius, required super.colors, super.stops, super.tileMode, super.focal, super.focalRadius, super.transform});

  /// किनारे तक मिटता गोल रंग = रोशनी/आभा: लाइट में बिल्कुल नहीं
  @override
  List<Color> get colors => Plain.on && super.colors.last.a < .06 ? List.filled(super.colors.length, _none) : _flat(super.colors);
}

class OpSweep extends SweepGradient {
  const OpSweep({super.center, super.startAngle, super.endAngle, required super.colors, super.stops, super.tileMode, super.transform});
  @override
  List<Color> get colors => _flat(super.colors);
}

const _none = Color(0x00FFFFFF);

/// चमक / 3D का "होंठ" / छाया: लाइट में कुछ नहीं
class OpGlow extends BoxShadow {
  const OpGlow({super.color, super.offset, super.blurRadius, super.spreadRadius, super.blurStyle});
  @override
  Color get color => Plain.on ? _none : super.color;
  @override
  double get blurRadius => Plain.on ? 0 : super.blurRadius;
}

/// अक्षर/आइकन की चमक: लाइट में कुछ नहीं
class OpTextGlow extends Shadow {
  const OpTextGlow({super.color, super.offset, super.blurRadius});
  @override
  Color get color => Plain.on ? _none : super.color;
  @override
  double get blurRadius => Plain.on ? 0 : super.blurRadius;
}

/// `BorderRadius.circular`: लाइट में ज़्यादा से ज़्यादा 6
/// एक कोने की गोलाई (जहाँ `BorderRadius.only/vertical/horizontal` चाहिए)
Radius opCorner(double r) => Radius.circular(Plain.on ? math.min(r, Plain.corner) : r);

BorderRadius opRadius(double r) => BorderRadius.circular(Plain.on ? math.min(r, Plain.corner) : r);

/// भराव का हल्का/गहरा रूप (ढाल के सिरे, बटन की किनार): लाइट में वही रंग, नया रंग नहीं बनता
Color opShade(Color c, Color to, double t) => Plain.on ? c : Color.lerp(c, to, t)!;

/// सीधे पन्ने पर पड़ा पाठ (देखें [OnPage])
extension OnPageText on TextStyle {
  TextStyle get pg => color == null ? this : copyWith(color: color!.pg);
}

/// लाइट (सुनहरी) थीम में लंबा पाठ सीधे गहरे पन्ने पर नहीं, हल्के काग़ज़ पर। डार्क और सफ़ेद में केवल [child]।
class OnPaper extends StatelessWidget {
  const OnPaper({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(12, 9, 12, 10)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Duo.golden
      ? Container(
          width: double.infinity,
          padding: padding,
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFFFFF3D2), Color(0xFFFFFDF6)]),
            border: Border(left: BorderSide(color: Color(0xFFD99A1E), width: 3)),
          ),
          child: child,
        )
      : child;
}
