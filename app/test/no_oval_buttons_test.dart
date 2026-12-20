// निदेशक (दूसरा फ़ीडबैक भाग 2, "स्थायी नियम" 2): पूरे ऐप में कहीं भी ओवल/पिल/StadiumBorder बटन या chip नहीं —
// बटन/chip/टैब-टॉगल = क्षैतिज, तिरछे किनारे वाले आयत (SlantBorder / ChamferShape / OpBtn / OpChip)।
// यह टेस्ट lib/ और ../packages/*/lib/ में गोल/पिल आकार के पैटर्न खोजता है। अनुमति केवल:
//   (1) उसी पंक्ति में `oval-ok: <कारण>` लिखा हो — गोल अवतार, षट्कोण, छोटे सूचक-बिंदु, प्रगति-पट्टी, radio/switch जैसे
//       सिस्टम-नियंत्रण, या आकार थीम/shape: से तिरछा;
//   (2) नीचे [pendingAudit] की फ़ाइल (दूसरे थ्रेड का क्षेत्र; उनका ऑडिट बाक़ी — पूरा होते ही प्रविष्टि हटाएँ)।
// Material के बटन/chip का default आकार core/theme.dart से तिरछा है (नीचे अलग जाँच)।
// चलाएँ: flutter test test/no_oval_buttons_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/theme.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder;

/// गोल/पिल आकार के पैटर्न
final _patterns = <(String, RegExp)>[
  ('StadiumBorder', RegExp(r'\bStadiumBorder\b')),
  ('CircleBorder', RegExp(r'\bCircleBorder\b')),
  ('BoxShape.circle', RegExp(r'BoxShape\.circle\b')),
  ('ClipOval', RegExp(r'\bClipOval\b')),
  ('pill radius (≥ 30)', RegExp(r'(BorderRadius|Radius)\.circular\(\s*([3-9]\d|\d{3,})(\.\d+)?\s*\)')),
  ('FilterChip/ChoiceChip/ActionChip/InputChip', RegExp(r'\b(FilterChip|ChoiceChip|ActionChip|InputChip)\s*\(')),
  ('SegmentedButton', RegExp(r'\bSegmentedButton\s*[<(]')),
];

/// दूसरे थ्रेड/एजेंट की फ़ाइलें — उनका ओवल-ऑडिट वे ख़ुद कर रहे हैं (20 दिसं 2026)। ऑडिट पूरा होते ही प्रविष्टि हटाएँ।
const pendingAudit = <String, String>{
  'lib/screens/study.dart': 'MCQ/पढ़ाई एजेंट',
  '../packages/oprep_arcade/lib/src/games/practice.dart': 'MCQ एजेंट (गिरते ऑप्शन-बटन)',
  'lib/screens/game_practice.dart': 'MCQ एजेंट',
  'lib/widgets/topic_picker.dart': 'MCQ/पढ़ाई एजेंट',
  'lib/master/': 'MCQ/पढ़ाई एजेंट (master/*)',
  'lib/screens/room.dart': 'सेल्फ़-स्टडी रूम एजेंट',
  'lib/screens/coins_hub.dart': 'सेल्फ़-स्टडी रूम एजेंट',
  'lib/widgets/study_zone.dart': 'सेल्फ़-स्टडी रूम एजेंट',
  'lib/screens/leaderboard.dart': 'लीडरबोर्ड एजेंट',
  'lib/screens/person_sheet.dart': 'लीडरबोर्ड एजेंट + कम्युनिटी थ्रेड',
  'lib/screens/progress.dart': 'प्रोग्रेस एजेंट',
  'lib/widgets/progress/': 'प्रोग्रेस एजेंट',
  'lib/screens/community.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/friends.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/challenges.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/live_match.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/inbox.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/invite_popups.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/coinloot.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/qa.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/cloud_ui.dart': 'कम्युनिटी थ्रेड',
  'lib/screens/home.dart': '"आज" पन्ना एजेंट (सामग्री)',
  'lib/widgets/today/': '"आज" पन्ना एजेंट',
};

bool _pending(String rel) => pendingAudit.keys.any((k) => k.endsWith('/') ? rel.startsWith(k) : rel == k);

/// पंक्ति का कोड-भाग (// टिप्पणी से पहले; "///" पूरी पंक्ति टिप्पणी)
String _code(String line) {
  final t = line.trimLeft();
  if (t.startsWith('//')) return '';
  final i = line.indexOf('//');
  return i < 0 ? line : line.substring(0, i);
}

List<String> scan() {
  final bad = <String>[];
  final roots = <(Directory, String)>[(Directory('lib'), '')];
  for (final p in Directory('../packages').listSync().whereType<Directory>()) {
    final lib = Directory('${p.path}/lib');
    if (lib.existsSync()) roots.add((lib, '../packages/${p.uri.pathSegments.where((x) => x.isNotEmpty).last}/lib/'));
  }
  for (final (dir, prefix) in roots) {
    for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final rel = prefix.isEmpty ? f.path.replaceAll('\\', '/') : '$prefix${f.path.substring(dir.path.length + 1)}'.replaceAll('\\', '/');
      if (_pending(rel)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final code = _code(lines[i]);
        for (final (name, re) in _patterns) {
          if (re.hasMatch(code) && !lines[i].contains('oval-ok:')) bad.add('$rel:${i + 1}  [$name]  ${lines[i].trim()}');
        }
      }
    }
  }
  return bad;
}

void main() {
  test('कोई ओवल/पिल बटन या chip नहीं (अनुमत: `oval-ok: कारण` वाली पंक्ति, या pendingAudit की फ़ाइल)', () {
    final bad = scan();
    expect(bad, isEmpty, reason: 'ओवल/पिल आकार मिले — तिरछा आयत (SlantBorder/ChamferShape) करें, या सचमुच अपवाद हो तो पंक्ति में `oval-ok: <कारण>` लिखें:\n${bad.join('\n')}');
  });

  test('pendingAudit की हर फ़ाइल मौजूद है (ग़लत/पुरानी प्रविष्टि नहीं)', () {
    for (final k in pendingAudit.keys) {
      expect(k.endsWith('/') ? Directory(k).existsSync() : File(k).existsSync(), isTrue, reason: k);
    }
  });

  test('Material बटन/chip का default आकार थीम से तिरछा (M3 का StadiumBorder नहीं)', () {
    final t = buildTheme();
    for (final s in [t.filledButtonTheme.style, t.elevatedButtonTheme.style, t.outlinedButtonTheme.style, t.textButtonTheme.style, t.segmentedButtonTheme.style]) {
      expect(s?.shape?.resolve(const {}), isA<SlantBorder>());
    }
    expect(t.chipTheme.shape, isA<SlantBorder>());
    expect(t.floatingActionButtonTheme.shape, isA<SlantBorder>());
  });

  test('पैटर्न सही पकड़ते हैं (स्व-जाँच)', () {
    bool hit(String l) => _patterns.any((p) => p.$2.hasMatch(_code(l)));
    expect(hit('shape: StadiumBorder(),'), isTrue);
    expect(hit('borderRadius: BorderRadius.circular(999),'), isTrue);
    expect(hit('borderRadius: BorderRadius.circular(12),'), isFalse);
    expect(hit('decoration: BoxDecoration(shape: BoxShape.circle),'), isTrue);
    expect(hit('ChoiceChip(selected: true)'), isTrue);
    expect(hit('/// गोल ActionChip( नहीं'), isFalse);
    expect(Colors.white, isNotNull);
  });
}
