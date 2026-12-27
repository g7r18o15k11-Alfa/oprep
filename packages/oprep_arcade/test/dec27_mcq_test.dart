// 27 दिसं 2026 (निदेशक): हर MCQ से पहले संगीत/समय, बीच में घड़ी बंद, प्रश्न का समय, स्पीकर दोबारा = चुप, रफ़ पैनल, ⭐,
// रिकॉर्डिंग बंद होते ही खेल रुके। चित्र: test/goldens/dec27/ (gitignored)
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import 'helpers.dart';

const long = 'रेलवे के अनुसार दूरी = चाल × समय। पहली गाड़ी 60 किमी/घंटा से 2 घंटे चली, इसलिए 120 किमी। दूसरी गाड़ी 80 किमी/घंटा से चली और उसे यह दूरी पकड़ने में अतिरिक्त समय लगा। '
    'सापेक्ष चाल = 80 − 60 = 20 किमी/घंटा। समय = 120 ÷ 20 = 6 घंटे। याद रखें: एक ही दिशा में चाल घटती है, उलटी दिशा में जुड़ती है।';

PracticeQuestion pq(int i, {String subject = 'polity', List<String>? o, String? x}) => PracticeQuestion(
  id: 'q$i',
  subject: subject,
  textHi: 'भारत के प्रथम राष्ट्रपति कौन थे? (प्रश्न $i)',
  optionsHi: o ?? ['प्रसाद $i', 'नेहरू $i', 'पटेल $i', 'आज़ाद $i'],
  answer: 0,
  explanationHi: x ?? 'डॉ. राजेंद्र प्रसाद 1950 से 1962 तक भारत के पहले राष्ट्रपति रहे।',
);

class Rig {
  final port = FakeMusicPort();
  final freeze = ValueNotifier(0);
  final tutor = ValueNotifier<bool?>(null);
  final favs = <String>{};
  final rough = MemoryRoughStore();
  final said = <String>[];
  int stops = 0;
  Completer<void>? voice;
  bool host = true;
  final progress = sampleProgress();
  late final music = GameMusic(port, enabled: () => host, retryDelay: Duration.zero, renderer: (_) async => [Uint8List(4)]);

  ArcadeStudyHooks hooks() => ArcadeStudyHooks(
    music: music,
    onMusicOn: () => host = true,
    speak: (text, _) {
      said.add(text);
      return (voice = Completer<void>()).future;
    },
    stopSpeech: () async => stops++,
    favorites: FavoriteHook(isFav: (i) => favs.contains(i.id), toggle: (i) => favs.remove(i.id) ? false : favs.add(i.id)),
    rough: rough,
    record: ArcadeRecordHooks(freeze: freeze, tutor: tutor),
  );
}

