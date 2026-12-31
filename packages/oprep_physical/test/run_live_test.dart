// दौड़ के समय की खिड़की: ऊपर बनता रास्ता, नीचे संख्याएँ; कुछ स्क्रोल नहीं, कोई अक्षर कटे नहीं।
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/run_live_view.dart';
import 'package:oprep_physical/src/screens/home_widgets.dart' show PSlab;
import 'package:oprep_physical/src/theme.dart' show PC, PTag;
import 'package:oprep_physical/src/widgets/route_map.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, G, OpBtn, OnPage;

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

  void fix() {
    final p = _loop[meters.round()];
    src.ctl.add(RunFix(lat: 25.6 + p.dy / 111195.0802, lon: 87.9 + p.dx / (111195.0802 * math.cos(25.6 * math.pi / 180)), accuracy: 4));
  }

  Future<void> open(PetExam e, PetGender g, {double w = 360, double h = 800, double scale = 1, bool still = true, String lang = 'hi'}) async {
    t.view.physicalSize = Size(w * 3, h * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: still), child: x!),
      home: RunWatchScreen(
          key: UniqueKey(), exam: e, gender: g, lang: lang, locationSource: src, voice: const SilentRunVoice(), clock: () => Duration(seconds: sec)),
    ));
    await t.pump();
    fix();
    await t.pump();
    await t.pump();
    await t.tap(find.text(PStrings(lang).t('start_run')));
    await t.pump();
    await t.pump();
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
String _plain(WidgetTester t, String k) {
  final w = t.widget<Text>(_key(k));
  return w.data ?? w.textSpan!.toPlainText();
}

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
  for (final k in ['rw_exam', 'rw_clock', if (projected) ...['rw_proj', 'rw_proj_res'] else 'rw_proj_wait']) {
    expect(_key(k), findsOneWidget, reason: '$what: $k');
  }
  if (projected) expect(_plain(t, 'rw_proj_res'), endsWith('(अनुमान)'));
  final map = t.getRect(find.byType(RouteMap)), body = t.getRect(find.byType(RunLiveView));
  if (!RunLiveView.sun) expect(map.height / body.height, inInclusiveRange(.28, .46), reason: what);
  // the clock is the biggest thing below the map
  final clock = t.getRect(_key('rw_clock'));
  expect(clock.height, greaterThanOrEqualTo(60), reason: what);
  if (projected) expect(clock.height, greaterThan(t.getRect(_key('rw_proj')).height), reason: what);
  for (final label in [hi.t(paused ? 'resume' : 'pause'), hi.t('stop')]) {
    final b = t.getRect(find.widgetWithText(OpBtn, label));
    expect(b.height, inInclusiveRange(40, 48), reason: '$what: $label');
    expect(b.top, greaterThan(clock.bottom));
    expect(b.bottom, lessThanOrEqualTo(screen.bottom));
  }
}

Future<void> _pumpMap(WidgetTester t, List<List<double>> route, {bool live = false, bool still = true, List<double>? meters}) => t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 640), disableAnimations: still),
        child: Center(child: SizedBox(width: 360, height: 320, child: RouteMap(route: route, meters: meters, s: hi, live: live))),
      ),
    ));

