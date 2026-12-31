// प्रश्न-पत्र जनरेटर का इंजन — papergen_app/web/www/engine.js का Dart पोर्ट (केवल OPrep के काम का हिस्सा:
// एक सेट, विषय-वार क्रम, वन-लाइनर/सब्जेक्टिव/ऑफ़लाइन-संपादन नहीं)। बिना AI: प्रश्न-बैंक + परीक्षा-ट्रेंड के भार से छँटाई।
// समता: test/papergen/pg_engine_parity_test.dart — node में असली engine.js से बने "सोने" वाले नतीजों से ID-दर-ID मिलान।
//
// रिकॉर्ड-ढाँचा (build_data.py): [id, उप-टॉपिक कोड, प्रश्न, [4 विकल्प], उत्तर(0-3), कठिनाई(0/1/2/3),
//   दोहराव-समूह, {परीक्षा-कुंजी: वर्ष}, नवीनतम वर्ष, flags, व्याख्या, भाषा]
// ध्यान: JS की sort स्थिर (stable) है, Dart की List.sort नहीं — इसलिए यहाँ हर जगह [stableSort]।
import 'dart:math' as math;

class PgF {
  PgF._();
  static const stmt = 1, lock = 2, ca = 4, ol = 8, band = 16, psc = 32, alfa = 64;
}

class PgLevel {
  const PgLevel(this.mix, this.stmt, this.psc);
  final List<double> mix;
  final double stmt, psc;
}

const pgLevels = {
  'E': PgLevel([0.70, 0.25, 0.05], 0, -2.5),
  'M': PgLevel([0.45, 0.43, 0.12], 0.4, -1.5),
  'H': PgLevel([0.20, 0.50, 0.30], 1.2, -0.3),
};
const _langSubj = {'हिंदी': 'hi', 'अंग्रेज़ी': 'en'};
const _nonGs = {'गणित', 'तर्कशक्ति (मानसिक क्षमता)', 'अंग्रेज़ी', 'हिंदी'};
const _caMinYear = 2025;

/// परीक्षा का पैटर्न (exams.json की एक प्रविष्टि)
class PgExam {
  PgExam(this.raw)
      : key = raw['key'] as String,
        name = raw['name'] as String,
        short = raw['short'] as String,
        n = (raw['n'] as num).toInt(),
        mark = (raw['mark'] as num).toDouble(),
        timeMin = (raw['time'] as num).toInt(),
        neg = (raw['neg'] as num?)?.toDouble() ?? 0,
        negFree = [for (final x in (raw['negFree'] as List? ?? const [])) '$x'],
        stmtMin = (raw['stmtMin'] as num?)?.toDouble() ?? 0,
        swapLang = raw['swapLang'] == true,
        langs = [for (final x in (raw['langs'] as List? ?? const ['hi'])) '$x'],
        subjects = {for (final e in (raw['subjects'] as Map).entries) '${e.key}': (e.value as num).toDouble()},
        subw = {
          for (final e in ((raw['subw'] as Map?) ?? const {}).entries)
            '${e.key}': {for (final c in (e.value as Map).entries) '${c.key}': (c.value as num).toDouble()}
        };
  final Map<String, dynamic> raw;
  final String key, name, short;
  final int n, timeMin;
  final double mark, neg, stmtMin;
  final List<String> negFree, langs;
  final bool swapLang;
  final Map<String, double> subjects; // क्रम मायने रखता है (JSON का क्रम)
  final Map<String, Map<String, double>> subw;

  /// विषय → उप-टॉपिक कोड → क्षेत्र: इन विषयों में क्षेत्र-वार गिनती पक्की (OPrep का जोड़; जनरेटर के डेटा में नहीं)
  Map<String, Map<String, String>> get areas => (raw['areas'] as Map<String, Map<String, String>>?) ?? const {};
  bool get fill => raw['fill'] == true;
}

/// 32-bit गुणा (Math.imul)
int _imul(int a, int b) => ((a & 0xFFFFFFFF) * (b & 0xFFFFFFFF)) & 0xFFFFFFFF;
int _i32(int x) => x.toSigned(32);

/// mulberry32 — engine.js के rng() के बराबर (seed 32-bit)
double Function() pgRng(int seed) {
  var a = seed & 0xFFFFFFFF;
  return () {
    a = _i32(a);
    a = _i32(a + 0x6D2B79F5);
    final ua = a & 0xFFFFFFFF;
    var t = _i32(_imul(a ^ (ua >> 15), 1 | a));
    final ut = t & 0xFFFFFFFF;
    t = _i32(t + _i32(_imul(t ^ (ut >> 7), 61 | t))) ^ t;
    t = _i32(t);
    final ut2 = t & 0xFFFFFFFF;
    return (((t ^ (ut2 >> 14)) & 0xFFFFFFFF)) / 4294967296;
  };
}

