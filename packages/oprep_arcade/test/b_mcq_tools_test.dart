// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B — MCQ-अभ्यास के औज़ार:
// (1) नतीजे में हर प्रश्न का scroll-बॉक्स · (2) पिछला/अगला प्रश्न · (3) अधूरा MCQ फिर वहीं से (पॉपअप) · (4) प्रश्न के नीचे हिं|EN।
// proof-चित्र: flutter test --update-goldens test/b_mcq_tools_test.dart  (PNG: test/goldens/b_mcq/, gitignored)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import 'package:oprep_arcade/src/ui/common.dart' show QuestionBand;

import 'helpers.dart';

PracticeQuestion bq(int i) => PracticeQuestion(
  id: 'q$i',
  textHi: 'भारत के प्रथम राष्ट्रपति कौन थे? (प्रश्न $i)',
  textEn: 'Who was the first President of India? (Q $i)',
  optionsHi: ['राजेंद्र प्रसाद $i', 'नेहरू $i', 'पटेल $i', 'आज़ाद $i'],
  optionsEn: ['Rajendra Prasad $i', 'Nehru $i', 'Patel $i', 'Azad $i'],
  answer: 0,
  explanationHi: 'डॉ. राजेंद्र प्रसाद 1950 से 1962 तक भारत के पहले राष्ट्रपति रहे।',
  explanationEn: 'Dr Rajendra Prasad was the first President (1950–1962).',
);

PracticeRequest req({int n = 4, McqResumeStore? store, String? key = 'DAR|topic:t1', McqMarking marking = const McqMarking(1)}) => PracticeRequest(
  id: 'topic:t1',
  titleHi: 'राजव्यवस्था',
  questions: [for (var i = 1; i <= n; i++) bq(i)],
  initialCount: n,
  countdown: false,
  resumeKey: key,
  resumeStore: store,
  marking: marking,
);

