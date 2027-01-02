// हर पन्ना, शीट, डायलॉग और दशा एक जगह: `--update-goldens` पर चित्र बनते हैं; बिना उसके वही पन्ने तीनों थीम और दोनों भाषाओं में
// 320×640 @1.3 पर परखे जाते हैं (कुछ कटे नहीं, "…" नहीं, पट्टी/बटन तय ऊँचाई से ऊँचे नहीं, अक्षर अपनी ज़मीन पर साफ़)।
// नीचे के नाम और आँकड़े केवल टेस्ट के लिए हैं।
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/home_widgets.dart' show PSlab;
import 'package:oprep_physical/src/screens/photo_strip.dart' show PhotoActions, PhotoView;
import 'package:oprep_physical/src/widgets/celebration.dart' show CelebrationBurst, showCelebration;
import 'package:oprep_style/oprep_style.dart';

import 'home_test.dart' as ht;
import 'photo_strip_test.dart' as p;
import 'report_test.dart' as r;
import 'support.dart';

const m = PetGender.male, f = PetGender.female;

enum Look { dark, light, white }

void setLook(Look l) {
  Duo.light = l != Look.dark;
  Duo.simple = l == Look.white;
}

class _Gps implements RunLocationSource {
  _Gps([this.access = LocationAccess.granted]);
  final LocationAccess access;
  final ctl = StreamController<RunFix>.broadcast();
  @override
  Future<LocationAccess> check() async => access;
  @override
  Future<LocationAccess> request() async => access;
  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) => ctl.stream;
  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

/// गाँव का टेढ़ा-मेढ़ा चक्कर, हर क़दम एक मीटर
final List<Offset> _loop = () {
  Offset at(double a) {
    final x = 60 + 13 * math.sin(2 * a + .6) + 6 * math.sin(3 * a) + 3 * math.cos(5 * a);
    return Offset(1.3 * x * math.cos(a), x * math.sin(a));
  }

  final out = [at(-2.2)];
  for (var a = -2.2; out.length < 6000; a += .0005) {
    if ((at(a) - out.last).distance >= 1) out.add(at(a));
  }
  return out;
}();

RunFix _fix(double meters, [double acc = 4]) {
  final o = _loop[meters.round()];
  return RunFix(lat: 25.6 + o.dy / 111195.0802, lon: 87.9 + o.dx / (111195.0802 * math.cos(25.6 * math.pi / 180)), accuracy: acc);
}

RunSession _saved(DateTime at, double speed, {PetExam exam = PetExam.sipahi, double? stop}) {
  var now = Duration.zero;
  final goal = PetEngine.rules(exam, m).run!.distanceMeters!;
  final tr = RunTracker(targetMeters: goal, clock: () => now)..start();
  for (var s = 0; tr.state != RunState.finished && s * speed < (stop ?? goal + 20); s++) {
    now = Duration(seconds: s);
    tr.addFix(_fix(s * (speed + .25 * math.sin(s / 60))));
  }
  if (tr.state != RunState.finished) tr.stop();
  return tr.toSession(startedAt: at, exam: exam, gender: m);
}

final _runs = [
  _saved(DateTime(2026, 12, 20, 6), 4.75),
  _saved(DateTime(2026, 12, 25, 6), 5.05),
  _saved(DateTime(2026, 12, 23, 6), 4.9, stop: 900),
];
final _weights = [
  for (final (i, kg) in [64.0, 63.2, 62.5, 62.9, 61.8].indexed) WeightEntry(date: DateTime(2026, 8 + i, 2), kg: kg),
];

/// एक दृश्य का मंच: नाप, थीम, भाषा
class Stage {
  Stage(this.t, {this.w = 360, this.h = 800, this.scale = 1, this.lang = 'hi'});
  final WidgetTester t;
  final double w, h, scale;
  final String lang;
  late final s = PStrings(lang);

  void size([double? height]) {
    t.view.physicalSize = Size(w * 2, (height ?? h) * 2);
    t.view.devicePixelRatio = 2;
  }