/// JS की स्थिर sort (insertion-merge): बराबरी पर मूल क्रम बना रहे
List<T> stableSort<T>(List<T> list, int Function(T a, T b) cmp) {
  final idx = List<int>.generate(list.length, (i) => i);
  final copy = List<T>.of(list);
  idx.sort((x, y) {
    final c = cmp(copy[x], copy[y]);
    return c != 0 ? c : x.compareTo(y);
  });
  for (var i = 0; i < idx.length; i++) {
    list[i] = copy[idx[i]];
  }
  return list;
}

void _shuffle<T>(List<T> arr, double Function() R) {
  for (var i = arr.length - 1; i > 0; i--) {
    final j = (R() * (i + 1)).floor();
    final t = arr[i];
    arr[i] = arr[j];
    arr[j] = t;
  }
}

T _pickW<T>(List<T> items, List<double> ws, double Function() R) {
  var t = 0.0;
  for (final w in ws) {
    t += w;
  }
  var x = R() * t;
  for (var i = 0; i < items.length; i++) {
    x -= ws[i];
    if (x <= 0) return items[i];
  }
  return items.last;
}

Map<String, int> pgLargestRemainder(Map<String, double> shares, int n) {
  final keys = shares.keys.where((k) => shares[k]! > 0).toList();
  var tot = 0.0;
  for (final k in keys) {
    tot += shares[k]!;
  }
  if (tot == 0) tot = 1;
  final raw = <String, double>{}, out = <String, int>{};
  for (final k in keys) {
    raw[k] = n * shares[k]! / tot;
    out[k] = raw[k]!.floor();
  }
  var left = n - keys.fold<int>(0, (a, k) => a + out[k]!);
  final order = stableSort<String>(List.of(keys), (a, b) => ((raw[b]! - out[b]!) - (raw[a]! - out[a]!)).sign.toInt());
  for (final k in order) {
    if (left > 0) {
      out[k] = out[k]! + 1;
      left--;
    }
  }
  return {for (final k in keys) if (out[k]! != 0) k: out[k]!};
}

/// बैंक का रिकॉर्ड (सूची) — पढ़ने के छोटे नाम
typedef PgRec = List<dynamic>;

class PgData {
  PgData({required this.exams, required this.tax, required this.subjects});

  /// exams.json (सूची)
  final List<PgExam> exams;

  /// tax.json: उप-टॉपिक कोड → [विषय, अध्याय, टॉपिक, उप-टॉपिक]
  final Map<String, List<String>> tax;

  /// meta.json का subjects: कोड → नाम
  final Map<String, String> subjects;

  /// विषय-कोड → रिकॉर्ड (डाउनलोड/लोड होने पर)
  final Map<String, List<PgRec>> q = {};
  late final Map<String, String> byName = {for (final e in subjects.entries) e.value: e.key};

  PgExam? exam(String key) {
    for (final e in exams) {
      if (e.key == key) return e;
    }
    return null;
  }

  String subjName(String code) {
    final t = tax[code];
    if (t != null && t.isNotEmpty && t[0].isNotEmpty) return t[0];
    return subjects[code.split('-')[0]] ?? '';
  }

  static PgData fromJson(List exams, Map tax, Map meta) => PgData(
        exams: [for (final e in exams) PgExam((e as Map).cast<String, dynamic>())],
        tax: {
          for (final e in tax.entries) '${e.key}': [for (final x in (e.value as List)) '$x']
        },
        subjects: {for (final e in (meta['subjects'] as Map).entries) '${e.key}': '${(e.value as List)[0]}'},
      );
}

class PgCfg {
  PgCfg({required this.exam, required this.seed, this.level = 'M', this.lang = 'hi', this.nMcq, this.usedIds = const {}, this.usedGroups = const {}, this.relax = const {}});
  final String exam;
  final int seed;
  final String level, lang;
  final int? nMcq;
  final Set<String> usedIds;
  final Set<Object?> usedGroups;

  /// इन विषयों में "पहले आ चुके" की रोक नहीं (पूल ख़त्म होने पर केवल उसी विषय में दोहराव; बाकी विषय ताज़ा ही)
  final Set<String> relax;
}

class PgShortfall {
  PgShortfall(this.subject, this.want, this.got);
  final String subject;
  final int want, got;
}

