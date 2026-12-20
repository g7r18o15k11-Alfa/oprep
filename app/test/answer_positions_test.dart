// v0.3.2 — निदेशक: "परीक्षा वाले पूरे पेपर में हर MCQ का सही उत्तर A" — हर पेपर/अभ्यास रास्ते को असली launch
// functions + असली content packs से खोलकर देखा जाता है कि सही उत्तर A/B/C/D में बराबर बँटा दिखे।
//
// नियम (40+ प्रश्नों के सेट पर): कोई अक्षर 40% से ज़्यादा नहीं · ताले से बाहर वाले प्रश्नों में हर अक्षर ≥ 15% ·
// ताले वाले (स्थान-निर्भर विकल्प) प्रश्न ≤ 20%। छोटे सेट: हर अक्षर n/4 ± (2 + ताले वाले)।
// साथ में: TestScreen पर दिखी विकल्प-पंक्तियाँ = दिखने वाला क्रम; समीक्षा (Review) की कुंजी = वही क्रम;
// व्याख्या के "(a)…" अक्षर नए क्रम के हिसाब से।
// चलाएँ: flutter test test/answer_positions_test.dart
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/coinloot_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/schedule.dart';
import 'package:oprep/engine/shuffle.dart';
import 'package:oprep/screens/arcade.dart';
import 'package:oprep/screens/current_affairs.dart' show startCaQuiz;
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/placement.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, teardown;
import 'ui_v031_test.dart' show phone;

const exams = ['sipahi', 'daroga', 'ntpc', 'sscgd'];

/// एक सेट के दिखने वाले उत्तर-स्थान: रिपोर्ट + नियम
class Dist {
  Dist(this.label, List<Question> shown, {List<Question>? source})
      : n = shown.length,
        pos = answerPositions(shown, width: 5),
        lockedIdx = {
          for (var i = 0; i < shown.length; i++)
            if (questionLock((source ?? shown)[i]) == OrderLock.full) i
        },
        freePos = answerPositions([
          for (var i = 0; i < shown.length; i++)
            if (questionLock((source ?? shown)[i]) != OrderLock.full) shown[i]
        ], width: 5);
  final String label;
  final int n;
  final List<int> pos, freePos;
  final Set<int> lockedIdx;
  int get locked => lockedIdx.length;
  double get lockRate => n == 0 ? 0 : locked / n;

  void check() {
    if (n == 0) return;
    final why = '$label n=$n pos=$pos free=$freePos locked=$locked';
    if (n >= 40) {
      for (final c in pos) {
        expect(c / n, lessThanOrEqualTo(.40), reason: why);
      }
      // हर अक्षर ≥ 15%. ताले वाले प्रश्न अपनी जगह रहते हैं और बाकी उनका झुकाव बराबर करते हैं — इसलिए यह जाँच
      // छात्र को दिखने वाले पूरे पेपर पर; अगर ताले वाले न झुके हों तो बाकी में भी हर अक्षर ≥ 15%।
      for (var k = 0; k < 4; k++) {
        expect(pos[k] / n, greaterThanOrEqualTo(.15), reason: why);
      }
      final lockedPos = [for (var k = 0; k < 4; k++) pos[k] - freePos[k]];
      if (locked == 0 || lockedPos.reduce(max) - lockedPos.reduce(min) <= 1) {
        for (var k = 0; k < 4; k++) {
          expect(freePos[k] / (n - locked), greaterThanOrEqualTo(.15), reason: why);
        }
      }
      expect(lockRate, lessThanOrEqualTo(.20), reason: why);
    } else {
      for (var k = 0; k < 4; k++) {
        expect((pos[k] - n / 4).abs(), lessThanOrEqualTo(2 + locked + .75), reason: why);
      }
    }
  }

  @override
  String toString() => '$label n=$n A/B/C/D=${pos.take(4).join('/')} locked=$locked (${(lockRate * 100).round()}%)';
}

/// नक़ली खेल: जो PracticeRequest आया, उसके विकल्प/सही-index वैसे ही दर्ज (खेल वही क्रम दिखाता है)
class CaptureGame {
  final requests = <PracticeRequest>[];
  Future<PracticeOutcome?> open(BuildContext context, {required ArcadeConfig config, required PracticeRequest request, Future<void> Function()? openExamRunner}) async {
    requests.add(request);
    return null;
  }

  List<int> positions(String lang) {
    final c = List<int>.filled(5, 0);
    for (final q in requests.last.questions) {
      final it = q.toDrillItem(lang);
      if (it != null && it.correctIndex < 5) c[it.correctIndex]++;
    }
    return c;
  }
}

