// वाहन की चाल: सवारी दौड़ नहीं गिनी जाती, और असली दौड़ पर यह चेतावनी कभी नहीं आती।
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/format.dart';
import 'package:oprep_physical/src/run_coach.dart';
import 'package:oprep_physical/src/screens/band_boxes.dart';
import 'package:oprep_physical/src/screens/home_widgets.dart' show RunShareButton;
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'support.dart';

const _hi = PStrings('hi'), _m = PetGender.male;

/// Runs [speed] (m/s at each second) on a straight line with a GPS error of [noise] metres (1 sigma).
({RunTracker t, List<RunEvent> events, int? flaggedAt}) _sim(double Function(int sec) speed, {double target = 1609.344, double noise = 0, int seed = 1, int maxSec = 900}) {
  var now = Duration.zero, d = 0.0;
  int? at;
  final rnd = math.Random(seed), events = <RunEvent>[];
  double error() => noise * math.sqrt(-2 * math.log(1 - rnd.nextDouble())) * math.cos(2 * math.pi * rnd.nextDouble());
  final t = RunTracker(
    targetMeters: target,
    checkpointMeters: 200,
    clock: () => now,
    grade: (s) => s < 300 ? 2 : 1,
    onEvent: (e) {
      events.add(e);
      if (e is VehicleEvent) at = now.inSeconds;
    },
  )..start();
  for (var s = 0; s <= maxSec && t.state == RunState.running; s++) {
    now = Duration(seconds: s);
    if (s > 0) d += speed(s);
    t.addFix(RunFix(lat: 25 + (d + error()) / 111195.0802, lon: 87 + error() / 100800, accuracy: 4));
  }
  return (t: t, events: events, flaggedAt: at);
}

RunSession _run(int day, int sec, {bool vehicle = false}) => RunSession(
    startedAt: DateTime(2026, 12, day), exam: PetExam.sipahi, gender: _m, targetMeters: 1609.344, distanceMeters: 1609.344, elapsedMs: sec * 1000, targetTimeMs: sec * 1000, reachedTarget: true, vehicle: vehicle);

