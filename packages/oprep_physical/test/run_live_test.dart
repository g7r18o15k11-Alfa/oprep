// दौड़ के समय की खिड़की: ऊपर बनता रास्ता, नीचे संख्याएँ; कुछ स्क्रोल नहीं, कोई अक्षर कटे नहीं।
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/run_cue.dart';
import 'package:oprep_physical/src/widgets/watch_ui.dart';
import 'package:oprep_physical/src/screens/run_live_view.dart';
import 'package:oprep_physical/src/widgets/route_map.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'support.dart';

const hi = PStrings('hi');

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

/// A winding village loop, sampled so that one step is one metre.
final List<Offset> _loop = () {
  Offset at(double a) {
    final r = 118 + 26 * math.sin(2 * a + .6) + 13 * math.sin(3 * a) + 6 * math.cos(5 * a);
    return Offset(1.3 * r * math.cos(a), r * math.sin(a));
  }

  final out = [at(-2.2)];
  for (var a = -2.2; out.length < 6000; a += .0005) {
    final p = at(a);
    if ((p - out.last).distance >= 1) out.add(p);
  }
  return out;
}();

class _Run {
  _Run(this.t);
  final WidgetTester t;
  final src = _Source();
  int sec = 0;
  double meters = 0;

  /// Handed back to the host.
  RunSettings? settings;

  void fix() {
    final p = _loop[meters.round()];
    src.ctl.add(RunFix(lat: 25.6 + p.dy / 111195.0802, lon: 87.9 + p.dx / (111195.0802 * math.cos(25.6 * math.pi / 180)), accuracy: 4));
  }

  Future<void> open(PetExam e, PetGender g, {double w = 360, double h = 800, double scale = 1, bool still = true, String lang = 'hi', RunSettings set = const RunSettings(sun: false)}) async {
    t.view.physicalSize = Size(w * 3, h * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: still), child: x!),
      home: RunWatchScreen(
          key: UniqueKey(), exam: e, gender: g, lang: lang, locationSource: src, voice: const SilentRunVoice(), settings: set, onSettingsChanged: (x) => settings = x, clock: () => Duration(seconds: sec)),
    ));
    await t.pump();
    fix();
    await t.pump();
    await t.pump();
    await startRun(t, PStrings(lang).t('start_run'));
  }

  Future<void> run(double to, double speed) async {
    while (meters < to && tracker.state == RunState.running) {
      sec++;
      meters += speed;
      fix();
      await t.pump(const Duration(milliseconds: 1));
    }
    await t.pump();
    await t.pump();
  }

  RunTracker get tracker => t.state<RunWatchScreenState>(find.byType(RunWatchScreen)).tracker!;
}

Finder _key(String k) => find.byKey(ValueKey(k));
/// The live window: nothing scrolls, everything is inside the screen, no text is cut, the essentials are there.
void _expectLive(WidgetTester t, String what, {required bool projected, bool paused = false}) {
  expect(t.takeException(), isNull, reason: what);
  expect(find.byType(Scrollable), findsNothing, reason: what);
  final screen = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  for (final e in find.byType(RichText).evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    final text = p.text.toPlainText();
    expect(p.didExceedMaxLines, isFalse, reason: '$what: $text');
    expect(text.contains('…'), isFalse, reason: '$what: $text');
    final r = MatrixUtils.transformRect(p.getTransformTo(null), Offset.zero & p.size);
    expect(screen.inflate(.5).contains(r.topLeft / t.view.devicePixelRatio) && screen.inflate(.5).contains(r.bottomRight / t.view.devicePixelRatio), isTrue,
        reason: '$what: $text $r');
  }
  for (final k in ['rw_exam', 'rw_gps', 'rw_voice', 'rw_watch', 'rw_say', 'rw_marks', 'rw_proj_res', 'rw_left', 'rw_bar', 'rw_laps_row']) {
    expect(_key(k), findsOneWidget, reason: '$what: $k');
  }
  // every mark on the screen says that it is an estimate
  expect(t.widget<Text>(_key('rw_proj')).data, matches(projected ? r'^(\d+:)?\d+:\d\d \((अनुमान|estimate)\)$' : r'^\((अनुमान|estimate)\)$'), reason: what);
  expect(find.byType(RouteMap), findsNothing, reason: 'the map is on the result page');
  // the watch is the biggest thing
  final watch = t.getRect(_key('rw_watch')), body = t.getRect(find.byType(RunLiveView));
  expect(watch.height / body.height, greaterThan(.36), reason: what);
  for (final k in ['rw_pause', 'rw_stop', 'rw_reset']) {
    final b = t.getRect(find.descendant(of: _key(k), matching: find.byType(Container)).first);
    expect(b.height, 48, reason: '$what: $k');
    expect(b.top, greaterThan(watch.bottom));
    expect(b.bottom, lessThanOrEqualTo(screen.bottom));
  }
  expect(find.text(hi.t(paused ? 'resume' : 'pause')), findsOneWidget, reason: what);
}

