// कोच रिपोर्ट का Dart रूप = coach_report.py: 600 बनावटी छात्र (data/coach_report_cases.json उसी से बनी)।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/coach_report.dart';

void main() {
  CoachBook.load(File('../../physical_app/assets/coach/coach_report.json').readAsStringSync());
  final b = CoachBook.instance!;
  test('600 छात्र: हर नतीजा वही', () {
    final all = (jsonDecode(File('test/data/coach_report_cases.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
    expect(all.length, 600);
    for (final (i, c) in all.indexed) {
      final a = c['a'] as Map, p = c['p'] as Map, want = c['out'] as Map;
      final r = b.report([
        for (final x in c['runs'] as List) (seconds: (x['time_s'] as num).toDouble(), parts: x['laps'] == null ? null : [for (final l in x['laps'] as List) (l as num).toDouble()], daysAgo: x['days_ago'] as int),
      ], ReportAnswers(pains: (a['pain'] as List).cast(), symptoms: {...(a['symptoms'] as List).cast<String>()}, easyRuns: a['easy_runs'] as int, danger: a['danger'] as bool, flags: a['flags'] as bool),
          ReportProfile(meters: (p['distance_m'] as num).toDouble(), exam: p['exam'] as String, gender: p['gender'] as String, targetSec: p['target_s'] as int, age: p['age'] as int?, bmi: (p['bmi'] as num?)?.toDouble(), heightCm: 170, examInDays: p['exam_in_days'] as int?, level: p['level'] as int));
      final (speak, one) = b.spoken(r);
      expect({'voice': r.voice, 'advice': r.advice, 'cause': r.cause, 'plan': r.plan, 'pattern': r.pattern, 'trend': r.trend, 'goal': r.nextGoal, 'speak': speak, 'one': one, 'food': r.food}, want, reason: '$i');
      for (final x in [...r.voice, ...r.advice]) {
        expect([b.say(x, 'hi'), b.say(x, 'en')], everyElement(isNotEmpty), reason: x);
      }
    }
  });

  test('पुरानी सहेजी दौड़ के चक्कर चौथाई माने जाएँ; 1000 मी. में बिना चौथाई के कुछ नहीं', () {
    RunSession r(double m, List<int> laps, {List<int> parts = const []}) =>
        RunSession(startedAt: DateTime(2027), exam: PetExam.sipahi, gender: PetGender.male, targetMeters: m, distanceMeters: m, elapsedMs: 340000, targetTimeMs: 340000, reachedTarget: true, lapsMs: laps, partsMs: parts);
    expect(quartersOf(r(1600, [80000, 160000, 250000, 340000])), [80, 80, 90, 90]);
    expect(quartersOf(r(1000, [130000, 270000])), isNull);
    expect(quartersOf(RunSession.fromJson(r(1000, const [], parts: [80000, 160000, 250000]).toJson())), [80, 80, 90, 90]);
  });
}