  Future<void> show(Widget home, {bool still = true, bool open = true}) async {
    size();
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      theme: physicalTheme(),
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: still), child: x!),
      home: home,
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    if (open) await openProgress(t);
  }

  /// सूची जितनी लंबी है उतनी ऊँची स्क्रीन: पूरा पन्ना एक चित्र में
  Future<void> full() async {
    const tall = 9000.0;
    size(tall);
    await t.pumpAndSettle();
    final list = pageList, box = t.getRect(list);
    var end = box.top;
    for (final e in find.descendant(of: list, matching: find.byWidgetPredicate((w) => w is RichText || w is EditableText || w is DecoratedBox || w is CustomPaint)).evaluate()) {
      final o = e.renderObject! as RenderBox;
      if (o.hasSize) end = math.max(end, o.localToGlobal(o.size.bottomLeft(Offset.zero)).dy);
    }
    size(math.max(h, (end + 16 + tall - box.bottom).ceilToDouble()));
    await t.pumpAndSettle();
  }

  Future<void> tap(Finder x) async {
    if (x.evaluate().isEmpty) await t.scrollUntilVisible(x, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(x);
    await t.pumpAndSettle();
    await t.tap(x);
    await t.pumpAndSettle();
  }

  Future<void> tapText(String key) => tap(find.text(s.t(key)).last);

  Widget home({PetExam exam = PetExam.sipahi, PetGender g = m, List<PetTestEntry>? log, List<RunSession>? runs, List<PhotoRef>? photos, bool bar = true, bool chosen = true}) => PhysicalHome(
        exam: exam,
        examChosen: chosen,
        gender: g,
        lang: lang,
        now: p.today,
        showAppBar: bar,
        petHistory: log ??
            [
              ...p.entries,
              for (final x in ht.sample(m))
                if (x.exam == PetExam.daroga || x.exam == PetExam.agniveer) x,
            ],
        runHistory: runs ?? _runs,
        weightLog: _weights,
        profile: const BodyProfile(heightCm: 168, ageYears: 21),
        onPetTestDeleted: (_) {},
        onRunDeleted: (_) {},
        onShareReport: (_, _) {},
        photos: photos ?? [p.photo(13), p.photo(21), p.photo(26)],
        onAddPhoto: (_, _) {},
        onDeletePhoto: (_) {},
        onSharePhoto: (_) {},
        photoBuilder: p.sample,
        onShareRun: (_) {},
      );

  Future<void> strip(String id, [PetExam x = PetExam.sipahi]) => tap(find.byKey(ValueKey('ph_striphead_${x.id}_$id')));

  // ---- रनिंग घड़ी
  late _Gps _gps;
  var sec = 0;
  var meters = 0.0;
  RunTracker get tracker => t.state<RunWatchScreenState>(find.byType(RunWatchScreen)).tracker!;

  Future<void> watch({bool sun = true, WatchLook look = WatchLook.classic, PetExam exam = PetExam.sipahi, LocationAccess access = LocationAccess.granted, double? acc = 4}) async {
    _gps = _Gps(access);
    sec = 0;
    meters = 0;
    await show(RunWatchScreen(
      exam: exam,
      gender: m,
      lang: lang,
      locationSource: _gps,
      voice: const SilentRunVoice(),
      settings: RunSettings(sun: sun, look: look),
      clock: () => Duration(milliseconds: sec * 1000 + (sec == 0 ? 0 : 347)),
      coachName: lang == 'hi' ? 'मनोज' : 'Manoj',
      history: _runs,
      onShareRun: (_) {},
    ));
    if (acc != null) _gps.ctl.add(_fix(0, acc));
    await t.pump();
    await t.pump();
  }

  Future<void> start() async {
    await startRun(t, s.t('start_run'));
  }

  Future<void> go(double to, double speed) async {
    while (meters < to && tracker.state == RunState.running) {
      sec++;
      meters += speed;
      _gps.ctl.add(_fix(meters));
      await t.pump(const Duration(milliseconds: 1));
    }
    await t.pump();
    await t.pump();
  }

  Future<void> live({PetExam exam = PetExam.sipahi, double to = 910, double speed = 5.52, bool sun = true, WatchLook look = WatchLook.classic}) async {
    await watch(exam: exam, sun: sun, look: look);
    await start();
    await go(to, speed);
  }

  Future<void> done({PetExam exam = PetExam.sipahi, List<double> speeds = const [5.7, 5.5, 5.3, 5.0]}) async {
    await live(exam: exam, to: 0);
    for (final (i, v) in speeds.indexed) {
      await go(i == speeds.length - 1 ? 5900 : (i + 1) * 400, v);
    }
  }

  Future<void> sheet(PetEvent e, [List<String> values = const [], bool save = false]) async {
    await show(home());
    await strip(e.id);
    await tapText(e == PetEvent.run ? 'ev_write_time' : 'ev_write');
    for (final (i, v) in values.indexed) {
      await t.enterText(find.byType(TextField).at(i), v);
    }
    await t.pumpAndSettle();
    if (save) await tapText('save');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
  }

  Future<void> photoView({bool missing = false}) async {
    await show(PhotoView(photo: p.photo(26), value: 53, rule: PetEngine.rules(PetExam.sipahi, m).rule(PetEvent.highJump)!, s: s,
        actions: PhotoActions(onAdd: (_, _) {}, onDelete: (_) {}, onShare: (_) {}, builder: missing ? null : p.sample)));
    if (missing) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await t.pumpAndSettle();
    }
  }
}

