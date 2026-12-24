// 25 दिसं: दरोगा/NTPC/SSC GD/अग्निवीर के स्टडी नोट — फ़ाइल और manifest मेल खाएँ, भीतरी कोड न दिखें, 320 dp पर पढ़े जाएँ
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/widgets/markdown.dart';

import 'support/test_fonts.dart';
import 'screens_test.dart' show seeded, app, settle, teardown;
import 'v038_test.dart' show phone;

Object? _gz(File f) => jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync())));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);

  test('नोट-फ़ाइल ⇔ manifest; शीर्षक और तालिका ठीक; भीतरी कोड नहीं', () {
    const least = {'sipahi': 279, 'daroga': 133, 'ntpc': 31, 'sscgd': 35, 'agniveer': 18};
    for (final e in least.entries) {
      final man = _gz(File('assets/content/${e.key}/manifest.json.gz')) as Map;
      final marked = {
        for (final s in man['subjects'] as List)
          for (final c in s['chapters'] as List)
            for (final t in c['topics'] as List)
              if (t['notes'] == true) t['id'] as String
      };
      final files = Directory('assets/content/${e.key}/notes').listSync().whereType<File>().toList();
      expect({for (final f in files) f.uri.pathSegments.last.replaceAll('.json.gz', '')}, marked, reason: e.key);
      expect(marked.length, greaterThanOrEqualTo(e.value));
      for (final f in files) {
        final md = (_gz(f) as Map)['md'] as String;
        final blocks = parseMarkdown(md);
        expect(blocks.whereType<MdHeading>().length, greaterThan(1), reason: f.path);
        for (final t in blocks.whereType<MdTable>()) {
          expect({for (final r in t.rows) r.length}.length, 1, reason: '${f.path}: ${t.rows.first}');
        }
        expect(RegExp(r'\b[A-Z]{3}-[A-Z]{3}-\d\d|</?b>|पूरी सूची में कुल').hasMatch(md), isFalse, reason: f.path);
      }
    }
  });

  test('content का हर फ़ोल्डर pubspec में दर्ज है (नहीं तो फ़ाइल APK में जाती ही नहीं)', () {
    final spec = File('pubspec.yaml').readAsStringSync();
    final dirs = {for (final f in Directory('assets/content').listSync(recursive: true).whereType<File>()) '${f.parent.path}/'};
    for (final d in dirs) {
      expect(spec.contains('$d\n'), isTrue, reason: d);
    }
  });

  for (final (exam, topic) in [('daroga', 'polity-union-1'), ('ntpc', 'mb-mat-ari-05'), ('sscgd', 'mb-eng-grm-02'), ('agniveer', 'mb-rea-ver-04'),
        ('sipahi', 'maths-5-5'), ('sipahi', 'chemistry-5-3'), ('sipahi', 'physics-3-3'), ('sipahi', 'hindi-1-1'), ('sipahi', 'maths-4-4')]) {
    testWidgets('$exam/$topic 320×640 पर खुले', (t) async {
      phone(t, w: 320, h: 640);
      final st = await seeded(t);
      final m = (await t.runAsync(() => st.repo.manifest(exam)))!;
      await t.pumpWidget(app(st, NotesScreen(exam: exam, topic: m.topicById[topic]!)));
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await settle(t);
      }
      expect(t.takeException(), isNull);
      // सिपाही नोटों में पहले खंड से पहले भूमिका और "परीक्षा की नज़र से" आता है
      expect(find.textContaining(exam == 'sipahi' ? 'परीक्षा की नज़र से' : '1. ', findRichText: true), findsWidgets, reason: 'नोट का पहला हिस्सा दिखे');
      expect(t.state<NotesScreenState>(find.byType(NotesScreen)).source, 'alfa');
      await expectLater(find.byType(NotesScreen), matchesGoldenFile('goldens/study_notes/${exam}_${topic}_320.png'));
      await teardown(t);
    });
  }
}
