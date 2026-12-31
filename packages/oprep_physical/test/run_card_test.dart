// दौड़ के नतीजे का चित्र और "नतीजा शेयर करें" बटन। नीचे के नाम और आँकड़े केवल टेस्ट के लिए हैं।
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'report_test.dart' show colours, save;
import 'run_bands_test.dart' show Runner, expectFits;
import 'support.dart';

const m = PetGender.male, f = PetGender.female;
final _button = find.byKey(const ValueKey('rc_share'));

/// असली मैदान जैसा रास्ता: [around] मीटर का अंडाकार चक्कर, GPS की हल्की लहर के साथ, थोड़ा तिरछा मैदान।
(List<List<double>>, List<double>) _ground(double meters, {double around = 388}) {
  final r = math.Random(7);
  final straight = around * .27, radius = (around - 2 * straight) / (2 * math.pi);
  final pts = <List<double>>[], at = <double>[];
  var ex = 0.0, ey = 0.0;
  for (var d = 0.0; ; d = math.min(meters, d + 6)) {
    var u = d % around;
    double x, y;
    if (u < straight) {
      (x, y) = (u - straight / 2, -radius);
    } else if ((u -= straight) < math.pi * radius) {
      final a = u / radius - math.pi / 2;
      (x, y) = (straight / 2 + radius * math.cos(a), radius * math.sin(a));
    } else if ((u -= math.pi * radius) < straight) {
      (x, y) = (straight / 2 - u, radius);
    } else {
      final a = (u - straight) / radius + math.pi / 2;
      (x, y) = (-straight / 2 + radius * math.cos(a), radius * math.sin(a));
    }
    ex = ex * .93 + (r.nextDouble() - .5) * 1.6;
    ey = ey * .93 + (r.nextDouble() - .5) * 1.6;
    x += ex;
    y += ey;
    const tilt = .3;
    pts.add([x * math.cos(tilt) - y * math.sin(tilt), x * math.sin(tilt) + y * math.cos(tilt)]);
    at.add(d);
    if (d >= meters) return (pts, at);
  }
}

RunSession _run(PetExam e, PetGender g, List<double> laps, {double? total, double? dist, bool route = true, DateTime? at, int? target, PetRegion region = PetRegion.general}) {
  final goal = PetEngine.rules(e, g, region: region).run!.distanceMeters!;
  final cum = <int>[];
  for (final x in laps) {
    cum.add((cum.isEmpty ? 0 : cum.last) + (x * 1000).round());
  }
  final ms = total == null ? cum.last : (total * 1000).round(), d = dist ?? goal;
  final (pts, meters) = route ? _ground(d) : (<List<double>>[], <double>[]);
  return RunSession(
      startedAt: at ?? DateTime(2026, 12, 27, 6, 15), exam: e, gender: g, targetMeters: goal, distanceMeters: d, elapsedMs: ms, targetTimeMs: d >= goal ? ms : null,
      reachedTarget: d >= goal, lapsMs: cum, route: pts, routeMeters: meters, targetSec: target);
}

final _sipahi = _run(PetExam.sipahi, m, [72, 75, 79, 80], total: 306.42);
final _earlier = _run(PetExam.sipahi, m, [74, 77, 80, 81], total: 312.9, at: DateTime(2026, 12, 20, 6));
final _fiveKm = _run(PetExam.sscgd, m, [108, 110, 111, 112, 113, 114, 113, 115, 116, 117, 118, 116], total: 1419.35);

