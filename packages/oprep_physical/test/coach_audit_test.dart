// हर वह हिन्दी पंक्ति जो कोच बोल सकता है: क्या वह पूरी की पूरी रिकॉर्ड की हुई क्लिप से बनती है? एक भी टुकड़ा न हो तो पूरी पंक्ति
// फ़ोन की आवाज़ में जाती है। AUDIT_MANIFEST=<पुरानी manifest.json> से पहले की हालत गिनी जा सकती है।
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/coach_clips.dart';
import 'package:oprep_physical/src/run_coach.dart';

const _s = PStrings('hi');

/// Every key the coach (or the watch in its voice) speaks as it is.
const _fixed = [
  'v_start', 'v_countdown', 'v_drop_fail', 'v_safety', 'v_vehicle', 'v_not_track', 'v_cool_stretch', 'v_finish_long', 'v_c_unsteady', 'v_c_steady', //
];

/// Calls [say] with every line: all exams, both genders, all regions, all targets, every 200 m mark and lap, every
/// second of a 200 m stretch and of the forecast, every finish second up to 90 minutes. The sentences of a line are
/// independent of each other, so the 200 m time and the forecast need not be crossed with each other.
void everyLine(void Function(String line) say) {
  for (final k in _fixed) {
    say(_s.t(k));
  }
  say(RunCoach.countdown('hi'));
  for (final q in RunCoach.quarterCues) {
    for (final k in q) {
      say(_s.t(k));
    }
  }
  say(_s.f('v_c_final', {'k': 200}));
  for (var x = 1; x < RunCoach.maxForecastSec; x++) {
    say(_s.f('v_c_record', {'x': x < 100 ? '$x सेकंड' : '${x ~/ 60} मिनट ${x % 60} सेकंड'}));
  }
  final seen = <EventRule>{};
  for (final e in PetExam.values) {
    for (final g in PetGender.values) {
      for (final region in PetRegion.values) {
        final rule = PetEngine.rules(e, g, region: region).run;
        if (rule == null || !seen.add(rule)) continue;
        final dist = rule.distanceMeters!;
        say(RunCoach.sample(rule, 'hi'));
        for (final b in rule.scored ? rule.bands : const <Band>[]) {
          say(_s.f('v_drop_marks', {'m': b.marks}));
        }
        for (final a in rule.bands) {
          for (final b in rule.bands) {
            if (a.marks <= b.marks) continue;
            for (var x = 1; x <= 10; x++) {
              if (rule.bands.indexOf(a) + 1 == rule.bands.indexOf(b)) say(_s.f('v_c_gain', {'x': '$x सेकंड', 'g': a.marks - b.marks}));
            }
          }
        }
        for (var sec = 100; sec <= 5400; sec++) {
          final sc = PetEngine.scoreEvent(rule, sec);
          final t = '${sec ~/ 60} मिनट ${sec % 60} सेकंड';
          say('${!sc.passed ? (sec >= RunCoach.maxFinishSec ? _s.t('v_finish_long') : _s.f('v_finish_fail', {'t': t})) : (rule.scored ? _s.f('v_finish_marks', {'t': t, 'm': sc.marks}) : _s.f('v_finish_pass', {'t': t}))} ${_s.t('v_cool_now')}');
        }
        for (final t in RunTarget.choices(e, g, rule)) {
          for (var mark = 200.0; dist - mark >= RunCoach.quietMeters; mark += 200) {
            void both(int lastSec, double projected) {
              final p = CheckpointEvent(meters: mark, atMs: 0, lastMs: lastSec * 1000, projectedSec: projected);
              for (final before in [lastSec * 1000, (t.evenSec(200) * 1000).round()]) {
                final v = RunCoach.verdictOf(rule, 'hi', t, p, beforeMs: before);
                for (final x in [null, v]) {
                  say(RunCoach.pointText(rule, 'hi', p, full: false, verdict: x));
                  if (mark % 400 == 0) say(RunCoach.lapText(rule, 'hi', LapEvent(index: mark ~/ 400, lapMs: lastSec * 2000, atMs: 0, corrected: true), p, verdict: x));
                }
              }
              say(RunCoach.pointText(rule, 'hi', p, full: true));
              say(RunCoach.pointText(rule, 'hi', p, full: false, push: false));
            }

            // every forecast at an even pace, then every 200 m time (a stop in the stretch: up to 50 minutes)
            for (var sec = 150; sec <= 4200; sec += dist > 2000 ? 7 : 1) {
              both((sec * 200 / dist).round(), sec.toDouble());
            }
            for (var last = 15; last < 3000; last += last < 160 ? 1 : 61) {
              both(last, t.seconds.toDouble());
            }
          }
        }
      }
    }
  }
  for (var n = 1; n <= RunCoach.maxLaps; n++) {
    for (var sec = 30; sec < RunCoach.maxForecastSec; sec++) {
      say(RunCoach.lapText(PetEngine.rules(PetExam.sscgd, PetGender.male).run!, 'hi', LapEvent(index: n, lapMs: sec * 1000, atMs: 0, corrected: true), null));
    }
  }
}

