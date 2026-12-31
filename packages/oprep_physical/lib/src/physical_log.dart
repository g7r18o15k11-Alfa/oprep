// एक परीक्षा के अभ्यास का हिसाब। हर परीक्षा का डेटा अलग रहता है: नाप और GPS दौड़ उसी परीक्षा की मानी जाती है
// जिसके लिए वे दर्ज हुईं। अंक सहेजे नहीं जाते, नियम से निकलते हैं। शुद्ध Dart।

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

/// एक परीक्षा + लिंग (+ क्षेत्र) का अपना अभ्यास। दूसरी परीक्षा की entry या दौड़ इसमें कभी नहीं आती।
class PhysicalLog {
  PhysicalLog({
    required this.exam,
    required this.gender,
    this.region = PetRegion.general,
    List<PetTestEntry> entries = const [],
    List<RunSession> runs = const [],
  }) : rules = PetEngine.rules(exam, gender, region: region) {
    this.entries = [for (final e in entries) if (e.exam == exam && e.gender == gender && e.region == region) e];
    // अधूरी दौड़ के और वाहन की चाल के अंक नहीं बनते; दूरी की जाँच इसलिए कि SSC GD में क्षेत्र के हिसाब से दूरी अलग है
    this.runs = [
      for (final r in runs)
        if (!r.vehicle && r.exam == exam && r.gender == gender && r.targetTimeMs != null && r.reachedTarget && sameRunDistance(r.targetMeters, rules.run?.distanceMeters)) r,
    ];
    for (final r in rules.events) {
      _samples[r.event] = r.event == PetEvent.run ? _runSamples() : _eventSamples(r.event);
    }
  }

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final ExamPetRules rules;

  /// इसी परीक्षा की हाथ से भरी entries और पूरी हुई GPS दौड़ें।
  late final List<PetTestEntry> entries;
  late final List<RunSession> runs;
  final Map<PetEvent, List<PetSample>> _samples = {};

  /// एक दिन, एक नाप (पुराने डेटा में दोहराव हो तो सूची की आख़िरी)।
  List<PetSample> _eventSamples(PetEvent ev) => _sorted({
        for (final e in entries)
          if (e.results.valueOf(ev) case final v?) _dayOf(e.date): PetSample(e.date, v),
      }.values.toList());

  List<PetSample> _runSamples() => _sorted([
        for (final e in entries)
          if (e.results.runSeconds case final v?) PetSample(e.runAt ?? e.date, v),
        for (final r in runs) PetSample(r.startedAt, r.targetTimeMs! / 1000),
      ]);

  /// इस स्पर्धा की सारी नापें, पुरानी पहले।
  List<PetSample> samples(PetEvent e) => _samples[e] ?? const [];

  bool get hasData => _samples.values.any((l) => l.isNotEmpty);

  /// आख़िरी अभ्यास का दिन।
  DateTime? get lastDay {
    DateTime? d;
    for (final l in _samples.values) {
      if (l.isNotEmpty && (d == null || l.last.day.isAfter(d))) d = l.last.day;
    }
    return d;
  }

  num? latest(PetEvent e) => samples(e).isEmpty ? null : samples(e).last.value;

  /// सबसे अच्छी नाप (दौड़ में सबसे कम समय)।
  num? best(PetEvent e) {
    final lower = e == PetEvent.run;
    num? best;
    for (final x in samples(e)) {
      if (best == null || (lower ? x.value < best : x.value > best)) best = x.value;
    }
    return best;
  }

  /// इस स्पर्धा के आख़िरी दो अभ्यास: 1 बेहतर, -1 कमज़ोर, 0 बराबर; null = पिछला अभ्यास नहीं।
  /// वही नापें जो स्क्रीन पर दिखती हैं: दौड़ पूरे सेकंड में, गोला (जहाँ नियम हो) पूरे फ़ीट में।
  int? eventTrend(PetEvent e) {
    final rule = rules.rule(e), l = samples(e);
    if (rule == null || l.length < 2) return null;
    num shown(num v) => e == PetEvent.run ? v.ceil() : PetEngine.normalize(rule, v);
    final d = shown(l.last.value) - shown(l[l.length - 2].value);
    return (rule.lowerIsBetter ? -d : d).sign.toInt();
  }

  num? get bestRun => best(PetEvent.run);