Widget _launcher(AppState st, Future<void> Function(BuildContext) go) =>
    app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => go(c), child: const Text('go'))))));

Future<void> _tapGo(WidgetTester t) async {
  await t.tap(find.text('go'));
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// TestScreen पर हर प्रश्न: पंक्तियाँ (अक्षर + पाठ) = दिखने वाला क्रम; फिर जमा → समीक्षा की कुंजी वही
Future<List<Question>> _walkExamRunner(WidgetTester t, AppState st, String label) async {
  expect(find.byType(TestScreen), findsOneWidget, reason: label);
  final ts = t.state<TestScreenState>(find.byType(TestScreen));
  final shown = List.of(ts.qs);
  expect(shown.map((q) => q.id).toList(), ts.spec.questions.map((q) => q.id).toList(), reason: '$label: प्रश्न-क्रम वही');
  final lang = st.mcqLangFor(ts.spec.exam);
  for (var i = 0; i < shown.length; i++) {
    ts.goTo(i);
    await t.pump();
    final q = shown[i];
    final opts = q.options(q.showLang(lang));
    final rows = t.widgetList<OptionRow>(find.byType(OptionRow)).toList();
    expect(rows.length, opts.length, reason: '$label q$i');
    for (var k = 0; k < rows.length; k++) {
      expect(rows[k].letter, String.fromCharCode(65 + k));
      expect(rows[k].text, opts[k], reason: '$label q$i row$k');
    }
    // मूल प्रश्न का सही पाठ = दिखने वाले सही स्थान का पाठ
    final orig = ts.spec.questions[i];
    expect(opts[q.answer], orig.options(q.showLang(lang))[orig.answer], reason: '$label q$i उत्तर-पाठ');
    // हर दूसरा प्रश्न: पहला विकल्प चुनें (समीक्षा में सही/ग़लत दोनों दिखें)
    if (i.isEven) ts.select(0);
  }
  await t.pump();
  ts.submit();
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
  final rs = t.widget<ResultScreen>(find.byType(ResultScreen));
  expect([for (final q in rs.spec.questions) '${q.id}:${q.answer}:${q.oHi ?? q.oEn}'], [for (final q in shown) '${q.id}:${q.answer}:${q.oHi ?? q.oEn}'],
      reason: '$label: परिणाम/समीक्षा = दिखने वाला क्रम');
  await t.scrollUntilVisible(find.text(st.s.t('review_all')), 300, scrollable: find.descendant(of: find.byType(ResultScreen), matching: find.byType(Scrollable)).first);
  await t.pump();
  await t.tap(find.text(st.s.t('review_all')));
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
  final rv = t.widget<ReviewScreen>(find.byType(ReviewScreen));
  expect(identical(rv.spec.questions, rs.spec.questions) || rv.spec.questions.length == shown.length, isTrue);
  // पहला प्रश्न (स्क्रीन पर): हरा = दिखने वाला सही अक्षर, और "(X)" वाली पंक्ति वही अक्षर
  final first = find.descendant(of: find.byType(ReviewScreen), matching: find.byType(QuestionView)).first;
  final rows = t.widgetList<OptionRow>(find.descendant(of: first, matching: find.byType(OptionRow))).toList();
  final correct = [for (final r in rows) if (r.state == OptState.correct) r.letter];
  expect(correct, [String.fromCharCode(65 + shown[0].answer)], reason: '$label review key');
  final letter = String.fromCharCode(65 + shown[0].answer);
  final banner = rs.answers[0] == shown[0].answer ? st.s.t('correct') : st.s.f('wrong_ans', {'a': letter});
  expect(find.descendant(of: first, matching: find.text(banner)), findsOneWidget, reason: '$label review banner');
  return shown;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final report = <String>[];
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });
  tearDownAll(() {
    // ignore: avoid_print
    print('ANSWER POSITIONS\n${report.join('\n')}');
  });

  group('परीक्षा-runner रास्ते (असली UI: TestScreen → परिणाम → समीक्षा)', () {
    for (final exam in exams) {
      testWidgets('$exam: रोज़ का पूरा पेपर, साप्ताहिक मॉक, PRAHAR/PYQ पूरे पेपर, बॉस', (t) async {
        phone(t);
        final st = await seeded(t);
        final specs = <String, TestSpec?>{};
        await t.runAsync(() async {
          specs['daily_paper'] = await Launch.dailyPaper(st, exam);
          specs['weekly_mock'] = await Launch.weeklyMock(st, exam, Schedule.weekSunday(st.now));
          final mocks = await st.repo.mocks(exam);
          final prahar = mocks.where((m) => !m.isPyq).toList();
          final pyq = mocks.where((m) => m.isPyq).toList();
          if (prahar.isNotEmpty) specs['full_paper PRAHAR'] = await Launch.mock(st, exam, prahar.first);
          if (pyq.isNotEmpty) specs['full_paper PYQ'] = await Launch.mock(st, exam, pyq.last);
          final man = await st.repo.manifest(exam);
          final ch = [for (final s in man.subjects) ...s.chapters].where((c) => c.topics.isNotEmpty).toList();
          if (ch.isNotEmpty) specs['boss'] = await Launch.boss(st, exam, ch.first);
        });
        for (final e in specs.entries) {
          final spec = e.value;
          if (spec == null || spec.questions.isEmpty) continue;
          await t.pumpWidget(_launcher(st, (c) => startTest(c, () async => spec)));
          await _tapGo(t);
          final shown = await _walkExamRunner(t, st, '$exam ${e.key}');
          final d = Dist('$exam | ${e.key}', shown, source: spec.questions);
          report.add('$d');
          d.check();
          await teardown(t);
        }
      });
    }

    testWidgets('साइड-मेनू → पूरे पेपर और पुराने पेपर (PapersScreen → नियम → शुरू)', (t) async {
      phone(t);
      final st = await seeded(t);
      late List<MockMeta> ms;
      await t.runAsync(() async {
        ms = await st.repo.mocks('sipahi');
        for (final m in ms.take(2)) {
          await st.repo.mock('sipahi', m.id);
        }
      });
      await t.pumpWidget(app(st, const PapersScreen(exam: 'sipahi')));
      await t.pump(const Duration(milliseconds: 200));
      // 20 दिसं: मेनू = "मॉक टेस्ट ▾" और "PYQ ▾" — पुराने पेपर PYQ की सूची में
      final pyqFirst = ms.firstWhere((m) => m.isPyq);
      await t.tap(find.byKey(const ValueKey('mt_pyq_row')));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.text(pyqFirst.title('hi')));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(st.s.t('start_paper')), findsOneWidget);
      await t.ensureVisible(find.text(st.s.t('start_paper')));
      await t.pump();
      await t.tap(find.text(st.s.t('start_paper')));

      for (var i = 0; i < 40; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 60));
      }
      final shown = await _walkExamRunner(t, st, 'drawer PRAHAR');
      final d = Dist('sipahi | drawer → ${pyqFirst.id}', shown);
      report.add('$d');
      d.check();
      await teardown(t);
    });
  });

  group('अभ्यास → खेल रास्ते (PracticeRequest का क्रम = खेल में दिखने वाला क्रम)', () {
    late CaptureGame game;
    setUp(() {
      game = CaptureGame();
      GamePractice.opener = game.open;
    });
    tearDown(() => GamePractice.opener = ArcadePractice.open);

    for (final exam in exams) {
      testWidgets('$exam: मिशन/दैनिक क्विज़, PYQ मिक्स, टॉपिक, कमज़ोर टॉपिक, ग़लतियाँ', (t) async {
        phone(t);
        final st = await seeded(t);
        st.currentExam = exam;
        final specs = <String, TestSpec?>{};
        await t.runAsync(() async {
          final man = await st.repo.manifest(exam);
          specs['daily_quiz'] = await Launch.dailyQuiz(st, exam);
          specs['pyq_practice'] = await Launch.pyqPractice(st, exam);
          specs['subject (सभी विषय, 50)'] = await Launch.filtered(st, exam, kind: 'subject', title: 'mix', filter: st.qFilterFor(exam), n: 50);
          final tp = man.topicById.values.where((x) => x.parts.isNotEmpty).toList();
          if (tp.isNotEmpty) {
            specs['topic'] = await Launch.filtered(st, exam, kind: 'topic', title: tp.first.name('hi'), filter: st.qFilterFor(exam), topics: [tp.first.id], ref: tp.first.id);
            specs['weak'] = await Launch.weak(st, exam, tp.first.id);
          }
          specs['mistakes'] = await Launch.mistakes(st, exam);
        });
        for (final e in specs.entries) {
          final spec = e.value;
          if (spec == null || spec.questions.isEmpty) continue;
          await t.pumpWidget(_launcher(st, (c) => startTest(c, () async => spec)));
          await _tapGo(t);
          expect(game.requests, isNotEmpty, reason: e.key);
          final req = game.requests.last;
          final shown = GamePractice.last!.spec.questions;
          // खेल को वही क्रम मिला
          for (var i = 0; i < req.questions.length; i++) {
            expect(req.questions[i].answer, shown[i].answer);
            expect(req.questions[i].optionsHi ?? req.questions[i].optionsEn, shown[i].oHi ?? shown[i].oEn);
          }
          // खेल वही विकल्प-क्रम दिखाता है (जो प्रश्न खेल में चल सकते हैं)
          final playable = [for (var i = 0; i < shown.length; i++) if (req.questions[i].toDrillItem(st.lang) != null) shown[i]];
          expect(game.positions(st.lang).take(4).toList(), answerPositions(playable));
          final d = Dist('$exam | ${e.key}', shown, source: spec.questions);
          report.add('$d');
          d.check();
          await teardown(t);
        }
      });
    }

    testWidgets('करंट-अफ़ेयर्स अभ्यास (APK की प्रति) + Essentials तेज़-परीक्षा', (t) async {
      phone(t);
      final st = await seeded(t);
      await t.runAsync(() async {
        await st.feeds.load();
        await st.repo.essentials('sipahi');
      });
      if (st.feeds.ca != null) {
        await t.pumpWidget(_launcher(st, (c) => startCaQuiz(c)));
        await _tapGo(t);
        final shown = GamePractice.last!.spec.questions;
        final d = Dist('feeds | ca_quiz', shown);
        report.add('$d');
        d.check();
        await teardown(t);
      }
      final kit = st.repo.essentialsIfLoaded('sipahi');
      final all = <int>[0, 0, 0, 0, 0];
      var n = 0;
      for (final deck in kit.decks.values.where((x) => x.cards.length >= 10).take(12)) {
        await t.pumpWidget(_launcher(st, (c) => openEssQuickGame(c, deck, seed: deck.id.hashCode)));
        await _tapGo(t);
        final c = game.positions(st.lang);
        for (var k = 0; k < 5; k++) {
          all[k] += c[k];
        }
        n += game.requests.last.questions.length;
        await teardown(t);
      }
      report.add('sipahi | Essentials quick test (12 decks) n=$n A/B/C/D=${all.take(4).join('/')}');
      for (var k = 0; k < 4; k++) {
        expect(all[k] / n, inInclusiveRange(.15, .35), reason: '$all');
      }
    });
  });

  group('स्थिर रास्ते: स्तर-जाँच, योद्धा बनाम राक्षस, Coin Loot', () {
    for (final exam in exams) {
      test('$exam: स्तर-जाँच (placement) + आर्केड कमज़ोर-टॉपिक स्रोत', () async {
        SharedPreferences.setMockInitialValues({});
        final st = await AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: Clock(DateTime(2026, 12, 2, 10)));
        st.currentExam = exam;
        final pl = await loadPlacement(st, exam, seed: 7);
        final d = Dist('$exam | placement', pl);
        report.add('$d');
        d.check();
        final src = await WeakTopicSource(st).fetch(count: 40, lang: 'hi');
        if (src.isNotEmpty) {
          final c = [0, 0, 0, 0, 0];
          for (final q in src) {
            c[q.answerIndex]++;
          }
          report.add('$exam | arcade monster battle n=${src.length} A/B/C/D=${c.take(4).join('/')}');
          for (var k = 0; k < 4; k++) {
            expect((c[k] - src.length / 4).abs(), lessThanOrEqualTo(3), reason: '$c');
          }
        }
      });
    }

    test('Coin Loot: कार्ड के विकल्प shuffle; खुला न हो तो कोई विकल्प "सही" नहीं', () async {
      SharedPreferences.setMockInitialValues({});
      final clock = Clock(DateTime.utc(2026, 12, 2, 4, 30));
      final st = await AppState.create(
          repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400),
          clock: clock,
          cloud: CloudService(store: MemoryDocStore(now: clock.now), auth: MemoryAuth(nextUid: 'u1')));
      final svc = CoinLootService.of(st.cloud)..rnd = Random(9);
      final man = await st.repo.manifest('sipahi');
      final qs = (await st.repo.subjectQuestions('sipahi', man.subject('polity')!)).where((q) => q.answer == 0).take(400).toList();
      final c = [0, 0, 0, 0, 0];
      for (final q in qs) {
        final card = svc.cardFor(q);
        expect(card.q.options('hi')[card.q.answer], q.options('hi')[q.answer]);
        c[card.q.answer]++;
      }
      report.add('sipahi | Coin Loot cards (all source answers = A) n=${qs.length} A/B/C/D=${c.take(4).join('/')}');
      for (var k = 0; k < 4; k++) {
        expect(c[k] / qs.length, inInclusiveRange(.15, .35), reason: '$c');
      }
    });
  });

  group('हर पेपर (सभी मॉक × 4 परीक्षाएँ) — कई प्रयास', () {
    for (final exam in exams) {
      test('$exam: हर PRAHAR/PYQ पेपर, 12 प्रयास — नियम हर बार', () async {
        SharedPreferences.setMockInitialValues({});
        final st = await AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: Clock(DateTime(2026, 12, 2, 10)));
        var papers = 0, worstLock = 0.0, worstMax = 0.0;
        String worst = '';
        for (final m in await st.repo.mocks(exam)) {
          final spec = (await Launch.mock(st, exam, m))!;
          papers++;
          for (var k = 0; k < 12; k++) {
            final shown = displayPaper(spec.questions, '${1764670000000000 + k * 7919}-full_paper');
            // वही attempt = वही क्रम (समीक्षा/फिर खोलना)
            if (k == 0) {
              final again = displayPaper(spec.questions, '${1764670000000000}-full_paper');
              expect([for (final q in again) q.oHi ?? q.oEn], [for (final q in shown) q.oHi ?? q.oEn]);
            }
            final d = Dist('$exam ${m.id} #$k', shown, source: spec.questions)..check();
            if (d.lockRate > worstLock) worstLock = d.lockRate;
            final mx = d.pos.reduce(max) / d.n;
            if (mx > worstMax) {
              worstMax = mx;
              worst = '$d';
            }
          }
        }
        report.add('$exam | all $papers mock papers × 12 attempts: worst lock ${(worstLock * 100).round()}%, worst single letter ${(worstMax * 100).round()}% ($worst)');
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  });

  group('व्याख्या के अक्षर', () {
    Question q(String x, {String? qHi, List<String>? o, int a = 1}) =>
        Question(id: 'x1', subject: 'gk', qHi: qHi ?? 'राजधानी?', oHi: o ?? ['पटना', 'गया', 'आरा', 'छपरा'], answer: a, xHi: x);

    test('"✅ सही उत्तर: (B) …" और "(b)" — दिखने वाले अक्षर में', () {
      final shown = displayPaper([for (var i = 0; i < 40; i++) q('✅ सही उत्तर: (B) गया। विकल्प (a) ग़लत।')], 'e1');
      for (final s in shown) {
        final ans = String.fromCharCode(65 + s.answer);
        expect(s.xHi, startsWith('✅ सही उत्तर: ($ans) गया।'));
        final patnaAt = s.oHi!.indexOf('पटना');
        expect(s.xHi, endsWith('विकल्प (${String.fromCharCode(97 + patnaAt)}) ग़लत।'));
      }
    });

    test('प्रश्न की अपनी (a)/(b) सूची: सिर्फ़ उत्तर वाला अक्षर बदले, सूची-चिह्न नहीं', () {
      final m = Question(
        id: 'm1',
        subject: 'gk',
        qt: 'match',
        qHi: 'सूची-I को सूची-II से सुमेलित करें:\n(a) आवृत्ति\n(b) आवेश\n(c) फ्लक्स\n(d) प्रतिरोध\nसूची-II:\n1. वेबर\n2. ओम\n3. हर्ट्ज़\n4. कूलॉम',
        oHi: ['a-3, b-4, c-2, d-1', 'a-3, b-4, c-1, d-2', 'a-4, b-3, c-1, d-2', 'a-3, b-1, c-4, d-2'],
        answer: 1,
        xHi: '(b) आवृत्ति (a) हर्ट्ज़ में; आवेश (b) कूलॉम में।',
      );
      expect(questionLock(m), OrderLock.none, reason: 'कोड प्रश्न की सूची से अर्थ लेते हैं');
      for (var k = 0; k < 30; k++) {
        final s = m.permuted(optionPermutation(4, OrderLock.none, k));
        final ans = String.fromCharCode(97 + s.answer);
        expect(s.xHi, '($ans) आवृत्ति (a) हर्ट्ज़ में; आवेश (b) कूलॉम में।');
        expect(s.oHi![s.answer], 'a-3, b-4, c-1, d-2');
      }
    });
  });
}
