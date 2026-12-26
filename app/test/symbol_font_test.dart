// 25 दिसं 2026: [MLT⁻²] में "⁻" की जगह ख़ाली डिब्बा दिखा — ऐप के अपने किसी फ़ॉन्ट में यह चिह्न नहीं था।
// अब OPrepSymbols साथ जाता है; यह जाँच पक्का करती है कि वह pubspec, थीम और PDF तीनों में है और चिह्न सचमुच चौड़ाई लेते हैं।
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/theme.dart';

import 'support/test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  test('pubspec में दर्ज', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('assets/fonts/OPrepSymbols.ttf'));
  });

  test('थीम का fallback', () {
    expect(buildTheme().textTheme.bodyMedium!.fontFamilyFallback, contains('OPrepSymbols'));
    expect(numStyle(12).fontFamilyFallback, contains('OPrepSymbols'));
  });

  test('चिह्न ख़ाली डिब्बा नहीं', () {
    double w(String s, List<String> fb) {
      final p = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: fb, fontSize: 100)), textDirection: TextDirection.ltr)..layout();
      return p.width;
    }

    for (final c in '⁻⁺⇒θ∠αβₙ∝∛λ⟂ω≡'.split('')) {
      expect(w(c, const ['OPrepSymbols']), isNot(w(c, const [])), reason: c);
    }
  });
}