/// दृश्य: नाम → मंच सजाना। नाम के आगे का अंक पन्नों का क्रम है।
final scenes = <String, Future<void> Function(Stage)>{
  '00_first_open': (x) => x.show(x.home(chosen: false), open: false),
  '00_ready': (x) => x.show(x.home(), open: false),
  '00_ready_pass_only': (x) => x.show(x.home(exam: PetExam.daroga), open: false),
  '00_ready_5km': (x) => x.show(x.home(exam: PetExam.sscgd), open: false),
  '00_ready_tab': (x) => x.show(Scaffold(body: x.home(bar: false)), open: false),
  '00_settings': (x) async {
    await x.show(x.home(), open: false);
    await openSettings(x.t);
  },
  '00_settings_name': (x) async {
    await x.show(x.home(), open: false);
    await openSettings(x.t);
    await x.tap(find.byKey(const ValueKey('rd_name_row')));
  },
  '00_settings_look': (x) async {
    await x.show(x.home(), open: false);
    await openSettings(x.t);
    await x.tap(find.byKey(const ValueKey('rd_look_row')));
  },
  '00_settings_feedback': (x) async {
    await x.show(x.home(), open: false);
    await openSettings(x.t, feedback: true);
  },
  '00_menu': (x) async {
    await x.show(x.home(), open: false);
    await x.tap(find.byKey(const ValueKey('rd_menu')));
  },
  '01_home': (x) async {
    await x.show(x.home());
    await x.full();
  },
  '02_home_empty': (x) async {
    await x.show(x.home(log: const [], runs: const []));
    await x.full();
  },
  '03_home_no_pet': (x) async => x.show(x.home(exam: PetExam.ntpc)),
  '04_home_agniveer': (x) async {
    await x.show(x.home(exam: PetExam.agniveer));
    await x.full();
  },
  '05_total_bars': (x) async {
    await x.show(x.home());
    await x.strip('total');
    await x.full();
  },
  '06_run_open': (x) async {
    await x.show(x.home());
    await x.strip('run');
    await x.full();
  },
  '07_run_line': (x) async {
    await x.show(x.home());
    await x.strip('run');
    await x.tapText('g_line');
    await x.full();
  },
  '08_jump_photos': (x) async {
    await x.show(x.home());
    await x.strip('high_jump');
    await x.full();
  },
  '09_few_data': (x) async {
    await x.show(x.home(log: p.entries.take(2).toList(), runs: const [], photos: const []));
    await x.strip('shot_put');
    await x.full();
  },
  '10_other_exam': (x) async {
    await x.show(x.home());
    await x.tap(find.byKey(const ValueKey('ph_box_daroga')));
    await x.strip('long_jump', PetExam.daroga);
    await x.full();
  },
  '11_exam_picker': (x) async {
    await x.show(x.home(), open: false);
    await x.tap(find.byKey(const ValueKey('ph_exam')));
  },
  '12_share_sheet': (x) async {
    await x.show(x.home());
    await x.tap(find.byKey(const ValueKey('ph_share_sipahi')));
  },
  '13_entry_sheet': (x) => x.sheet(PetEvent.highJump),
  '14_entry_sheet_value': (x) => x.sheet(PetEvent.run, ['5', '12']),
  '15_entry_sheet_error': (x) => x.sheet(PetEvent.run, ['5', '75'], true),
  '16_entry_sheet_sure': (x) => x.sheet(PetEvent.run, ['3', '10'], true),
  '17_edit_sheet': (x) async {
    await x.show(x.home());
    await x.strip('high_jump');
    await x.tap(find.byTooltip(x.s.t('pl_edit')).first);
    FocusManager.instance.primaryFocus?.unfocus();
    await x.t.pumpAndSettle();
  },
  '18_delete_dialog': (x) async {
    await x.show(x.home());
    await x.strip('high_jump');
    await x.tap(find.byTooltip(x.s.t('pl_delete')).first);
  },
  '19_celebration': (x) async {
    await x.show(x.home(), still: false);
    showCelebration(x.t.element(pageList), title: x.s.t('c_record'), sub: eventName(x.s, PetEvent.run));
    await x.t.pump();
    await x.t.pump(const Duration(milliseconds: 330));
  },
  '20_celebration_still': (x) async {
    await x.show(x.home());
    showCelebration(x.t.element(pageList), title: x.s.t('c_testPass'), sub: examName(x.s, PetExam.sipahi));
    await x.t.pump();
  },
  '21_toast': (x) async {
    await x.sheet(PetEvent.run, ['5', '30']);
    await x.tapText('save');
    await x.t.pump(const Duration(milliseconds: 300));
  },
  '22_test_entry': (x) async {
    await x.show(PetEntryScreen(exam: PetExam.agniveer, gender: m, lang: x.lang, date: p.today, onSave: (_) {}));
    await x.full();
  },
  '23_test_entry_filled': (x) async {
    await x.show(PetEntryScreen(exam: PetExam.sipahi, gender: m, lang: x.lang, date: p.today, onSave: (_) {}, initial: p.entries[3]));
    await x.full();
  },
  '24_test_entry_sure': (x) async {
    await x.show(PetEntryScreen(exam: PetExam.daroga, gender: m, lang: x.lang, date: p.today, onSave: (_) {}, initial: ht.entry(9, PetExam.daroga, m, PetResults(runSeconds: 170, longJumpInches: ftIn(35)))));
    await x.full();
    await x.tapText('save');
    await x.full();
  },
  '25_watch_ready': (x) async {
    await x.watch();
    await x.full();
  },
  '26_watch_pass_only': (x) async {
    await x.watch(exam: PetExam.daroga);
    await x.full();
  },
  '27_watch_searching': (x) => x.watch(acc: null),
  '28_watch_weak': (x) async {
    await x.watch(acc: 48);
    await x.full();
  },
  '29_watch_voice_test': (x) async {
    await x.watch();
    await openSettings(x.t, feedback: true);
    await x.tap(find.byKey(const ValueKey('rw_voice_test')));
  },
  '30_watch_voice_off': (x) async {
    await x.watch();
    await x.tap(find.byKey(const ValueKey('rd_voice')));
  },
  '31_denied': (x) async {
    await x.watch(access: LocationAccess.denied);
    await x.full();
  },
  '32_denied_forever': (x) => x.watch(access: LocationAccess.deniedForever),
  '33_gps_off': (x) => x.watch(access: LocationAccess.serviceOff),
  '34_no_gps': (x) => x.watch(access: LocationAccess.unsupported),
  '35_live_start': (x) => x.live(to: 60),
  '36_live': (x) => x.live(),
  '37_live_no_sun': (x) => x.live(sun: false),
  '34_countdown': (x) async {
    await x.watch();
    await x.t.tap(find.text(x.s.t('start_run')));
    await x.t.pump();
  },
  '37_live_no_sun_digital': (x) async => x.live(sun: false, look: WatchLook.digital),
  '37_live_no_sun_track': (x) async => x.live(sun: false, look: WatchLook.track),
  '37_live_no_sun_racing': (x) async => x.live(sun: false, look: WatchLook.racing),
  '38_live_fail': (x) => x.live(to: 700, speed: 3.6),
  '39_live_paused': (x) async {
    await x.live();
    await x.t.tap(find.byKey(const ValueKey('rw_pause')));
    await x.t.pump();
  },
  '40_live_5km': (x) => x.live(exam: PetExam.sscgd, to: 3300, speed: 3.5),
  '41_stop_dialog': (x) async {
    await x.live();
    await x.t.tap(find.byKey(const ValueKey('rw_stop')));
    await x.t.pumpAndSettle();
  },
  '42_done': (x) async {
    await x.done();
    await x.full();
  },
  '43_done_fail': (x) async {
    await x.done(speeds: [4.2]);
    await x.full();
  },
  '44_done_pass_only': (x) async {
    await x.done(exam: PetExam.daroga, speeds: [5.0, 4.8, 4.5]);
    await x.full();
  },
  '45_not_reached': (x) async {
    await x.live();
    await x.t.tap(find.byKey(const ValueKey('rw_stop')));
    await x.t.pumpAndSettle();
    await x.t.tap(find.text(x.s.t('stop')).last);
    await x.t.pumpAndSettle();
    await x.full();
  },
  '46_saved': (x) async {
    await x.done();
    await x.tapText('save');
    await x.t.pump(const Duration(milliseconds: 400));
  },
  '47_history': (x) async {
    await x.show(RunHistoryScreen(runs: _runs, exam: PetExam.sipahi, gender: m, lang: x.lang, onShareRun: (_) {}));
    await x.full();
  },
  '48_history_exams': (x) async {
    await x.show(RunHistoryScreen(
        runs: [..._runs, _saved(DateTime(2026, 12, 22, 6), 4.6, exam: PetExam.agniveer), _saved(DateTime(2026, 12, 18, 6), 4, exam: PetExam.daroga)],
        exam: PetExam.agniveer, gender: m, lang: x.lang));
  },
  '49_history_empty': (x) => x.show(RunHistoryScreen(runs: const [], exam: PetExam.sipahi, gender: m, lang: x.lang)),
  '50_run_detail': (x) async {
    await x.show(RunDetailScreen(run: _runs[1], lang: x.lang, onShareRun: (_) {}));
    await x.full();
  },
  '51_run_detail_short': (x) async {
    await x.show(RunDetailScreen(run: _runs[2], lang: x.lang, onShareRun: (_) {}));
    await x.full();
  },
  '52_workouts': (x) async {
    await x.show(WorkoutsScreen(lang: x.lang, focus: PetEvent.highJump, events: const [PetEvent.run, PetEvent.highJump, PetEvent.shotPut]));
    await x.full();
  },
  '53_rules': (x) async {
    await x.show(PetRulesScreen(exam: PetExam.sipahi, gender: m, lang: x.lang));
    await x.full();
  },
  '54_rules_pass_only': (x) async {
    await x.show(PetRulesScreen(exam: PetExam.daroga, gender: f, lang: x.lang));
    await x.full();
  },
  '55_rules_agniveer': (x) async {
    await x.show(PetRulesScreen(exam: PetExam.agniveer, gender: m, lang: x.lang));
    await x.full();
  },
  '56_bmi': (x) async {
    await x.show(BmiScreen(exam: PetExam.sipahi, gender: m, lang: x.lang, now: p.today, profile: const BodyProfile(heightCm: 168, ageYears: 21), weightLog: _weights));
    await x.full();
  },
  '57_bmi_army': (x) async {
    await x.show(BmiScreen(
        exam: PetExam.agniveer, gender: m, lang: x.lang, now: p.today, profile: const BodyProfile(heightCm: 171, ageYears: 18, ageMonths: 6), weightLog: [WeightEntry(date: DateTime(2026, 12, 2), kg: 74)]));
    await x.full();
  },
  '58_bmi_empty': (x) async {
    await x.show(BmiScreen(exam: PetExam.homeguard, gender: f, lang: x.lang, now: p.today));
    await x.full();
  },
  '59_photo': (x) => x.photoView(),
  '60_photo_delete': (x) async {
    await x.photoView();
    await x.tapText('ph_delete');
  },
  '61_photo_missing': (x) => x.photoView(missing: true),
  '62_photo_source': (x) async {
    await x.show(Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => showPhotoSourceSheet(c, lang: x.lang, date: p.today), child: const Text('x')))));
    await x.tap(find.text('x'));
  },
};

