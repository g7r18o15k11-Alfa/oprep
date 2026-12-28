import 'package:material_ui/material_ui.dart';

/// कूट-भाषा वाले प्रश्नों का फ़ॉन्ट (Atkinson Hyperlegible, OFL): I, l, 1 और O, 0 साफ़ अलग दिखते हैं (निदेशक, 27 दिसं 2026)।
/// फ़ॉन्ट ऐप की pubspec में है; न मिले तो सामान्य फ़ॉन्ट।
const codeFont = 'AtkinsonHyperlegible';

final _run = RegExp(r'[A-Za-z0-9]+');
final _digit = RegExp(r'[0-9]'), _upper = RegExp(r'[A-Z]'), _lower = RegExp(r'[a-z]');

/// इस टुकड़े में अक्षर-अंक का भ्रम हो सकता है? [reasoning] में "SOIL", "I", "l" जैसे अकेले कूट भी; बाकी विषयों में केवल
/// अक्षर और अंक मिले हुए ("XI10O")। आम शब्द और संख्याएँ नहीं बदलतीं।
bool _isCode(String t, bool reasoning) {
  final up = _upper.hasMatch(t), dig = _digit.hasMatch(t), low = _lower.hasMatch(t);
  if (dig && (up || (reasoning && low && !RegExp(r'^\d+[a-z]+$').hasMatch(t)))) return true;
  if (!reasoning || dig) return false;
  return up && !low || t == 'l' || t == 'o' || t == 'i';
}

/// null = इस पाठ में ऐसा कुछ नहीं (सामान्य [Text] ही ठीक)
List<TextSpan>? codeSpans(String text, {bool reasoning = false}) {
  if (!text.contains(_run)) return null;
  final out = <TextSpan>[];
  var at = 0;
  for (final m in _run.allMatches(text)) {
    if (!_isCode(m[0]!, reasoning)) continue;
    if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start)));
    out.add(TextSpan(text: m[0], style: const TextStyle(fontFamily: codeFont, letterSpacing: .6)));
    at = m.end;
  }
  if (out.isEmpty) return null;
  if (at < text.length) out.add(TextSpan(text: text.substring(at)));
  return out;
}

/// [Text] की जगह: वही पाठ, कूट-अक्षर साफ़ फ़ॉन्ट में
Widget codeText(String text, {bool reasoning = false, TextStyle? style, TextAlign? textAlign, int? maxLines, TextOverflow? overflow}) {
  final l = codeSpans(text, reasoning: reasoning);
  if (l == null) return Text(text, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
  return Text.rich(TextSpan(children: l), style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
}

/// विषय की पहचान ('reasoning', 'reasoning_verbal'…)
bool isReasoning(String? subject) => subject != null && subject.contains('reason');
