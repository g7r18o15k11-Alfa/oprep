import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../content/models.dart' show Question;
import '../../content/papergen_repo.dart';
import '../../core/app_state.dart';
import '../../screens/test_runner.dart' show TestSpec;
import 'pg_adapter.dart';
import 'pg_engine.dart';

/// OPrep की परीक्षा → जनरेटर की परीक्षा। जिस परीक्षा का पैटर्न जनरेटर में नहीं (अभी अग्निवीर), वह यहाँ नहीं:
/// उसमें "मॉक टेस्ट" की जगह पहले से बने PRAHAR मॉक ही दिखेंगे (कुछ गढ़ा नहीं जाता)।
class PgSeries {
  const PgSeries(this.gen, this.nameHi, this.nameEn);
  final String gen, nameHi, nameEn;
  String title(String lang) => lang == 'en' ? 'PRAHAR $nameEn Mock Test' : 'प्रहार $nameHi मॉक टेस्ट';
}

const pgSeries = <String, PgSeries>{
  'sipahi': PgSeries('CSBC', 'बिहार पुलिस सिपाही', 'Bihar Police Constable'),
  'daroga': PgSeries('BPSSC', 'दरोगा', 'Daroga'),
  'ntpc': PgSeries('NT1', 'NTPC', 'NTPC'),
  'sscgd': PgSeries('GD', 'SSC GD', 'SSC GD'),
};

PgSeries? pgSeriesFor(String exam) => pgSeries[exam];

/// पेपर-नंबर का रिकॉर्ड-संदर्भ (TestRecord.ref): `pg:जनरेटर-परीक्षा:N`
String pgRef(String genKey, int n) => 'pg:$genKey:$n';
int? pgNumberOfRef(String ref, String genKey) {
  final p = ref.split(':');
  return p.length == 3 && p[0] == 'pg' && p[1] == genKey ? int.tryParse(p[2]) : null;
}

