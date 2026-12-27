// QA (केवल runner पर): असली RecordService से रिकॉर्डिंग। परिदृश्य /data/local/tmp/qa_scenario में, काम "QA DO <x>" छापकर rec_drive.py से।
import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;
import 'package:oprep/widgets/record_layer.dart' show FaceCam;

// ignore: avoid_print
void say(String s) => print('QA $s');
Finder k(String x) => find.byKey(ValueKey(x));
bool has(Finder f) => f.evaluate().isNotEmpty;
RecordingController get rc => RecordingController.instance;

Future<void> wait(WidgetTester t, int ms) => Future<void>.delayed(Duration(milliseconds: ms)).then((_) => t.pump());
Future<bool> until(WidgetTester t, String what, bool Function() ok, {int sec = 60}) async {
  final w = Stopwatch()..start();
  while (!ok() && w.elapsed.inSeconds < sec) {
    await wait(t, 100);
  }
  final r = ok();
  say('${r ? 'OK' : 'FAIL'} $what (${w.elapsedMilliseconds} ms)');
  return r;
}

Future<void> tap(WidgetTester t, String key) async {
  if (!has(k(key))) return say('FAIL बटन नहीं: $key');
  await t.tap(k(key).first, warnIfMissed: false);
  await wait(t, 300);
}