Future<Rig> open(WidgetTester t, List<PracticeQuestion> qs, {Size size = const Size(360, 640), int? round, double scale = 1}) async {
  phone(t, size: size);
  final rig = Rig();
  final cfg = ArcadeConfig(
    lang: 'hi',
    level: WarriorLevel.bronze,
    spendableCoins: 0,
    progress: rig.progress,
    onStartPlay: (_, _) async => true,
    onResult: (_, _) {},
    sound: const SilentArcadeSound(),
    haptics: false,
    now: testNow,
    hooks: rig.hooks(),
  );
  final r = PracticeRequest(id: 'x', titleHi: 'राजव्यवस्था', questions: qs, initialCount: qs.length, countdown: false, roundSize: round);
  await show(
    t,
    Builder(
      builder: (ctx) => Material(child: TextButton(onPressed: () => ArcadePractice.open(ctx, config: cfg, request: r), child: const Text('go'))),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  return rig;
}

Finder k(String v) => find.byKey(ValueKey(v));
Future<void> tap(WidgetTester t, String key) async {
  await t.tap(k(key));
  await t.pump();
  await t.pump(const Duration(milliseconds: 60));
}

Future<void> start(WidgetTester t) async {
  await t.tap(k('pr_start'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> shot(WidgetTester t, String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/dec27/$n.png'));
double topOf(WidgetTester t, int i) => t.getRect(k('fall_opt_$i')).top;
bool playing(Rig r) => r.music.audible;

Future<void> leave(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 12));
}

void main() {
  setUpAll(loadFonts);

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    testWidgets('सेटअप ${size.width}: समय और संगीत हमेशा सामने, गणित में संगीत पहले से बंद और 60 से', (t) async {
      final r = await open(t, [for (var i = 1; i <= 12; i++) pq(i, subject: 'maths')], size: size);
      expect(k('mcq_time_60').hitTestable(), findsOneWidget);
      expect(k('mcq_time_auto'), findsNothing);
      expect(k('pr_start').hitTestable(), findsOneWidget);
      expect(find.text('संगीत बंद'), findsOneWidget);
      await shot(t, 'setup_${size.width.round()}');
      await start(t);
      expect(playing(r), isFalse);
      expect(find.text('60'), findsWidgets);
      await tap(t, 'game_music');
      expect(playing(r), isTrue);
      await tap(t, 'game_music');
      expect(playing(r), isFalse);
      await leave(t);
    });
  }

  testWidgets('मिला-जुला सेट: विषय अनुसार 30 और 60; पसंद याद', (t) async {
    final r = await open(t, [pq(1), pq(2, subject: 'reasoning'), pq(3)]);
    expect(k('mcq_time_auto'), findsOneWidget);
    expect(find.text('संगीत चालू'), findsOneWidget);
    await start(t);
    expect(playing(r), isTrue);
    expect(find.text('30'), findsWidgets);
    await tap(t, 'mcq_next');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('60'), findsWidgets);
    expect(McqPrefs.saved(r.progress, McqPrefs.mix), isNull);
    await leave(t);
  });

  testWidgets('घड़ी छूकर बंद: विकल्प वहीं ठहरें, समय फिर भी दर्ज; दोबारा छूने पर पूरा नया समय', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i)]);
    await start(t);
    await t.pump(const Duration(seconds: 10));
    await tap(t, 'mcq_clock');
    final y = topOf(t, 0);
    await shot(t, 'clock_off');
    await t.pump(const Duration(seconds: 40));
    expect(topOf(t, 0), y);
    expect(find.text('घड़ी बंद'), findsOneWidget);
    await tap(t, 'mcq_clock');
    expect(find.text('30'), findsWidgets);
    await t.pump(const Duration(seconds: 5));
    await t.tap(k('fall_opt_0'));
    await t.pump(const Duration(milliseconds: 500));
    await tap(t, 'mcq_next');
    // दूसरा: बिना घड़ी, 50 से
    await tap(t, 'mcq_clock');
    await t.pump(const Duration(seconds: 50));
    await tap(t, 'mcq_fav');
    expect(r.favs, {'q2'});
    await tap(t, 'mcq_next');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('घड़ी बंद'), findsOneWidget, reason: 'अगले प्रश्न पर भी बंद');
    await t.tap(k('fall_opt_1'));
    await t.pump(const Duration(milliseconds: 500));
    await tap(t, 'mcq_next');
    await t.pump(const Duration(seconds: 1));
    expect(k('mcq_took'), findsOneWidget);
    expect(find.descendant(of: k('mcq_review_0'), matching: find.textContaining('5')), findsWidgets);
    expect(k('mcq_filter_3'), findsOneWidget);
    await shot(t, 'result');
    await t.tap(k('mcq_filter_3'));
    await t.pump();
    expect(k('mcq_review_2'), findsNothing);
    await t.tap(k('mcq_review_0'));
    await t.pump();
    await shot(t, 'result_open');
    await leave(t);
  });

  testWidgets('🔊 दोबारा = तुरंत चुप, संगीत नीचे; उत्तर/ऊपर का स्पीकर भी चुप कराए', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i)]);
    await start(t);
    await tap(t, 'mcq_speak');
    expect(r.said, hasLength(1));
    expect(find.byIcon(Icons.stop_circle_rounded), findsOneWidget);
    expect(r.port.calls, contains('duck:120000'));
    await tap(t, 'mcq_speak');
    expect(r.said, hasLength(1));
    expect(find.byIcon(Icons.stop_circle_rounded), findsNothing);
    await tap(t, 'mcq_speak');
    await t.tap(k('fall_opt_0'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.stop_circle_rounded), findsNothing);
    await t.tap(find.byIcon(Icons.volume_up_rounded).first);
    await t.pump(const Duration(milliseconds: 60));
    expect(playing(r), isFalse, reason: 'स्पीकर बंद = संगीत भी बंद');
    await leave(t);
  });

  testWidgets('रिकॉर्डिंग बंद = खेल उसी क्षण रुके, समय न गिने; "आगे खेलें" से वहीं', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i)]);
    await start(t);
    await t.pump(const Duration(seconds: 5));
    r.freeze.value++;
    await t.pump(const Duration(milliseconds: 60));
    expect(k('pause_held'), findsOneWidget);
    expect(playing(r), isFalse);
    await shot(t, 'pause_held');
    expect(find.text('25'), findsWidgets);
    await t.pump(const Duration(seconds: 90));
    expect(find.text('25'), findsWidgets);
    await tap(t, 'pause_go');
    expect(k('pause_held'), findsNothing);
    expect(playing(r), isTrue);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('22'), findsWidgets);
    await leave(t);
  });

  testWidgets('फ़ोन की घंटी = खेल उसी क्षण रुके, समय न गिने; "आगे खेलें" से वहीं', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i)]);
    await start(t);
    await t.pump(const Duration(seconds: 5));
    ArcadeCalls.on.value = true;
    addTearDown(() => ArcadeCalls.on.value = false);
    await t.pump(const Duration(milliseconds: 60));
    expect(k('pause_go'), findsOneWidget);
    expect(playing(r), isFalse);
    expect(find.text('25'), findsWidgets);
    await t.pump(const Duration(seconds: 90));
    expect(find.text('25'), findsWidgets);
    ArcadeCalls.on.value = false; // कॉल ख़त्म: अपने-आप नहीं चलता
    await t.pump(const Duration(seconds: 2));
    await tap(t, 'pause_go');
    expect(k('pause_go'), findsNothing);
    expect(playing(r), isTrue);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('22'), findsWidgets);
    await leave(t);
  });

  testWidgets('मुक़ाबला: घड़ी नहीं बदलती, कैलकुलेटर नहीं, रिकॉर्डिंग बंद होने पर खेल चलता रहे', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i)], round: 3);
    expect(k('mcq_time_30'), findsNothing);
    await start(t);
    expect(k('mcq_clock'), findsNothing);
    r.freeze.value++;
    await t.pump(const Duration(milliseconds: 60));
    expect(k('pause_go'), findsNothing);
    await tap(t, 'rough_handle');
    await t.pump(const Duration(milliseconds: 400));
    expect(k('rough_tab_2'), findsNothing);
    await leave(t);
  });

  testWidgets('रफ़ पैनल: प्रश्न दिखता रहे, लिखना, बैक से बंद, हर प्रश्न का अपना पन्ना', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i, subject: 'maths', x: long)]);
    await start(t);
    await shot(t, 'play');
    await tap(t, 'rough_handle');
    await t.pump(const Duration(milliseconds: 400));
    final panel = t.getRect(k('rough_layer'));
    expect(panel.bottom, lessThanOrEqualTo(t.getRect(k('dq_strip')).top + 1), reason: 'प्रश्न ढका नहीं');
    await t.dragFrom(t.getCenter(k('rough_canvas')), const Offset(60, 40));
    await t.pump();
    expect(k('rough_layer'), findsOneWidget, reason: 'लिखने से बंद न हो');
    expect(r.rough.pages.keys, ['q1']);
    await shot(t, 'rough');
    await tap(t, 'rough_tab_2');
    await shot(t, 'rough_calc');
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await nav.maybePop();
    await t.pump(const Duration(milliseconds: 300));
    expect(k('rough_layer'), findsNothing);
    expect(k('mcq_ask_leave'), findsNothing);
    expect(k('rough_dot'), findsOneWidget);
    await t.tap(k('fall_opt_1'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await shot(t, 'why_long');
    await t.pump(const Duration(seconds: 4));
    expect(k('dq_explain_wrong'), findsOneWidget, reason: 'लंबी व्याख्या: पढ़ने का समय');
    await tap(t, 'mcq_next');
    await t.pump(const Duration(milliseconds: 300));
    expect(k('rough_dot'), findsNothing);
    await leave(t);
  });

  testWidgets('लंबा वीडियो: घड़ी बंद, उत्तर के बाद छूने पर ही अगला', (t) async {
    final r = await open(t, [for (var i = 1; i <= 3; i++) pq(i)]);
    r.tutor.value = false;
    await start(t);
    expect(find.text('घड़ी बंद'), findsOneWidget);
    await t.tap(k('fall_opt_1'));
    await t.pump(const Duration(seconds: 30));
    expect(k('dq_explain_wrong'), findsOneWidget);
    await tap(t, 'mcq_next');
    await t.pump(const Duration(milliseconds: 300));
    expect(k('dq_explain_wrong'), findsNothing);
    await t.tap(k('fall_opt_0'));
    await t.pump(const Duration(seconds: 30));
    expect(k('dq_explain'), findsOneWidget);
    await leave(t);
  });
}