/// निदेशक की तुलना के लिए: हर रूप का नमूना
const few = ['00_first_open', '00_ready', '00_settings', '00_menu', '01_home', '04_home_agniveer', '06_run_open', '08_jump_photos', '14_entry_sheet_value', '16_entry_sheet_sure', '23_test_entry_filled', '25_watch_ready', '36_live', '42_done', '47_history', '53_rules', '56_bmi'];

Future<void> end(WidgetTester t) async {
  await t.pump(const Duration(seconds: 8));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 100));
}

void main() {
  setUpAll(loadFonts);
  tearDown(() {
    setLook(Look.dark);
  });

  if (autoUpdateGoldenFiles) {
    // केवल चित्र। सब रूप चाहिए तो --dart-define=ALL=1
    const all = bool.hasEnvironment('ALL');
    for (final (look, w, hh, scale) in [
      (Look.dark, 360.0, 800.0, 1.0),
      (Look.light, 360.0, 800.0, 1.0),
      (Look.white, 360.0, 800.0, 1.0),
      (Look.dark, 320.0, 640.0, 1.3),
    ]) {
      for (final MapEntry(key: name, value: scene) in scenes.entries) {
        final tag = scale > 1 ? 's320' : look.name;
        if (tag != 'dark' && !all && !few.contains(name)) continue;
        testWidgets('चित्र $tag $name', (t) async {
          addTearDown(t.view.reset);
          setLook(look);
          await scene(Stage(t, w: w, h: hh, scale: scale));
          await golden(find.byType(MaterialApp), '${tag}_$name');
          await end(t);
        });
      }
    }
    testWidgets('चित्र: रिपोर्ट और दौड़ का कार्ड', (t) => t.runAsync(() async {
          final d = ReportInput(exam: PetExam.sipahi, gender: m, entries: p.entries, runs: _runs, studentName: 'राहुल कुमार', date: p.today);
          Future<void> put(ui.Image i, String n) async {
            await r.save(i, n);
            i.dispose();
          }

          await put(await renderReportPoster(d), 'doc_70_poster');
          for (final (i, x) in (await renderReportPages(d)).indexed) {
            await put(x, 'doc_7${i + 1}_page');
          }
          final few = ReportInput(exam: PetExam.daroga, gender: m, entries: [ht.entry(20, PetExam.daroga, m, const PetResults(runSeconds: 380, highJumpInches: 50), month: 12)], date: p.today);
          await put(await renderReportPoster(few), 'doc_73_poster_few');
          await put(await buildRunCard(run: _runs[1], studentName: 'राहुल कुमार', history: _runs), 'doc_74_run_card');
          await put(await buildRunCard(run: _runs[2], studentName: 'राहुल कुमार', history: _runs), 'doc_75_run_card_short');
        }));
    return;
  }

  for (final look in Look.values) {
    for (final lang in ['hi', 'en']) {
      for (final MapEntry(key: name, value: scene) in scenes.entries) {
        testWidgets('साफ़ 320×640 @1.3 ${look.name} $lang $name', (t) async {
          addTearDown(t.view.reset);
          setLook(look);
          await scene(Stage(t, w: 320, h: 640, scale: 1.3, lang: lang));
          await expectNeat(t, '${look.name} $lang $name');
          await end(t);
        });
      }
    }
  }
}

