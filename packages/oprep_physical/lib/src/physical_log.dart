// सारी नापों का एक हिसाब: नाप एक बार सहेजी जाती है, अंक हमेशा चुनी हुई परीक्षा के नियम से निकलते हैं। शुद्ध Dart।

import 'models.dart';
import 'pet_engine.dart';
import 'pet_rules.dart';

/// एक नाप: कब और कितनी (सेकंड / इंच / गिनती; कुल अंक की कड़ी में अंक)।
class PetSample {
  const PetSample(this.at, this.value);
  final DateTime at;
  final num value;

  DateTime get day => _dayOf(at);
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// एक परीक्षा + लिंग (+ क्षेत्र) की नज़र से सारी नापें।
///
/// कूद/गोला/पुल-अप: उसी लिंग की हर परीक्षा की entry से। दौड़: केवल वही जिनकी दूरी इस परीक्षा की
/// दूरी जितनी है (±1 मी.) — 1 मील और 1.6 कि.मी. कभी नहीं मिलते।
class PhysicalLog {
  PhysicalLog({
    required this.exam,
    required this.gender,
    this.region = PetRegion.general,
    List<PetTestEntry> entries = const [],
    List<RunSession> runs = const [],
  }) : rules = PetEngine.rules(exam, gender, region: region) {
    for (final r in rules.events) {
      _samples[r.event] = r.event == PetEvent.run ? _runSamples(r, entries, runs) : _eventSamples(r.event, entries);
    }
  }

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final ExamPetRules rules;
  final Map<PetEvent, List<PetSample>> _samples = {};

  /// एक दिन, एक नाप: उसी दिन दो परीक्षाओं की entry में हो तो सूची की आख़िरी।
  List<PetSample> _eventSamples(PetEvent ev, List<PetTestEntry> entries) => _sorted({
        for (final e in entries)
          if (e.gender == gender)
            if (e.results.valueOf(ev) case final v?) _dayOf(e.date): PetSample(e.date, v),
      }.values.toList());

  List<PetSample> _runSamples(EventRule rule, List<PetTestEntry> entries, List<RunSession> runs) => _sorted([
        for (final e in entries)
          if (e.gender == gender && e.results.runSeconds != null && sameRunDistance(_runDistance(e), rule.distanceMeters))
            PetSample(e.runAt ?? e.date, e.results.runSeconds!),
        for (final r in runs)
          if (r.gender == gender && r.reachedTarget && r.targetTimeMs != null && sameRunDistance(r.targetMeters, rule.distanceMeters))
            PetSample(r.startedAt, r.targetTimeMs! / 1000),
      ]);

  /// इस स्पर्धा की सारी नापें, पुरानी पहले।
  List<PetSample> samples(PetEvent e) => _samples[e] ?? const [];

  num? latest(PetEvent e) => samples(e).isEmpty ? null : samples(e).last.value;

  /// इस दूरी का सबसे अच्छा समय (सेकंड)।
  num? get bestRun {
    num? best;
    for (final x in samples(PetEvent.run)) {
      if (best == null || x.value < best) best = x.value;
    }
    return best;
  }

  PetScore _score(num? Function(PetEvent) value) =>
      PetEngine.score(exam, gender, PetResults.fromValues({for (final r in rules.events) r.event: ?value(r.event)}), region: region);

  /// अभी की स्थिति: हर स्पर्धा की सबसे नई नाप।
  late final PetScore standing = _score(latest);

  /// जिन स्पर्धाओं की कोई नाप नहीं।
  List<PetEvent> get missing => [for (final e in standing.events) if (!e.entered) e.event];

  /// हर अभ्यास-दिन पर कुल अंक (उस दिन तक की सबसे नई नापों से); पहले उस दिन से जब सब स्पर्धाएँ आ चुकी हों।
  late final List<PetSample> totals = _totals();

  List<PetSample> _totals() {
    if (!rules.scored) return const [];
    final days = {for (final l in _samples.values) for (final x in l) x.day}.toList()..sort();
    final next = {for (final e in _samples.keys) e: 0};
    final now = <PetEvent, num>{};
    final out = <PetSample>[];
    for (final d in days) {
      _samples.forEach((ev, list) {
        var i = next[ev]!;
        while (i < list.length && !list[i].day.isAfter(d)) {
          now[ev] = list[i++].value;
        }
        next[ev] = i;
      });
      if (now.length == rules.events.length) out.add(PetSample(d, _score((e) => now[e]).total));
    }
    return out;
  }

  static List<PetSample> _sorted(List<PetSample> l) {
    // stable sort: एक ही समय की नापों में सूची का क्रम बना रहे
    final idx = List.generate(l.length, (i) => i)
      ..sort((a, b) {
        final c = l[a].at.compareTo(l[b].at);
        return c != 0 ? c : a.compareTo(b);
      });
    return [for (final i in idx) l[i]];
  }
}

double? _runDistance(PetTestEntry e) => PetEngine.rules(e.exam, e.gender, region: e.region).run?.distanceMeters;

/// दो दौड़-दूरियाँ एक ही मानी जाएँ? (±1 मी.)
bool sameRunDistance(double? a, double? b) => a != null && b != null && (a - b).abs() <= 1;

/// [e] को [all] में जोड़ना। उसी दिन + परीक्षा + लिंग + क्षेत्र की entry हो तो उसमें मिलता है (बाकी स्पर्धाएँ नहीं मिटतीं)।
/// उसी दिन किसी दूसरी परीक्षा की entry में वही कूद/गोला/पुल-अप हो तो वह नाप भी यही हो जाती है: एक दिन, एक नाप।
/// `changed` = host को सहेजने वाली entries (पहली = मुख्य)।
({List<PetTestEntry> entries, List<PetTestEntry> changed}) mergePetEntry(List<PetTestEntry> all, PetTestEntry e) {
  bool day(PetTestEntry x) => _dayOf(x.date) == _dayOf(e.date) && x.gender == e.gender;
  bool same(PetTestEntry x) => day(x) && x.exam == e.exam && x.region == e.region;
  var merged = e;
  PetTestEntry? base;
  for (final x in all.where(same)) {
    base = base == null ? x : base.mergedWith(x);
  }
  if (base != null) merged = base.mergedWith(e);

  final out = <PetTestEntry>[], synced = <PetTestEntry>[];
  var placed = false;
  for (final x in all) {
    if (same(x)) {
      if (!placed) out.add(merged);
      placed = true;
    } else if (day(x)) {
      final diff = {
        for (final ev in PetEvent.values)
          if (ev != PetEvent.run && e.results.valueOf(ev) != null && x.results.valueOf(ev) != null && x.results.valueOf(ev) != e.results.valueOf(ev))
            ev: e.results.valueOf(ev)!,
      };
      final y = diff.isEmpty ? x : x.withResults(x.results.merge(PetResults.fromValues(diff)));
      if (diff.isNotEmpty) synced.add(y);
      out.add(y);
    } else {
      out.add(x);
    }
  }
  if (!placed) out.add(merged);
  return (entries: out, changed: [merged, ...synced]);
}