/// The sentences of [line] that [clips] cannot say.
List<String> uncovered(CoachClips clips, String line, Map<String, bool> known) => [
      for (final m in RegExp(r'[^।!]+[।!]').allMatches(line))
        if (!(known[m[0]!.trim()] ??= clips.lineOf(m[0]!.trim()) != null)) m[0]!.trim()
    ];

void main() {
  test('no Hindi line of the coach is left to the phone', () {
    final old = Platform.environment['AUDIT_MANIFEST'];
    final json = File(old ?? '../oprep_coach_voice/assets/coach/hi/manifest.json').readAsStringSync();
    final clips = CoachClips.fromManifest(json, (_) async => ByteData(0));
    final known = <String, bool>{}, lines = <String>{}, bad = <String>{}, pieces = <String, int>{};
    everyLine((line) {
      if (!lines.add(line)) return;
      final lost = uncovered(clips, line, known);
      if (lost.isEmpty) return;
      bad.add(line);
      for (final x in lost) {
        pieces[x] = (pieces[x] ?? 0) + 1;
      }
    });
    debugPrint('${lines.length} different lines, ${known.length} different sentences; to the phone: ${bad.length} lines because of ${pieces.length} sentences');
    final out = Platform.environment['AUDIT_OUT'];
    if (out != null) File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(pieces));
    expect(lines.length, greaterThan(20000));
    if (old != null) return;
    // Only sentences with a clip that is marked "extra" and not recorded yet: the coach has another recorded line for
    // them (laps), or the phone says that one line (countdown, vehicle, not a 400 m track). Empty once all are recorded.
    final list = jsonDecode(File('tool/coach_clips/clips.json').readAsStringSync()) as Map<String, dynamic>;
    final extra = {for (final MapEntry(:key, :value) in list.entries) if (value['extra'] == true && !clips.clips.containsKey(key)) key};
    final planned = CoachClips(
        {...clips.clips, for (final MapEntry(:key, :value) in list.entries) if (!clips.clips.containsKey(key)) key: (text: value['text'] as String, ms: 900, pre: 30, post: 40)},
        rate: clips.rate, missing: 0, read: clips.read);
    for (final x in pieces.keys) {
      final line = planned.lineOf(x);
      expect(line, isNotNull, reason: x);
      expect(line!.parts.any((p) => extra.contains(p.key)), isTrue, reason: x);
    }
    debugPrint('clips to record: $extra');
    // a line is its sentences: the whole line too, for a sample
    var i = 0;
    for (final x in lines) {
      if (i++ % 97 == 0) expect(planned.lineOf(x), isNotNull, reason: x);
    }
  });
}
