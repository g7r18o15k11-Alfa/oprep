import 'models.dart';
import 'pet_engine.dart';
import 'pet_rules.dart';
import 'strings.dart';

/// m:ss (whole seconds, rounded down) — for live clocks.
String fmtClock(num seconds) {
  final s = seconds.floor();
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
  return '${h > 0 ? '$h:' : ''}$mm:${sec.toString().padLeft(2, '0')}';
}

/// ".250" — the milliseconds after [fmtClock].
String fmtMillis(int ms) => '.${(ms % 1000).toString().padLeft(3, '0')}';

/// m:ss.mmm — a measured run time (shown only; marks are still counted by the old rule).
String fmtClockMs(int ms) => '${fmtClock(ms ~/ 1000)}${fmtMillis(ms)}';

/// m:ss.t — for finish times (tenths, rounded up so a time is never shown faster than measured).
String fmtFinish(num seconds) {
  final tenths = (seconds * 10 - 1e-6).ceil();
  final whole = tenths ~/ 10;
  return '${fmtClock(whole)}.${tenths % 10}';
}

/// Run time: whole seconds as m:ss, GPS times with tenths (320.4 → 5:20.4, so it never looks like 5:20).
String fmtRun(num seconds) => seconds == seconds.floor() ? fmtClock(seconds) : fmtFinish(seconds);

String fmtFtIn(PStrings s, num inches) {
  final i = inches.round();
  final ft = i ~/ 12, inch = i % 12;
  if (s.en) return inch == 0 ? '$ft ft' : '$ft ft $inch in';
  return inch == 0 ? '$ft फ़ीट' : '$ft फ़ीट $inch इंच';
}

/// Compact feet and inches for charts and reports: 4'5", 18'.
String fmtFtInShort(num inches) {
  final i = inches.round();
  return i % 12 == 0 ? "${i ~/ 12}'" : "${i ~/ 12}'${i % 12}\"";
}

/// Whole feet only (`EventRule.wholeFeet`, shot put): inches are dropped, never shown.
String fmtFeet(PStrings s, num inches) {
  final ft = (inches / 12).floor();
  return s.en ? '$ft ft' : '$ft फ़ीट';
}

String fmtInches(PStrings s, num inches) => s.en ? '${inches.round()} in' : '${inches.round()} इंच';

String fmtDistance(PStrings s, double meters) {
  if (meters < 1000) return '${meters.round()} ${s.t('m')}';
  return '${(meters / 1000).toStringAsFixed(2)} ${s.t('km')}';
}

String fmtPace(PStrings s, double? secPerKm) => secPerKm == null || secPerKm > 3600 ? '–' : '${fmtClock(secPerKm)} ${s.t('per_km')}';

String fmtDate(PStrings s, DateTime d) => '${d.day} ${s.month(d.month)}';

String fmtNum(double v, [int digits = 1]) => v.toStringAsFixed(digits);

String examName(PStrings s, PetExam e) => s.t('exam_${e.id}');
String eventName(PStrings s, PetEvent e) => s.t('ev_${e.id}');

/// A difference in an event's unit: "14 सेकंड", "2 इंच", "1 फ़ीट", "3 पुल-अप".
/// Shot put shows inches too, unless [wholeFeet] (pass the exam's `EventRule.wholeFeet`).
String fmtDelta(PStrings s, PetEvent e, num d, {bool wholeFeet = false}) => switch (e) {
      PetEvent.run => s.f('sec_n', {'d': d.round()}),
      PetEvent.pullUps => s.en && d.round() == 1 ? '1 pull-up' : s.f('pull_n', {'d': d.round()}),
      PetEvent.shotPut when wholeFeet => fmtFeet(s, d),
      _ => fmtInchesOrFeet(s, d),
    };

/// Value of an event in its natural unit ([wholeFeet] as in [fmtDelta]).
String fmtEventValue(PStrings s, PetEvent e, num? v, {bool wholeFeet = false}) {
  if (v == null) return s.t('not_set');
  return switch (e) {
    PetEvent.run => fmtRun(v),
    PetEvent.shotPut when wholeFeet => s.en ? '${v ~/ 12}+ ft' : '${v ~/ 12}+ फ़ीट',
    PetEvent.highJump || PetEvent.longJump || PetEvent.shotPut => fmtFtIn(s, v),
    PetEvent.pullUps => '${v.round()}',
    PetEvent.ditch || PetEvent.zigzag => v >= 1 ? s.t('pass') : s.t('fail'),
  };
}