void main() {
  setUpAll(loadFonts);
  tearDown(() => Duo.light = false);

  Future<void> card(WidgetTester t, String shot, RunSession r, {String name = 'मनोज कुमार', String lang = 'hi', List<RunSession> history = const []}) => t.runAsync(() async {
        final img = await buildRunCard(run: r, studentName: name, lang: lang, history: history);
        expect((img.width, img.height), (1080, 1920), reason: shot);
        expect(await colours(img), greaterThan(50), reason: shot);
        await save(img, shot);
        img.dispose();
        expect(t.takeException(), isNull, reason: shot);
      });

  testWidgets('चित्र 1080×1920: हर तरह की दौड़', (t) async {
    PStrings.brand = ('ALFA PET कोच', 'ALFA PET Coach');
    addTearDown(() => PStrings.brand = null);
    await card(t, 'physical_15a_run_card_sipahi', _sipahi, history: [_earlier, _sipahi]);
    await card(t, 'physical_15b_run_card_homeguard', _run(PetExam.homeguard, m, [80, 80, 81, 83]));
    await card(t, 'physical_15c_run_card_5km', _fiveKm);
    await card(t, 'physical_15d_run_card_noroute', _run(PetExam.sipahi, m, [72, 75, 79, 80], total: 306.42, route: false), history: [_earlier]);
    await card(t, 'x_daroga_f', _run(PetExam.daroga, f, [130, 138], total: 338.2), name: 'प्रियंका कुमारी');
    await card(t, 'x_hg_late', _run(PetExam.homeguard, m, [84, 92, 97, 99]));
    await card(t, 'x_unfinished', _run(PetExam.sipahi, m, [72, 80], total: 200, dist: 985));
    await card(t, 'x_en_long', _sipahi, lang: 'en', name: 'Abhimanyu Pratap Narayan Singh Chauhan J', history: [_earlier]);
    await card(t, 'x_800', _run(PetExam.homeguard, f, [118, 131]), name: '');
    await card(t, 'x_hour', _run(PetExam.sscgd, m, [for (var i = 0; i < 12; i++) 700.0 + i], total: 8890));
    await card(t, 'x_5km_noroute', _run(PetExam.sscgd, m, _fiveKmLaps, total: 1419.35, route: false));
    await card(t, 'x_short', _run(PetExam.sipahi, m, [], total: 42, dist: 180));
    await card(t, 'x_nothing', _run(PetExam.sipahi, m, [], total: 3, dist: 0, route: false));
    await card(t, 'x_ladakh_en', _run(PetExam.sscgd, m, [90, 95, 100, 104], region: PetRegion.ladakh), lang: 'en');
    await card(t, 'x_agni_en', _run(PetExam.agniveer, m, [78, 82, 84, 85]), lang: 'en');
  });

  test('पुराना JSON (बिना लैप, लक्ष्य, दूरी-बिंदु) खुलता है; नया पूरा लौटता है', () {
    final j = jsonDecode(jsonEncode(_sipahi.toJson())) as Map<String, dynamic>;
    final back = RunSession.fromJson(j);
    expect(back.lapsMs, [72000, 147000, 226000, 306000]);
    expect(back.routeMeters.length, back.route.length);
    expect(back.toJson(), _sipahi.toJson());
    expect(RunSession.fromJson(_run(PetExam.sipahi, m, [72], dist: 400, target: 320).toJson()).targetSec, 320);
    for (final k in ['laps_ms', 'route_m', 'target_s']) {
      j.remove(k);
    }
    final old = RunSession.fromJson(j);
    expect((old.lapsMs.length, old.routeMeters.length, old.targetSec, old.targetTimeMs), (0, 0, null, 306420));
  });

  testWidgets('पुरानी सहेजी दौड़ (केवल कि.मी. के स्प्लिट) का भी चित्र बनता है', (t) async {
    final (pts, _) = _ground(oneMileMeters);
    final old = RunSession.fromJson({
      'started': '2026-11-20T06:10:00', 'exam': 'sipahi', 'gender': 'male', 'target_m': oneMileMeters, 'dist_m': 1609.3, 'elapsed_ms': 330500, 'target_ms': 330500, 'reached': true,
      'splits_ms': [203000], 'split_m': 1000, 'route': pts, 'marks': 30, 'passed': true, //
    });
    await card(t, 'x_old', old);
  });

  for (final light in [false, true]) {
    testWidgets('दौड़ पूरी: बटन, सही दौड़, सहेजने से पहले और बाद; 320×640 @1.3 (${light ? 'लाइट' : 'डार्क'})', (t) async {
      Duo.light = light;
      final shared = <RunSession>[];
      var r = Runner(t)
        ..onShare = shared.add
        ..targets = {'sipahi_male': 320};
      await r.open(PetExam.sipahi, m);
      expect(_button, findsNothing);
      await r.start();
      await r.run(1700, 5.25);
      if (!light) await golden(find.byType(MaterialApp), 'physical_15e_done_share_button');
      await t.tap(_button);
      expect((shared.single.exam, shared.single.targetSec, shared.single.lapsMs.length, shared.single.reachedTarget), (PetExam.sipahi, 320, 4, true));
      expect(shared.single.targetTimeMs, r.state.tracker!.targetTimeMs);
      expect(shared.single.routeMeters.length, shared.single.route.length);
      await t.tap(find.text('सहेजें'));
      await t.pump(const Duration(seconds: 5));
      await t.tap(_button);
      expect(shared.last.startedAt, shared.first.startedAt);
      await t.pumpWidget(const SizedBox());

      for (final share in [shared.add, null]) {
        r = Runner(t)..onShare = share;
        await r.open(PetExam.sipahi, m, w: 320, h: 640, scale: 1.3);
        await r.start();
        await r.run(1700, 5.25);
        expect(_button, share == null ? findsNothing : findsOneWidget);
        await expectFits(t, 'done 320');
      }
    });
  }

  testWidgets('सहेजी दौड़ का पन्ना: callback हो तो बटन, वही दौड़; न हो तो नहीं', (t) async {
    for (final on in [true, false]) {
      final shared = <RunSession>[];
      await t.pumpWidget(MaterialApp(
          key: UniqueKey(),
          theme: physicalTheme(),
          home: RunHistoryScreen(runs: [_earlier, _sipahi], exam: PetExam.sipahi, gender: m, lang: 'hi', onShareRun: on ? shared.add : null)));
      await t.tap(find.text('5:12.900').last);
      await t.pumpAndSettle();
      expect(_button, on ? findsOneWidget : findsNothing);
      if (!on) continue;
      await t.tap(_button);
      expect(shared.single, same(_earlier));
    }
  });
}

const _fiveKmLaps = <double>[108, 110, 111, 112, 113, 114, 113, 115, 116, 117, 118, 116];
