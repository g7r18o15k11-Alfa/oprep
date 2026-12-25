/// alfaacademy.in की live feeds (करंट अफ़ेयर्स PRAHAR, नौकरी सूचना) — models + सख़्त जाँच वाले parsers।
/// हर parser ग़लत/अधूरा डेटा मिलने पर null लौटाता है (या ख़राब पंक्तियाँ छोड़ देता है), ताकि ऐप
/// cache/APK वाली प्रति पर लौट सके। Schema वेबसाइट प्रोजेक्ट के साथ तय है (28 नवंबर 2026)।
library;

String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
List<String> _strList(Object? v) => v is List ? [for (final x in v) if (_str(x) != null) _str(x)!] : const [];
int? _int(Object? v) => v is int ? v : (v is num && v == v.roundToDouble() ? v.toInt() : null);
DateTime? _date(Object? v) {
  final s = _str(v);
  if (s == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return null;
  return DateTime.tryParse(s);
}

/// feed में हर चीज़ के अंदर वैकल्पिक `en` (केवल अनुवाद वाले खाने)। उसे हिंदी खानों के ऊपर रखकर वही JSON लौटाता है;
/// जो खाना `en` में नहीं या जिसकी सूची की लंबाई अलग है, वह हिंदी में ही रहता है। कोई `en` न हो तो null।
Object? feedInEnglish(Object? json) {
  if (json is! Map) return null;
  var found = false;
  Map merge(Map x) {
    final en = x['en'];
    final out = {...x}..remove('en');
    if (en is! Map) return out;
    en.forEach((k, v) {
      final hi = x[k];
      final ok = hi is List ? v is List && v.length == hi.length : _str(v) != null;
      if (hi != null && ok) {
        out[k] = v;
        found = true;
      }
    });
    return out;
  }

  final out = merge(json);
  for (final k in const ['items', 'jobs', 'cards']) {
    if (out[k] is List) out[k] = [for (final x in out[k] as List) x is Map ? merge(x) : x];
  }
  return found ? out : null;
}

// ------------------------------------------------------------------ करंट अफ़ेयर्स
class CaIssue {
  CaIssue({required this.id, required this.ank, required this.from, required this.to, required this.label, required this.cards, this.practice});
  final String id, label, cards;
  final int ank;
  final DateTime from, to;
  final String? practice;
}

/// index.json → issues (नए पहले)। जो issue अधूरा हो, छोड़ दिया जाता है।
List<CaIssue>? parseCaIndex(Object? json) {
  if (json is! Map || json['issues'] is! List) return null;
  final out = <CaIssue>[];
  for (final i in json['issues'] as List) {
    if (i is! Map) continue;
    final id = _str(i['id']), cards = _str(i['cards']), label = _str(i['label']);
    final ank = _int(i['ank']);
    final from = _date(i['from']), to = _date(i['to']);
    if (id == null || cards == null || label == null || ank == null || from == null || to == null) continue;
    if (!cards.startsWith('/') || cards.contains('..')) continue; // सिर्फ़ उसी साइट का path
    out.add(CaIssue(id: id, ank: ank, from: from, to: to, label: label, cards: cards, practice: _str(i['practice'])));
  }
  out.sort((a, b) => b.to.compareTo(a.to));
  return out.isEmpty ? null : out;
}

class CaCard {
  CaCard(this.id, this.tag, this.date, this.title, this.points, this.gk);
  final String id, tag, title;
  final String? date;
  final List<String> points, gk;
}

/// fact cards JSON ({id, ank, from, to, title, cards:[{id, tag, d, t, p[], gk[]}]})
List<CaCard>? parseCaCards(Object? json) {
  final list = json is Map ? json['cards'] : null;
  if (list is! List) return null;
  final out = <CaCard>[];
  for (final c in list) {
    if (c is! Map) continue;
    final id = _str(c['id']), t = _str(c['t']);
    if (id == null || t == null) continue;
    out.add(CaCard(id, _str(c['tag']) ?? '', _str(c['d']), t, _strList(c['p']), _strList(c['gk'])));
  }
  return out.isEmpty ? null : out;
}

class CaMcq {
  CaMcq(this.q, this.options, this.answer, this.exp, {this.tag});

  /// विषय (कार्डों के `tag` जैसा) — वेबसाइट का practice JSON अभी नहीं भेजता; आए तो फ़िल्टर लगता है (v0.3.2)
  final String? tag;
  final String q;
  final List<String> options;
  final int answer;
  final String? exp;
}

class CaPractice {
  CaPractice(this.oneLiners, this.mcq, {this.olTags = const []});
  final List<(String q, String a)> oneLiners;

  /// वन-लाइनर का विषय (तीसरा खाना, हो तो) — [oneLiners] के क्रम में
  final List<String?> olTags;
  final List<CaMcq> mcq;
}

/// practice JSON: ol = [[q, a]], mcq = [[q, [4 विकल्प], उत्तर 0-आधारित, व्याख्या]]
CaPractice? parseCaPractice(Object? json) {
  if (json is! Map) return null;
  final ol = <(String, String)>[];
  final olTags = <String?>[];
  for (final r in (json['ol'] is List ? json['ol'] as List : const [])) {
    if (r is List && r.length >= 2 && _str(r[0]) != null && _str(r[1]) != null) {
      ol.add((_str(r[0])!, _str(r[1])!));
      olTags.add(r.length > 2 ? _str(r[2]) : null);
    }
  }
  final mcq = <CaMcq>[];
  for (final r in (json['mcq'] is List ? json['mcq'] as List : const [])) {
    if (r is! List || r.length < 3) continue;
    final q = _str(r[0]);
    final opts = r[1] is List ? (r[1] as List) : const [];
    final ans = _int(r[2]);
    if (q == null || opts.length != 4 || opts.any((o) => _str(o) == null) || ans == null || ans < 0 || ans > 3) continue;
    mcq.add(CaMcq(q, [for (final o in opts) _str(o)!], ans, r.length > 3 ? _str(r[3]) : null, tag: r.length > 4 ? _str(r[4]) : null));
  }
  return (ol.isEmpty && mcq.isEmpty) ? null : CaPractice(ol, mcq, olTags: olTags);
}

/// एक पूरा अंक (index की प्रविष्टि + cards + अभ्यास)
class CaBundle {
  CaBundle(this.issue, this.cards, this.practice, {required this.live, this.fetchedAt, this.english = false});

  /// कार्ड English में हैं (feed में `en` था)
  final bool english;
  final CaIssue issue;
  final List<CaCard> cards;
  final CaPractice? practice;
  final bool live; // true = वेबसाइट से (या उसकी cache), false = APK की प्रति
  final DateTime? fetchedAt;
}

// ------------------------------------------------------------------ नौकरी सूचना
class JobKV {
  JobKV(this.k, this.v);
  final String k, v;
}

class Job {
  Job({
    required this.id,
    required this.title,
    required this.org,
    this.cat,
    this.stage,
    this.posts,
    this.postName,
    this.qual,
    this.minQual,
    this.salary,
    this.mode,
    this.source,
    this.startDate,
    this.lastDate,
    this.datesMore = const [],
    this.fee = const [],
    this.ageMin,
    this.ageMax,
    this.ageMaxText,
    this.ageOn,
    this.ageNote,
    this.eligibility = const [],
    this.selection = const [],
    this.how = const [],
    this.summary,
    this.note,
  });
  final String id, title, org;
  final String? cat, stage, posts, postName, qual, minQual, salary, mode, source, ageNote, summary, note, ageMaxText;
  final DateTime? startDate, lastDate, ageOn;
  final List<JobKV> datesMore, fee;
  final double? ageMin, ageMax; // ageMax = रेंज ("37–42") हो तो ऊपरी मान
  final List<String> eligibility, selection, how;

  bool get isApply => stage == 'apply';
  int? daysLeft(DateTime today) => lastDate?.difference(DateTime(today.year, today.month, today.day)).inDays;
  bool openOn(DateTime today) => isApply && (daysLeft(today) ?? -1) >= 0;
  String get detailUrl => 'https://www.alfaacademy.in/job.html?id=${Uri.encodeQueryComponent(id)}';
}

class JobsFeed {
  JobsFeed(this.updated, this.items, {required this.live, this.fetchedAt, this.english = false});

  /// सूचनाएँ English में हैं (feed में `en` था)
  final bool english;
  final DateTime? updated;
  final List<Job> items;
  final bool live;
  final DateTime? fetchedAt;
}

List<JobKV> _kv(Object? v) =>
    v is List ? [for (final x in v) if (x is Map && _str(x['k']) != null && _str(x['v']) != null) JobKV(_str(x['k'])!, _str(x['v'])!)] : const [];

(double?, String?) _age(Object? v) {
  if (v is num) return (v.toDouble(), null);
  final s = _str(v);
  if (s == null) return (null, null);
  final nums = RegExp(r'\d+(\.\d+)?').allMatches(s).map((m) => double.parse(m.group(0)!)).toList();
  return (nums.isEmpty ? null : nums.reduce((a, b) => a > b ? a : b), s);
}

/// jobs.json ({updated, items:[…]}) — id/title/org बिना सूचना छोड़ी जाती है
JobsFeed? parseJobs(Object? json, {required bool live, DateTime? fetchedAt, bool english = false}) {
  final list = json is Map ? (json['items'] ?? json['jobs']) : null;
  if (list is! List) return null;
  final out = <Job>[];
  final seen = <String>{};
  for (final x in list) {
    if (x is! Map) continue;
    final id = _str(x['id']), title = _str(x['title']), org = _str(x['org']);
    if (id == null || title == null || org == null || !seen.add(id)) continue;
    final (amax, amaxText) = _age(x['age_max']);
    final (amin, _) = _age(x['age_min']);
    out.add(Job(
      id: id,
      title: title,
      org: org,
      cat: _str(x['cat']),
      stage: _str(x['stage']),
      posts: _str(x['posts']) ?? (x['posts'] is num ? '${x['posts']}' : null),
      postName: _str(x['post_name']),
      qual: _str(x['qual']),
      minQual: _str(x['min_qual']),
      salary: _str(x['salary']),
      mode: _str(x['mode']),
      source: _str(x['source']),
      startDate: _date(x['start_date']),
      lastDate: _date(x['last_date']),
      datesMore: _kv(x['dates_more']),
      fee: _kv(x['fee']),
      ageMin: amin,
      ageMax: amax,
      ageMaxText: amaxText,
      ageOn: _date(x['age_on']),
      ageNote: _str(x['age_note']),
      eligibility: _strList(x['eligibility']),
      selection: _strList(x['selection']),
      how: _strList(x['how']),
      summary: _str(x['summary']),
      note: _str(x['note']),
    ));
  }
  return JobsFeed(_date(json is Map ? json['updated'] : null), out, live: live, fetchedAt: fetchedAt, english: english);
}

enum JobFit { yes, check, no }

/// छात्र की पढ़ाई (और जहाँ age_min/age_max/age_on तीनों हों, आयु) से — शक हो तो "जाँचें", छिपाएँ नहीं।
JobFit jobFit(Job j, {required String education, String? dob}) {
  const rank = {'below10': 0, '10': 1, '12': 2, 'graduate': 3, 'grad': 3, 'pg': 4};
  final need = rank[j.minQual];
  final have = rank[education] ?? 0;
  if (need != null && have < need) return JobFit.no;
  var fit = need == null ? JobFit.check : JobFit.yes;
  if (j.ageMin != null && j.ageMax != null && j.ageOn != null) {
    if (dob == null) return JobFit.check;
    final b = DateTime.parse(dob), on = j.ageOn!;
    var age = on.year - b.year;
    if (on.month < b.month || (on.month == b.month && on.day < b.day)) age--;
    if (age < j.ageMin!.floor()) return JobFit.no;
    if (age > j.ageMax!) {
      // श्रेणी-छूट (5 वर्ष तक) हो सकती है — छिपाएँ नहीं
      return age <= j.ageMax! + 5 ? JobFit.check : JobFit.no;
    }
    if (j.ageMaxText != null && j.ageMaxText!.contains(RegExp(r'[–-]'))) fit = JobFit.check; // रेंज: श्रेणी पर निर्भर
  } else if (j.ageMin != null || j.ageMax != null) {
    fit = JobFit.check;
  }
  return fit;
}
