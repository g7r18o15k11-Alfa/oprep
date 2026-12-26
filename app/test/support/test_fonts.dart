// Test-only emoji/symbol fonts (NOT app assets). The Flutter test engine has no system
// fallback font, so ⊠ boxes appear for emoji/symbols; loading these fixes golden renders.
import 'dart:io';

import 'package:flutter/services.dart';

/// Directory of this file's fonts, resolved from the package root (cwd of `flutter test`).
Future<void> loadEmojiFonts([String dir = 'test/fonts']) async {
  Future<ByteData> f(String n) async => ByteData.sublistView(await File('$dir/$n').readAsBytes());
  await (FontLoader('NotoEmojiTest')..addFont(f('NotoEmoji.ttf'))).load();
  await (FontLoader('NotoSymbolsTest')
        ..addFont(f('NotoSansSymbols2.ttf'))
        ..addFont(f('NotoSansSymbols.ttf')))
      .load();
}

/// AI टीचर बोर्ड की लिखावट (ये ऐप assets हैं — Kalam + Patrick Hand), ताकि goldens में असली हस्तलिपि दिखे।
Future<void> loadHandFonts([String dir = 'assets/fonts']) async {
  Future<ByteData> f(String n) async => ByteData.sublistView(await File('$dir/$n').readAsBytes());
  await (FontLoader('Kalam')..addFont(f('Kalam-Regular.ttf'))).load();
  await (FontLoader('PatrickHand')..addFont(f('PatrickHand-Regular.ttf'))).load();
}

/// समीक्षा 13 🔴2: ऐप के **सारे** फ़ॉन्ट (pubspec के परिवार) + MaterialIcons + इमोजी — एक जगह से।
/// पहले हर test अपने-आप Mukta/SpaceGrotesk ही लोड करता था; नोट्स का डिफ़ॉल्ट TiroDevanagariHindi लोड न होने से
/// goldens में सारा देवनागरी □ (notes_pages_320_p1 / notes_pages_360_p2)। नए proof-test यही बुलाएँ।
Future<void> loadAppFonts({String assets = 'assets/fonts'}) async {
  Future<ByteData> f(String n) async => ByteData.sublistView(await File('$assets/$n').readAsBytes());
  const families = {
    'Mukta': ['Mukta-Regular.ttf', 'Mukta-SemiBold.ttf', 'Mukta-ExtraBold.ttf'],
    'SpaceGrotesk': ['SpaceGrotesk-Variable.ttf'],
    'Hind': ['Hind-Regular.ttf', 'Hind-Bold.ttf'],
    'Poppins': ['Poppins-Regular.ttf', 'Poppins-Bold.ttf'],
    'Martel': ['Martel-Regular.ttf', 'Martel-Bold.ttf'],
    'TiroDevanagariHindi': ['TiroDevanagariHindi-Regular.ttf'],
    'Kalam': ['Kalam-Regular.ttf'],
    'PatrickHand': ['PatrickHand-Regular.ttf'],
    'OPrepSymbols': ['OPrepSymbols.ttf'],
  };
  for (final e in families.entries) {
    final l = FontLoader(e.key);
    for (final n in e.value) {
      l.addFont(f(n));
    }
    await l.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  await (FontLoader('MaterialIcons')..addFont(icons.readAsBytes().then(ByteData.sublistView))).load();
  await loadEmojiFonts();
}