class _Source implements RunLocationSource {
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

class _Voice implements RunVoice {
  final said = <String>[];
  @override
  Future<String> init(String lang) async => lang;
  @override
  Future<void> speak(String text) async => said.add(text);
  @override
  Future<void> stop() async {}
}

void main() {
  setUpAll(loadFonts);
  tearDown(() {
    Duo.light = Duo.simple = false;
  });

  group('असली दौड़', () {
    void never(String what, double Function(int) speed, {double target = 1609.344}) {
      for (final (noise, seeds) in [(0.0, 1), (1.0, 40), (2.0, 40)]) {
        for (var seed = 0; seed < seeds; seed++) {
          final r = _sim(speed, target: target, noise: noise, seed: seed);
          expect(r.t.vehicle, isFalse, reason: '$what, noise $noise, seed $seed');
          expect(r.t.state, RunState.finished);
        }
      }
    }

    test('steady 5.3 m/s', () => never('steady', (_) => 5.3));
    test('a strong runner, last 200 m at 6.8 m/s', () => never('kick', (s) => s * 5.6 < 1400 ? 5.6 : 6.8));
    test('a 100 m sprint at 9 m/s, at the start or in the middle', () {
      never('start', (s) => s <= 11 ? 9 : 5.3);
      never('middle', (s) => s > 100 && s <= 111 ? 9 : 5.6);
    });
    test('800 m in 2:10', () => never('800', (_) => 800 / 130, target: 800));

    test('GPS: a 10 s burst, one far jump that stays, and a jump after a gap', () {
      expect(_sim((s) => s > 100 && s <= 110 ? 9.8 : 5.6).t.vehicle, isFalse);
      expect(_sim((s) => s > 100 && s <= 110 ? 14 : 5.6).t.vehicle, isFalse);
      expect(_sim((s) => s == 100 ? 400 : 5.6).t.vehicle, isFalse);
      var now = Duration.zero;
      final t = RunTracker(targetMeters: 1600, clock: () => now)..start();
      for (final (sec, m) in [(0, 0.0), (1, 5.0), (60, 800.0), (61, 805.0), (62, 810.0), (63, 815.0)]) {
        now = Duration(seconds: sec);
        t.addFix(RunFix(lat: 25 + m / 111195.0802, lon: 87, accuracy: 4));
      }
      expect(t.vehicle, isFalse);
    });
  });

  group('सवारी', () {
    test('8 m/s for 60 s inside a run flags once; no pace or 200 m events after it', () {
      final r = _sim((s) => s > 60 && s <= 120 ? 8 : 5.3);
      expect(r.flaggedAt, inInclusiveRange(85, 110));
      expect(r.events.whereType<VehicleEvent>().length, 1);
      final after = r.events.skipWhile((e) => e is! VehicleEvent).skip(1);
      expect(after.where((e) => e is PaceDropEvent || e is CheckpointEvent), isEmpty);
      expect(r.t.vehicle, isTrue, reason: 'stays after slowing down');
    });

    test('25, 30 and 45 km/h, with noise', () {
      for (final (kmh, within) in [(25, 125), (30, 50), (45, 60)]) {
        for (var seed = 0; seed < 20; seed++) {
          expect(_sim((_) => kmh / 3.6, noise: 1.5, seed: seed, target: 1600).flaggedAt, inInclusiveRange(40, within), reason: '$kmh km/h, seed $seed');
        }
      }
    });
  });

  test('the coach says it once and then nothing, not even a result', () {
    for (final from in [0, 215]) {
      // from 215 s: the finish comes soon after the flag
      var now = Duration.zero;
      final said = <String>[];
      final rule = PetEngine.rules(PetExam.sipahi, _m).run!;
      late RunCoach coach;
      final t = RunTracker(targetMeters: rule.distanceMeters!, checkpointMeters: 200, clock: () => now, onEvent: (e) => coach.onEvent(e));
      coach = RunCoach(rule: rule, tracker: t, lang: 'hi', speak: said.add);
      t.start();
      coach.start();
      var d = 0.0;
      for (var s = 0; t.state == RunState.running; s++) {
        now = Duration(seconds: s);
        if (s > 0) d += s > from ? 8 : 5.3;
        t.addFix(RunFix(lat: 25 + d / 111195.0802, lon: 87, accuracy: 4));
        coach.tick();
      }
      expect(t.vehicle, isTrue);
      expect(said.where((x) => x == _hi.t('v_vehicle')).length, 1);
      expect(said.last, _hi.t('v_vehicle'));
    }
  });

  test('JSON: the flag survives, an old run has none, a real run writes none', () {
    RunSession again(RunSession r) => RunSession.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
    expect(again(_run(1, 200, vehicle: true)).vehicle, isTrue);
    expect(_run(1, 200).toJson().containsKey('vehicle'), isFalse);
    expect(again(_run(1, 200)).vehicle, isFalse);
    final s = _sim((_) => 8).t.toSession(startedAt: DateTime(2026, 12), exam: PetExam.sipahi, gender: _m, marks: 50, passed: true);
    expect((s.vehicle, s.marks, s.passed), (true, null, null));
  });

  test('bests and the log (charts, report) ignore it', () {
    final runs = [_run(1, 330), _run(2, 200, vehicle: true), _run(3, 340)];
    expect(bestExamTimeMs(runs, PetExam.sipahi, _m, 1609.344), 330000);
    final log = PhysicalLog(exam: PetExam.sipahi, gender: _m, runs: runs);
    expect(log.bestRun, 330);
    expect([for (final x in log.samples(PetEvent.run)) x.value], [330, 340]);
  });

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Widget app(Widget home) => MaterialApp(debugShowCheckedModeBanner: false, theme: physicalTheme(), home: home);

  for (final theme in ['dark', 'light', 'white']) {
    for (final sun in [true, false]) {
      testWidgets('screens: live, done, saved ($theme, sun $sun)', (t) async {
        phone(t);
        Duo.light = theme != 'dark';
        Duo.simple = theme == 'white';
        final src = _Source(), voice = _Voice(), coins = <String>[], records = <PhysicalRecord>[];
        var now = Duration.zero;
        RunSession? saved;
        await t.pumpWidget(app(RunWatchScreen(
          exam: PetExam.sipahi,
          gender: _m,
          lang: 'hi',
          locationSource: src,
          voice: voice,
          settings: RunSettings(sun: sun),
          clock: () => now,
          history: [_run(1, 330)],
          onShareRun: (_) {},
          onSaved: (r) => saved = r,
          onCoins: (_, x) => coins.add(x),
          onRecord: records.add,
        )));
        await t.pump();
        void fix(int s) {
          now = Duration(seconds: s);
          final a = s * 8 / 64;
          src.ctl.add(RunFix(lat: 25.6 + 64 * math.sin(a) / 111195.0802, lon: 87.9 + 64 * math.cos(a) / 100280, accuracy: 4));
        }

        fix(0);
        await t.pump();
        await t.pump();
        await startRun(t, 'दौड़ शुरू करें');
        final tracker = t.state<RunWatchScreenState>(find.byType(RunWatchScreen)).tracker!;
        for (var s = 1; tracker.state == RunState.running; s++) {
          fix(s);
          await t.pump(const Duration(milliseconds: 1));
          if (s == 100) {
            expect(find.text(_hi.t('rw_vehicle')), findsOneWidget);
            expect(t.widget<Text>(find.byKey(const ValueKey('rw_proj'))).data, '(अनुमान)', reason: 'no time, no marks');
            expect(t.widget<Text>(find.byKey(const ValueKey('rw_proj_res'))).textSpan!.toPlainText(), '–/50');
            expect(find.byKey(const ValueKey('rw_cue_none')), findsOneWidget);
            await golden(find.byType(MaterialApp), 'vehicle_live_${theme}_$sun');
          }
        }
        await t.pump();
        await t.pump();
        expect(find.byKey(const ValueKey('rw_done_vehicle')), findsOneWidget);
        expect(find.textContaining('अंक'), findsNothing);
        expect(find.byType(RunBandBoxes), findsNothing);
        expect(find.byType(RunShareButton), findsNothing);
        await golden(find.byType(MaterialApp), 'vehicle_done_${theme}_$sun');
        await t.tap(find.text('सहेजें'));
        await t.pump();
        expect((saved!.vehicle, saved!.marks), (true, null));
        expect(coins, isEmpty);
        expect(records, isEmpty);
        expect(voice.said.last, _hi.t('v_vehicle'));
        await t.pump(const Duration(seconds: 100));
        expect(voice.said.last, _hi.t('v_vehicle'), reason: 'no stretching reminder');
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('history: label, no marks, not the best; its page has no share button', (t) async {
    phone(t);
    await t.pumpWidget(app(RunHistoryScreen(runs: [_run(1, 330), _run(2, 200, vehicle: true)], exam: PetExam.sipahi, gender: _m, lang: 'hi', onShareRun: (_) {})));
    expect(find.text('वाहन की चाल: गिनी नहीं गई'), findsOneWidget);
    expect(find.textContaining('अंक'), findsOneWidget);
    expect(find.text(fmtClockMs(330000)), findsNWidgets(2));
    await golden(find.byType(MaterialApp), 'vehicle_history');
    await t.tap(find.text('वाहन की चाल: गिनी नहीं गई'));
    await t.pumpAndSettle();
    expect(find.text('वाहन की चाल: गिनी नहीं गई'), findsOneWidget);
    expect(find.byType(RunShareButton), findsNothing);
  });
}
