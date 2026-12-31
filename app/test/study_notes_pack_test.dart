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
    const least = {'sipahi': 331, 'daroga': 374, 'ntpc': 47, 'sscgd': 84, 'agniveer': 38, 'bssc': 279, 'ssc_chsl': 276, 'ssc_cgl': 200, 'capf': 238, 'rpf': 280, 'alp': 200, 'rrb_groupd': 188, 'ntpc_cbt2': 203, 'ssc_mts': 203, 'ssc_cpo': 200, 'bpsc': 200, 'bpsc_ldc': 200, 'bpsc_aedo': 200, 'bihar_civil_court': 230, 'nda': 239, 'cds': 271, 'upsc_prelims': 234, 'vidhan_parishad': 125, 'patna_high_court': 119, 'bihar_fireman_homeguard': 152, 'bssc_office_attendant': 93, 'bssc_field_assistant': 95, 'bssc_ldc_welfare': 33, 'ssc_matric': 232, 'ssc_steno': 231};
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
        expect(RegExp(r'\b[A-Z]{3}-[A-Z]{3}-\d\d|</?b>|पूरी सूची में कुल|in the full list').hasMatch(md), isFalse, reason: f.path);
      }
    }
  });

  test('English नोट: हिंदी वाले जैसा ही ढाँचा (खंड, तालिका, बिंदु) और देवनागरी नहीं', () {
    var n = 0;
    final bad = <String>[]; // सब कमियाँ एक साथ दिखें
    for (final exam in ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
      for (final f in Directory('assets/content/$exam/notes').listSync().whereType<File>()) {
        final d = _gz(f) as Map;
        final en = d['md_en'] as String?;
        if (en == null) {
          bad.add('English नहीं ${f.path}'); // 0.6.0 से हर नोट दोनों भाषाओं में
          continue;
        }
        n++;
        // अंग्रेज़ी शब्द-जोड़ों की तालिका में हिंदी अर्थ का खाना English नोट में नहीं होता: वहाँ केवल पंक्तियाँ मिलाएँ
        final words = RegExp(r'/mb-eng-voc-0[56]\.').hasMatch(f.path);
        String shape(String md) => [for (final b in parseMarkdown(md)) b is MdTable && words ? 'तालिका ${b.rows.length}' : b is MdTable ? 'तालिका ${b.rows.length}×${b.rows.first.length}' : '${b.runtimeType}'].join(',');
        if (shape(en) != shape((d['md'] as String).replaceAll('> [चित्र: मूल PDF देखें]\n', ''))) bad.add('ढाँचा ${f.path}');
        // भाषा के विषय: उदाहरण के हिंदी शब्द; बाकी में केवल '…' के भीतर (प्रश्न का शब्द)
        if (!RegExp('^(hindi-|mb-hin-|(mb-)?eng-|english-)').hasMatch('${d['topic']}')) {
          if (RegExp('[\u0904-\u0963]').hasMatch(en.replaceAll(RegExp(r"'[^'\n]*'"), ''))) bad.add('देवनागरी ${f.path}');
        }
        if (!'${d['md']}'.contains('पूरी सूची में')) expect(en, isNot(contains('in the full list')), reason: f.path);
      }
    }
    expect(bad, isEmpty);
    expect(n, greaterThan(450));
  });

  test('content का हर फ़ोल्डर pubspec में दर्ज है (नहीं तो फ़ाइल APK में जाती ही नहीं)', () {
    final spec = File('pubspec.yaml').readAsStringSync();
    final dirs = {for (final f in Directory('assets/content').listSync(recursive: true).whereType<File>()) '${f.parent.path}/'};
    for (final d in dirs) {
      expect(spec.contains('$d\n'), isTrue, reason: d);
    }
  });

  for (final (exam, topic) in [('sipahi', 'maths-5-5'), ('daroga', 'polity-union-1'), ('ntpc', 'mb-mat-ari-05')]) {
    testWidgets('$exam/$topic English में 320×640 पर खुले', (t) async {
      phone(t, w: 320, h: 640);
      final st = await seeded(t);
      st.lang = 'en';
      final m = (await t.runAsync(() => st.repo.manifest(exam)))!;
      await t.pumpWidget(app(st, NotesScreen(exam: exam, topic: m.topicById[topic]!)));
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await settle(t);
      }
      expect(t.takeException(), isNull);
      expect(find.textContaining(RegExp('(?!हिंदी)[क-ह][ऀ-ॿ ]{4}'), findRichText: true), findsNothing);
      await expectLater(find.byType(NotesScreen), matchesGoldenFile('goldens/study_notes/${exam}_${topic}_en_320.png'));
      await teardown(t);
    });
  }

  for (final (exam, topic) in [('daroga', 'polity-union-1'), ('ntpc', 'mb-mat-ari-05'), ('sscgd', 'mb-eng-grm-02'), ('agniveer', 'mb-rea-ver-04'),
        ('sipahi', 'maths-5-5'), ('sipahi', 'chemistry-5-3'), ('sipahi', 'physics-3-3'), ('sipahi', 'hindi-1-1'), ('sipahi', 'mb-eng-grm-02'), ('sipahi', 'mb-eng-voc-01'), ('sipahi', 'maths-4-4')]) {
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
