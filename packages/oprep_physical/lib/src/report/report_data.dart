// प्रगति रिपोर्ट (चित्र और PDF) का साझा हिसाब: कौन-सी नापें, कौन-सी रेखाएँ, किस नतीजे का कौन-सा दर्जा।

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../screens/home_widgets.dart' show graphChange, graphGoal;
import '../strings.dart';

/// "शेयर" की शीट में छात्र का चुनाव।
enum ReportFormat { png, pdf }

/// एक परीक्षा की रिपोर्ट के लिए सब कुछ। दौड़ का रास्ता, फ़ोन, ई-मेल इसमें आते ही नहीं।
class ReportInput {
  ReportInput({
    required this.exam,
    required this.gender,
    this.region = PetRegion.general,
    List<PetTestEntry> entries = const [],
    List<RunSession> runs = const [],
    String studentName = '',
    this.lang = 'hi',
    required this.date,
    this.showGender = true,
  })  : studentName = studentName.replaceAll(RegExp(r'\s+'), ' ').trim(),
        s = PStrings(lang),
        log = PhysicalLog(exam: exam, gender: gender, region: region, entries: entries, runs: runs);

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;

  /// ख़ाली हो तो रिपोर्ट में नाम की जगह परीक्षा का नाम बड़ा आता है।
  final String studentName;
  final String lang;

  /// रिपोर्ट की तारीख़ (आज)।
  final DateTime date;

  /// false = "पुरुष/महिला" न लिखें (जिस छात्र पर केवल नियम उस वर्ग के लगते हैं)।
  final bool showGender;
  final PStrings s;
  final PhysicalLog log;

  /// ग्राफ़ इससे कम नापों पर नहीं बनता (पन्ने के ग्राफ़ जैसा)।
  static const minPoints = 3;

  /// "पुरुष", "पुरुष · लद्दाख" या ख़ाली।
  String get who => [
        if (showGender) s.t('gender_${gender.id}'),
        if (region != PetRegion.general) s.t('region_short_${region.id}'),
      ].join(' · ');

  String get dateText => '${fmtDate(s, date)} ${date.year}';

  /// रिपोर्ट के ग्राफ़: कुल (अंक वाली परीक्षा) और हर नापी जाने वाली स्पर्धा।
  List<PetEvent?> get metrics => [if (log.rules.scored) null, for (final r in log.rules.events) if (!r.boolean) r.event];

  /// पोस्टर का एक ग्राफ़: कुल; केवल-पास वाली परीक्षा में दौड़ (या पहली नाप वाली स्पर्धा)।
  PetEvent? get mainMetric => log.rules.scored ? null : (log.rules.run ?? log.rules.events.first).event;

  /// अभी की स्थिति: बड़ा शब्द/अंक, उसका दर्जा, और नीचे की पंक्ति (क्या बाकी, किसमें फ़ेल)।
  ({String text, Grade grade, String? note}) get status {
    final sc = log.standing, missing = log.missing, failed = sc.failed;
    String names(Iterable<PetEvent> l) => l.map((e) => eventName(s, e)).join(', ');
    final note = [
      if (failed.isNotEmpty) s.f('h_failing', {'events': names(failed.map((e) => e.event))}),
      if (missing.isNotEmpty) s.f('h_missing', {'events': names(missing)}),
    ].join(' · ');
    final (text, grade) = !sc.scored && failed.isNotEmpty
        ? (s.t('h_fail'), Grade.fail)
        : missing.isNotEmpty
            ? (s.t('incomplete'), failed.isEmpty ? Grade.none : Grade.fail)
            : (sc.scored ? '${sc.total}' : s.t('pass'), gradeOfTotal(sc));
    return (text: text, grade: grade, note: note.isEmpty ? null : note);
  }

  /// कुल अंक बन गए हैं (सब स्पर्धाएँ दर्ज)।
  bool get hasTotal => log.rules.scored && log.missing.isEmpty;

  /// अब तक का सबसे बड़ा कुल।
  int? get bestTotal => log.totals.isEmpty ? null : log.totals.fold<int>(0, (m, x) => x.value > m ? x.value.toInt() : m);

  int get practiceDays => {for (final r in log.rules.events) for (final x in log.samples(r.event)) x.day}.length;

  /// ग्राफ़ वाला छोटा रूप: 5:16, 4'5", 18', 9
  String short(PetEvent? m, num v) => switch (m) {
        null || PetEvent.pullUps => '${v.round()}',
        // समय कभी असली से तेज़ न दिखे
        PetEvent.run => fmtClock(v.ceil()),
        PetEvent.ditch || PetEvent.zigzag => v >= 1 ? s.t('pass') : s.t('h_fail'),
        _ => fmtFtInShort(PetEngine.normalize(log.rules.rule(m)!, v)),
      };

  /// तालिका और डिब्बों की नाप (GPS का दसवाँ हिस्सा भी)।
  String value(PetEvent e, num? v) => v == null ? '–' : (e == PetEvent.run ? fmtRun(v) : short(e, v));

  /// "40/50", "पास", "फ़ेल"
  String verdict(EventScore e) => !e.entered
      ? '–'
      : !e.passed
          ? s.t('h_fail')
          : (e.rule.scored ? '${e.marks}/${e.maxMarks}' : s.t('pass'));

  String metricName(PetEvent? m) {
    if (m == null) return s.t('rp_total_prog');
    final r = log.rules.rule(m)!;
    return [eventName(s, m), if (r.implementKey != null) s.t(r.implementKey!)].join(' · ');
  }