/// बना पेपर: क्रम में प्रश्न-रिकॉर्ड + हर प्रश्न का विकल्प-क्रम (perm[नई स्थिति] = पुराना विकल्प-क्रमांक)
class PgPaper {
  PgPaper(this.exam, this.base, this.order, this.perm, this.shortfall);
  final PgExam exam;
  final List<PgRec> base; // बनने का क्रम
  final List<int> order; // base में सूचकांक, दिखने के क्रम में
  final List<List<int>> perm; // order के हर स्थान का
  final List<PgShortfall> shortfall;
  List<String> get ids => [for (final i in order) base[i][0] as String];
}

class PgEngine {
  PgEngine(this.d);
  final PgData d;

  double _scoreQ(PgRec r, PgExam? exam, PgLevel lv, int want, double Function() R) {
    var sc = 0.0;
    final ex = (r[7] as Map?) ?? const {};
    final fl = r[9] as int;
    if (exam != null && ex[exam.key] != null && (ex[exam.key] as num) != 0) {
      sc += 3 + ((ex[exam.key] as num) >= 2020 ? 0.6 : 0);
    } else if (fl & PgF.band != 0) {
      sc += 2;
    } else if (fl & PgF.alfa != 0) {
      sc += 1;
    } else if (fl & PgF.psc != 0) {
      sc += lv.psc;
    }
    final dd = (r[5] as int) == 0 ? 1 : r[5] as int;
    if (dd == want) {
      sc += 2;
    } else if ((dd - want).abs() == 1) {
      sc += 0.6;
    }
    if (fl & PgF.stmt != 0) sc += lv.stmt;
    if ((r[8] as int) >= 2022) sc += 0.4;
    return sc + R() * 1.1;
  }

  List<PgRec> _poolFor(String subject, String cfgLang, Set<String> usedIds, Set<Object?> usedGroups) {
    final code = d.byName[subject];
    final arr = (code == null ? null : d.q[code]) ?? const <PgRec>[];
    final wantLang = _langSubj[subject] ?? cfgLang;
    final isLangSubj = _langSubj.containsKey(subject);
    final out = <PgRec>[];
    for (final r in arr) {
      // भाषा-विषय (हिंदी/अंग्रेज़ी) में भाषा-छन्नी नहीं: उनके सब रिकॉर्ड अपनी ही भाषा के हैं (engine.js जैसा)
      if (!isLangSubj && r[11] != wantLang) continue;
      if (usedIds.contains(r[0]) || usedGroups.contains(r[6])) continue;
      if (((r[9] as int) & PgF.ca) != 0 && (r[8] as int) < _caMinYear) continue;
      out.add(r);
    }
    return out;
  }

  static bool _sameEvent(PgRec r, Set<Object?> events) => r.length > 12 && (r[12] as List).any(events.contains);

  /// परीक्षा के हिसाब से विषय-हिस्सा (भाषा-खंड की अदला-बदली सहित)
  Map<String, double> shares(PgExam ex, String lang) {
    final s = Map<String, double>.of(ex.subjects);
    if (lang == 'en' && ex.swapLang && s.containsKey('हिंदी')) {
      s['अंग्रेज़ी'] = (s['अंग्रेज़ी'] ?? 0) + s['हिंदी']!;
      s.remove('हिंदी');
    }
    return s;
  }

  Map<String, int> autoAlloc(PgExam ex, int n, String lang) => pgLargestRemainder(shares(ex, lang), n);