Future<void> openPr(WidgetTester t, PracticeRequest r, {String lang = 'hi', Size size = const Size(360, 640)}) async {
  phone(t, size: size);
  final cfg = ArcadeConfig(
    lang: lang,
    level: WarriorLevel.bronze,
    spendableCoins: 0,
    progress: sampleProgress(),
    onStartPlay: (_, _) async => true,
    onResult: (_, _) {},
    sound: const SilentArcadeSound(),
    haptics: false,
    now: testNow,
  );
  await show(
    t,
    Builder(
      builder: (ctx) => Material(child: TextButton(onPressed: () => ArcadePractice.open(ctx, config: cfg, request: r), child: const Text('go'))),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> startGame(WidgetTester t) async {
  await t.tap(find.byKey(const ValueKey('pr_start')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Finder fopt(int i) => find.byKey(ValueKey('fall_opt_$i'));

Future<void> answer(WidgetTester t, int i) async {
  await t.tap(fopt(i));
  await t.pump(const Duration(milliseconds: 50));
  await t.tap(find.byKey(const ValueKey('mcq_next')));
  await t.pump(const Duration(milliseconds: 300));
}

String stripText(WidgetTester t) {
  final w = t.widget<QuestionBand>(find.byKey(const ValueKey('dq_strip')));
  return w.text;
}

/// सूची पन्ने का कम से कम आधा हिस्सा घेरे, बटन उसके ऊपर दिखें
Future<void> toBox(WidgetTester t) async {
  final box = t.getRect(find.byKey(const ValueKey('mcq_review_box')));
  final page = t.getRect(find.byType(Scaffold).last);
  expect(box.height, greaterThanOrEqualTo(page.height * .5 - 1));
  expect(t.getRect(find.byKey(const ValueKey('mcq_result_btns'))).bottom, lessThanOrEqualTo(box.top));
}

Future<void> seeRow(WidgetTester t, int i) => t.scrollUntilVisible(
  find.byKey(ValueKey('mcq_review_$i')),
  120,
  scrollable: find.descendant(of: find.byKey(const ValueKey('mcq_review_box')), matching: find.byType(Scrollable)),
);

Future<void> shot(WidgetTester t, String name) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/b_mcq/$name.png'));
}

class _MemStore implements McqResumeStore {
  McqResume? r;
  @override
  McqResume? read(String k) => r;
  @override
  void write(McqResume x) => r = x;
  @override
  void clear(String k) => r = null;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('नतीजा-बॉक्स: हर प्रश्न — प्रश्न, सही उत्तर, आपका उत्तर, सही/ग़लत/छोड़ा, व्याख्या; scroll होता है', (t) async {
    await openPr(t, req(n: 3, key: null));
    await startGame(t);
    await answer(t, 0); // सही
    await answer(t, 1); // ग़लत
    await t.tap(find.byKey(const ValueKey('mcq_next'))); // बिना उत्तर = छोड़ा
    await t.pump(const Duration(milliseconds: 600));
    final box = find.byKey(const ValueKey('mcq_review_box'));
    expect(box, findsOneWidget);
    await toBox(t);
    expect(find.descendant(of: box, matching: find.byType(ListView)), findsOneWidget);
    Finder inRow(int i, String text) => find.descendant(of: find.byKey(ValueKey('mcq_review_$i')), matching: find.textContaining(text, findRichText: true));
    expect(inRow(0, 'सही'), findsWidgets);
    expect(inRow(0, 'व्याख्या ▸'), findsOneWidget);
    await seeRow(t, 1);
    expect(inRow(1, 'ग़लत'), findsOneWidget);
    expect(inRow(1, 'नेहरू 2'), findsOneWidget, reason: 'आपका उत्तर');
    expect(inRow(1, 'राजेंद्र प्रसाद 2'), findsOneWidget, reason: 'सही उत्तर');
    await seeRow(t, 2);
    expect(inRow(2, 'छोड़ा'), findsOneWidget);
    expect(inRow(2, 'उत्तर नहीं दिया'), findsOneWidget);
    // केवल ग़लत; पूरा पन्ना; वापस नतीजे पर
    await t.tap(find.byKey(const ValueKey('mcq_filter_1')));
    await t.pump();
    expect(find.byKey(const ValueKey('mcq_review_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('mcq_review_0')), findsNothing);
    expect(find.byKey(const ValueKey('mcq_review_2')), findsNothing, reason: 'छोड़ा ग़लत नहीं');
    await t.tap(find.byKey(const ValueKey('mcq_review_open')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('mcq_review_full')), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('mcq_review_full')), findsNothing);
    expect(box, findsOneWidget, reason: 'वापस = नतीजा ही');
    await teardownWidget(t);
  });

  // 25 दिसं 2026 (निदेशक): "फिनिश अर्ली" बटन; वापस दबाने पर पहले पूछें, MCQ न खोए
  for (final (lang, w) in [('hi', 320.0), ('en', 360.0)]) {
    testWidgets('जल्दी समाप्त करें + वापस पर सवाल ($lang $w)', (t) async {
      final store = _MemStore();
      await openPr(t, req(n: 6, store: store, marking: const McqMarking(2, .2)), lang: lang, size: Size(w, 640));
      await startGame(t);
      final fin = find.byKey(const ValueKey('mcq_finish'));
      await t.tap(fin); // कोई उत्तर नहीं → कुछ नहीं
      await t.pump();
      expect(find.byKey(const ValueKey('mcq_ask_finish')), findsNothing);
      await answer(t, 0);
      await answer(t, 1);
      expect(find.text('1.8/12'), findsOneWidget, reason: 'ऊपर मिले/पूरे अंक');
      await shot(t, 'finish_${lang}_${w.round()}');
      // फ़ोन का बैक → सवाल; "जारी रखें" → वही प्रश्न
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('mcq_ask_leave')), findsOneWidget);
      await shot(t, 'leave_${lang}_${w.round()}');
      await t.tap(find.byKey(const ValueKey('mcq_ask_no')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('mcq_ask_leave')), findsNothing);
      expect(find.byKey(const ValueKey('mcq_nav')), findsOneWidget);
      expect(store.r?.answers.length, 2, reason: 'उत्तर लिखे जा चुके');
      // समाप्त करें → सवाल → नतीजा 2 प्रश्नों का
      await t.tap(fin);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('mcq_ask_finish')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mcq_ask_yes')));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('mcq_review_box')), findsOneWidget);
      expect(find.textContaining('1.8/4', findRichText: true), findsWidgets, reason: 'दरोगा जैसा: 1 सही (+2), 1 ग़लत (−0.2)');
      expect(find.text(lang == 'hi' ? 'केवल ग़लत 1' : 'Only wrong 1'), findsOneWidget);
      expect(find.textContaining('−0.2', findRichText: true), findsOneWidget, reason: 'कटे अंक अलग');
      await shot(t, 'result_${lang}_${w.round()}');
      expect(store.r, isNull, reason: 'समाप्त = अधूरा नहीं');
      await t.pump(const Duration(seconds: 3));
      expect(t.takeException(), isNull);
      await teardownWidget(t);
    });
  }

  test('मार्किंग: 1/3 कटौती, माइनस कुल, छोड़ा 0', () {
    const m = McqMarking(1, 1 / 3);
    final r = DrillRun(roundSize: 5);
    final it = bq(1).toDrillItem('hi')!;
    DrillAnswer go(bool ok, int? k) => r.submit(item: it, isCorrect: ok, ms: 100, allottedSec: 30, chosenIndex: k);
    go(false, 1);
    go(false, 2);
    go(false, null); // छोड़ा
    expect(McqMarking.fmt(m.total(r)), '−0.67');
    go(true, 0);
    expect(McqMarking.fmt(m.total(r)), '0.33');
    expect(m.wrongText, '1/3');
    expect(McqMarking.fmt(20), '20');
    expect(McqMarking.fmt(0), '0');
  });

  testWidgets('वापस → बाहर जाएँ: उत्तर बचे रहें', (t) async {
    final store = _MemStore();
    await openPr(t, req(n: 6, store: store));
    await startGame(t);
    await answer(t, 0);
    await t.tap(find.byIcon(Icons.close_rounded).first);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const ValueKey('mcq_ask_yes')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('mcq_nav')), findsNothing);
    expect(store.r?.answers.length, 1);
    await teardownWidget(t);
  });

  testWidgets('प्रश्न के नीचे [पिछला] [हिं|EN] [अगला]; भाषा बदलने से उत्तर/प्रगति नहीं बिगड़ती', (t) async {
    await openPr(t, req(n: 4, key: null));
    await startGame(t);
    final nav = find.byKey(const ValueKey('mcq_nav'));
    expect(nav, findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byKey(const ValueKey('dq_lang'))), findsOneWidget, reason: 'भाषा-बटन प्रश्न के नीचे');
    expect(find.byKey(const ValueKey('dq_lang')), findsOneWidget, reason: 'ऊपर HUD में दोबारा नहीं');
    final q = t.getRect(find.byKey(const ValueKey('rain_q_scroll')));
    expect(t.getRect(nav).top, greaterThanOrEqualTo(q.bottom - 1));
    await answer(t, 0);
    expect(stripText(t), 'प्रश्न 2 / 4');
    await t.tap(find.byKey(const ValueKey('dq_lang')));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Patel 2'), findsOneWidget, reason: 'विकल्प English में');
    expect(stripText(t), 'प्रश्न 2 / 4', reason: 'प्रगति वैसी ही');
    await t.tap(fopt(0));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.byKey(const ValueKey('dq_lang')));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('पटेल 2'), findsOneWidget);
    expect(stripText(t), 'प्रश्न 2 / 4', reason: 'उत्तर के बाद भाषा बदलने पर भी');
    await teardownWidget(t);
  });

  testWidgets('पिछला प्रश्न: खेल रुकता, पिछला प्रश्न अपने उत्तर के साथ; अगला = लौटें, घड़ी वहीं से', (t) async {
    await openPr(t, req(n: 4, key: null));
    await startGame(t);
    await t.tap(find.byKey(const ValueKey('mcq_prev')));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey('mcq_peek')), findsNothing, reason: 'पहले प्रश्न पर पिछला नहीं');
    await answer(t, 1); // ग़लत
    await answer(t, 0);
    expect(stripText(t), 'प्रश्न 3 / 4');
    await t.tap(find.byKey(const ValueKey('mcq_prev')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('mcq_peek')), findsOneWidget);
    expect(find.text('प्रश्न 2 / 4 · देख रहे हैं'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('peek_prev')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('प्रश्न 1 / 4 · देख रहे हैं'), findsOneWidget);
    expect(find.text('नेहरू 1'), findsOneWidget);
    await t.pump(const Duration(seconds: 40));
    expect(find.byKey(const ValueKey('mcq_peek')), findsOneWidget, reason: 'देखते समय खेल रुका — समय से आगे नहीं गया');
    await t.tap(find.byKey(const ValueKey('peek_next')));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const ValueKey('peek_next'))); // आख़िरी = खेल पर लौटें
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('mcq_peek')), findsNothing);
    expect(stripText(t), 'प्रश्न 3 / 4', reason: 'वही प्रश्न जारी');
    await teardownWidget(t);
  });

  testWidgets('अधूरा MCQ: रिकॉर्ड → पॉपअप "प्रश्न 2 तक… प्रश्न 3 से" → आगे करें (वहीं से) → पूरा = रिकॉर्ड मिटा', (t) async {
    final store = MemoryMcqResumeStore(now: () => testNow);
    await openPr(t, req(n: 4, store: store));
    await startGame(t);
    await answer(t, 0);
    await answer(t, 1);
    final rec = store.read('DAR|topic:t1')!;
    expect(rec.done, 2);
    expect(rec.ids, ['q1', 'q2', 'q3', 'q4']);
    expect(rec.answers.map((a) => a.ok), [true, false]);
    expect(rec.answers[1].chosen, 'नेहरू 2');
    await teardownWidget(t);

    await openPr(t, req(n: 4, store: store));
    expect(find.byKey(const ValueKey('mcq_resume')), findsOneWidget);
    expect(find.text('आप प्रश्न 2 तक कर चुके हैं, प्रश्न 3 से आगे करें'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mcq_resume_go')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(stripText(t), 'प्रश्न 3 / 4');
    expect(find.text('भारत के प्रथम राष्ट्रपति कौन थे? (प्रश्न 3)'), findsOneWidget);
    await answer(t, 0);
    await answer(t, 0);
    await t.pump(const Duration(milliseconds: 600));
    await toBox(t);
    expect(find.byKey(const ValueKey('mcq_review_0')), findsOneWidget, reason: 'नतीजे में पहले के उत्तर भी');
    await seeRow(t, 3);
    expect(find.byKey(const ValueKey('mcq_review_3')), findsOneWidget);
    expect(find.text('केवल ग़लत 1'), findsOneWidget);
    expect(store.read('DAR|topic:t1'), isNull, reason: 'पूरा होने पर रिकॉर्ड मिटा');
    await teardownWidget(t);
  });

  testWidgets('अधूरा MCQ: नए सिरे से = रिकॉर्ड मिटे; सप्ताह-भर पुराना अपने-आप मिटे; बिना उत्तर रिकॉर्ड नहीं', (t) async {
    var now = testNow;
    final store = MemoryMcqResumeStore(now: () => now);
    await openPr(t, req(n: 4, store: store));
    await startGame(t);
    expect(store.read('DAR|topic:t1'), isNull, reason: '0 उत्तर = कोई रिकॉर्ड नहीं');
    await answer(t, 0);
    await teardownWidget(t);
    await openPr(t, req(n: 4, store: store));
    await t.tap(find.byKey(const ValueKey('mcq_resume_fresh')));
    await t.pump(const Duration(milliseconds: 300));
    expect(store.read('DAR|topic:t1'), isNull);
    expect(find.byKey(const ValueKey('pr_start')), findsOneWidget, reason: 'सेटअप पर ही');
    await teardownWidget(t);

    store.write(const McqResume(key: 'DAR|topic:t1', ids: ['q1', 'q2', 'q3'], answers: [McqResumeEntry(id: 'q1', chosen: 'x', ok: false)], ts: 0));
    now = testNow.add(const Duration(days: 8));
    await openPr(t, req(n: 4, store: store));
    expect(find.byKey(const ValueKey('mcq_resume')), findsNothing);
    expect(store.records, isEmpty);
    await teardownWidget(t);
  });

  test('McqResume JSON: आना-जाना', () {
    const r = McqResume(key: 'k', ids: ['a', 'b'], answers: [McqResumeEntry(id: 'a', chosen: 'उत्तर', ok: true)], ts: 5, extra: {'idx': 1});
    final back = McqResume.fromJson('k', r.toJson())!;
    expect(back.ids, ['a', 'b']);
    expect(back.answers.single.chosen, 'उत्तर');
    expect(back.answers.single.ok, isTrue);
    expect(back.extra['idx'], 1);
    expect(back.resumable, isTrue);
  });

  // ---------------------------------------------------------------- proof-चित्र
  for (final (tag, lang, size) in [('hi360', 'hi', Size(360, 640)), ('hi320', 'hi', Size(320, 640)), ('en360', 'en', Size(360, 640))]) {
    testWidgets('proof $tag', (t) async {
      final store = MemoryMcqResumeStore(now: () => testNow);
      await openPr(t, req(n: 5, store: store), lang: lang, size: size);
      await startGame(t);
      await shot(t, '${tag}_1_प्रश्न_नीचे_पिछला_भाषा_अगला');
      await answer(t, 0);
      await t.tap(fopt(1));
      await t.pump(const Duration(milliseconds: 60));
      await shot(t, '${tag}_2_ग़लत_उत्तर_नीचे_बटन');
      await t.tap(find.byKey(const ValueKey('mcq_next')));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const ValueKey('mcq_prev')));
      await t.pump(const Duration(milliseconds: 200));
      await shot(t, '${tag}_3_पिछला_प्रश्न_देखें');
      expect(t.takeException(), isNull);
      await teardownWidget(t);

      await openPr(t, req(n: 5, store: store), lang: lang, size: size);
      await t.pump(const Duration(milliseconds: 300));
      await shot(t, '${tag}_4_अधूरा_MCQ_पॉपअप');
      await t.tap(find.byKey(const ValueKey('mcq_resume_go')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await answer(t, 0);
      await answer(t, 2);
      await t.tap(find.byKey(const ValueKey('mcq_next')));
      await t.pump(const Duration(milliseconds: 600));
      await shot(t, '${tag}_5_नतीजा_ऊपर');
      await toBox(t);
      await shot(t, '${tag}_6_नतीजा_हर_प्रश्न_बॉक्स');
      expect(t.takeException(), isNull);
      await teardownWidget(t);
    });
  }
}