void main() {
  setUpAll(loadFonts);
  setUp(() => RunLiveView.sun = false);
  tearDown(() {
    RunLiveView.sun = false;
    Duo.light = false;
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
        await _pumpMap(t, r, live: true, still: false);
        expect(find.text('GPS से रास्ता यहाँ बनेगा'), findsOneWidget);
        expect(t.state<RouteMapState>(find.byType(RouteMap)).pulsing, isFalse);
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

    testWidgets('the dot pulses only live, and not when animations are off', (t) async {
      final r = [[0.0, 0.0], [0.0, 60.0]];
      await _pumpMap(t, r, live: true, still: false);
      final st = t.state<RouteMapState>(find.byType(RouteMap));
      expect(st.pulsing, isTrue);
      await t.pump(const Duration(milliseconds: 700));
      expect(t.takeException(), isNull);
      await _pumpMap(t, r, live: true);
      expect(st.pulsing, isFalse);
      await _pumpMap(t, r, still: false);
      expect(st.pulsing, isFalse);
    });
  });

  for (final light in [false, true]) {
    for (final (w, h, scale) in [(320.0, 640.0, 1.3), (360.0, 640.0, 1.0), (360.0, 800.0, 1.0), (360.0, 800.0, 1.3), (412.0, 915.0, 1.0)]) {
      testWidgets('live fits without scrolling: ${w.round()}×${h.round()} @$scale ${light ? 'light' : 'dark'}', (t) async {
        Duo.light = light;
        for (final (e, g) in [
          (PetExam.sipahi, PetGender.male),
          (PetExam.daroga, PetGender.female),
          (PetExam.sscgd, PetGender.male),
          (PetExam.homeguard, PetGender.female),
        ]) {
          for (final sun in [false, true]) {
            RunLiveView.sun = sun;
            final what = '${e.id} ${g.id} sun=$sun';
            final r = _Run(t);
            await r.open(e, g, w: w, h: h, scale: scale);
            _expectLive(t, '$what start', projected: false);
            expect(find.text('GPS से रास्ता यहाँ बनेगा'), findsOneWidget);
            await r.run(620, 4.7);
            _expectLive(t, '$what 620 m', projected: true);
            await t.tap(find.text('रोकें'));
            await t.pump();
            _expectLive(t, '$what paused', projected: true, paused: true);
            expect(_key('rw_paused'), findsOneWidget);
            await t.tap(find.text('फिर चलाएँ'));
            await t.pump();
            await r.run(720, .9); // too slow: fail colours and hint
            _expectLive(t, '$what slow', projected: true);
            expect(_plain(t, 'rw_proj_res'), startsWith('फ़ेल'));
          }
        }
      });
    }
  }

  testWidgets('what is left out on a short screen: the stats first; everything is there on a usual one', (t) async {
    final r = _Run(t);
    await r.open(PetExam.sipahi, PetGender.male, w: 320, h: 640, scale: 1.3);
    await r.run(500, 4.7);
    for (var i = 0; i < 2; i++) {
      // the same with and without "धूप": no room for the stats and the hint, but the lap line is there
      expect(_key('rw_stat_dist'), findsNothing);
      expect(_key('rw_gap'), findsNothing);
      expect(_key('rw_lap_goal'), findsOneWidget);
      await t.tap(find.text('धूप'));
      await t.pump();
    }
    // split screen: then the lap line goes; when no useful map is left either, the numbers get all the room
    for (final (h, lap, map) in [(560.0, false, true), (480.0, false, true), (420.0, false, false)]) {
      t.view.physicalSize = Size(320 * 3, h * 3);
      await t.pump();
      expect(t.takeException(), isNull, reason: '$h');
      expect(_key('rw_exam'), findsOneWidget, reason: '$h');
      expect(_key('rw_lap_goal'), lap ? findsOneWidget : findsNothing, reason: '$h');
      expect(find.byType(RouteMap), map ? findsOneWidget : findsNothing, reason: '$h');
      for (final k in ['rw_clock', 'rw_proj', 'rw_proj_res']) {
        expect(_key(k), findsOneWidget, reason: '$h $k');
      }
      expect(find.text('ख़त्म करें'), findsOneWidget);
    }
    final u = _Run(t);
    await u.open(PetExam.sipahi, PetGender.male);
    await u.run(500, 4.7);
    expect(_plain(t, 'rw_stat_dist'), '${u.tracker.distance.round()} मी.');
    expect(_plain(t, 'rw_stat_left'), fmtDistance(hi, u.tracker.remainingMeters));
    expect(_plain(t, 'rw_stat_pace'), endsWith('/कि.मी.'));
    expect(t.widget<PTag>(_key('rw_dist_total')).text, endsWith('/ 1.61 कि.मी.'));
    expect(t.widget<PTag>(_key('rw_gps')).text, 'GPS ±4 मी.');
    expect(_key('rw_gap'), findsOneWidget);
    // average pace and splits are for the result page
    expect(find.text('औसत रफ़्तार'), findsNothing);
    expect(find.text(hi.t('splits')), findsNothing);
  });

  testWidgets('निदेशक के रंग: आसमानी घड़ी मिलीसेकंड के साथ, हरे आँकड़े, भरे खाने, नीला/हरा/लाल बटन', (t) async {
    for (final light in [false, true]) {
      Duo.light = light;
      RunLiveView.sun = false;
      final r = _Run(t);
      await r.open(PetExam.sipahi, PetGender.male);
      await r.run(500, 4.7);
      final clock = t.widget<Text>(_key('rw_clock'));
      expect(clock.style!.color, G.cyan.pg);
      expect(clock.textSpan!.toPlainText(), matches(RegExp(r'^\d+:\d\d\.\d{3}$')));
      for (final k in ['rw_stat_dist', 'rw_stat_left', 'rw_stat_pace']) {
        expect(t.widget<Text>(_key(k)).style!.color, PC.green.pg, reason: k);
      }
      expect(t.widget<PTag>(_key('rw_gps')).bg, PC.green);
      expect(t.widget<PTag>(_key('rw_dist_total')).bg, Color(G.blue.lite));
      expect(t.widget<PSlab>(_key('rw_sun')).selected, isTrue); // हमेशा सुनहरा
      expect(t.widget<OpBtn>(_key('rw_pause')).color, Color(G.blue.lite));
      expect(t.widget<OpBtn>(_key('rw_stop')).color, G.danger2);
      await t.tap(_key('rw_pause'));
      await t.pump();
      expect(t.widget<OpBtn>(_key('rw_pause')).label, 'फिर चलाएँ');
      expect(t.widget<OpBtn>(_key('rw_pause')).color, Color(PC.green.lite));
      expect(t.takeException(), isNull);
    }
    Duo.light = false;
  });

  testWidgets('"धूप": bigger clock, strongest contrast, kept for the session', (t) async {
    for (final light in [false, true]) {
      Duo.light = light;
      RunLiveView.sun = false;
      final r = _Run(t);
      await r.open(PetExam.sipahi, PetGender.male);
      await r.run(500, 4.7);
      Color ink() => t.widget<Text>(_key('rw_clock')).style!.color!;
      final before = t.getRect(_key('rw_clock')).height;
      expect(t.getSize(_key('rw_sun')).height, greaterThanOrEqualTo(44));
      await t.tap(find.text('धूप'));
      await t.pump();
      expect(RunLiveView.sun, isTrue);
      expect(t.getRect(_key('rw_clock')).height, greaterThan(before));
      final box = t.widget<Container>(find.ancestor(of: _key('rw_clock'), matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration)).first);
      final paper = (box.decoration! as BoxDecoration).color!;
      expect((paper.computeLuminance() + .05) / (ink().computeLuminance() + .05), greaterThan(15));
      // the next run of the same session starts in the same mode
      final again = _Run(t);
      await again.open(PetExam.daroga, PetGender.female);
      expect(RunLiveView.sun, isTrue);
      await t.tap(find.text('धूप'));
      await t.pump();
      expect(RunLiveView.sun, isFalse);
    }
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

  // ---- निदेशक के लिए चित्र (केवल --update-goldens पर बनते हैं) ----
  testWidgets('चित्र 10', (t) async {
    Future<void> shot(String n) => golden(find.byType(MaterialApp), n);
    Future<_Run> live(PetExam e, {double w = 360, double h = 800, double scale = 1, double to = 900}) async {
      final r = _Run(t);
      await r.open(e, PetGender.male, w: w, h: h, scale: scale);
      await r.run(to, 4.9);
      return r;
    }

    var r = await live(PetExam.sipahi);
    await shot('physical_10a_live_khidki');
    await t.tap(find.text('धूप'));
    await t.pump();
    await shot('physical_10c_live_dhoop');
    await t.tap(find.text('धूप'));
    await t.pump();
    await r.run(1700, 4.9);
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    await shot('physical_10e_natija_rasta');
    await live(PetExam.sipahi, w: 320, h: 640, scale: 1.3);
    await shot('physical_10d_live_320');
    await t.tap(find.text('रोकें'));
    await t.pump();
    await shot('x_paused_320');
    r = await live(PetExam.sscgd, to: 3400);
    await shot('x_5km');
    r = await live(PetExam.sipahi, to: 500);
    await r.run(900, 2.4);
    await shot('x_fail');
    await t.tap(find.text('धूप'));
    await t.pump();
    await shot('x_fail_sun');
    await t.tap(find.text('धूप'));
    await t.pump();
    await live(PetExam.sipahi, to: 0);
    await shot('x_start');
    Duo.light = true;
    await live(PetExam.sipahi);
    await shot('physical_10b_live_light');
    await t.tap(find.text('धूप'));
    await t.pump();
    await shot('x_dhoop_light');
  });
}