/// FNV-1a 32-bit → पेपर N का seed (हमेशा वही N, वही पेपर)
int pgSeed(String genKey, int n) {
  var h = 0x811C9DC5;
  for (final c in '$genKey#$n'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h == 0 ? 1 : h;
}

/// मॉक टेस्ट (असीमित): पेपर N बनाना/दोबारा बनाना, रिकॉर्ड फ़ोन में (प्रश्न-ID सूची; PDF नहीं)
class PapergenService {
  PapergenService(this.st, {PapergenRepo? repo}) : repo = repo ?? PapergenRepo();
  final AppState st;
  final PapergenRepo repo;

  static const storeKey = 'oprep_papergen_v1';
  static final _byState = Expando<PapergenService>('papergen');
  static PapergenService of(AppState st) => _byState[st] ??= PapergenService(st);

  /// टेस्ट: नकली डेटा-स्रोत वाली सेवा लगाना
  @visibleForTesting
  static void install(AppState st, PapergenService svc) => _byState[st] = svc;

  /// सहेजा: {जनरेटर-परीक्षा: {"N": {"b": [प्रश्न-ID, बनने के क्रम में], "l": भाषा}}}
  Map<String, dynamic> _all() => st.store.read(storeKey) ?? <String, dynamic>{};

  Map<String, dynamic> _exam(String gen) => ((_all()[gen] as Map?) ?? const {}).cast<String, dynamic>();

  /// सबसे बड़ा खोला गया पेपर-नंबर (0 = कोई नहीं)
  int maxOpened(String gen) => _exam(gen).keys.map((k) => int.tryParse(k) ?? 0).fold(0, (a, b) => a > b ? a : b);

  /// खोले जा चुके पेपर, क्रम में
  List<int> openedNumbers(String gen) => [for (final k in _exam(gen).keys) ?int.tryParse(k)]..sort();

  bool opened(String gen, int n) => _exam(gen).containsKey('$n');

  /// सूची में कितने पेपर दिखें: कम-से-कम 5, और खोले गए से 3 आगे (अनंत: "और पेपर" से बढ़ता है)
  int listLength(String gen, {int extra = 0}) {
    final m = maxOpened(gen);
    return (m + 3 > 5 ? m + 3 : 5) + extra;
  }

  /// पेपर N की सारी तैयारी (डेटा उतारना भी); प्रश्न-ID सहेजना। null = डेटा/इंटरनेट नहीं।
  Future<TestSpec?> specFor(String exam, int n, {void Function(int, int)? onProgress}) async {
    final series = pgSeriesFor(exam);
    if (series == null) return null;
    final lang = st.lang;
    // डेटा न हो/इंटरनेट न हो तो PapergenUnavailable (startTest इसे "फ़ोन में सामग्री नहीं मिली + दोबारा कोशिश" दिखाता है)
    var d = await repo.core();
    final ex = d.exam(series.gen);
    if (ex == null) throw PapergenUnavailable('exam ${series.gen}');
    d = await repo.ensureExam(ex, onProgress: onProgress);
    final paper = _paper(d, ex, n, lang);
    final qs = pgQuestions(d, paper);
    final s = st.s;
    return TestSpec(
      kind: 'full_paper',
      exam: exam,
      title: '${series.title(lang)} · ${lang == 'en' ? 'Paper' : 'पेपर'} $n',
      questions: qs,
      examMode: true,
      durationSec: ex.timeMin * 60,
      perCorrect: ex.mark,
      perWrong: ex.neg,
      ref: pgRef(series.gen, n),
      markingNote: s.f('mt_marking', {'c': _num(ex.mark), 'w': _num(ex.neg)}),
    );
  }

  static String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');

  PgPaper _paper(PgData d, PgExam ex, int n, String uiLang) {
    final eng = PgEngine(d);
    final genLang = uiLang == 'en' && ex.langs.contains('en') ? 'en' : 'hi';
    // सहेजा नक्शा बदलने लायक़ नहीं हो सकता — नई प्रति पर काम
    final all = <String, dynamic>{for (final e in _all().entries) e.key: Map<String, dynamic>.of((e.value as Map).cast<String, dynamic>())};
    final mine = (all[ex.key] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final seed = pgSeed(ex.key, n);
    final saved = mine['$n'];
    if (saved is Map) {
      final index = <String, PgRec>{};
      for (final nm in ex.subjects.keys) {
        final c = d.byName[nm];
        for (final r in (c == null ? const <PgRec>[] : d.q[c] ?? const <PgRec>[])) {
          index[r[0] as String] = r;
        }
      }
      final recs = [for (final id in (saved['b'] as List)) index['$id']];
      if (recs.every((r) => r != null)) {
        return eng.layout(ex, [for (final r in recs) r!], _subjOrder(eng, ex, (saved['l'] as String?) ?? genLang), seed);
      }
    }
    // पहले आ चुके प्रश्न दोहराए नहीं जाएँगे; पूल कम पड़े तो ही दोहराव (असीमित पेपर का वादा)
    final used = <String>{for (final e in mine.entries) if (e.key != '$n') ...[for (final x in ((e.value as Map)['b'] as List)) '$x']};
    var p = eng.generate(PgCfg(exam: ex.key, seed: seed, lang: genLang, usedIds: used));
    // (पहले पूरी रोक हटाते थे; अब केवल कमी वाले विषय में — बाकी विषय ताज़ा रहते हैं)
    if (p.shortfall.isNotEmpty && used.isNotEmpty) {
      final relax = {for (final f in p.shortfall) f.subject};
      p = eng.generate(PgCfg(exam: ex.key, seed: seed, lang: genLang, usedIds: used, relax: relax));
    }
    mine['$n'] = {'b': [for (final r in p.base) r[0]], 'l': genLang};
    all[ex.key] = mine;
    st.store.write(storeKey, all);
    return p;
  }

  List<String> _subjOrder(PgEngine eng, PgExam ex, String lang) {
    final alloc = eng.autoAlloc(ex, ex.n, lang);
    return stableSort<String>(alloc.keys.toList(), (a, b) => alloc[b]! - alloc[a]!);
  }

  /// समीक्षा/जाँच के लिए: पेपर N के प्रश्न (सहेजे हुए या नए)
  Future<List<Question>?> questionsFor(String exam, int n) async => (await specFor(exam, n))?.questions;
}
