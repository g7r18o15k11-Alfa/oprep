import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// असली फ़ॉन्ट (Mukta, SpaceGrotesk, आइकन) ताकि नाप और चित्र ऐप जैसे हों।
Future<void> loadFonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  const dir = '../../app/assets/fonts';
  await (FontLoader('Mukta')
        ..addFont(file('$dir/Mukta-Regular.ttf'))
        ..addFont(file('$dir/Mukta-SemiBold.ttf'))
        ..addFont(file('$dir/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(file('$dir/SpaceGrotesk-Variable.ttf'))).load();
  // <flutter>/bin/cache/artifacts/engine/<platform>/flutter_tester
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent.path;
  await (FontLoader('MaterialIcons')..addFont(file('$artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

/// चित्र repo में नहीं रखे जाते: `--update-goldens` पर बनते हैं; फ़ाइल न हो तो मिलान नहीं होता।
Future<void> golden(Finder f, String name) async {
  if (!autoUpdateGoldenFiles && !File('test/goldens/$name.png').existsSync()) return;
  await expectLater(f, matchesGoldenFile('goldens/$name.png'));
}
