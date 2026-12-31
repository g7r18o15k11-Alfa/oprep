// "परीक्षा का विश्लेषण" पन्ना + अग्निवीर के अभ्यास मॉक (ढाँचा, दोहराव, English, व्याख्या, ग़लती-डायरी से मेल)।
//   flutter test --update-goldens test/exam_analysis_test.dart → test/goldens/ean_*.png
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/exam_analysis.dart';
import 'package:oprep/screens/exam_analysis.dart';
import 'package:oprep/screens/study.dart';

import 'screens_test.dart' show seeded, app, teardown;

const exams = ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno'];
final _dev = RegExp('[\u0900-\u097F]');

dynamic _gz(String p) => jsonDecode(utf8.decode(gzip.decode(File('assets/content/$p.json.gz').readAsBytesSync())));

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  test('पाँचों परीक्षाओं का विश्लेषण: जोड़ पेपर जितना, English में देवनागरी नहीं', () async {
    for (final e in exams) {
      final a = (await ExamAnalysis.load(e))!;
      final sum = a.subjects.fold<double>(0, (v, r) => v + r.now);
      // SSC GD में हिंदी या अंग्रेज़ी में से एक: दोनों सूची में हैं; NTPC के कुछ प्रश्नों का विषय पक्का नहीं (~4%)
      expect(sum, inInclusiveRange(a.size * .95, e == 'sscgd' ? 100.5 : a.size * 1.005), reason: e);
      expect(a.topics.length, 15, reason: e);
      expect([for (final r in [...a.subjects, ...a.topics]) if (_dev.hasMatch('${r.name('en')}${r.subject('en') ?? ''}')) r.name('en')], isEmpty, reason: e);
      // AEDO अब तक एक ही बार हुई: पुराना खाना ख़ाली
      if (a.before.papers > 0) expect(a.recent.from, greaterThan(a.before.from), reason: e);
    }
    expect(await ExamAnalysis.load('koi_aur'), isNull);
  });

  test('अग्निवीर के अभ्यास मॉक: 35 × 50 प्रश्न, दोहराव नहीं, हर प्रश्न अभ्यास-पैक में भी', () {
    final all = (_gz('agniveer/mocks/index') as List).cast<Map>();
    // सेना के नमूना पेपर और छात्रों की याद वाली पालियाँ (27 दिसं) अलग सूची हैं; यहाँ केवल बने हुए अभ्यास मॉक
    final index = [for (final m in all) if ((_gz('agniveer/mocks/${m['id']}') as Map)['kind'] == 'practice_mock') m];
    final man = _gz('agniveer/manifest') as Map;
    expect(index.length, 35);
    expect(man['counts']['mocks'], all.length);
    final pack = <String, Map>{};
    for (final s in man['subjects'] as List) {
      var n = 0;
      for (var i = 0; i < (s['parts'] as int); i++) {
        for (final q in _gz('agniveer/q/${s['id']}/$i') as List) {
          pack[q['id'] as String] = q as Map;
          n++;
        }
      }
      expect(n, s['q'], reason: '${s['id']} की गिनती');
    }
    expect(pack.length, man['counts']['q']);
    final seen = <String>{};
    for (final m in index) {
      final d = _gz('agniveer/mocks/${m['id']}') as Map;
      final qs = (d['questions'] as List).cast<Map>();
      expect(qs.length, 50);
      expect(d['kind'], 'practice_mock');
      expect((d['marking'] as Map)['wrong'], 0); // सेना की ई-बुक: ऋणात्मक अंक नहीं
      final sec = [for (final q in qs) q['s']];
      expect(sec.sublist(15, 30).toSet().difference({'bio', 'physics', 'chemistry'}), isEmpty);
      expect(sec.sublist(30, 45).toSet(), {'maths'});
      expect(sec.sublist(45).toSet(), {'reasoning'});
      expect(sec.sublist(0, 15).toSet().intersection({'bio', 'physics', 'chemistry', 'maths', 'reasoning'}), isEmpty);
      for (final q in qs) {
        expect(seen.add(q['id'] as String), isTrue, reason: 'दोहराया ${q['id']}');
        expect(jsonEncode(pack[q['id']]), jsonEncode(q), reason: '${q['id']}');
        expect(q['x'], isNotEmpty);
        expect(_dev.hasMatch('${q['qe']}'), isFalse, reason: '${q['id']}');
      }
    }
  });

  for (final (w, lang, e) in [(320.0, 'hi', 'sipahi'), (320.0, 'en', 'daroga'), (360.0, 'en', 'ntpc'), (320.0, 'hi', 'sscgd'), (360.0, 'hi', 'agniveer')]) {
    testWidgets('पन्ना: $e $lang ${w.toInt()}', (t) async {
      t.view.physicalSize = Size(w * 2, 2500 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, ExamAnalysisScreen(exam: e)));
      await _settle(t);
      expect(find.byKey(const ValueKey('exam_analysis')), findsOneWidget);
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/ean_${e}_$lang.png'));
      await teardown(t);
    });
  }

  testWidgets('पढ़ाई टैब का बटन पन्ना खोलता है', (t) async {
    t.view.physicalSize = const Size(640, 2800);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold(body: SingleChildScrollView(child: StudyBody(exam: 'sipahi')))));
    await _settle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/ean_button.png'));
    await t.tap(find.byKey(const ValueKey('study_analysis')));
    await _settle(t);
    expect(find.byKey(const ValueKey('exam_analysis')), findsOneWidget);
    await teardown(t);
  });
}
