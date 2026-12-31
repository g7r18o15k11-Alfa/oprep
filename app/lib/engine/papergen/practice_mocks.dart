import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../content/models.dart';
import '../../content/repo.dart' show ContentRepo;
import '../../core/app_state.dart';
import '../../core/l10n.dart' show S;
import '../paper.dart' show noCutSubjects;
import '../../core/storage.dart' show dayKey;
import '../../screens/test_runner.dart' show TestSpec;
import 'pg_engine.dart';

/// "+" से बना अभ्यास मॉक (फ़ोन में सहेजा: केवल प्रश्नों की पहचान)
class MadeMock {
  MadeMock(this.n, this.ids, this.lang, this.day);
  final int n;

  /// [स्रोत-परीक्षा, विषय, हिस्सा, प्रश्न-ID] — पूरा बैंक खोले बिना वही पेपर दोबारा खुले
  final List<List<Object?>> ids;
  final String lang, day;
  Map<String, Object?> toJson() => {'q': ids, 'l': lang, 'd': day};
  static MadeMock fromJson(int n, Map j) =>
      MadeMock(n, [for (final x in j['q'] as List) List<Object?>.of(x as List)], '${j['l'] ?? 'hi'}', '${j['d'] ?? ''}');
}

/// नया मॉक नहीं बन सका: इन विषयों के नए प्रश्न ख़त्म
class PracticeExhausted implements Exception {
  PracticeExhausted(this.sections);
  final List<String> sections;
  @override
  String toString() => 'PracticeExhausted($sections)';
}

/// मॉक के शुरू-पन्ने, PDF और नतीजे पर उस परीक्षा का ख़ास नियम (null = कुछ अलग नहीं)
String? mockRuleNote(String exam, S s) => switch (exam) {
  'agniveer' || 'bssc' => s.t('mk_unsure'),
  'bpsc' || 'bpsc_ldc' || 'bpsc_aedo' => s.t('mk_opt_e'),
  'ssc_cpo' || 'ssc_matric' => s.t('mk_timer15'),
  'nda' || 'cds' || 'upsc_prelims' || 'ssc_steno' || 'patna_high_court' => s.t('mk_$exam'),
  _ => noCutSubjects.containsKey(exam) ? s.t('mk_session') : null,
};

typedef PracticeShape = ({int n, int min, double mark, double neg});

class _Pool {
  _Pool(this.data, this.byId, this.min, this.mark, this.neg);
  final Map<String, PgData> data; // भाषा → इंजन का डेटा
  final Map<String, List<dynamic>> byId;
  final int min;
  final double mark, neg;
}

/// मॉक-सूची के "+" बटन का मॉक (निदेशक, 25 दिसं): प्रश्न-पत्र जनरेटर वाले इंजन ([PgEngine]) से, फ़ोन पर ही, बिना इंटरनेट।
/// कच्चा माल `<exam>/practice.json.gz` (tools/content_pack/practice_pool.py: परीक्षा का पैटर्न, टॉपिक-भार, छँटे प्रश्न)।
/// वादा: जो प्रश्न छात्र के सामने आ चुका (बने-बनाए मॉक, पहले बने अभ्यास मॉक, दिए हुए PYQ पेपर, अभ्यास) वह दोबारा नहीं;
/// एक ही सवाल के दो रूप (दोहराव-समूह) भी नहीं। प्रश्न कम पड़ें तो अधूरा पेपर नहीं बनता, [PracticeExhausted] आता है।
class PracticeMocks {
  PracticeMocks(this.st);
  final AppState st;
  static const storeKey = 'oprep_practice_mocks_v1';
  static final _byState = Expando<PracticeMocks>('practice_mocks');
  static PracticeMocks of(AppState st) => _byState[st] ??= PracticeMocks(st);

  final Map<String, _Pool?> _pools = {};

  static String refOf(String exam, int n) => 'pm:$exam:$n';

  Map<String, dynamic> _all() => st.store.read(storeKey) ?? <String, dynamic>{};

  /// इस परीक्षा के बने मॉक, क्रम में
  List<MadeMock> made(String exam) {
    final m = (_all()[exam] as Map?) ?? const {};
    return [for (final e in m.entries) MadeMock.fromJson(int.parse('${e.key}'), e.value as Map)]..sort((a, b) => a.n - b.n);
  }

  Future<bool> available(String exam) async => await _pool(exam) != null;