  PetScore _score(num? Function(PetEvent) value) =>
      PetEngine.score(exam, gender, PetResults.fromValues({for (final r in rules.events) r.event: ?value(r.event)}), region: region);

  /// अभी की स्थिति: हर स्पर्धा की सबसे नई नाप।
  late final PetScore standing = _score(latest);

  /// जिन स्पर्धाओं की कोई नाप नहीं।
  List<PetEvent> get missing => [for (final e in standing.events) if (!e.entered) e.event];

  /// हर अभ्यास-दिन की पूरी स्थिति (उस दिन तक की सबसे नई नापों से); पहले उस दिन से जब सब स्पर्धाएँ आ चुकी हों।
  late final List<(DateTime, PetScore)> days = _days();

  /// अंक वाली परीक्षा में कुल अंक की कड़ी।
  List<PetSample> get totals => rules.scored ? [for (final (d, s) in days) PetSample(d, s.total)] : const [];

  List<(DateTime, PetScore)> _days() {
    if (rules.events.isEmpty) return const [];
    final all = {for (final l in _samples.values) for (final x in l) x.day}.toList()..sort();
    final next = {for (final e in _samples.keys) e: 0};
    final now = <PetEvent, num>{};
    final out = <(DateTime, PetScore)>[];
    for (final d in all) {
      _samples.forEach((ev, list) {
        var i = next[ev]!;
        while (i < list.length && !list[i].day.isAfter(d)) {
          now[ev] = list[i++].value;
        }
        next[ev] = i;
      });
      if (now.length == rules.events.length) out.add((d, _score((e) => now[e])));
    }
    return out;
  }

  /// पिछले अभ्यास से: 1 बेहतर, -1 कमज़ोर, 0 बराबर; null = तुलना लायक पिछला अभ्यास नहीं।
  /// कुल अंक बनते हों तो उनसे; नहीं तो आख़िरी दिन की स्पर्धाओं के औसत बदलाव से।
  int? get trend {
    final last = lastDay;
    final t = totals;
    if (t.length >= 2 && t.last.day == last) return (t.last.value - t[t.length - 2].value).sign.toInt();
    var sum = 0.0, n = 0;
    for (final r in rules.events) {
      final l = samples(r.event);
      if (l.length < 2 || l.last.day != last) continue;
      final a = l[l.length - 2].value, d = l.last.value - a;
      sum += (r.lowerIsBetter ? -d : d) / (r.boolean || a == 0 ? 1 : a);
      n++;
    }
    return n == 0 ? null : sum.sign.toInt();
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

/// दो दौड़-दूरियाँ एक ही मानी जाएँ? (±1 मी.)
bool sameRunDistance(double? a, double? b) => a != null && b != null && (a - b).abs() <= 1;

/// एक ही अभ्यास-दिन की entry: दिन + परीक्षा + लिंग + क्षेत्र।
bool samePetEntry(PetTestEntry a, PetTestEntry b) =>
    _dayOf(a.date) == _dayOf(b.date) && a.exam == b.exam && a.gender == b.gender && a.region == b.region;

/// [e] को [all] में जोड़ना। उसी दिन और उसी परीक्षा की entry हो तो उसमें मिलता है (बाकी स्पर्धाएँ नहीं मिटतीं);
/// दूसरी परीक्षा की entry कभी नहीं छुई जाती। `merged` = host को सहेजने वाली entry।
({List<PetTestEntry> entries, PetTestEntry merged}) mergePetEntry(List<PetTestEntry> all, PetTestEntry e) {
  PetTestEntry? base;
  for (final x in all.where((x) => samePetEntry(x, e))) {
    base = base == null ? x : base.mergedWith(x);
  }
  final merged = base == null ? e : base.mergedWith(e);
  final out = <PetTestEntry>[];
  var placed = false;
  for (final x in all) {
    if (!samePetEntry(x, e)) {
      out.add(x);
    } else if (!placed) {
      out.add(merged);
      placed = true;
    }
  }
  if (!placed) out.add(merged);
  return (entries: out, merged: merged);
}

/// [e] वाले दिन की entry (उसी परीक्षा की) हटाकर बची सूची।
List<PetTestEntry> removePetEntry(List<PetTestEntry> all, PetTestEntry e) => [for (final x in all) if (!samePetEntry(x, e)) x];
