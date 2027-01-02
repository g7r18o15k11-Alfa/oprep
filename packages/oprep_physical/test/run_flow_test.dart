// पहले पन्ने से नतीजे तक, असली पन्नों पर: नक़ली GPS से धीमी → लय में → ज़्यादा तेज़ → पूरी दौड़।
// चित्र: flutter test --update-goldens --dart-define=SHOTS=/कहीं/ test/run_flow_test.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/run_cue.dart';
import 'package:oprep_physical/src/widgets/watch_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import 'support.dart';

const m = PetGender.male, f = PetGender.female;
const _shots = String.fromEnvironment('SHOTS');
Finder _key(String k) => find.byKey(ValueKey(k));

class Gps implements RunLocationSource {
  Gps([this.access = LocationAccess.granted]);
  LocationAccess access;
  LocationAccess? afterAsking;
  final ctl = StreamController<RunFix>.broadcast();
  final modes = <bool>[];
  @override
  Future<LocationAccess> check() async => access;
  @override
  Future<LocationAccess> request() async => access = afterAsking ?? access;
  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) {
    modes.add(foreground);
    return ctl.stream;
  }

  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

class Voice implements RunVoice {
  final said = <String>[];
  int stops = 0;
  @override
  Future<String> init(String lang) async => lang;
  @override
  Future<void> speak(String text) async => said.add(text);
  @override
  Future<void> stop() async => stops++;
}

/// The host: keeps what the page hands back, like both apps do.
class Host {
  Host(this.t, {this.lang = 'hi', this.w = 360, this.h = 800, this.scale = 1, this.exam = PetExam.sipahi, this.gender = m, this.chosen = true, this.settings = const RunSettings(sun: false)});
  final WidgetTester t;
  final String lang;
  final double w, h, scale;
  PetExam exam;
  final PetGender gender;
  bool chosen;
  RunSettings settings;
  PetRegion region = PetRegion.general;
  final gps = Gps();
  final voice = Voice();
  Map<String, int> targets = {};
  List<RunSession> runs = [];
  List<PetTestEntry> pet = [];
  String? name = 'मनोज';
  late final s = PStrings(lang);
  int ms = 0;
  double meters = 0;
  bool bar = true, board = false;
  ProGate? pro;
  RunPhone phone = const RunPhone();
  String? player;
  final mentor = <(MentorWay, MentorTopic)>[];
  bool warmUp = false;
  final trials = <RunSession>[], shared = <String>[];
  List<MyTrack> tracks = [];

  Future<void> open() async {
    t.view.physicalSize = Size(w * 3, h * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: x!),
      home: StatefulBuilder(
        builder: (c, set) => PhysicalHome(
          exam: exam,
          examChosen: chosen,
          gender: gender,
          region: region,
          lang: lang,
          showAppBar: bar,
          board: board,
          pro: pro,
          playerName: player,
          warmUp: warmUp,
          onWarmed: () => set(() => warmUp = false),
          onTrialRun: trials.add,
          onShareTrial: (_, n) => shared.add(n),
          tracks: tracks,
          onTracksChanged: (x) => tracks = x,
          onShareReport: board ? (_, _) {} : null,
          onPetTestSaved: (e) => set(() => pet = [...pet, e]),
          now: DateTime.now(), // the same day as the run's own start
          onMentor: board ? (w, x) => mentor.add((w, x)) : null,
          petHistory: pet,
          runHistory: runs,
          coachName: name,
          onCoachNameChanged: (n) => set(() => name = n),
          onExamChanged: (e) => set(() {
            exam = e;
            chosen = true;
          }),
          runTargets: targets,
          onRunTargetChanged: (k, v) => set(() => targets = {...targets, k: v}),
          runSettings: settings,
          onRunSettingsChanged: (x) => set(() => settings = x),
          onRunSaved: (r) => set(() => runs = [...runs, r]),
          onShareRun: (_) {},
          locationSource: gps,
          phone: phone,
          voice: voice,
          clock: () => Duration(milliseconds: ms),
        ),
      ),
    ));
    await t.pump();
    await fix();
  }

  Future<void> fix([double acc = 4]) async {
    final a = meters / (400 / 2 / math.pi);
    gps.ctl.add(RunFix(lat: 25.6 + 400 / 2 / math.pi * math.sin(a) / 111195.0802, lon: 87.9 + 400 / 2 / math.pi * math.cos(a) / (111195.0802 * math.cos(25.6 * math.pi / 180)), accuracy: acc));
    await t.pump(const Duration(milliseconds: 1));
    await t.pump(const Duration(milliseconds: 1));
  }

  Future<void> tap(Finder x) async {
    await t.tap(x);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
  }

  RunWatchScreenState get run => t.state<RunWatchScreenState>(find.byType(RunWatchScreen));
  RunTracker get tracker => run.tracker!;

  Future<void> start() async {
    await tap(_key('rd_start'));
    await tap(_key('rw_count'));
  }

  Future<void> go(double to, double speed) async {
    while (meters < to && tracker.state == RunState.running) {
      ms += 1000;
      meters += speed;
      await fix();
    }
    await t.pump();
  }

  /// Over the line of the PET कोच: 50 m of jogging, then the result.
  Future<void> jog() async {
    expect(_key('cl_result'), findsOneWidget);
    for (var i = 0; i < 25 && t.any(_key('cl_result')); i++) {
      ms += 1000;
      meters += 2.5;
      await fix();
    }
    expect(_key('cl_result'), findsNothing);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> end() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 100));
  }
}