  Future<_Pool?> _pool(String exam) async {
    if (_pools.containsKey(exam)) return _pools[exam];
    final j = await st.repo.practicePool(exam);
    if (j == null) return _pools[exam] = null;
    final rows = [for (final r in j['q'] as List) r as List];
    final topics = [for (final t in j['topics'] as List) (t as List)];
    Map<String, double> sec(String lang) =>
        {for (final e in ((lang == 'en' ? j['sec_en'] : null) ?? j['sec'] as Map).entries) '${e.key}': (e.value as num).toDouble()};
    String code(List r) => '${r[1]}|${'${r[2]}'.padLeft(4, '0')}';
    PgData build(String lang) {
      final sections = sec(lang);
      final subw = <String, Map<String, double>>{};
      final areas = <String, Map<String, String>>{};
      final tax = <String, List<String>>{};
      final q = <String, List<PgRec>>{};
      for (final r in rows) {
        final langs = '${r[7]}', s = '${r[1]}';
        if (!sections.containsKey(s)) continue;
        final full = lang == 'hi' ? langs.contains('h') : langs.contains('e');
        if (!full && !(lang == 'en' && langs.contains('x'))) continue;
        final c = code(r), t = topics[r[2] as int];
        tax[c] ??= [s, '', '${t[0]}'];
        (subw[s] ??= {})[c] = (t[1] as num).toDouble();
        if (s == 'current_affairs' && t.length > 2) (areas[s] ??= {})[c] = '${t[2]}';
        final fl = r[6] as int, year = r[5] as int;
        // इंजन का रिकॉर्ड; भाषा यहीं छँट चुकी, इसलिए सब पर वही भाषा। English व्याख्या न हो तो वह प्रश्न बाद में चुना जाए।
        (q[s] ??= []).add([
          r[0], c, '', const ['', '', '', ''], 0, r[3], r[4],
          full && fl & 8 != 0 ? {exam: year == 0 ? 1 : year} : const {},
          fl & PgF.ca != 0 ? 2025 : year, (fl & (PgF.stmt | PgF.ca)) | (full ? 0 : PgF.psc), '', lang,
          if (r.length > 11) r[11],
        ]);
      }
      final ex = PgExam({
        'key': exam, 'name': exam, 'short': exam, 'n': j['n'], 'mark': j['mark'], 'time': j['min'], 'neg': j['neg'],
        // सिपाही/दरोगा में कथन-मिलान का न्यूनतम हिस्सा (जनरेटर के exams.json से)
        'stmtMin': const {'sipahi': .10, 'daroga': .15}[exam] ?? 0,
        'langs': ['hi', 'en'], 'subjects': sections, 'subw': subw, 'areas': areas, 'fill': true,
      });
      return PgData(exams: [ex], tax: tax, subjects: {for (final s in sections.keys) s: s})..q.addAll(q);
    }

    return _pools[exam] = _Pool({'hi': build('hi'), 'en': build('en')}, {for (final r in rows) '${r[0]}': r}, (j['min'] as num).toInt(),
        (j['mark'] as num).toDouble(), (j['neg'] as num).toDouble());
  }

  /// छात्र के सामने आ चुके प्रश्न: अभ्यास/क्विज़/मॉक में हल किए, दिए हुए PYQ पेपर के सब, पुराने ऑनलाइन पेपर के, और पहले बने मॉक के
  Future<Set<String>> _seen(String exam) async {
    final seen = <String>{...st.progress.qa.keys};
    for (final m in made(exam)) {
      seen.addAll([for (final x in m.ids) '${x[3]}']);
    }
    final given = {for (final t in st.progress.tests) t.ref};
    for (final m in await st.repo.mocks(exam)) {
      if (m.isPyq && given.contains(m.id)) {
        seen.addAll([for (final q in (await st.repo.mock(exam, m.id))?.questions ?? const <Question>[]) q.id]);
      }
    }
    // पुराने ऑनलाइन पेपर (oprep_papergen_v1) की ID "MQ-000123"; ऐप में उसी प्रश्न की ID "…-mq-000123"
    final nums = <String>{};
    void online(String id) {
      final m = RegExp(r'MQ-(\d+)$').firstMatch(id);
      if (m != null) nums.add(m.group(1)!);
    }

    for (final e in (st.store.read('oprep_papergen_v1') ?? const {}).values) {
      for (final p in (e as Map).values) {
        for (final id in ((p as Map)['b'] as List? ?? const [])) {
          online('$id');
        }
      }
    }
    seen.toList().forEach(online);
    if (nums.isNotEmpty) {
      for (final id in (await _pool(exam))!.byId.keys) {
        final m = RegExp(r'-mq-(\d+)$').firstMatch(id);
        if (m != null && nums.contains(m.group(1))) seen.add(id);
      }
    }
    return seen;
  }

  /// अगला मॉक बनाकर सहेजना। [PracticeExhausted] = किसी विषय के नए प्रश्न पूरे पेपर लायक़ नहीं बचे।
  Future<MadeMock> make(String exam) async {
    final p = await _pool(exam);
    if (p == null) throw PracticeExhausted(const []);
    final seen = await _seen(exam);
    final n = made(exam).fold(0, (a, m) => m.n > a ? m.n : a) + 1;
    final m = _generate(p, exam, n, st.lang, seen);
    final all = Map<String, dynamic>.of(_all());
    all[exam] = {...?(all[exam] as Map?), '$n': m.toJson()};
    st.store.write(storeKey, all);
    return m;
  }

