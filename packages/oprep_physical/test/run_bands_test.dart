// रनिंग घड़ी: परीक्षा के अंक-डिब्बे, अनुमान के साथ जलता डिब्बा, 200 मीटर की आवाज़, छोटे फ़ोन पर कोई overflow नहीं।
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/run_cue.dart';
import 'package:oprep_physical/src/run_coach.dart';
import 'package:oprep_physical/src/screens/band_boxes.dart';
import 'package:oprep_physical/src/screens/run_live_view.dart';

import 'support.dart';

const m = PetGender.male, f = PetGender.female;
const hi = PStrings('hi'), en = PStrings('en');

class Source implements RunLocationSource {
  final ctl = StreamController<RunFix>.broadcast();
  @override
  Future<LocationAccess> check() async => LocationAccess.granted;
  @override
  Future<LocationAccess> request() async => LocationAccess.granted;
  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) => ctl.stream;
  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

/// Drives the watch: a runner going north, one fix per second.
class Runner implements RunVoice {
  Runner(this.t);
  final WidgetTester t;
  final src = Source();
  int sec = 0;
  double meters = 0;

  /// (second, metres, text)
  final said = <(int, double, String)>[];

  /// The countdown's words.
  final counted = <String>[];

  String? coachName;
  RunSettings settings = const RunSettings();
  Map<String, int> targets = const {};

  /// Targets handed back to the host.
  final chosen = <(String, int)>[];
  List<RunSession> history = const [];

  /// The host's share callback; null = no button.
  ValueChanged<RunSession>? onShare;

  /// Names handed back to the host.
  final names = <String>[];

  String? speaks;
  bool broken = false;

  @override
  Future<String> init(String lang) async => broken ? throw StateError('no engine') : speaks ?? lang;
  @override
  Future<void> speak(String text) async => countdown.contains(text) ? counted.add(text) : said.add((sec, meters, text));
  @override
  Future<void> stop() async {}

  void _fix() => src.ctl.add(RunFix(lat: 25.6 + meters / 111195.0802, lon: 87.9, accuracy: 4));

  Future<void> open(PetExam e, PetGender g, {String lang = 'hi', double w = 360, double h = 800, double scale = 1, PetRegion region = PetRegion.general}) async {
    t.view.physicalSize = Size(w * 3, h * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: x!),
      home: RunWatchScreen(
          key: UniqueKey(), exam: e, gender: g, region: region, lang: lang, locationSource: src, voice: this, clock: () => Duration(seconds: sec),
          settings: settings, coachName: coachName, history: history, onShareRun: onShare, onCoachNameChanged: names.add,
          runTargets: targets, onRunTargetChanged: (k, x) => chosen.add((k, x))),
    ));
    await t.pump();
    _fix();
    await t.pump();
    await t.pump();
  }

  Future<void> start([String label = 'दौड़ शुरू करें']) async {
    await startRun(t, label);
  }

  /// Runs until [toMeters] at [speed] m/s (or until the watch stops).
  Future<void> run(double toMeters, double speed) async {
    while (meters < toMeters && state.tracker!.state == RunState.running) {
      sec++;
      meters += speed;
      _fix();
      await t.pump(const Duration(milliseconds: 1));
    }
    await t.pump();
    await t.pump();
  }

  RunWatchScreenState get state => t.state<RunWatchScreenState>(find.byType(RunWatchScreen));
  List<RunBandBox> get boxes => t.widgetList<RunBandBox>(find.byType(RunBandBox)).toList();
  List<String> get lit => [for (final b in boxes) if (b.lit) b.band.result];
  String get proj => t.widget<Text>(find.byKey(const ValueKey('rw_proj'))).data!;
  String plain(String key) => t.widget<Text>(find.byKey(ValueKey(key))).textSpan!.toPlainText();
}

List<String> texts(PStrings s, PetExam e, PetGender g) =>
    [for (final b in runBands(s, PetEngine.rules(e, g).run!)) '${b.limitText} → ${b.result}'];