  /// मुख्य: एक पेपर (एक सेट, विषय-वार क्रम)
  PgPaper generate(PgCfg cfg) {
    final R = pgRng(cfg.seed);
    final exam = d.exam(cfg.exam);
    if (exam == null) throw ArgumentError('अज्ञात परीक्षा: ${cfg.exam}');
    final lv = pgLevels[cfg.level]!;
    final nMcq = cfg.nMcq ?? exam.n;
    final alloc = autoAlloc(exam, nMcq, cfg.lang);
    final taken = <Object?>{}, events = <Object?>{};
    final shortfall = <PgShortfall>[];
    final base = <PgRec>[];
    final subjOrder = stableSort<String>(alloc.keys.toList(), (a, b) => alloc[b]! - alloc[a]!);
    final pools = <String, List<PgRec>>{};
    for (final subject in subjOrder) {
      final k = alloc[subject]!;
      if (k == 0) continue;
      final relaxed = cfg.relax.contains(subject);
      final pool = pools[subject] = _poolFor(subject, cfg.lang, relaxed ? const {} : cfg.usedIds, relaxed ? const {} : cfg.usedGroups);
      final bySub = <String, List<PgRec>>{};
      for (final r in pool) {
        (bySub[r[1] as String] ??= []).add(r);
      }
      final sw = exam.subw[subject] ?? const <String, double>{};
      final codes = bySub.keys.toList();
      final wsKnown = [for (final c in codes) if ((sw[c] ?? 0) > 0) sw[c]!];
      final minW = wsKnown.isNotEmpty ? wsKnown.reduce(math.min) : 1.0;
      final wmap = <String, double>{
        for (final c in codes) c: (sw[c] ?? 0) != 0 ? sw[c]! : (wsKnown.isNotEmpty ? minW * 0.12 : math.sqrt(bySub[c]!.length)),
      };
      // OPrep के मॉक में ([PgExam.fill]) विषय के टॉपिक ही गिने-चुने हों तो सीमा उतनी ढीली कि पेपर पूरा बन सके
      final cap = math.max(math.max(2, (k / 6).ceil()), exam.fill && wmap.isNotEmpty ? (k / wmap.length).ceil() : 0);
      final cnt = <String, int>{};
      // करंट अफेयर्स ([PgExam.areas]): हर क्षेत्र और टॉपिक से उसके भार जितने ही, और एक घटना (r[12]) से एक ही प्रश्न।
      // पूल कम पड़े तो पहले क्षेत्र की सीमा ढीली होती है, घटना वाली रोक आख़िरी बारी तक रहती है।
      final area = exam.areas[subject];
      final areaW = <String, double>{}, areaN = <String, int>{};
      if (area != null) {
        wmap.forEach((c, w) => areaW.update(area[c] ?? c, (v) => v + w, ifAbsent: () => w));
      }
      final areaTot = areaW.values.fold(0.0, (a, b) => a + b);
      final allW = Map.of(wmap);
      var loose = 0;
      var got = 0, guard = 0;
      while (got < k && guard++ < k * 60) {
        if (wmap.isEmpty) {
          if (area == null || ++loose > 3) break;
          wmap.addAll(allW);
        }
        final cs = wmap.keys.toList();
        final code = _pickW(cs, [for (final c in cs) wmap[c]!], R);
        final ar = area == null ? null : area[code] ?? code;
        int most(double w) => math.max(1, (k * w / areaTot).ceil()) + loose;
        if (area == null ? (cnt[code] ?? 0) >= cap : (cnt[code] ?? 0) >= most(wmap[code]!) || (areaN[ar] ?? 0) >= most(areaW[ar]!)) {
          wmap.remove(code);
          continue;
        }
        final want = 1 + ['E', 'M', 'H'].indexOf(_pickW(['E', 'M', 'H'], lv.mix, R));
        final cands = bySub[code]!.where((r) => !taken.contains(r[6]) && (loose > 2 || !_sameEvent(r, events))).toList();
        if (cands.isEmpty) {
          wmap.remove(code);
          continue;
        }
        PgRec? best;
        var bs = -1e9;
        for (final r in cands) {
          final s = _scoreQ(r, exam, lv, want, R);
          if (s > bs) {
            bs = s;
            best = r;
          }
        }
        base.add(best!);
        taken.add(best[6]);
        if (best.length > 12) events.addAll(best[12] as List);
        if (ar != null) areaN[ar] = (areaN[ar] ?? 0) + 1;
        cnt[code] = (cnt[code] ?? 0) + 1;
        got++;
      }
      if (got < k) shortfall.add(PgShortfall(subject, k, got));
    }

    // ---- कथन/मिलान न्यूनतम (जैसे सिपाही ≥10%) ----
    final stmtMin = exam.stmtMin > 0 ? exam.stmtMin + (cfg.level == 'H' ? 0.05 : 0) : (cfg.level == 'H' ? 0.08 : 0);
    final needStmt = (stmtMin * base.length).ceil();
    var haveStmt = base.where((r) => (r[9] as int) & PgF.stmt != 0).length;
    if (haveStmt < needStmt) {
      final gsSubj = stableSort<String>(subjOrder.where((s) => !_nonGs.contains(s) && !exam.areas.containsKey(s)).toList(), (a, b) => (alloc[b] ?? 0) - (alloc[a] ?? 0));
      var rounds = 0;
      while (haveStmt < needStmt && rounds++ < 400) {
        var done = false;
        for (final subject in gsSubj) {
          if (haveStmt >= needStmt) break;
          final victims = <List<Object>>[];
          for (var i = 0; i < base.length; i++) {
            final r = base[i];
            if (d.subjName(r[1] as String) == subject && (r[9] as int) & PgF.stmt == 0) victims.add([r, i]);
          }
          if (victims.isEmpty) continue;
          final v = victims[(R() * victims.length).floor()];
          final vr = v[0] as PgRec;
          final vi = v[1] as int;
          final cands = (pools[subject] ?? const <PgRec>[]).where((r) => (r[9] as int) & PgF.stmt != 0 && !taken.contains(r[6])).toList();
          if (cands.isEmpty) continue;
          final same = cands.where((r) => r[1] == vr[1]).toList();
          final list = same.isNotEmpty ? same : cands;
          PgRec? best;
          var bs = -1e9;
          for (final r in list) {
            final s = _scoreQ(r, exam, lv, (vr[5] as int) == 0 ? 2 : vr[5] as int, R);
            if (s > bs) {
              bs = s;
              best = r;
            }
          }
          taken.remove(vr[6]);
          taken.add(best![6]);
          base[vi] = best;
          haveStmt++;
          done = true;
        }
        if (!done) break;
      }
    }
    return _buildSet(exam, base, subjOrder, cfg.seed, shortfall);
  }