  MadeMock _generate(_Pool p, String exam, int n, String lang, Set<String> seen) {
    final d = p.data[lang == 'en' ? 'en' : 'hi']!;
    final groups = <Object?>{for (final id in seen) if (p.byId[id] case final r?) r[4]};
    final seed = pgSeed32('$exam#$lang#$n#${seen.length}');
    final paper = PgEngine(d).generate(PgCfg(exam: exam, seed: seed, lang: lang == 'en' ? 'en' : 'hi', usedIds: seen, usedGroups: groups));
    if (paper.shortfall.isNotEmpty) throw PracticeExhausted([for (final s in paper.shortfall) s.subject]);
    // विषय परीक्षा के क्रम में, विषय के भीतर मिले-जुले टॉपिक (असली पेपर जैसा)
    final order = d.exams.first.subjects.keys.toList();
    final mixed = [for (final r in paper.base) (r, pgSeed32('$seed|${r[0]}'))];
    mixed.sort((a, b) {
      final s = order.indexOf(d.subjName(a.$1[1] as String)) - order.indexOf(d.subjName(b.$1[1] as String));
      return s != 0 ? s : a.$2.compareTo(b.$2);
    });
    return MadeMock(
        n,
        [
          for (final (r, _) in mixed)
            if (p.byId[r[0]] case final row?) [_home(row) ?? exam, row[8], row[9], row[0]],
        ],
        lang,
        dayKey(st.now));
  }

  /// दूसरी परीक्षा के बैंक से लिया प्रश्न: उस परीक्षा का नाम
  static String? _home(List row) => row.length > 10 && row[10] != '' ? '${row[10]}' : null;

  static int pgSeed32(String s) {
    var h = 0x811C9DC5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return h == 0 ? 1 : h;
  }

  /// मॉक के प्रश्न, पेपर के क्रम में
  Future<List<Question>> questions(String exam, MadeMock m) async {
    final want = {for (final x in m.ids) '${x[3]}'};
    final got = <String, Question>{};
    for (final (e, s, p) in {for (final x in m.ids) ('${x[0]}', '${x[1]}', (x[2] as num).toInt())}) {
      for (final q in await st.repo.questionPart(e, s, p)) {
        if (want.contains(q.id)) got[q.id] = q;
      }
    }
    // ऐप के नए संस्करण में प्रश्न दूसरे हिस्से में चला गया या हटा हो: नई सूची से ढूँढें, न मिले तो छोड़ें
    final lost = [for (final x in m.ids) if (!got.containsKey('${x[3]}')) x];
    if (lost.isNotEmpty) {
      final p = await _pool(exam);
      for (final x in lost) {
        final r = p?.byId['${x[3]}'];
        if (r == null) continue;
        for (final q in await st.repo.questionPart(_home(r) ?? '${x[0]}', '${r[8]}', r[9] as int)) {
          if (q.id == x[3]) got[q.id] = q;
        }
      }
    }
    // दूसरी परीक्षा का विषय-नाम यहाँ न हो तो इसी परीक्षा वाला नाम: नतीजा, PDF और ग़लती-डायरी में सही जगह गिने
    final man = await st.repo.manifest(exam);
    Question own(Question q) {
      if (man.subject(q.subject) != null) return q;
      final s = ContentRepo.gkNames.where((n) => man.subject(n) != null).firstOrNull;
      return s == null || !ContentRepo.gkNames.contains(q.subject) ? q : q.inSubject(s);
    }

    return [
      for (final x in m.ids)
        if (got['${x[3]}'] case final q?) own(q),
    ];
  }

  Future<TestSpec?> spec(String exam, MadeMock m) async {
    final p = await _pool(exam);
    if (p == null) return null;
    final qs = await questions(exam, m);
    if (qs.isEmpty) return null;
    final s = st.s;
    return TestSpec(
      kind: 'full_paper',
      exam: exam,
      title: s.f('pm_title', {'n': m.n}),
      questions: qs,
      examMode: true,
      durationSec: p.min * 60,
      perCorrect: p.mark,
      perWrong: p.neg,
      ref: refOf(exam, m.n),
      markingNote: [s.t('pm_note'), ?mockRuleNote(exam, s)].join('\n'),
    );
  }

  /// परीक्षा का ढाँचा (सूची और PDF के लिए): प्रश्न, मिनट, अंक, कटौती
  Future<PracticeShape?> shape(String exam) async {
    final p = await _pool(exam);
    return p == null ? null : (n: p.data['hi']!.exams.first.n, min: p.min, mark: p.mark, neg: p.neg);
  }

  /// जाँच: नए छात्र के लिए कितने मॉक बनेंगे (सहेजे बिना); हर मॉक के ID भी
  @visibleForTesting
  Future<(List<MadeMock>, List<String>)> exhaust(String exam, String lang) async {
    final p = (await _pool(exam))!;
    final seen = <String>{}, out = <MadeMock>[];
    while (true) {
      try {
        final m = _generate(p, exam, out.length + 1, lang, seen);
        out.add(m);
        seen.addAll([for (final x in m.ids) '${x[3]}']);
      } on PracticeExhausted catch (e) {
        return (out, e.sections);
      }
    }
  }
}