/// Every text on the page (also below the fold) fits: no overflow, no cut line. The live window has no fold: nothing scrolls.
Future<void> expectFits(WidgetTester t, String what) async {
  for (var i = 0; i < 8; i++) {
    expect(t.takeException(), isNull, reason: what);
    for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
      expect(p.didExceedMaxLines, isFalse, reason: '$what: ${p.text.toPlainText()}');
      expect(p.text.toPlainText().contains('…') && !p.text.toPlainText().startsWith('GPS'), isFalse, reason: what);
    }
    if (what.startsWith('settings')) return; // a sheet above the page
    if (what.startsWith('live')) {
      expect(find.byType(Scrollable), findsNothing, reason: what);
      expect(find.byType(RunLiveView), findsOneWidget, reason: what);
      return;
    }
    await t.drag(pageList, const Offset(0, -250));
    await t.pump();
  }
  await t.drag(pageList, const Offset(0, 5000));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadFonts);

  test('box texts come from each exam\'s rule', () {
    expect(texts(hi, PetExam.sipahi, m), ['5:00 से कम → 50 अंक', '5:20 तक → 40 अंक', '5:40 तक → 30 अंक', '6:00 तक → 20 अंक', '6:00 से ज़्यादा → फ़ेल']);
    expect(texts(hi, PetExam.sipahi, f), ['4:00 से कम → 50 अंक', '4:20 तक → 40 अंक', '4:40 तक → 30 अंक', '5:00 तक → 20 अंक', '5:00 से ज़्यादा → फ़ेल']);
    expect(texts(hi, PetExam.agniveer, m), ['5:30 तक → 60 अंक', '5:45 तक → 48 अंक', '6:00 तक → 36 अंक', '6:15 तक → 24 अंक', '6:15 से ज़्यादा → फ़ेल']);
    expect(texts(hi, PetExam.daroga, m), ['6:30 तक → पास', '6:30 से ज़्यादा → फ़ेल']);
    expect(texts(hi, PetExam.homeguard, f), ['5:00 तक → पास', '5:00 से ज़्यादा → फ़ेल']);
    expect(texts(en, PetExam.sipahi, m).first, 'under 5:00 → 50 marks');
  });

  testWidgets('ready: distance, pass time and every target with its marks; the note about estimates is in the settings', (t) async {
    final r = Runner(t);
    await r.open(PetExam.sipahi, m);
    expect(find.text('1 मील · 6:00 तक पास'), findsOneWidget);
    List<String> tile(int sec) => [for (final x in t.widgetList<Text>(find.descendant(of: find.byKey(ValueKey('rw_target_$sec')), matching: find.byType(Text)))) x.data ?? x.textSpan!.toPlainText()];
    // full marks need less than five minutes
    expect([for (final s in [300, 320, 340, 360]) tile(s).join(' ')], ['<5:00 50 अंक', '5:20 40 अंक', '5:40 30 अंक', '6:00 20 अंक']);
    expect(find.text('अंक अनुमान हैं, GPS कुछ सेकंड आगे-पीछे हो सकता है'), findsNothing);
    await openSettings(t, feedback: true);
    expect(find.text('अंक अनुमान हैं, GPS कुछ सेकंड आगे-पीछे हो सकता है'), findsOneWidget);
  });

  testWidgets('pass/fail exams never mention marks, before, during and after the run', (t) async {
    for (final (e, g, sp) in [(PetExam.daroga, m, 4.0), (PetExam.sscgd, f, 3.0), (PetExam.homeguard, m, 4.2)]) {
      final r = Runner(t);
      await r.open(e, g, h: 2400);
      expect(find.textContaining('अंक'), findsNothing);
      await openSettings(t, feedback: true);
      expect(find.textContaining('अंक'), findsNothing);
      await closeSettings(t);
      await r.start();
      await r.run(500, sp);
      expect(r.plain('rw_proj_res'), 'फ़ेल'); // all three are too slow
      expect(r.proj, matches(r'^\d+:\d\d \(अनुमान\)$'));
      expect(r.state.cue, RunCue.faster);
      expect(find.textContaining('अंक'), findsNothing);
      await r.run(1700, sp);
      expect(find.text('दौड़ पूरी!'), findsOneWidget);
      expect(r.boxes.length, 2);
      expect(r.lit, ['फ़ेल']);
      expect(find.textContaining('अंक'), findsNothing);
      expect(r.said.where((x) => x.$3.contains('अंक')), isEmpty);
    }
  });

  testWidgets('marks and time follow the projection; the result lights its box', (t) async {
    final r = Runner(t);
    await r.open(PetExam.sipahi, m, h: 1200);
    await r.start();
    await r.run(80, 5.5);
    expect((r.plain('rw_proj_res'), r.proj), ('–/50', '(अनुमान)'));
    expect(t.widget<Text>(find.byKey(const ValueKey('rw_say'))).data, 'रफ़्तार नापी जा रही है'); // the coach's first line is over
    await r.run(300, 5.5); // 1609 m / 5.5 = 4:53
    expect(r.plain('rw_proj_res'), '50/50');

    await r.run(700, 5.1);
    expect((r.plain('rw_proj_res'), r.state.cue), ('40/50', RunCue.faster));
    await r.run(1000, 3.4);
    expect(r.plain('rw_proj_res'), 'फ़ेल');
    await r.run(1700, 5.6);
    final done = r.state.tracker!.targetTimeMs! / 1000;
    expect(r.lit, ['${PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, m).run!, done).marks} अंक']);
  });

  testWidgets('shown time and marks agree for every fraction of a second', (t) async {
    final r = Runner(t);
    await r.open(PetExam.sipahi, m);
    await r.start();
    final rule = PetEngine.rules(PetExam.sipahi, m).run!;
    var seen = 0;
    for (var i = 0; i < 280; i++) {
      await r.run(r.meters + 1, 4.55 + 0.45 * math.sin(i / 25));
      final shown = RegExp(r'(\d+):(\d\d)').firstMatch(r.proj);
      if (shown == null) continue;
      seen++;
      final sc = PetEngine.scoreEvent(rule, int.parse(shown[1]!) * 60 + int.parse(shown[2]!));
      expect(r.plain('rw_proj_res'), sc.passed ? '${sc.marks}/50' : 'फ़ेल');
    }
    expect(seen, greaterThan(200));
  });

  testWidgets('voice every 200 m: time and marks; none right before the finish; no separate kilometre line', (t) async {
    final r = Runner(t);
    await r.open(PetExam.sipahi, m);
    await r.start();
    await r.run(1700, 4.9); // 1609.344 / 4.9 = 328.4 s → 5:29
    final every = [for (final x in r.said) if (RegExp(r'^\d+ मीटर।').hasMatch(x.$3)) x.$3];
    expect(every.length, 7); // 200 … 1400; 1600 is 9 m before the line
    for (final (i, x) in every.indexed) {
      expect(x, matches('^${(i + 1) * 200} मीटर। .*पूरी दौड़ 5 मिनट 29 सेकंड( में)?, 30 अंक।'));
    }
    expect(r.said.map((x) => x.$3).where((x) => x.contains('किलोमीटर पूरा')), isEmpty);
    expect(r.said.last.$3, startsWith('दौड़ पूरी। समय 5 मिनट'));
  });

  testWidgets('voice for pass/fail exams, and in English', (t) async {
    var r = Runner(t);
    await r.open(PetExam.daroga, m);
    await r.start();
    await r.run(420, 4.5);
    expect(r.said.last.$3, '400 मीटर। 200 मीटर 44 सेकंड। पूरी दौड़ 5 मिनट 58 सेकंड, पास। लय ठीक है।');

    r = Runner(t);
    await r.open(PetExam.daroga, m);
    await r.start();
    await r.run(420, 4);
    final late = RegExp(r'^400 मीटर। 200 मीटर 50 सेकंड। पूरी दौड़ 6 मिनट (\d+) सेकंड, समय-सीमा से (\d+) सेकंड देर। हर 200 में 3 सेकंड कम, तो पास।$').firstMatch(r.said.last.$3)!;
    expect(int.parse(late[1]!) - 30, int.parse(late[2]!));

    r = Runner(t);
    await r.open(PetExam.sipahi, m, lang: 'en');
    await r.start('Start run');
    await r.run(420, 4.9);
    expect(r.said.last.$3, '400 metres. 200 metres in 41 seconds. Whole run 5 minutes 29 seconds, 30 marks. Cut 5 seconds per 200 for 50 marks.');
  });

  testWidgets('the 200 m line is skipped within 8 s of a pace-drop line', (t) async {
    var skipped = 0;
    // slow down at different points before the 800 m mark
    for (var from = 700; from <= 790; from += 10) {
      final r = Runner(t);
      await r.open(PetExam.sipahi, m);
      await r.start();
      await r.run(from.toDouble(), 5.6);
      await r.run(900, 3.8);
      final drops = [for (final x in r.said) if (x.$3.startsWith('रफ़्तार कम हुई')) x];
      final at800 = [for (final x in r.said) if (x.$3.startsWith('800 मीटर')) x];
      expect(drops, isNotEmpty);
      if (at800.isEmpty) {
        skipped++;
        expect(drops.any((d) => d.$2 <= 810 && d.$2 > 800 - 8 * 5.6), isTrue, reason: '$from ${r.said}');
      }
      expectGaps(r);
    }
    expect(skipped, greaterThan(0));
  });

  testWidgets('no line starts before the one before it is over (at least 8 s), whatever the pace does; no pace-drop line is lost', (t) async {
    final rnd = math.Random(5);
    var drops = 0;
    for (var i = 0; i < 6; i++) {
      final r = Runner(t);
      await r.open(i.isEven ? PetExam.sipahi : PetExam.sscgd, m);
      await r.start();
      while (r.state.tracker!.state == RunState.running) {
        await r.run(r.meters + 60 + rnd.nextInt(120), 3.0 + rnd.nextDouble() * 2.8);
      }
      expectGaps(r);
      drops += r.said.where((x) => x.$3.startsWith('रफ़्तार कम हुई')).length;
      // 5 km: every full kilometre is announced (by the 200 m line), or skipped only for a pace-drop or safety line
      for (final km in i.isOdd ? [1000, 2000, 3000, 4000] : const <int>[]) {
        final near = [for (final x in r.said) if (x.$2 > km - 60 && x.$2 < km + 40) x.$3];
        expect(near.any((x) => x.startsWith('$km मीटर।') || x.startsWith('रफ़्तार कम हुई') || x.startsWith('सीने')), isTrue, reason: '$km $near');
      }
    }
    expect(drops, greaterThan(0));
  });

  test('band table of every event comes from its rule', () {
    List<String> of(PetExam e, PetGender g, PetEvent ev) => [for (final b in runBands(hi, PetEngine.rules(e, g).rule(ev)!)) '${b.limitText} → ${b.result}'];
    expect(of(PetExam.sipahi, m, PetEvent.highJump),
        ['कम-से-कम 5 फ़ीट → 25 अंक', 'कम-से-कम 4 फ़ीट 8 इंच → 21 अंक', 'कम-से-कम 4 फ़ीट 4 इंच → 17 अंक', 'कम-से-कम 4 फ़ीट → 13 अंक', '4 फ़ीट से कम → फ़ेल']);
    expect(of(PetExam.sipahi, m, PetEvent.shotPut),
        [
          '20 फ़ीट से ज़्यादा → 25 अंक',
          '19 फ़ीट से ज़्यादा → 21 अंक',
          '18 फ़ीट से ज़्यादा → 17 अंक',
          '17 फ़ीट से ज़्यादा → 13 अंक',
          '16 से 17 फ़ीट तक → 9 अंक',
          '16 फ़ीट से कम → फ़ेल',
        ]);
    expect(of(PetExam.daroga, f, PetEvent.longJump), ['कम-से-कम 9 फ़ीट → पास', '9 फ़ीट से कम → फ़ेल']);
    expect(of(PetExam.agniveer, m, PetEvent.pullUps).last, '6 से कम → फ़ेल');
    // no pass mark there: 0 marks, not a fail
    expect(of(PetExam.homeguard, m, PetEvent.shotPut).last, '16 फ़ीट तक → 0 अंक');
    expect(of(PetExam.homeguard, m, PetEvent.shotPut)[1], '19 फ़ीट से ज़्यादा, 20 फ़ीट तक → 4 अंक');
  });

  testWidgets('ready: earphone line and "आवाज़ परखें"; off with the switch; never throws', (t) async {
    final button = find.byKey(const ValueKey('rw_voice_test'));
    final said = find.byKey(const ValueKey('rw_voice_said'));
    Future<Runner> open(PetExam e, PetGender g, {String lang = 'hi', String? speaks, bool broken = false}) async {
      final r = Runner(t)
        ..speaks = speaks
        ..broken = broken;
      await r.open(e, g, lang: lang, h: 1600);
      await openSettings(t, feedback: true);
      expect(said, findsNothing);
      await t.tap(button);
      await t.pump();
      await t.pump();
      expect(t.widget<Text>(said).data, r.said.single.$3); // shown, so it is seen even when muted
      expect(t.takeException(), isNull);
      return r;
    }

    for (final (e, g, text) in [
      (PetExam.sipahi, m, 'आवाज़ की जाँच। 400 मीटर। 200 मीटर 40 सेकंड। पूरी दौड़ 5 मिनट 20 सेकंड, 40 अंक। हर 200 में 4 सेकंड कम, तो 50 अंक।'),
      (PetExam.sipahi, f, 'आवाज़ की जाँच। 400 मीटर। 200 मीटर 52 सेकंड। पूरी दौड़ 4 मिनट 20 सेकंड, 40 अंक।'),
      (PetExam.agniveer, m, 'आवाज़ की जाँच। 400 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 30 सेकंड, 60 अंक। यही रफ़्तार बनाए रखें।'),
      (PetExam.daroga, m, 'आवाज़ की जाँच। 400 मीटर। 200 मीटर 48 सेकंड। पूरी दौड़ 6 मिनट 30 सेकंड, पास। यही रफ़्तार बनाए रखें।'),
    ]) {
      expect((await open(e, g)).said.single.$3, text);
    }
    // no Hindi voice on the phone: the spoken and the shown line are both English
    expect((await open(PetExam.sipahi, m, speaks: 'en')).said.single.$3, 'Voice check. 400 metres. 200 metres in 40 seconds. Whole run 5 minutes 20 seconds, 40 marks. Cut 4 seconds per 200 for 50 marks.');
    await open(PetExam.sipahi, m, broken: true);

    final r = await open(PetExam.sipahi, m);
    expect(find.text('आवाज़ सुनने के लिए ब्लूटूथ ईयरफ़ोन लगा लें'), findsOneWidget);
    expect(find.text('सड़क पर दौड़ें तो एक कान खुला रखें'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('rw_voice_switch')));
    await t.pump();
    await t.tap(button);
    await t.pump();
    expect(r.said.length, 1);
    expect(said, findsNothing);
    await t.tap(find.byKey(const ValueKey('rw_voice_switch')));
    await t.pump();
    await t.tap(button);
    await t.pump();
    expect(r.said.length, 2);
  });

  testWidgets('home: what the live feedback gives is one fold away in the settings', (t) async {
    t.view.physicalSize = const Size(320 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    for (final (lang, line, ear) in [
      ('hi', 'लाइव फ़ीडबैक में क्या मिलेगा', 'आवाज़ सुनने के लिए ब्लूटूथ ईयरफ़ोन लगा लें'),
      ('en', PStrings('en').t('rd_fb'), 'Use Bluetooth earphones to hear the voice'),
    ]) {
      await t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        theme: physicalTheme(),
        builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3), disableAnimations: true), child: x!),
        home: PhysicalHome(key: UniqueKey(), exam: PetExam.sipahi, gender: m, lang: lang, showAppBar: true, voice: Runner(t)),
      ));
      await t.pumpAndSettle();
      expect(find.text(ear), findsNothing);
      await openSettings(t);
      expect(find.text(line), findsOneWidget);
      expect(find.text(ear), findsNothing);
      await press(t, find.byKey(const ValueKey('rd_fb_row')));
      await t.pump();
      expect(find.text(ear), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  for (final lang in ['hi', 'en']) {
    for (final e in PetExam.values.where((e) => e != PetExam.ntpc)) {
      for (final g in PetGender.values) {
        testWidgets('320×640 @1.3 fits: ${e.id} ${g.id} $lang', (t) async {
          final r = Runner(t);
          await r.open(e, g, lang: lang, w: 320, h: 640, scale: 1.3);
          await expectFits(t, 'ready');
          await openSettings(t, feedback: true);
          await press(t, find.byKey(const ValueKey('rw_voice_test')));
          await t.pump();
          expect(find.byKey(const ValueKey('rw_voice_said')), findsOneWidget);
          await expectFits(t, 'settings, voice tested');
          await closeSettings(t);
          await r.start(PStrings(lang).t('start_run'));
          await expectFits(t, 'live, no projection');
          await r.run(300, 5.2);
          expect(r.proj, matches(r'\d:\d\d'));
          await expectFits(t, 'live');
          await r.run(700, 2.4);
          await expectFits(t, 'live, slow');
          await r.run(5100, 4.2);
          expect(r.lit.length, 1);
          await expectFits(t, 'done');
        });
      }
    }
  }

  testWidgets('other phone widths and text sizes fit too (five boxes in a row are tightest in the result)', (t) async {
    for (final w in [340.0, 360.0, 393.0, 412.0]) {
      for (final sc in [1.0, 1.15, 1.3]) {
        final r = Runner(t);
        await r.open(PetExam.sipahi, m, w: w, scale: sc);
        await expectFits(t, 'ready $w $sc');
        await r.start();
        await r.run(300, 4.7);
        await expectFits(t, 'live $w $sc');
        await r.run(1700, 4.7);
        await expectFits(t, 'done $w $sc');
      }
    }
  });

  // ---- निदेशक के लिए चित्र (केवल --update-goldens पर बनते हैं) ----
  testWidgets('चित्र 7', (t) async {
    Future<void> shot(String n) => golden(find.byType(MaterialApp), n);
    var r = Runner(t);
    await r.open(PetExam.sipahi, m);
    await shot('physical_7a_ghadi_taiyar');
    await r.start();
    await r.run(930, 4.92);
    await shot('physical_7b_ghadi_live');
    await r.run(1700, 4.92);
    await shot('x_done');
    r = Runner(t);
    await r.open(PetExam.daroga, m);
    await shot('physical_7c_ghadi_daroga');
    await r.start();
    await r.run(500, 4.0);
    await shot('x_live_fail');
    r = Runner(t);
    await r.open(PetExam.sipahi, m, w: 320, h: 640, scale: 1.3);
    await shot('physical_7d_ghadi_320');
    await r.start();
    await r.run(500, 4.92);
    await shot('x_live_320');
    t.view.physicalSize = const Size(360 * 3, 800 * 3);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: x!),
      home: PhysicalHome(
        exam: PetExam.sipahi,
        gender: m,
        lang: 'hi',
        showAppBar: true,
        now: DateTime(2026, 11, 23),
        petHistory: [
          PetTestEntry(
              date: DateTime(2026, 11, 21), exam: PetExam.sipahi, gender: m, results: PetResults(runSeconds: 328, highJumpInches: 52, shotPutInches: 18 * 12)),
        ],
      ),
    ));
    await t.pumpAndSettle();
    await shot('physical_7e_home_line');
  });
}

/// Every line starts only when the one before it is over by the estimate, and at least 8 s after it (the finish line may cut in).
void expectGaps(Runner r, [String lang = 'hi']) {
  for (var i = 1; i < r.said.length; i++) {
    if (r.said[i].$3.contains(lang == 'en' ? 'Run complete' : 'दौड़ पूरी।')) continue;
    // chest pain does not wait behind the numbers
    if (r.said[i].$3 == PStrings(lang).t('v_safety')) continue;
    expect((r.said[i].$1 - r.said[i - 1].$1) * 1000, greaterThanOrEqualTo(math.max(8000, speechMs(r.said[i - 1].$3, lang))), reason: '${r.said}');
  }
}