/// The picture behind the pages is read from the disk.
Future<void> art(WidgetTester t) async {
  await t.runAsync(() => precacheImage(PageBack.stadiumArt, t.element(find.byType(Scaffold).first)));
  await t.pump();
}

Future<void> shot(String n) async {
  if (_shots.isEmpty || !autoUpdateGoldenFiles) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots$n.png'));
}

/// Nothing overflows, nothing is cut, no "…".
void neat(WidgetTester t, String what) {
  expect(t.takeException(), isNull, reason: what);
  for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
    expect(p.didExceedMaxLines, isFalse, reason: '$what: ${p.text.toPlainText()}');
    expect(p.text.toPlainText().contains('…'), isFalse, reason: '$what: ${p.text.toPlainText()}');
  }
}

void theme(String x) {
  Duo.light = x != 'dark';
  Duo.simple = x == 'white';
}

PetTestEntry _entry(int day, PetResults r) => PetTestEntry(date: DateTime(2026, 12, day), exam: PetExam.sipahi, gender: m, results: r);
final _log = [
  _entry(12, const PetResults(runSeconds: 335, highJumpInches: 48, shotPutInches: 210)),
  _entry(20, const PetResults(runSeconds: 318, highJumpInches: 50, shotPutInches: 214)),
];

void main() {
  setUpAll(loadFonts);
  tearDown(() => theme('dark'));

  testWidgets('पूरी दौड़: पहली बार खुला ऐप → परीक्षा → लक्ष्य → गिनती → धीमे, लय में, ज़्यादा तेज़ → नतीजा', (t) async {
    final h = Host(t, chosen: false)..settings = const RunSettings(sun: false);
    await h.open();
    // पहली बार भी बीच में कोई पन्ना नहीं: शुरू का बटन चालू, परीक्षा ऊपर की पट्टी से बदलती है
    expect(_key('rd_exams'), findsNothing);
    expect(t.widget<StartBtn>(_key('rd_start')).onTap, isNotNull);
    neat(t, 'first open');
    await shot('step_1_first_open');
    await h.tap(_key('ph_exam'));
    await h.tap(_key('rd_exam_sipahi'));
    expect((h.exam, h.chosen), (PetExam.sipahi, true));
    expect(_key('rd_exams'), findsNothing);
    await shot('step_2_exam');
    await h.tap(_key('rw_target_300'));
    expect(h.targets, {'sipahi_male': 300});
    await shot('step_3_ready');

    await h.tap(_key('rd_start'));
    expect(find.byType(RunWatchScreen), findsOneWidget);
    expect(h.voice.said, ['तीन']);
    expect(h.run.watch.value.count, 3);
    await shot('step_4_countdown');
    await t.pump(const Duration(seconds: 1));
    expect((h.voice.said.last, h.run.watch.value.count), ('दो', 2));
    await t.pump(const Duration(seconds: 1));
    h.ms = 7000; // the clock runs on; the watch starts at zero with "दौड़ो!"
    expect(h.run.tracker, isNull);
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(h.voice.said, ['तीन', 'दो', 'एक', 'मनोज, दौड़ शुरू।']);
    expect((h.tracker.state, h.tracker.elapsedMs), (RunState.running, 0));
    expect(h.gps.modes.last, isTrue, reason: 'foreground service from the countdown on');
    await h.fix();

    // धीमे
    await h.go(405, 5.2);
    expect(h.run.cue, RunCue.faster);
    expect(_key('rw_cue_faster'), findsOneWidget);
    neat(t, 'slow');
    await shot('step_5_slow');
    // लय में
    await h.go(605, 5.6);
    expect(h.run.cue, RunCue.onPace);
    neat(t, 'on pace');
    await shot('step_6_on_pace');
    // ज़रूरत से ज़्यादा तेज़
    await h.go(1010, 6.6);
    expect(h.run.cue, RunCue.slower);
    neat(t, 'fast');
    await shot('step_7_fast');
    await h.go(1700, 5.6);
    expect(find.text('दौड़ पूरी!'), findsOneWidget);
    neat(t, 'result');
    await shot('step_8_result');
    await h.tap(find.text('सहेजें'));
    expect(h.runs.single.reachedTarget, isTrue);
    await h.tap(find.text('ठीक है'));
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.byType(RunWatchScreen), findsNothing);
    expect(_key('rd_start'), findsOneWidget);
    await h.end();
  });

  if (_shots.isEmpty) return;
  testWidgets('बाक़ी चित्र', (t) async {
    final h = Host(t)..pet = _log;
    await h.open();
    await h.tap(_key('rd_gear'));
    await shot('settings');
    await h.tap(_key('rd_look_row'));
    await shot('settings_look');
    await h.end();
    final p = Host(t)..pet = _log;
    await p.open();
    await shot('ready_everyday');
    await p.tap(_key('rd_menu'));
    await shot('menu');
    await p.end();
    final q = Host(t)..pet = _log;
    await q.open();
    await openProgress(t);
    await t.pump(const Duration(seconds: 1));
    await shot('progress_open');
    await q.end();
    for (final look in WatchLook.values) {
      final r = Host(t, settings: RunSettings(sun: false, look: look));
      await r.open();
      await r.start();
      await r.go(805, 5.0);
      await shot('look_${look.name}');
      await r.end();
    }
    for (final x in ['light', 'white']) {
      theme(x);
      final r = Host(t, settings: const RunSettings(sun: false))..pet = _log;
      await r.open();
      await shot('${x}_ready');
      await r.tap(_key('rd_gear'));
      await shot('${x}_settings');
      await r.end();
      final u = Host(t, settings: const RunSettings(sun: false), chosen: false);
      await u.open();
      await shot('${x}_first_open');
      await u.end();
      final v = Host(t, settings: const RunSettings(sun: false));
      await v.open();
      await v.start();
      await v.go(805, 5.0);
      await shot('${x}_run');
      await v.end();
    }
    theme('dark');
    final z = Host(t, settings: const RunSettings());
    await z.open();
    await z.start();
    await z.go(805, 5.0);
    await shot('sunlight_run');
    await z.end();
    final e = Host(t, lang: 'en')
      ..pet = _log
      ..name = 'Manoj';
    await e.open();
    await shot('en_ready');
    await e.start();
    await e.go(805, 5.0);
    await shot('en_run');
    await e.end();
    final k = Host(t, exam: PetExam.sscgd);
    await k.open();
    await shot('5km_ready');
    await k.start();
    await k.go(3300, 3.6);
    await shot('5km_run');
    await k.tap(_key('rw_pause'));
    await shot('5km_paused');
    await k.end();
    final n = Host(t, w: 320, h: 640, scale: 1.3);
    await n.open();
    await shot('s320_ready');
    await n.start();
    await n.go(805, 5.0);
    await shot('s320_run');
    await n.end();
    final d = Host(t)..gps.access = LocationAccess.denied;
    await d.open();
    await d.tap(_key('rd_start'));
    await shot('denied');
    await d.end();
  });
}