/// Text for one mark band ("5:00 से कम", "कम-से-कम 4 फ़ीट", "17 फ़ीट से ज़्यादा", "16 से 17 फ़ीट तक").
String bandText(PStrings s, EventRule r, Band b) {
  String val(num x) => fmtEventValue(s, r.event, x, wholeFeet: r.wholeFeet);
  final v = val(b.limit);
  if (r.wholeFeet) return v; // "20+ फ़ीट"
  // "12 से ज़्यादा, 13 फ़ीट तक": पूरा खाँचा, जैसा विज्ञापन में
  if (r.zeroBelow && !b.inclusive && b != r.bands.first) {
    return s.f('band_gt_le', {'a': v, 'b': val(r.bands[r.bands.indexOf(b) - 1].limit)});
  }
  // "16 से 17 फ़ीट तक": दोनों सिरे शामिल, क्योंकि ऊपर वाला खाँचा "17 से ज़्यादा" है
  final i = r.bands.indexOf(b);
  if (!r.lowerIsBetter && b.inclusive && i > 0 && !r.bands[i - 1].inclusive) {
    final hi = r.bands[i - 1].limit;
    return s.f('band_from_to', {'a': b.limit % 12 == 0 && hi % 12 == 0 ? b.limit ~/ 12 : v, 'b': val(hi)});
  }
  final key = r.lowerIsBetter ? (b.inclusive ? 'band_le' : 'band_lt') : (b.inclusive ? 'band_ge' : 'band_gt');
  return s.f(key, {'v': v});
}

/// The 0-marks line of a [EventRule.zeroBelow] event ("4 फ़ीट से कम", "12 फ़ीट तक").
String zeroBandText(PStrings s, EventRule r) =>
    s.f(r.passBand.inclusive ? 'band_lt' : 'band_le', {'v': r.wholeFeet ? fmtFeet(s, r.passBand.limit) : fmtEventValue(s, r.event, r.passBand.limit)});

/// Human tip, e.g. "दौड़ में 18 सेकंड कम = +10 अंक".
String tipText(PStrings s, PetTip t) {
  final ev = eventName(s, t.event);
  final isRun = t.event == PetEvent.run;
  final isReps = t.event == PetEvent.pullUps;
  final d = isRun || isReps ? '${t.delta}' : (t.event == PetEvent.shotPut && t.wholeFeet ? fmtFeet(s, t.delta) : fmtInchesOrFeet(s, t.delta));
  switch (t.kind) {
    case TipKind.nextBand:
      return s.f(isRun ? 'tip_run_next' : (isReps ? 'tip_reps_next' : 'tip_dist_next'), {'d': d, 'm': t.gainMarks, 'event': ev});
    case TipKind.toPass:
      if (t.event == PetEvent.ditch || t.event == PetEvent.zigzag) return s.f('tip_bool_pass', {'event': ev});
      return s.f(isRun ? 'tip_run_pass' : (isReps ? 'tip_reps_pass' : 'tip_dist_pass'), {'d': d, 'event': ev});
    case TipKind.margin:
      return s.f(isRun ? 'tip_run_margin' : 'tip_dist_margin', {'d': d});
  }
}

/// Under a foot → "7 इंच"; otherwise ft+in.
String fmtInchesOrFeet(PStrings s, num inches) => inches < 12 ? fmtInches(s, inches) : fmtFtIn(s, inches);

/// Speakable seconds: "1 सेकंड", "14 सेकंड".
String spokenSeconds(PStrings s, num n) => n == 1 ? s.t('v_sec_1') : s.f('v_sec_n', {'x': n});

/// Speakable time: "4 मिनट 10 सेकंड".
String spokenTime(PStrings s, num seconds) {
  final t = seconds.round(), m = t ~/ 60;
  return '${m == 1 ? s.t('v_min_1') : s.f('v_min_n', {'x': m})} ${spokenSeconds(s, t % 60)}';
}
