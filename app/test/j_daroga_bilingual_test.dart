// फ़ोन-जाँच 3, खंड J (दरोगा डेटा): ऐप-पैक में दरोगा के केवल 212 वन-लाइनर (सिर्फ़ इतिहास, हिंदी) थे और प्रश्नों में
// English नहीं — English चुनने पर भी हिंदी। जड़-कारण: बन चुके 9,112 वन-लाइनर + 7,447 MCQ (hi+en, exam_oneliners/DAR)
// कभी पैक-स्रोत (content/daroga) में जुड़े ही नहीं। अब tools/content_pack/dar_import.py → content/daroga/_bank_import/
// → build.py। ये tests पुराने पैक पर fail होते (ol 212, xe 0, qe 0) और अब pass।
// चलाएँ: flutter test --update-goldens test/j_daroga_bilingual_test.dart   PNG: test/goldens/J_daroga/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/screens/oneliners.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

final _dev = RegExp(r'[ऀ-ॿ]');

ContentRepo _repo() => ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400);

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts();
}

void _phone(WidgetTester t, double w) {
  t.view.physicalSize = Size(w * 3, 640 * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('दरोगा पैक: डेटा', () {
    late ContentRepo repo;
    late Manifest man;
    setUpAll(() async {
      repo = _repo();
      man = await repo.manifest('daroga');
    });

    test('वन-लाइनर सारे मुख्य विषयों में (पहले केवल इतिहास के 212)', () {
      expect(man.counts['ol'], greaterThan(9000));
      for (final id in ['history', 'geography', 'polity', 'economy', 'physics', 'chemistry', 'bio', 'current_affairs', 'bihar_gk', 'misc']) {
        final s = man.subject(id)!;
        expect(s.ol, greaterThan(100), reason: id);
        expect(s.topics.where((t) => t.ol > 0), isNotEmpty, reason: '$id: वन-लाइनर टॉपिक पर दिखें');
      }
    });

    test('भौतिकी के वन-लाइनर: English चुनने पर English पाठ (D2/J: पहले हिंदी ही)', () async {
      final ols = await repo.oneliners('daroga', 'physics');
      final withEn = ols.where((o) => o.en != null).toList();
      expect(withEn.length, greaterThan(ols.length * 0.9));
      for (final o in withEn.take(200)) {
        expect(_dev.hasMatch(o.text('en')), isFalse, reason: o.id);
        expect(_dev.hasMatch(o.text('hi')), isTrue, reason: o.id);
      }
    });

    test('हिंदी विषय के वन-लाइनर: English मोड में English व्याख्या (26 दिसं से), हिंदी मोड में हिंदी', () async {
      final ols = await repo.oneliners('daroga', 'hindi');
      expect(ols, isNotEmpty);
      expect([for (final o in ols) if (o.en == null || !RegExp('[A-Za-z]{3}').hasMatch(o.text('en')) || o.text('hi') != o.hi) o.id], isEmpty);
    });

    test('प्रश्न: ज़्यादातर में English पाठ + विकल्प; उत्तर-index दोनों भाषाओं में एक', () async {
      var all = 0, en = 0;
      for (final s in man.subjects) {
        for (final q in await repo.subjectQuestions('daroga', s)) {
          all++;
          if (q.hasText('en')) {
            en++;
            if (q.qEn != null && q.oEn != null && q.oHi != null) expect(q.oEn!.length, q.oHi!.length, reason: q.id);
          }
        }
      }
      expect(all, greaterThan(9500));
      expect(en / all, greaterThan(0.7));
    });

    test('पुराना पैक-प्रश्न उसी id पर English के साथ (मॉक भी वही रिकॉर्ड)', () async {
      final mocks = await repo.mocks('daroga');
      expect(mocks, isNotEmpty);
      final m = (await repo.mock('daroga', mocks.firstWhere((m) => m.isPyq).id))!;
      final en = m.questions.where((q) => q.hasText('en')).length;
      expect(en, greaterThan(m.questions.length ~/ 3), reason: m.meta.id);
      expect(m.questions.every((q) => q.id.startsWith('daroga-q-')), isTrue);
    });
  });

  group('दरोगा वन-लाइनर पन्ना (proof)', () {
    setUpAll(_fonts);
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0), ('en', 320.0)]) {
      testWidgets('भौतिकी › प्रकाश — $lang ${w.toInt()}', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang, profile: Profile()
          ..name = 'आरव'
          ..exams = ['daroga']
          ..createdAt = '2026-11-28');
        st.currentExam = 'daroga';
        late Subject sub;
        late Topic topic;
        await t.runAsync(() async {
          final man = await st.repo.manifest('daroga');
          sub = man.subject('physics')!;
          topic = sub.topics.firstWhere((x) => x.hi == 'भौतिक-प्रकाश');
          await st.repo.oneliners('daroga', 'physics');
        });
        expect(topic.ol, greaterThan(20));
        await t.pumpWidget(app(st, OneLinersScreen(exam: 'daroga', subject: sub, topic: topic)));
        for (var i = 0; i < 4; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await settle(t);
        }
        expect(t.takeException(), isNull);
        final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((s) => s.length > 25).toList();
        expect(texts, isNotEmpty);
        if (lang == 'en') {
          expect(texts.where((s) => !_dev.hasMatch(s)).length, greaterThan(3), reason: 'English पाठ दिखे');
        }
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/J_daroga/ol_physics_${lang}_${w.toInt()}.png'));
        await teardown(t);
      });
    }
  });
}