/// 1 kHz, 100 ms
Uint8List beep() {
  const rate = 44100, n = 4410;
  final b = ByteData(44 + n * 2);
  void s(int at, String x) => [for (var i = 0; i < x.length; i++) b.setUint8(at + i, x.codeUnitAt(i))];
  s(0, 'RIFF');
  b.setUint32(4, 36 + n * 2, Endian.little);
  s(8, 'WAVEfmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  s(36, 'data');
  b.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    b.setInt16(44 + i * 2, (28000 * sin(2 * pi * 1000 * i / rate)).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

final flash = ValueNotifier(false);
late AudioPlayer player;

/// चमक बदलने से स्क्रीन पर बनने तक की देरी (emulator धीमा है): तालमेल के नाप से घटाने के लिए
final frames = <FrameTiming>[];
final lat = <int>[];

Future<void> marker(WidgetTester t) async {
  await player.stop(); // SoundPool: बिना stop के दूसरी बार नहीं बजता
  frames.clear();
  final t0 = Timeline.now;
  flash.value = true;
  unawaited(player.resume());
  await wait(t, 500);
  flash.value = false;
  unawaited(Future<void>.delayed(const Duration(seconds: 3), () {
    final f = frames.where((x) => x.timestampInMicroseconds(FramePhase.buildStart) >= t0);
    if (f.isEmpty) return;
    lat.add((f.first.timestampInMicroseconds(FramePhase.rasterFinish) - t0) ~/ 1000);
    if (lat.length >= 24) {
      lat.sort();
      say('LAT चमक बनने में देरी ms: ${lat[2]} / ${lat[12]} / ${lat[21]}');
      lat.clear();
    }
  }));
}

/// खेल चलता रहे: विकल्प, अगला, दोबारा खेलें
Future<void> play(WidgetTester t, int i) async {
  for (final key in ['pause_go', 'mcq_next', 'mcq_again', 'fall_opt_${i % 4}']) {
    if (has(k(key).hitTestable())) {
      await t.tap(k(key).hitTestable().first, warnIfMissed: false);
      return;
    }
  }
}

Future<bool> start(WidgetTester t, {required bool long, bool cam = true}) async {
  final st = AppScope.read(navigatorKey.currentContext!);
  final store = RecordStore(st);
  store.prefs
    ..long = long
    ..longClock = false
    ..face = cam
    ..mic = true
    ..music = false;
  store.seen = true;
  store.save();
  final m = await st.repo.manifest('sipahi');
  final topic = m.subjects.first.topics.first;
  final qs = (await st.repo.topicQuestions('sipahi', topic)).toList();
  unawaited(startTest(navigatorKey.currentContext!, () async => TestSpec(kind: 'topic', exam: 'sipahi', title: 'QA', questions: qs, ref: topic.id)));
  if (!await until(t, 'MCQ खिड़की', () => has(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_RecordPlayButton')))) return false;
  await wait(t, 1200);
  if (has(k('mcq_resume_fresh'))) await tap(t, 'mcq_resume_fresh'); // पिछली परख का अधूरा MCQ
  await wait(t, 600);
  await t.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_RecordPlayButton').first);
  if (!await until(t, 'रिकॉर्डिंग-शीट', () => has(k('rec_go')))) return false;
  await wait(t, 800);
  say('${has(k('rs_long')) && has(k('rs_short')) ? 'OK' : 'FAIL'} शुरू में छोटी रील / लंबा वीडियो');
  await tap(t, long ? 'rs_long' : 'rs_short');
  say('SHOT sheet_${long ? 'long' : 'short'}');
  await wait(t, 2500);
  await tap(t, 'rec_go');
  say('DO consent');
  if (!await until(t, 'रिकॉर्डिंग शुरू (${long ? 'लंबी' : 'छोटी'})', () => rc.recording, sec: 90)) {
    say('state=${rc.state} err=${rc.error}');
    return false;
  }
  await until(t, 'intro के बाद खेल', () => rc.phase == RecPhase.live, sec: 30);
  say('ऑडियो=${rc.audio} कैमरा=${rc.cameraOn} preview=${FaceCam.instance.controller?.value.isInitialized}');
  navigatorKey.currentState!.overlay!.insert(OverlayEntry(
      builder: (_) => Positioned(
          left: 0,
          bottom: 60,
          child: IgnorePointer(child: ValueListenableBuilder(valueListenable: flash, builder: (_, v, _) => Container(width: 90, height: 60, color: v ? Colors.white : Colors.black))))));
  await wait(t, 1500);
  say('SHOT rec_live_${long ? 'long' : 'short'}');
  await wait(t, 2000);
  return true;
}

Future<void> saved(WidgetTester t, {int sec = 120}) async {
  await until(t, 'सहेजा गया', () => rc.state == RecState.saved || rc.state == RecState.failed, sec: sec);
  final r = rc.last;
  say('RESULT ok=${r?.ok} reason=${r?.reason} seconds=${r?.seconds} audio=${r?.audio} gallery=${r?.gallery} error=${r?.error}');
  await wait(t, 1500);
  say('${has(k('rec_share_screen')) ? 'OK' : 'FAIL'} शेयर-पन्ना');
  say('SHOT share');
  await wait(t, 2500);
  if (has(k('rec_share_screen'))) navigatorKey.currentState!.pop();
  await wait(t, 1500);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('rec', (t) async {
    WidgetsBinding.instance.addTimingsCallback(frames.addAll);
    final old = FlutterError.onError;
    FlutterError.onError = (d) => say('ERR ${d.exceptionAsString().split('\n').first}');
    final sc = File('/data/local/tmp/qa_scenario').readAsStringSync().trim().split(' ');
    say('SCENARIO $sc');
    final seed = await AppState.create();
    seed
      ..lang = 'hi'
      ..adult = true
      ..onboarded = true
      ..streakCelebrated = 1000
      ..profile = (Profile()
        ..name = 'परीक्षण'
        ..dob = '2000-01-01'
        ..gender = 'M'
        ..education = '12'
        ..exams = ['sipahi']
        ..createdAt = '2026-12-01')
      ..currentExam = 'sipahi'
      ..save();
    seed.store.flush();
    await wait(t, 500);
    player = AudioPlayer(playerId: 'qa');
    await player.setPlayerMode(PlayerMode.lowLatency);
    final f = File('${Directory.systemTemp.path}/qa_beep.wav')..writeAsBytesSync(beep());
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(DeviceFileSource(f.path));
    await app.main();
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 120);
    await wait(t, 6000);
    navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1000);

    try {
    switch (sc[0]) {
      case 'recover': // पिछली बार बीच में बंद हुआ था
        await wait(t, 25000);
        say('SHOT recovered');
        await wait(t, 2500);
      case 'long':
        final min = int.parse(sc[1]);
        final events = sc.length > 2;
        if (!await start(t, long: true, cam: !sc.contains('nocam'))) break;
        final w = Stopwatch()..start();
        var i = 0, call = false, home = false;
        while (rc.recording && rc.elapsed < min * 60) {
          final next = w.elapsedMilliseconds + 10000;
          await marker(t);
          await play(t, i++);
          if (i % 30 == 0) say('चल रहा है ${mmss(rc.elapsed)}');
          for (final (at, what) in [(min * 60 ~/ 3, 'call'), (min * 40, 'home')]) {
            final done = what == 'call' ? call : home;
            if (!events || done || rc.elapsed < at) continue;
            what == 'call' ? call = true : home = true;
            final before = rc.elapsed;
            say('DO $what');
            await until(t, '$what: रिकॉर्डिंग रुकी, खेल रुका', () => rc.paused && rc.pauseRequests.value, sec: 60);
            await Future<void>.delayed(const Duration(seconds: 45));
            await until(t, '$what: ऐप लौटा, रिकॉर्डिंग अब भी चालू', () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed && rc.recording, sec: 90);
            say('रुका समय नहीं गिना: $before → ${rc.elapsed}');
            say('SHOT ${what}_paused');
            await wait(t, 2500);
            await tap(t, 'rec_pause');
            await until(t, '$what: फिर शुरू, कैमरा चालू', () => !rc.paused && (sc.contains('nocam') || rc.cameraOn && FaceCam.instance.controller?.value.isInitialized == true), sec: 20);
            say('SHOT ${what}_resumed');
            await wait(t, 2500);
          }
          await wait(t, max(100, next - w.elapsedMilliseconds));
        }
        say('अंत में: recording=${rc.recording} elapsed=${rc.elapsed}');
        if (rc.recording) {
          final f0 = rc.freeze.value;
          await tap(t, 'rec_stop');
          say('${rc.freeze.value > f0 ? 'OK' : 'FAIL'} "बंद करें" छूते ही रुकने का इशारा');
        }
        await saved(t, sec: 600);
        say('${has(k('pause_held')) || has(k('pause_go')) ? 'OK' : 'FAIL'} लौटने पर खेल रुका हुआ');
        say('SHOT held');
        await wait(t, 2500);
      case 'short': // 3:00 पर अपने-आप
        if (!await start(t, long: false)) break;
        while (rc.recording) {
          await marker(t);
          await wait(t, 4800);
          if (has(k('mcq_next').hitTestable()) && has(k('dq_explain').hitTestable())) await tap(t, 'mcq_next');
        }
        await saved(t);
        say('${has(k('pause_held')) || has(k('pause_go')) ? 'OK' : 'देखें'} अपने-आप रुकने पर खेल रुका');
        say('SHOT short_held');
        await wait(t, 2500);
      case 'cut': // बीच में: kill | power | swipe | lock | space
        if (!await start(t, long: true)) break;
        for (var i = 0; i < 9; i++) {
          await marker(t);
          await play(t, i);
          await wait(t, 5000);
        }
        say('CUT AT ${rc.elapsed}');
        say('DO ${sc[1]}');
        if (sc[1] == 'space') {
          await until(t, 'जगह कम: अपने-आप रुका', () => !rc.recording, sec: 60);
          await saved(t);
        } else if (sc[1] == 'lock') {
          await Future<void>.delayed(const Duration(seconds: 30));
          await until(t, 'ताला खुला', () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed, sec: 90);
          await wait(t, 1500);
          say('ताले के बाद: state=${rc.state} paused=${rc.paused} reason=${rc.last?.reason}');
          say('SHOT after_lock');
          await wait(t, 2500);
          if (rc.recording) {
            if (rc.paused) await tap(t, 'rec_pause');
            await wait(t, 5000);
            await tap(t, 'rec_stop');
          }
          await saved(t);
        } else {
          await wait(t, 60000);
        }
    }
    } catch (e, st) {
      say('FAIL अपवाद $e');
      say('ERR ${st.toString().split('\n').take(4).join(' | ')}');
    }
    say('DONE');
    FlutterError.onError = old;
  }, timeout: Timeout.none);
}
