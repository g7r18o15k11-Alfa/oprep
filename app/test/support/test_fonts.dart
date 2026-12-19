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
