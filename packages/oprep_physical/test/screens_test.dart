// Screenshots (goldens) of the main screens in Hindi and English — for checking the look.
// Run: flutter test --update-goldens test/screens_test.dart
// The data below are TEST FIXTURES only (never shipped in the app).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'support.dart';

void _phone(WidgetTester t, {double h = 852}) {
  t.view.physicalSize = Size(393 * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
}

Widget _app(Widget home) => MaterialApp(debugShowCheckedModeBanner: false, theme: physicalTheme(),
    // पट्टी का तीर लगातार हिलता है — pumpAndSettle के लिए स्थिर
    builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: w!),
    home: home);

Future<void> _shot(WidgetTester t, String name, {bool settle = true}) async {
  if (settle) {
    await t.pumpAndSettle(const Duration(milliseconds: 100));
  } else {
    await t.pump(const Duration(milliseconds: 50));
  }
  await golden(find.byType(MaterialApp), name);
}

class FakeSource implements RunLocationSource {
  FakeSource(this.access);
  LocationAccess access;
  final StreamController<RunFix> ctl = StreamController<RunFix>.broadcast();
  int requests = 0;
  bool foreground = false;

  @override
  Future<LocationAccess> check() async => access;
  @override
  Future<LocationAccess> request() async {
    requests++;
    return access;
  }

  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) {
    this.foreground = foreground;
    return ctl.stream;
  }

  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

class RecordingVoice implements RunVoice {
  final said = <String>[];
  @override
  Future<String> init(String lang) async => lang;
  @override
  Future<void> speak(String text) async => said.add(text);
  @override
  Future<void> stop() async {}
}

// --- fixtures ------------------------------------------------------------
const _lat0 = 26.1, _lon0 = 87.95;

/// A point on a 400 m track-like oval (two 84.4 m straights + two semicircles r = 36.8 m).
RunFix _oval(double d, {double acc = 4}) {
  const straight = 84.39, r = 36.8, lap = 2 * straight + 2 * math.pi * r;
  var s = d % lap;
  double x, y;
  if (s < straight) {
    x = s;
    y = 0;
  } else if ((s -= straight) < math.pi * r) {
    final a = s / r;
    x = straight + r * math.sin(a);
    y = r - r * math.cos(a);
  } else if ((s -= math.pi * r) < straight) {
    x = straight - s;
    y = 2 * r;
  } else {
    s -= straight;
    final a = s / r;
    x = -r * math.sin(a);
    y = r + r * math.cos(a);
  }
  const mPerDeg = 111195.0802;
  return RunFix(lat: _lat0 + y / mPerDeg, lon: _lon0 + x / (mPerDeg * math.cos(_lat0 * math.pi / 180)), accuracy: acc);
}

List<PetTestEntry> _sipahiTests() => [
      PetTestEntry(
          date: DateTime(2026, 11, 2),
          exam: PetExam.sipahi,
          gender: PetGender.male,
          results: PetResults(runSeconds: 352, highJumpInches: 48, shotPutInches: ftIn(16, 8))),
      PetTestEntry(
          date: DateTime(2026, 11, 9),
          exam: PetExam.sipahi,
          gender: PetGender.male,
          results: PetResults(runSeconds: 341, highJumpInches: 50, shotPutInches: ftIn(17, 4))),
      PetTestEntry(
          date: DateTime(2026, 11, 16),
          exam: PetExam.sipahi,
          gender: PetGender.male,
          results: PetResults(runSeconds: 333, highJumpInches: 52, shotPutInches: ftIn(17, 10))),
      PetTestEntry(
          date: DateTime(2026, 11, 23),
          exam: PetExam.sipahi,
          gender: PetGender.male,
          results: PetResults(runSeconds: 326, highJumpInches: 52, shotPutInches: ftIn(18, 7))),
    ];

RunSession _runFixture() {
  Duration now = Duration.zero;
  final tr = RunTracker(targetMeters: oneMileMeters, clock: () => now)..start();
  for (var s = 0; tr.state != RunState.finished && s < 600; s++) {
    now = Duration(seconds: s);
    tr.addFix(_oval(s * 4.9));
  }
  return tr.toSession(startedAt: DateTime(2026, 11, 21, 6, 10), exam: PetExam.sipahi, gender: PetGender.male, marks: 40, passed: true);
}