Future<void> _pumpMap(WidgetTester t, List<List<double>> route, {List<double>? meters}) => t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 640), disableAnimations: true),
        child: Center(child: SizedBox(width: 360, height: 320, child: RouteMap(route: route, meters: meters, s: hi))),
      ),
    ));

void main() {
  setUpAll(loadFonts);
  tearDown(() {
    Duo.light = Duo.simple = false;
  });

  group('RouteShape / RouteFit', () {
    test('a straight 450 m has 4 marks, at 100, 200, 300, 400', () {
      final s = RouteShape.of([for (var y = 0; y <= 450; y += 9) [0.0, y.toDouble()]]);
      expect([for (final k in s.ticks) k.meters], [100, 200, 300, 400]);
      for (final k in s.ticks) {
        expect(k.x, 0);
        expect(k.y, closeTo(k.meters, 1e-6));
        expect((k.dx, k.dy), (0, 1));
      }
      expect([for (final k in s.ticks) k.major], [false, false, false, true]);
      expect(s.heading, const Offset(0, 1));
    });

    test('several marks inside one long segment, and one exactly on the last point', () {
      final s = RouteShape.of([[0, 0], [300, 0]]);
      expect([for (final k in s.ticks) (k.meters, k.x.round())], [(100, 100), (200, 200), (300, 300)]);
    });

    test('north is up; a short or straight path keeps the minimum span and stays inside', () {
      const area = Rect.fromLTWH(20, 40, 300, 200);
      final short = RouteFit(RouteShape.of([[0, 0], [0, 12]]), area);
      expect((short.spanX, short.spanY), (RouteFit.minSpan, RouteFit.minSpan));
      expect(short.scale, closeTo(200 / RouteFit.minSpan, 1e-9));
      expect(short.map(0, 12).dy, lessThan(short.map(0, 0).dy));
      final long = RouteFit(RouteShape.of([[0, 0], [1000, 0]]), area);
      expect(long.spanY, RouteFit.minSpan);
      expect(long.map(0, 0), const Offset(20, 140));
      expect(long.map(1000, 0).dx, closeTo(320, 1e-9));
    });

    test('marks follow the distance of the run: a stretch walked while paused is a gap and adds nothing', () {
      var now = Duration.zero;
      final tr = RunTracker(targetMeters: 1000, clock: () => now)..start();
      void at(double m) => tr.addFix(RunFix(lat: 25 + m / 111195.0802, lon: 87, accuracy: 4));
      for (var i = 0; i <= 30; i++) {
        now = Duration(seconds: i);
        at(i * 5);
      }
      tr
        ..pause()
        ..resume();
      for (var i = 0; i <= 30; i++) {
        now = Duration(seconds: 40 + i);
        at(450 + i * 5);
      }
      expect(tr.routeMeters.length, tr.route.length);
      final s = RouteShape.of(tr.route, meters: tr.routeMeters);
      expect(s.gaps.length, 1);
      expect([for (final k in s.ticks) (k.meters, k.y.round())], [(100, 100), (200, 500), (300, 600)]);
    });

    test('marks stay right when the tracker thins out a very long route', () {
      var now = Duration.zero;
      final tr = RunTracker(targetMeters: 20000, clock: () => now)..start();
      for (var i = 0; i <= 3200; i++) {
        now = Duration(seconds: i);
        tr.addFix(RunFix(lat: 25 + i * 4 / 111195.0802, lon: 87, accuracy: 4));
      }
      expect(tr.route.length, lessThan(3000));
      expect(tr.routeMeters.length, tr.route.length);
      final s = RouteShape.of(tr.route, meters: tr.routeMeters);
      expect(s.gaps, isEmpty);
      expect(s.ticks.length, 128);
      expect(s.ticks.last.y, closeTo(12800, 1));
    });

    test('scale bar is a round length that fits', () {
      for (final (max, m) in [(9.0, 5.0), (10.0, 10.0), (47.0, 20.0), (130.0, 100.0), (999.0, 500.0), (2300.0, 2000.0)]) {
        expect(scaleBarMeters(max), m);
      }
    });
  });

  group('RouteMap', () {
    testWidgets('no route, one point, no movement: the hint', (t) async {
      for (final r in <List<List<double>>>[[], [[0, 0]], [[0, 0], [0, 0]]]) {
        await _pumpMap(t, r);
        expect(find.text('GPS से रास्ता यहाँ बनेगा'), findsOneWidget);
        expect(t.takeException(), isNull);
      }
      await _pumpMap(t, [[0, 0], [0, 12]]);
      expect(find.text('GPS से रास्ता यहाँ बनेगा'), findsNothing);
    });

    testWidgets('3000 points paint; the shape is built once per new point, also when the same list grows', (t) async {
      final r = [for (var i = 0; i < 3000; i++) [_loop[i].dx, _loop[i].dy]];
      await _pumpMap(t, r);
      expect(t.takeException(), isNull);
      final st = t.state<RouteMapState>(find.byType(RouteMap));
      final first = st.shape;
      expect(first.ticks.length, (first.length / 100).floor());
      expect(first.ticks.length, greaterThan(28));
      await _pumpMap(t, r);
      expect(st.shape, same(first));
      r.add([_loop[3000].dx, _loop[3000].dy]);
      await _pumpMap(t, r);
      expect(st.shape, isNot(same(first)));
      expect(t.takeException(), isNull);
    });

  });

  for (final theme in ['dark', 'light', 'white']) {
    for (final (w, h, scale) in [(320.0, 640.0, 1.3), (360.0, 640.0, 1.0), (360.0, 800.0, 1.0), (360.0, 800.0, 1.3), (412.0, 915.0, 1.0)]) {
      testWidgets('live fits without scrolling: ${w.round()}×${h.round()} @$scale $theme', (t) async {
        Duo.light = theme != 'dark';
        Duo.simple = theme == 'white';
        for (final (i, (e, g)) in [
          (PetExam.sipahi, PetGender.male),
          (PetExam.daroga, PetGender.female),
          (PetExam.sscgd, PetGender.male),
          (PetExam.homeguard, PetGender.female),
        ].indexed) {
          for (final sun in [false, true]) {
            final look = WatchLook.values[(i + (sun ? 1 : 0)) % 4];
            final what = '${e.id} ${g.id} sun=$sun ${look.name}';
            final r = _Run(t);
            await r.open(e, g, w: w, h: h, scale: scale, set: RunSettings(sun: sun, look: look));
            _expectLive(t, '$what start', projected: false);
            await r.run(620, 4.7);
            _expectLive(t, '$what 620 m', projected: true);
            await t.tap(find.text('रोकें'));
            await t.pump();
            _expectLive(t, '$what paused', projected: true, paused: true);
            expect(_key('rw_paused'), findsOneWidget);
            await t.tap(find.text('फिर चलाएँ'));
            await t.pump();
            expect(_key('rw_paused'), findsNothing);
            await r.run(math.min(790, r.tracker.targetMeters - 40), .6); // too slow: fail, also for 800 m
            _expectLive(t, '$what slow', projected: true);
            expect(t.widget<Text>(_key('rw_proj_res')).textSpan!.toPlainText(), 'फ़ेल');
          }
        }
      });
    }
  }

  testWidgets('split screen: the bars go first, the watch, marks, voice and buttons stay', (t) async {
    final r = _Run(t);
    await r.open(PetExam.sipahi, PetGender.male, w: 320, h: 640, scale: 1.3);
    await r.run(500, 4.7);
    for (final (h, bars) in [(560.0, true), (480.0, true), (420.0, false), (360.0, false)]) {
      t.view.physicalSize = Size(320 * 3, h * 3);
      await t.pump();
      expect(t.takeException(), isNull, reason: '$h');
      for (final k in ['rw_watch', 'rw_marks', 'rw_voice', 'rw_say', 'rw_exam', 'rw_dist', 'rw_goal', 'rw_pause', 'rw_stop', 'rw_reset']) {
        expect(_key(k), findsOneWidget, reason: '$h $k');
      }
      expect(_key('rw_laps_row'), bars ? findsOneWidget : findsNothing, reason: '$h');
    }
  });

  testWidgets('buttons: blue pause, green resume, red stop, in every theme', (t) async {
    for (final light in [false, true]) {
      Duo.light = light;
      final r = _Run(t);
      await r.open(PetExam.sipahi, PetGender.male);
      await r.run(300, 4.7);
      ActTone tone(String k) => t.widget<ActionBtn>(_key(k)).tone;
      expect((tone('rw_pause'), tone('rw_stop')), (ActTone.blue, ActTone.red));
      await t.tap(_key('rw_pause'));
      await t.pump();
      expect((tone('rw_pause'), t.widget<ActionBtn>(_key('rw_pause')).label), (ActTone.green, 'फिर चलाएँ'));
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('"धूप" is the usual look: white paper, ink at least 7:1, coloured cues; the setting is handed back', (t) async {
    double ratio(Color a, Color b) => (math.max(a.computeLuminance(), b.computeLuminance()) + .05) / (math.min(a.computeLuminance(), b.computeLuminance()) + .05);
    expect(const RunSettings().sun, isTrue);
    for (final theme in ['dark', 'light', 'white']) {
      Duo.light = theme != 'dark';
      Duo.simple = theme == 'white';
      final r = _Run(t);
      await r.open(PetExam.sipahi, PetGender.male, set: const RunSettings());
      await r.run(500, 4.7);
      final paper = t.widget<ColoredBox>(find.descendant(of: find.byType(RunLiveView), matching: find.byType(ColoredBox)).first).color;
      expect(paper, const Color(0xFFFFFFFF));
      // exam, distance and target stand on their own dark strip
      for (final k in ['rw_exam', 'rw_dist', 'rw_goal']) {
        expect(ratio(t.widget<Text>(_key(k)).style!.color!, const Color(0xFF2F49A8)), greaterThan(5), reason: '$theme $k');
      }
      for (final k in ['rw_say', 'rw_left']) {
        expect(ratio(t.widget<Text>(_key(k)).style!.color!, paper), greaterThan(7), reason: '$theme $k');
      }
      const ink = RunInk(true);
      for (final c in [ink.text, ink.soft, ink.good, ink.warn, ink.bad]) {
        expect(ratio(c, paper), greaterThan(6), reason: '$c');
      }
      // not colourless: the cue tile and the edge keep the colour of the cue
      expect(_key('rw_cue_faster'), findsOneWidget);
      final edge = t.widget<CustomPaint>(_key('rw_edge')).painter! as CueEdge;
      expect((edge.cue, edge.paper), (RunCue.faster, true));
    }
    Duo.light = Duo.simple = false;
    final r = _Run(t);
    await r.open(PetExam.sipahi, PetGender.male);
    await r.run(300, 4.7);
    expect((t.widget<CustomPaint>(_key('rw_edge')).painter! as CueEdge).paper, isFalse);
  });

  testWidgets('back does not leave a running watch; the result shows the whole route in the same map', (t) async {
    final r = _Run(t);
    await r.open(PetExam.sipahi, PetGender.male, h: 1800);
    await r.run(500, 4.9);
    expect(t.widget<PopScope>(find.byType(PopScope).first).canPop, isFalse);
    await r.run(1700, 4.9);
    expect(find.text('दौड़ पूरी!'), findsOneWidget);
    final map = t.state<RouteMapState>(find.byType(RouteMap));
    expect([for (final k in map.shape.ticks) k.meters], [for (var m = 100; m <= 1600; m += 100) m]);
    expect(map.shape.length, closeTo(1609.344, .01));
    expect(t.getSize(find.byType(RouteMap)).height, 320);
  });

  testWidgets('finished before moving: no promise of a route', (t) async {
    final r = _Run(t);
    await r.open(PetExam.sipahi, PetGender.male, h: 1200);
    await t.tap(find.text('ख़त्म करें'));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: _key('rw_stop_ask'), matching: find.text('ख़त्म करें')));
    await t.pumpAndSettle();
    expect(find.text('इस दौड़ में रास्ता नहीं बना'), findsOneWidget);
    expect(find.text('GPS से रास्ता यहाँ बनेगा'), findsNothing);
  });
}
