import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/src/coach_words.g.dart';
import 'package:oprep_physical/src/run_settings.dart';
import 'package:oprep_physical/src/test_coach.dart';

void main() {
  test('1500 runs: the same lines at the same places as the reference (live_cues.py)', () {
    // only the numbers that the line really says
    String show(Iterable<Cue> x) => [
          for (final c in x)
            '${c.at} ${c.id} ${[
              for (final k in const ['lap', 'next', 't', 'p', 'late', 'd', 'left', 'need', 'marks'])
                if (coachWords[c.id]?.values.any((p) => p.join().contains('{$k}')) ?? false) '$k=${c.v[k]}',
            ]}'
        ].join('\n');
    for (final (i, x) in (jsonDecode(File('test/live_cues_fixture.json').readAsStringSync()) as List).indexed) {
      final clock = {for (final e in (x['clock'] as Map).entries) int.parse(e.key as String): (e.value as num).toDouble()};
      if (x['dist'] == 1000 && (clock[800]! < 165 || clock[800]! > 285)) continue; // outside the table of the reference
      final p = CuePlan(
        dist: x['dist'], girl: x['girl'], lap: (x['lap'] as num).toDouble(), goal: (x['goal'] as num).toDouble(), limit: (x['limit'] as num).toDouble(),
        homeGuard: x['hg'], solo: x['solo'], record: x['record'], pain: x['pain'], shin: x['shin'], raceNo: x['race_no'], every: x['every'],
        marksAt: const [(239, 50), (260, 40), (280, 30), (300, 20)],
      );
      final mine = [CuePlan.first, for (var m = 100; m < p.dist; m += 100) ...p.at(m, {for (final e in clock.entries) if (e.key <= m) e.key: e.value})]..sort((a, b) => a.at.compareTo(b.at));
      final ref = [for (final c in x['cues'] as List) (at: c[0] as int, id: c[1] as String, v: {for (final e in (c[2] as Map).entries) e.key as String: e.value as int})]..sort((a, b) => a.at.compareTo(b.at));
      expect(show(mine), show(ref), reason: '$i ${{...x as Map}..remove('cues')}');
    }
  });

  test('every line: no bracket left, with and without a name, both ways of talking, both languages', () {
    const v = {'lap': 67, 'next': 67, 't': 35, 'p': 34, 'late': 3, 'd': 5, 'left': 80, 'need': 50, 'marks': 50, 'gain': 6};
    for (final id in coachWords.keys) {
      for (final mode in TalkMode.values) {
        for (final lang in ['hi', 'en']) {
          for (final name in [null, 'रोहन']) {
            final x = TestCoach.line(id, mode: mode, lang: lang, name: name, v: v);
            if (x == null) {
              expect(id.startsWith('last200:B'), isTrue, reason: '$id $mode'); // the coach has one set
              continue;
            }
            expect(x, isNot(matches(RegExp(r'[{}]|  |,,|^,| ,'))), reason: x);
          }
        }
      }
    }
    expect(TestCoach.line('lap3', mode: TalkMode.friend, lang: 'hi', name: 'रोहन', v: v), '67 में! अब, रोहन, आगे वाला तेरा निशाना है। धीरे-धीरे काट उसे!');
    expect(TestCoach.line('last200:A:165', mode: TalkMode.friend, lang: 'hi', girl: true), 'तू कर सकती है!');
  });

  test('the plan of the clock: the numbers of the field data', () {
    List<int> marks(int dist, double lap, double goal) => [for (var m = 200; m <= dist; m += 200) CuePlan.planAt(m, dist: dist, lap: lap, goal: goal).round()];
    expect(marks(1000, 90, 236), [45, 90, 135, 180, 236]);
    expect(marks(1600, 121.25, 505), [61, 121, 182, 243, 303, 364, 431, 505]);
  });
}