final _weights = [
  WeightEntry(date: DateTime(2026, 7, 3), kg: 64.0),
  WeightEntry(date: DateTime(2026, 8, 2), kg: 63.2),
  WeightEntry(date: DateTime(2026, 9, 1), kg: 62.5),
  WeightEntry(date: DateTime(2026, 10, 4), kg: 62.9),
  WeightEntry(date: DateTime(2026, 11, 1), kg: 61.8),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  for (final lang in ['hi', 'en']) {
    testWidgets('home sipahi male $lang', (t) async {
      _phone(t, h: 1900);
      final coins = <String>[];
      await t.pumpWidget(_app(PhysicalHome(
        exam: PetExam.sipahi,
        gender: PetGender.male,
        lang: lang,
        showAppBar: true,
        petHistory: _sipahiTests(),
        runHistory: [_runFixture()],
        weightLog: _weights,
        profile: const BodyProfile(heightCm: 168, ageYears: 21),
        onCoins: (c, r) => coins.add(r),
      )));
      await _shot(t, 'home_sipahi_$lang');
      expect(find.textContaining(lang == 'hi' ? 'कुल 64/100' : 'Total 64/100'), findsOneWidget); // 30 + 17 + 17 (18'7")
    });
  }

  testWidgets('home daroga female empty hi', (t) async {
    _phone(t);
    await t.pumpWidget(_app(const PhysicalHome(exam: PetExam.daroga, gender: PetGender.female, lang: 'hi', showAppBar: true, petTestOpen: false)));
    await _shot(t, 'home_daroga_empty_hi');
  });

  testWidgets('home ntpc (no PET) + agniveer female (Women MP)', (t) async {
    _phone(t);
    await t.pumpWidget(_app(const PhysicalHome(exam: PetExam.ntpc, gender: PetGender.male, lang: 'hi', showAppBar: true)));
    await _shot(t, 'home_ntpc_hi');
    await t.pumpWidget(_app(const PhysicalHome(exam: PetExam.agniveer, gender: PetGender.female, lang: 'en', showAppBar: true)));
    await _shot(t, 'home_agniveer_female_en');
  });

  testWidgets('pet entry sipahi female hi — live score and save', (t) async {
    _phone(t, h: 1500);
    PetTestEntry? saved;
    await t.pumpWidget(_app(PetEntryScreen(
      exam: PetExam.sipahi,
      gender: PetGender.female,
      lang: 'hi',
      date: DateTime(2026, 11, 30),
      onSave: (e) => saved = e,
    )));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), '4');
    await t.enterText(fields.at(1), '25');
    await t.enterText(fields.at(2), '3');
    await t.enterText(fields.at(3), '5');
    await t.enterText(fields.at(4), '13');
    await t.enterText(fields.at(5), '6');
    expect(fields, findsNWidgets(6)); // shot put: feet + inches
    expect(find.textContaining('पूरे फ़ीट'), findsNothing);
    await t.pump();
    await _shot(t, 'entry_sipahi_female_hi');
    await t.tap(find.text('सहेजें'));
    await t.pump();
    expect(saved, isNotNull);
    expect(saved!.results.runSeconds, 265);
    expect(saved!.results.highJumpInches, 41);
    expect(saved!.results.shotPutInches, 162); // 13'6"
    final sc = PetEngine.score(saved!.exam, saved!.gender, saved!.results);
    expect(sc.total, 30 + 17 + 13);
    expect(find.text('गोला फेंक में 7 इंच ज़्यादा = +4 अंक'), findsOneWidget); // 14'1"
  });

  testWidgets('pet entry daroga: shot put still in whole feet, with the note', (t) async {
    _phone(t, h: 1500);
    await t.pumpWidget(_app(PetEntryScreen(exam: PetExam.daroga, gender: PetGender.male, lang: 'hi', date: DateTime(2026, 11, 30), onSave: (_) {})));
    expect(find.byType(TextField), findsNWidgets(7)); // run 2, high jump 2, long jump 2, shot put 1
    expect(find.textContaining('पूरे फ़ीट'), findsOneWidget);
  });

  testWidgets('pet entry agniveer en', (t) async {
    _phone(t, h: 1400);
    await t.pumpWidget(_app(PetEntryScreen(exam: PetExam.agniveer, gender: PetGender.male, lang: 'en', date: DateTime(2026, 11, 30), onSave: (_) {})));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), '5');
    await t.enterText(fields.at(1), '52');
    await t.enterText(fields.at(2), '8');
    await t.tap(find.text('Pass').first);
    await t.pump();
    await _shot(t, 'entry_agniveer_en');
  });

  testWidgets('run watch: ready → live → done (hi), coins + record', (t) async {
    _phone(t);
    final src = FakeSource(LocationAccess.granted);
    final voice = RecordingVoice();
    var now = Duration.zero;
    final coins = <(int, String)>[];
    final records = <PhysicalRecord>[];
    RunSession? saved;
    await t.pumpWidget(_app(RunWatchScreen(
      exam: PetExam.sipahi,
      gender: PetGender.male,
      lang: 'hi',
      locationSource: src,
      voice: voice,
      clock: () => now,
      history: [_runFixture()],
      onCoins: (c, r) => coins.add((c, r)),
      onRecord: records.add,
      onSaved: (r) => saved = r,
    )));
    await t.pump();
    src.ctl.add(_oval(0, acc: 4));
    await _shot(t, 'run_ready_hi');
    expect(src.foreground, isFalse);

    await t.tap(find.text('दौड़ शुरू करें'));
    await t.pump();
    await t.pump();
    expect(src.foreground, isTrue);
    // 5.45 m/s for ~170 s → about 920 m
    for (var s = 1; s <= 170; s++) {
      now = Duration(seconds: s);
      src.ctl.add(_oval(s * 5.45));
      await t.pump(const Duration(milliseconds: 1));
    }
    await _shot(t, 'run_live_hi', settle: false);
    final st = t.state<RunWatchScreenState>(find.byType(RunWatchScreen));
    expect(st.tracker!.distance, greaterThan(850));

    for (var s = 171; s <= 400 && st.tracker!.state != RunState.finished; s++) {
      now = Duration(seconds: s);
      src.ctl.add(_oval(s * 5.45));
      await t.pump(const Duration(milliseconds: 1));
    }
    await t.pump();
    await t.pump();
    expect(st.tracker!.state, RunState.finished);
    expect(voice.said.first, 'दौड़ शुरू।');
    // the 200 m line covers the kilometre mark; no second line about it
    expect(voice.said.where((x) => x.startsWith('1000 मीटर।')).length, 1);
    expect(voice.said.where((x) => x.contains('किलोमीटर')), isEmpty);
    expect(voice.said.last, contains('50 अंक'));
    await _shot(t, 'run_done_hi');
    await t.tap(find.text('सहेजें'));
    await t.pump();
    expect(saved!.reachedTarget, isTrue);
    expect(saved!.marks, 50);
    expect(coins.map((c) => c.$2), ['run_finished', 'personal_best']);
    expect(records.single.kind, 'gps_run_time');
    await t.pump(const Duration(seconds: 5)); // let the snackbar finish
  });

  testWidgets('run watch en: live (SSC GD female) and permission denied', (t) async {
    _phone(t);
    final src = FakeSource(LocationAccess.granted);
    var now = Duration.zero;
    await t.pumpWidget(_app(RunWatchScreen(
      exam: PetExam.sscgd,
      gender: PetGender.female,
      lang: 'en',
      locationSource: src,
      voice: const SilentRunVoice(),
      clock: () => now,
    )));
    await t.pump();
    src.ctl.add(_oval(0, acc: 6));
    await t.pump();
    await t.tap(find.text('Start run'));
    await t.pump();
    await t.pump();
    var dist = 0.0;
    for (var s = 1; s <= 260; s++) {
      now = Duration(seconds: s);
      dist += s < 200 ? 3.4 : 2.4;
      src.ctl.add(_oval(dist));
      await t.pump(const Duration(milliseconds: 1));
    }
    await _shot(t, 'run_live_sscgd_en', settle: false);

    final denied = FakeSource(LocationAccess.deniedForever);
    await t.pumpWidget(_app(RunWatchScreen(
        key: const ValueKey('denied'), exam: PetExam.sipahi, gender: PetGender.female, lang: 'hi', locationSource: denied, voice: const SilentRunVoice())));
    await _shot(t, 'run_denied_hi');
    final denied2 = FakeSource(LocationAccess.denied);
    await t.pumpWidget(_app(RunWatchScreen(
        key: const ValueKey('denied2'), exam: PetExam.daroga, gender: PetGender.male, lang: 'en', locationSource: denied2, voice: const SilentRunVoice())));
    await t.pumpAndSettle();
    await t.tap(find.text('Allow location'));
    await t.pumpAndSettle();
    expect(denied2.requests, 1);
    expect(find.text('Allow location'), findsOneWidget);
  });

  testWidgets('run history hi', (t) async {
    _phone(t);
    final runs = [_runFixture()];
    await t.pumpWidget(_app(RunHistoryScreen(runs: runs, exam: PetExam.sipahi, gender: PetGender.male, lang: 'hi')));
    await _shot(t, 'run_history_hi');
    await t.pumpWidget(_app(RunDetailScreen(run: runs.first, lang: 'en')));
    await _shot(t, 'run_detail_en');
  });

  testWidgets('bmi agniveer male hi', (t) async {
    _phone(t, h: 1700);
    await t.pumpWidget(_app(BmiScreen(
      exam: PetExam.agniveer,
      gender: PetGender.male,
      lang: 'hi',
      profile: const BodyProfile(heightCm: 171, ageYears: 19, ageMonths: 6),
      weightLog: _weights,
      now: DateTime(2026, 11, 28),
    )));
    await _shot(t, 'bmi_agniveer_hi');
  });

  testWidgets('bmi sipahi female teen en + weight log coins', (t) async {
    _phone(t, h: 1600);
    final coins = <String>[];
    final saved = <WeightEntry>[];
    await t.pumpWidget(_app(BmiScreen(
      exam: PetExam.sipahi,
      gender: PetGender.female,
      lang: 'en',
      profile: const BodyProfile(heightCm: 156, ageYears: 18, ageMonths: 2),
      weightLog: [WeightEntry(date: DateTime(2026, 10, 2), kg: 47.0)],
      now: DateTime(2026, 11, 28),
      onCoins: (c, r) => coins.add(r),
      onWeightSaved: saved.add,
    )));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), '46.5');
    await t.pump();
    await t.ensureVisible(find.text("Log today's weight"));
    await t.tap(find.text("Log today's weight"));
    await t.pump();
    expect(saved.single.kg, 46.5);
    expect(coins, ['weight_log']);
    await t.tap(find.text("Log today's weight"));
    await t.pump();
    expect(coins.length, 1); // once per month
    await t.pump(const Duration(seconds: 5));
    expect(find.text('weight 1.5 kg short'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    await _shot(t, 'bmi_sipahi_female_en');
  });

  testWidgets('workouts hi (high jump focus) and en', (t) async {
    _phone(t, h: 2400);
    await t.pumpWidget(_app(const WorkoutsScreen(
        lang: 'hi', focus: PetEvent.highJump, events: [PetEvent.run, PetEvent.highJump, PetEvent.shotPut])));
    await _shot(t, 'workouts_hi');
    await t.pumpWidget(_app(const WorkoutsScreen(lang: 'en', focus: PetEvent.pullUps, events: [PetEvent.run, PetEvent.pullUps])));
    await _shot(t, 'workouts_en');
  });

  testWidgets('rules sipahi female hi, agniveer en, sscgd ladakh hi', (t) async {
    _phone(t, h: 1600);
    await t.pumpWidget(_app(const PetRulesScreen(exam: PetExam.sipahi, gender: PetGender.female, lang: 'hi')));
    await _shot(t, 'rules_sipahi_female_hi');
    await t.pumpWidget(_app(const PetRulesScreen(exam: PetExam.sipahi, gender: PetGender.male, lang: 'hi')));
    await _shot(t, 'rules_sipahi_male_hi');
    expect(find.text('16 से 17 फ़ीट तक'), findsOneWidget);
    expect(find.text('17 फ़ीट से ज़्यादा'), findsOneWidget);
    expect(find.textContaining('पूरे फ़ीट'), findsNothing);
    await t.pumpWidget(_app(const PetRulesScreen(exam: PetExam.agniveer, gender: PetGender.male, lang: 'en')));
    await _shot(t, 'rules_agniveer_en');
    await t.pumpWidget(_app(const PetRulesScreen(exam: PetExam.daroga, gender: PetGender.male, lang: 'hi')));
    await _shot(t, 'rules_daroga_hi');
    expect(find.text('गोला फेंक की दूरी पूरे फ़ीट में गिनी जाती है; इंच से अंक नहीं बदलते।'), findsOneWidget);
  });
}
