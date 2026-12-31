// निदेशक के लिए: नक़ली सिपाही दौड़ की असली पंक्तियाँ, ऐप के ही जोड़ने वाले कोड से एक WAV में (tool/coach_clips/full_run.sh)।
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/coach_clips.dart';
import 'package:oprep_physical/src/format.dart';
import 'package:oprep_physical/src/run_coach.dart';

import 'track_laps_test.dart' show track;

const _dir = '../oprep_coach_voice/assets/coach/hi', _deg = 111195.0802;

/// (second, metres, line) of a run on a track: too slow in the second lap, then steady, then a strong end.
List<(int, double, String)> fullRun(CoachClips clips) {
  final rule = PetEngine.rules(PetExam.sipahi, PetGender.male).run!;
  var s = 0, d = 0.0;
  final said = <(int, double, String)>[];
  late final RunCoach coach;
  final t = RunTracker(
      targetMeters: rule.distanceMeters!,
      trackLapM: 400,
      checkpointMeters: RunCoach.everyMeters,
      clock: () => Duration(seconds: s),
      grade: (x) => projectedScore(rule, x).passed ? projectedScore(rule, x).marks : -1,
      onEvent: (x) => coach.onEvent(x));
  coach = RunCoach(
      rule: rule,
      tracker: t,
      lang: 'hi',
      target: RunTarget.pick(PetExam.sipahi, PetGender.male, rule, null),
      lineMs: (x) => switch (clips.lineOf(x)) { final l? => clips.lineMs(l), null => null },
      speak: (x) => said.add((s, d, x)));
  void fix() {
    final (x, y) = track(d);
    t.addFix(RunFix(lat: 25.6 + y * 1.02 / _deg, lon: 87.9 + x * 1.02 / (_deg * math.cos(25.6 * math.pi / 180)), accuracy: 4));
  }

  final count = clips.lineOf(RunCoach.countdown('hi')) != null;
  if (count) said.add((-3, 0, RunCoach.countdown('hi')));
  t.start();
  fix();
  coach.start(countedDown: count);
  while (t.state == RunState.running) {
    s++;
    d += 400 / (d < 200 ? 73 : d < 400 ? 80 : d < 1400 ? 71 : 66);
    fix();
    coach.tick();
  }
  return said;
}

void main() {
  final clips = CoachClips.fromManifest(File('$_dir/manifest.json').readAsStringSync(), (k) async => ByteData.sublistView(File('$_dir/$k.wav').readAsBytesSync()));

  test('the sample run needs no line of the phone', () {
    final said = fullRun(clips);
    expect([for (final x in said) if (clips.lineOf(x.$3) == null) x.$3], isEmpty);
    expect(said.last.$3, startsWith('दौड़ पूरी।'));
  });

  final out = Platform.environment['FULL_RUN'];
  test('write it', () async {
    final all = fullRun(clips);
    // condensed: these lines one after the other instead of five minutes
    final keep = [for (final x in (Platform.environment['FULL_RUN_KEEP'] ?? '').split(',')) if (x.isNotEmpty) int.parse(x)];
    for (final (i, x) in all.indexed) {
      debugPrint('$i ${clips.msOf(clips.lineOf(x.$3)!)} ms · ${fmtClock(math.max(0, x.$1))} · ${x.$2.round()} m · ${x.$3}');
    }
    final some = keep.isEmpty ? all : [for (final i in keep) all[i]];
    final wavs = [for (final x in some) pcmOf(ByteData.sublistView(await clips.wavOf(clips.lineOf(x.$3)!)), clips.rate)];
    File('$out/full_run.wav').writeAsBytesSync(joinWav([for (final w in wavs) (w, 700)], clips.rate));
    var at = 0;
    File('$out/full_run.tsv').writeAsStringSync([
      for (final (i, x) in some.indexed)
        () {
          final row = '${(at / 1000).toStringAsFixed(1)}\t${x.$1 < 0 ? '0:00' : fmtClock(x.$1)}\t${math.min(x.$2, oneMileMeters).round()}\t${x.$3}\n';
          at += wavs[i].length ~/ (clips.rate ~/ 500) + 700;
          return row;
        }()
    ].join());
  }, skip: out == null ? 'only with FULL_RUN=<folder>' : false);
}