  /// विषय-वार क्रम (विषय के भीतर उप-टॉपिक कोड से) + विकल्प-फेरबदल, सेट A (seed*31)
  PgPaper _buildSet(PgExam exam, List<PgRec> base, List<String> subjOrder, int seed, List<PgShortfall> shortfall) =>
      layout(exam, base, subjOrder, seed, shortfall: shortfall);

  /// base के क्रम से दिखने का क्रम और विकल्प-फेरबदल बनाना (सहेजे IDs से पेपर दोबारा बनाने में भी यही)
  PgPaper layout(PgExam exam, List<PgRec> base, List<String> subjOrder, int seed, {List<PgShortfall> shortfall = const []}) {
    final subjSeq = <String>[];
    for (final r in base) {
      final s = d.subjName(r[1] as String);
      if (!subjSeq.contains(s)) subjSeq.add(s);
    }
    final orderPref = subjOrder.isNotEmpty
        ? [...subjOrder.where(subjSeq.contains), ...subjSeq.where((s) => !subjOrder.contains(s))]
        : subjSeq;
    final R = pgRng(((seed * 31) + 0 * 7919) & 0xFFFFFFFF);
    final idx = <int>[];
    for (final s in orderPref) {
      final g = <List<int>>[];
      for (var i = 0; i < base.length; i++) {
        if (d.subjName(base[i][1] as String) == s) g.add([i]);
      }
      stableSort<List<int>>(g, (a, b) {
        final x = base[a[0]][1] as String, y = base[b[0]][1] as String;
        return x.compareTo(y) < 0 ? -1 : (x.compareTo(y) > 0 ? 1 : 0);
      });
      idx.addAll(g.map((x) => x[0]));
    }
    final targets = List<int>.generate(idx.length, (i) => i % 4);
    _shuffle(targets, R);
    final perm = <List<int>>[for (var i = 0; i < idx.length; i++) _permFor(base[idx[i]], targets[i], R)];
    _fixRuns(idx, perm, base);
    return PgPaper(exam, base, idx, perm, shortfall);
  }

  List<int> _permFor(PgRec r, int target, double Function() R) {
    if ((r[9] as int) & PgF.lock != 0) return [0, 1, 2, 3];
    final others = [0, 1, 2, 3].where((i) => i != (r[4] as int)).toList();
    _shuffle(others, R);
    return [...others.take(target), r[4] as int, ...others.skip(target)];
  }

  int _ansPos(PgRec r, List<int> p) => p.indexOf(r[4] as int);

  /// लगातार 3 एक ही उत्तर-अक्षर न हों
  void _fixRuns(List<int> idx, List<List<int>> perm, List<PgRec> base) {
    for (var pass = 0; pass < 3; pass++) {
      for (var i = 2; i < idx.length; i++) {
        final a = _ansPos(base[idx[i]], perm[i]), b = _ansPos(base[idx[i - 1]], perm[i - 1]), c = _ansPos(base[idx[i - 2]], perm[i - 2]);
        if (a == b && b == c && (base[idx[i]][9] as int) & PgF.lock == 0) {
          final r = base[idx[i]];
          final want = (a + 1 + (i % 3)) % 4;
          final others = [0, 1, 2, 3].where((x) => x != (r[4] as int)).toList();
          perm[i] = [...others.take(want), r[4] as int, ...others.skip(want)];
        }
      }
    }
  }
}
