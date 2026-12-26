// BPSC के असली पेपर (60वीं–68वीं) में पाँच विकल्प: खेल, परीक्षा-पन्ना और क्रम-ताला सब पाँचों के साथ चलें।
// साथ में: SSC MTS के सत्र 1 में कटौती नहीं; SSC CPO के तर्क पर "नहीं पूछा गया" झूठा न दिखे।
// PNG: flutter test --update-goldens test/five_options_test.dart → test/goldens/five/
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/topic_trend.dart';
import 'package:oprep/engine/paper.dart';
import 'package:oprep/engine/shuffle.dart';
import 'package:oprep/screens/arcade.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
// ignore: implementation_imports
import 'package:oprep_arcade/src/games/drill_play.dart' show DrillDebug;

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

List<Map<String, dynamic>> _paper(String id) =>
    ((jsonDecode(utf8.decode(gzip.decode(File('assets/content/bpsc/mocks/$id.json.gz').readAsBytesSync()))) as Map)['questions'] as List).cast();

int _long(Question q, String lang) => q.text(lang).length + q.options(lang).fold(0, (a, o) => a + o.length);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Question> five;
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
    five = [
      for (final f in Directory('assets/content/bpsc/mocks').listSync().whereType<File>())
        if (!f.path.endsWith('index.json.gz'))
          for (final q in _paper(f.path.split('/').last.replaceAll('.json.gz', '')))
            if ((q['o'] as List).length == 5) Question.fromJson(q),
    ];
  });

  test('BPSC: 11 असली पेपर; पाँच विकल्प वाले प्रश्न दोनों भाषाओं में पाँच विकल्प देते हैं', () {
    expect(Directory('assets/content/bpsc/mocks').listSync().length, 12);
    expect(five.length, greaterThan(1000));
    for (final q in five) {
      expect(q.options('hi').length, 5, reason: q.id);
      expect(q.options('en').length, 5, reason: q.id);
      expect(q.answer, inInclusiveRange(0, 4), reason: q.id);
    }
    expect({for (final q in five) q.answer}, {0, 1, 2, 3, 4});
  });

  test('पाँचवाँ विकल्प "कोई नहीं / एक से अधिक" क्रम बदलने पर भी अंत में', () {
    for (final q in five) {
      final last = q.options('hi').last;
      if (!isAllNone(last)) continue;
      for (var k = 0; k < 6; k++) {
        final p = q.permuted(optionPermutation(5, questionLock(q), k));
        expect(p.options('hi').last, last, reason: q.id);
        expect(p.options('hi')[p.answer], q.options('hi')[q.answer], reason: q.id);
        expect(p.options('en')[p.answer], q.options('en')[q.answer], reason: q.id);
      }
    }
    for (final x in ['उपर्युक्त में से कोई नहीं / एक से अधिक', 'इनमें से कोई नहीं / एक से अधिक']) {
      expect(isAllNone(x), isTrue, reason: x);
    }
    expect(isAllNone('None of the above / More than one of the above'), isTrue);
    // "कोई नहीं" / "एक से अधिक" जैसा हर आख़िरी विकल्प पहचाना जाए
    expect({
      for (final q in five)
        for (final o in [q.options('hi').last, q.options('en').last])
          if (RegExp('कोई नहीं|एक से अधिक|(none|more than one) of').hasMatch(o.toLowerCase()) && !isAllNone(o)) o,
    }, isEmpty);
  });

  test('SSC MTS: गणित और तर्क में ग़लत उत्तर पर कटौती नहीं, बाकी में 1 अंक', () {
    Question q(String id, String s) => Question.fromJson({'id': id, 's': s, 'q': 'x $id', 'o': ['a1', 'b1', 'c1', 'd1'], 'a': 0, 'or': 'bank'});
    final qs = [q('1', 'maths'), q('2', 'reasoning'), q('3', 'english'), q('4', 'history'), q('5', 'maths')];
    final r = scoreTest(qs, {0: 1, 1: 1, 2: 1, 3: 1, 4: 0}, perCorrect: 3, perWrong: 1, noCut: noCutSubjects['ssc_mts']!);
    expect((r.correct, r.wrong, r.negativeApplied, r.score), (1, 4, 2.0, 1.0));
    DrillQuestionResult d(String id, bool ok, int? c) => DrillQuestionResult(itemId: id, ref: id, correct: ok, chosenIndex: c, ms: 1, allottedMs: 1);
    final res = [d('1', false, 1), d('2', false, null), d('3', false, 2), d('5', true, 0)];
    const m = McqMarking(3, 1, null, {'1', '2', '5'});
    final run = DrillRun()
      ..results.addAll(res)
      ..correct = 1
      ..wrongAnswered = 2;
    expect(m.cut(run), 1);
    expect(m.total(run), 2);
  });

  test('CPO तर्क: असली पेपर नहीं, इसलिए कोई गिनती या क्रम नहीं; बाकी विषयों में पेपर हैं', () {
    final all = TopicTrends.parse(File('assets/guru/topics/ssc_cpo.json.gz').readAsBytesSync()).topics;
    for (final MapEntry(key: id, value: d) in all.entries) {
      expect(d.noPapers, id.startsWith('mb-rea-'), reason: id);
      if (d.noPapers) expect((d.total, d.level), (0, 0), reason: id);
    }
  });

  for (final (lang, w) in [('hi', 320.0), ('hi', 360.0), ('en', 320.0)]) {
    testWidgets('$lang ${w.toInt()}: पाँच विकल्प खेल और परीक्षा-पन्ने में, सबसे लंबे प्रश्न भी', (t) async {
      t.view.physicalSize = Size(w * 3, 640 * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
      final st = await seeded(t, lang: lang);
      st.currentExam = 'bpsc';
      final sorted = [...five]..sort((a, b) => _long(b, lang) - _long(a, lang));
      final short = five.firstWhere((q) => q.options(lang).take(4).every((o) => o.length <= 14) && q.text(lang).length < 80);
      late BuildContext ctx;
      await t.pumpWidget(app(st, Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      final cfg = arcadeConfig(ctx, st, sound: const SilentArcadeSound());
      final longOpt = [...five]..sort((a, b) => b.options(lang).fold(0, (m, o) => m > o.length ? m : o.length) - a.options(lang).fold(0, (m, o) => m > o.length ? m : o.length));
      final picks = [short, sorted[0], longOpt[0], longOpt[5], sorted[3], sorted[five.length ~/ 3], sorted[five.length ~/ 2]];
      for (var n = 0; n < picks.length; n++) {
        final item = practiceQuestion(picks[n]).toDrillItem(lang)!;
        expect(item.options.length, 5);
        for (final rain in [true, false]) {
          final env = ArcadeLauncher.makeEnv(ArcadeGames.fastFire, cfg);
          await t.pumpWidget(app(
              st,
              DrillPlayPage(
                env: env,
                source: ListDrillSource(id: 'pr.t', titleHi: 'BPSC', subject: 'history', list: [item]),
                config: DrillPlayConfig(recordKey: 'pr.t', title: 'BPSC', timer: DrillTimerMode.exam, rainOnly: rain, skin: DrillSkin.rain),
                debug: DrillDebug(item: item, t: 0),
              )));
          await settle(t);
          if (rain) {
            for (var k = 0; k < 5; k++) {
              final label = find.descendant(of: find.byKey(ValueKey('fall_opt_$k')), matching: find.text(item.options[k]));
              expect(t.renderObject<RenderParagraph>(find.descendant(of: label, matching: find.byType(RichText))).didExceedMaxLines, isFalse, reason: 'विकल्प कटा: ${item.options[k]}');
            }
          }
          expect(t.takeException(), isNull, reason: '${picks[n].id} rain=$rain');
          if (n < 3) await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/five/${lang}_${w.toInt()}_${n}_${rain ? 'rain' : 'arena'}.png'));
          await t.pumpWidget(const SizedBox());
          env.dispose();
          await t.pump(const Duration(seconds: 2));
        }
      }
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'mock', exam: 'bpsc', title: 'BPSC', questions: picks, examMode: true, durationSec: 600, ref: 'x'))));
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/five/${lang}_${w.toInt()}_exam.png'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