double _ratio(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return math.max(x, y) / math.min(x, y);
}

/// दिखने वाली ऊँचाई: सबसे बाहर का रंगा हुआ डिब्बा
double? _visible(Element e) {
  double? out;
  void walk(Element x) {
    if (out != null) return;
    final o = x.renderObject;
    if (o is RenderDecoratedBox && x.widget is DecoratedBox) {
      out = o.size.height;
      return;
    }
    x.visitChildElements(walk);
  }

  e.visitChildElements(walk);
  return out;
}

/// कुछ कटा नहीं, "…" नहीं, पर्दे के किनारे से सटा नहीं, पट्टी/बटन 40 से ऊँचे नहीं (एक पंक्ति वाले), और अक्षर अपनी ज़मीन पर साफ़।
Future<List<String>> audit(WidgetTester t, String what) async {
  final bad = <String>[];
  if (t.takeException() case final e?) bad.add('exception: ${'$e'.split('\n').first}');
  final screen = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  for (final type in [OpBtn, PSlab, OpChip]) {
    for (final e in find.byType(type).evaluate()) {
      final v = _visible(e), lines = find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.byType(RichText)).evaluate().map((x) => x.renderObject).whereType<RenderParagraph>();
      final many = lines.any((l) => l.maxLines != 1 && l.size.height > l.text.style!.fontSize! * l.textScaler.scale(1) * 2);
      if (v != null && v > (many ? 56 : 40.01)) bad.add('ऊँचा $type $v ${lines.map((l) => l.text.toPlainText())}');
    }
  }
  await t.runAsync(() async {
    final img = await captureImage(find.byType(MaterialApp).evaluate().single);
    final data = (await img.toByteData())!, w = img.width, k = w / screen.width;
    img.dispose();
    for (final e in find.byType(RichText).evaluate()) {
      final x = e.renderObject! as RenderParagraph, text = x.text.toPlainText();
      if (x.didExceedMaxLines) bad.add('कटा: $text');
      if (text.contains('…')) bad.add('…: $text');
      if (text.trim().isEmpty || !x.hasSize || !x.attached || (x.text as TextSpan).style?.fontFamily == 'MaterialIcons') continue;
      final rect = MatrixUtils.transformRect(x.getTransformTo(null), Offset.zero & x.size);
      if (rect.left.isNaN || rect.top.isNaN) continue; // सूची का वह हिस्सा जो पर्दे से बाहर है, बनता ही नहीं
      final r = rect;
      if (!screen.overlaps(r) || r.isEmpty) continue;
      final side = Scrollable.maybeOf(e, axis: Axis.horizontal) != null; // खिसकने वाली फ़ोटो-पट्टी किनारे पर कटती ही है
      if (!side && (r.left < 3.9 || r.right > screen.right - 3.9)) bad.add('किनारे से सटा: $text $r');
      // किसी और परत (शीट, जश्न) के नीचे दबा या धुँधला पाठ नहीं परखते
      var skip = false;
      e.visitAncestorElements((a) {
        final o = a.widget;
        if (o is Opacity && o.opacity < 1 || o is Visibility && !o.visible) skip = true;
        return !skip;
      });
      // सूची के किनारे पर आधा दबा पाठ
      e.visitAncestorElements((a) {
        if (a is RenderObjectElement && a.renderObject is RenderAbstractViewport) {
          final o = a.renderObject as RenderBox, box = MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size);
          if (r.top < box.top - 1 || r.bottom > box.bottom + 1) skip = true;
        }
        return !skip;
      });
      final route = ModalRoute.of(e);
      final party = find.byType(CelebrationBurst);
      if (party.evaluate().isNotEmpty && e.findAncestorWidgetOfExactType<CelebrationBurst>() == null) skip = true;
      if (skip || route != null && !route.isCurrent) continue;
      // ज़मीन = इस आयत में अक्षर के रंग से अलग सबसे आम रंग (ढाल में हर पंक्ति का रंग ज़रा अलग होता है)
      final count = <int, int>{};
      final q = Rect.fromLTRB(r.left * k, r.top * k, r.right * k, r.bottom * k).intersect(Offset.zero & Size(w.toDouble(), data.lengthInBytes / 4 / w)).deflate(1);
      var all = 0;
      for (var yy = q.top.ceil(); yy < q.bottom.floor(); yy++) {
        for (var xx = q.left.ceil(); xx < q.right.floor(); xx++) {
          final o = (yy * w + xx) * 4;
          final c = data.getUint8(o) >> 3 << 16 | data.getUint8(o + 1) >> 3 << 8 | data.getUint8(o + 2) >> 3;
          count[c] = (count[c] ?? 0) + 1;
          all++;
        }
      }
      if (all < 40) continue;
      Color of(int c) => Color.fromARGB(255, (c >> 16 & 31) * 8 + 4, (c >> 8 & 31) * 8 + 4, (c & 31) * 8 + 4);
      double worst(Color ink) {
        final far = count.entries.where((c) => _ratio(of(c.key), Color.alphaBlend(ink, of(c.key))) > 1.35).toList()..sort((a, b) => b.value - a.value);
        if (far.fold(0, (a, c) => a + c.value) < all * .25) return 1;
        final ground = of(far.first.key);
        return _ratio(Color.alphaBlend(ink, ground), ground);
      }

      x.text.visitChildren((span) {
        if (span is TextSpan && (span.text ?? '').trim().isNotEmpty) {
          // दायरे की शैली ऊपर से मिलती है; Text का रंग सबसे ऊपर वाले span पर
          final style = (x.text.style ?? const TextStyle()).merge(span.style);
          final c = style.color;
          if (c != null && RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(span.text!)) {
            final v = worst(c), size = style.fontSize ?? 14;
            if (v < (size >= 17 ? 3 : 4.2)) bad.add('फीका ${v.toStringAsFixed(1)}: "${span.text}" ${size.round()}');
          }
        }
        return true;
      });
    }
  });
  return bad;
}

Future<void> expectNeat(WidgetTester t, String what) async => expect(await audit(t, what), isEmpty, reason: what);