  /// इस स्पर्धा में कितना बाकी।
  String goal(EventScore e) {
    if (!e.entered) return s.t('ev_none');
    if (e.rule.boolean) return e.passed ? s.t('g_is_pass') : s.f('tip_bool_pass', {'event': eventName(s, e.event)});
    return graphGoal(s, log.rules, e.event, PetEngine.normalize(e.rule, e.value!));
  }

  ReportSeries series(PetEvent? m, {required int max}) {
    final rule = m == null ? null : log.rules.rule(m)!;
    final all = [
      if (rule == null)
        for (final (d, sc) in log.days) (PetSample(d, sc.total), gradeOfTotal(sc))
      else
        for (final x in log.samples(m!)) (PetSample(x.at, PetEngine.normalize(rule, x.value)), gradeOf(PetEngine.scoreEvent(rule, x.value))),
    ];
    final pts = all.length > max ? all.sublist(all.length - max) : all;
    final refs = <ReportRef>[];
    if (rule == null) {
      final min = log.rules.events.fold(0, (a, e) => a + (e.scored && !e.zeroBelow ? e.passBand.marks : 0));
      refs.add(ReportRef(log.rules.maxTotal, s.t('rp_ref_full'), '${log.rules.maxTotal}', full: true));
      if (min > 0) refs.add(ReportRef(min, s.t('rp_ref_min'), '$min'));
    } else {
      String at(Band b) => '${b.inclusive ? '' : (rule.lowerIsBetter ? '<' : '>')}${short(m, b.limit)}';
      if (rule.scored && rule.bands.length > 1) {
        refs.add(ReportRef(rule.bands.first.limit, s.t('rp_ref_full'), at(rule.bands.first), full: true));
      }
      refs.add(ReportRef(rule.passBand.limit, rule.zeroBelow ? s.f('rp_ref_first', {'m': rule.passBand.marks}) : s.t('rp_ref_pass'), at(rule.passBand)));
    }
    final samples = [for (final p in pts) p.$1];
    return ReportSeries(
      metric: m,
      lowerIsBetter: rule?.lowerIsBetter ?? false,
      points: samples,
      grades: [for (final p in pts) p.$2],
      refs: refs,
      capped: pts.length < all.length,
      change: samples.length < minPoints ? null : graphChange(s, log.rules, m, samples, exactDays: true),
    );
  }

  /// तारीख़वार पंक्तियाँ, नई पहले। एक दिन में एक ही स्पर्धा कई बार हुई हो (जैसे दो GPS दौड़) तो उतनी पंक्तियाँ।
  List<ReportRow> get rows {
    final byDay = <DateTime, Map<PetEvent, List<num>>>{};
    for (final r in log.rules.events) {
      for (final x in log.samples(r.event)) {
        ((byDay[x.day] ??= {})[r.event] ??= []).add(x.value);
      }
    }
    final totals = {for (final (d, sc) in log.rules.scored ? log.days : const <(DateTime, PetScore)>[]) d: sc};
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final d in days)
        for (var n = byDay[d]!.values.fold(0, (m, l) => l.length > m ? l.length : m), k = n - 1; k >= 0; k--)
          // दिन की आख़िरी नाप ऊपर, उसी के साथ उस दिन का कुल
          ReportRow(
            d,
            {
              for (final MapEntry(key: ev, value: l) in byDay[d]!.entries)
                if (l.length - n + k >= 0) ev: l[l.length - n + k],
            },
            k == n - 1 ? totals[d] : null,
          ),
    ];
  }
}

class ReportRow {
  const ReportRow(this.day, this.values, this._score);
  final DateTime day;
  final Map<PetEvent, num> values;
  final PetScore? _score;

  /// उस दिन तक की सबसे नई नापों का कुल (सब स्पर्धाएँ हों तभी)।
  int? get total => _score?.total;
  bool get failed => _score?.failed.isNotEmpty ?? false;
}

/// रंग का आधार: फ़ेल, पास, 60% से ऊपर, पूरे अंक (पन्ने के रंगों जैसा)।
enum Grade { none, fail, pass, good, full }

Grade gradeOf(EventScore e) {
  if (!e.entered) return Grade.none;
  if (!e.passed) return Grade.fail;
  return e.rule.scored ? _share(e.marks / e.maxMarks) : Grade.good;
}

Grade gradeOfTotal(PetScore s) => s.failed.isNotEmpty ? Grade.fail : (s.scored ? _share(s.total / s.maxTotal) : Grade.good);

Grade _share(double f) => f >= 1 ? Grade.full : (f >= .6 ? Grade.good : Grade.pass);

/// ग्राफ़ की एक सीमा-रेखा (पूरे अंक, पास)।
class ReportRef {
  const ReportRef(this.value, this.name, this.label, {this.full = false});
  final num value;
  final String name, label;
  final bool full;
}

class ReportSeries {
  const ReportSeries({
    required this.metric,
    required this.lowerIsBetter,
    required this.points,
    required this.grades,
    required this.refs,
    required this.capped,
    required this.change,
  });

  /// null = कुल अंक
  final PetEvent? metric;
  final bool lowerIsBetter;
  final List<PetSample> points;
  final List<Grade> grades;
  final List<ReportRef> refs;

  /// पुरानी नापें जगह की कमी से छूटीं।
  final bool capped;

  /// बदलाव का वाक्य और दिशा; null = डेटा कम।
  final (String, int)? change;
  bool get enough => points.length >= ReportInput.minPoints;
}
