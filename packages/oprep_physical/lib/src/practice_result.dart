// नई नाप सहेजने के बाद: एक वाक्य का नतीजा, जश्न कब, और "क्या यह सही है?" की सीमाएँ। शुद्ध Dart।

import 'format.dart';
import 'models.dart';
import 'pet_engine.dart';
import 'pet_rules.dart';
import 'physical_log.dart';
import 'strings.dart';

/// भूल से भरी नाप पकड़ने की सीमाएँ (विश्व रिकॉर्ड के आस-पास)। ये परीक्षा के नियम नहीं हैं:
/// इनसे आगे की नाप पर केवल "क्या यह सही है?" पूछा जाता है, छात्र "ठीक है" कहे तो सहेजी जाती है।
const petSanity = (
  /// दौड़ की दूरी (मी.) → इससे कम सेकंड पर पूछें
  runMinSeconds: {800: 100, 1000: 135, 1600: 210, 5000: 720},

  /// स्पर्धा → इससे ज़्यादा पर पूछें (इंच / गिनती)
  max: {PetEvent.highJump: 8 * 12, PetEvent.longJump: 30 * 12, PetEvent.shotPut: 75 * 12, PetEvent.pullUps: 60},
);

/// क्या यह नाप असंभव जैसी है?
bool looksWrong(EventRule rule, num value) {
  if (rule.event != PetEvent.run) {
    final max = petSanity.max[rule.event];
    return max != null && value > max;
  }
  for (final e in petSanity.runMinSeconds.entries) {
    // 1 मील (1609 मी.) भी 1600 मी. की सीमा में
    if (((rule.distanceMeters ?? 0) - e.key).abs() <= 10) return value < e.value;
  }
  return false;
}

/// जश्न के कारण, सबसे बड़ा पहले।
enum Celebration { totalFull, testPass, record, fullMarks, firstPass }

/// [entered] सहेजने से पहले ([before]) और बाद ([after]) की तुलना। ख़ाली = जश्न नहीं (हर entry पर नहीं होता)।
List<Celebration> celebrationsFor(PhysicalLog before, PhysicalLog after, Map<PetEvent, num> entered) {
  final out = <Celebration>{};
  for (final MapEntry(key: ev, :value) in entered.entries) {
    final rule = after.rules.rule(ev);
    if (rule == null) continue;
    final now = PetEngine.scoreEvent(rule, value);
    final v = PetEngine.normalize(rule, value);
    final best = before.best(ev);
    if (best != null && !rule.boolean) {
      final b = PetEngine.normalize(rule, best);
      if (rule.lowerIsBetter ? v < b : v > b) out.add(Celebration.record);
    }
    // जिस स्पर्धा में पास-सीमा ही नहीं (होमगार्ड की कूद, गोला) उसमें "पहली बार पास" नहीं
    if (!rule.zeroBelow && now.passed && !before.samples(ev).any((x) => PetEngine.scoreEvent(rule, x.value).passed)) out.add(Celebration.firstPass);
    if (rule.scored && now.marks == rule.maxMarks && PetEngine.scoreEvent(rule, before.latest(ev)).marks != rule.maxMarks) {
      out.add(Celebration.fullMarks);
    }
  }
  final a = after.standing, b = before.standing;
  bool won(PetScore s) => s.qualified && (!s.scored || s.total > 0);
  if (won(a) && !before.days.any((d) => won(d.$2))) out.add(Celebration.testPass);
  if (a.scored && a.qualified && a.total == a.maxTotal && b.total != b.maxTotal) out.add(Celebration.totalFull);
  return [for (final c in Celebration.values) if (out.contains(c)) c];
}

/// एक छोटा वाक्य (लिखा और बोला जाने वाला): "पिछली बार से 6 सेकंड तेज़, 40 अंक"।
String practiceLine(PStrings s, PhysicalLog after, Map<PetEvent, num> entered) {
  if (entered.length == 1) {
    final MapEntry(key: ev, :value) = entered.entries.first;
    final rule = after.rules.rule(ev)!;
    final sc = PetEngine.scoreEvent(rule, value);
    final verdict = sc.passed
        ? (rule.scored ? s.f('marks_d', {'d': sc.marks}) : s.t('pass'))
        : rule.boolean
            ? s.t('h_fail')
            : s.f('r_fail', {'d': fmtDelta(s, ev, sc.tip!.delta, wholeFeet: rule.wholeFeet)});
    final l = after.samples(ev);
    final prev = l.length < 2 || rule.boolean ? null : l[l.length - 2].value;
    if (prev == null) {
      final shown = switch (ev) {
        PetEvent.run => spokenTime(s, value.ceil()),
        PetEvent.ditch || PetEvent.zigzag => null,
        _ => fmtEventValue(s, ev, value, wholeFeet: rule.wholeFeet),
      };
      return '${[eventName(s, ev), ?shown].join(' ')}, $verdict';
    }
    // दौड़ पूरे सेकंड में, गोला (जहाँ नियम हो) पूरे फ़ीट में: जो स्क्रीन पर दिखता है उसी का अंतर
    num shown(num v) => ev == PetEvent.run ? v.ceil() : PetEngine.normalize(rule, v);
    final d = shown(value) - shown(prev);
    final up = rule.lowerIsBetter ? d < 0 : d > 0;
    final change = d == 0
        ? s.t('r_same')
        : s.f(ev == PetEvent.run ? (up ? 'r_run_up' : 'r_run_down') : (up ? 'r_up' : 'r_down'), {'d': fmtDelta(s, ev, d.abs(), wholeFeet: rule.wholeFeet)});
    return '$change, $verdict';
  }
  final sc = after.standing;
  if (after.missing.isNotEmpty) return s.f('h_missing', {'events': after.missing.map((e) => eventName(s, e)).join(', ')});
  final failed = sc.failed.isEmpty ? null : s.f('h_failing', {'events': sc.failed.map((e) => eventName(s, e.event)).join(', ')});
  if (!sc.scored) return failed ?? s.t('r_all_pass');
  final t = after.totals, d = t.length < 2 ? 0 : t.last.value - t[t.length - 2].value;
  return [
    s.f('h_total', {'n': sc.total, 'max': sc.maxTotal}),
    if (d != 0) s.f(d > 0 ? 'r_up' : 'r_down', {'d': s.f('marks_d', {'d': d.abs()})}),
    ?failed,
  ].join(', ');
}
