/// मास्टर-पैक (ALFA मास्टर बैंक v1.2 → tools/master_pack/build.py) के ढाँचे। पूरा विवरण: tools/master_pack/SCHEMA.md
library;

import '../content/label_en.dart';
import '../content/models.dart';

String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;
int _i(Object? v) => v is num ? v.toInt() : 0;
List<String> _ls(Object? v) => v is List ? [for (final x in v) '$x'] : const [];

/// catalog.json — हर फ़ाइल का sha256 + आकार, और पैक (विषय/पेपर/नोट्स) की फ़ाइल-सूची
class MasterCatalog {
  MasterCatalog(this.schema, this.version, this.bank, this.built, this.files, this.packs);
  final int schema;
  final String version, bank, built;
  final Map<String, ({String sha256, int bytes})> files;
  final Map<String, List<String>> packs;

  static MasterCatalog fromJson(Map<String, dynamic> j) => MasterCatalog(
        _i(j['schema']),
        '${j['v']}',
        '${j['bank']}',
        '${j['built']}',
        {
          for (final e in ((j['files'] as Map?) ?? const {}).entries)
            '${e.key}': (sha256: '${(e.value as Map)['sha256']}', bytes: _i((e.value as Map)['bytes'])),
        },
        {for (final e in ((j['packs'] as Map?) ?? const {}).entries) '${e.key}': _ls((e.value as Map)['files'])},
      );

  int packBytes(String pack) => (packs[pack] ?? const []).fold(0, (s, p) => s + (files[p]?.bytes ?? 0));
}

class MasterGroup {
  MasterGroup(this.id, this.hi, this.en);
  final String id, hi, en;
  String name(String lang) => lang == 'en' ? en : hi;
}

class MasterExam {
  MasterExam(this.raw);
  final Map<String, dynamic> raw;
  String get id => raw['id'] as String;
  String name(String lang) => (lang == 'en' ? raw['en'] : raw['hi']) as String;
  String get group => raw['group'] as String;
  List<String> get langs => _ls(raw['langs']);
  List<String> get subjects => _ls(raw['subjects']);
  int count(String k) => _i((raw['counts'] as Map?)?[k]);
  String? get noteHi => _s(raw['note_hi']);
  Map<String, dynamic>? get syllabus => raw['syllabus'] as Map<String, dynamic>?;
  bool get hindiOnly => langs.length == 1 && langs.first == 'hi';
}

class MasterRegistry {
  MasterRegistry(this.version, this.groups, this.exams);
  final String version;
  final List<MasterGroup> groups;
  final List<MasterExam> exams;
  MasterExam? exam(String id) {
    for (final e in exams) {
      if (e.id == id) return e;
    }
    return null;
  }

  static MasterRegistry fromJson(Map<String, dynamic> j) => MasterRegistry(
        '${j['v']}',
        [for (final g in (j['groups'] as List? ?? const [])) MasterGroup('${g['id']}', '${g['hi']}', '${g['en']}')],
        [for (final e in (j['exams'] as List? ?? const [])) MasterExam((e as Map).cast<String, dynamic>())],
      );
}

/// मास्टर बैंक के नाम (अध्याय, टॉपिक, उप-टॉपिक, नोट-शीर्षक) की English: assets/master/names_en.json, कुंजी = हिंदी नाम।
/// अलग फ़ाइल इसलिए कि Hosting वाले पुराने/नए दोनों tree.json पर एक ही तालिका चले। नाम न मिले तो हिंदी।
abstract final class MasterNames {
  static Map<String, String> en = const {};
  static final _no = RegExp(r'^[\d.]+\s*');
  static String of(String hi, String lang) {
    if (lang != 'en') return hi;
    final whole = en[hi];
    if (whole != null) return whole;
    final no = _no.firstMatch(hi)?.group(0) ?? '';
    final t = en[hi.substring(no.length)];
    return t == null ? hi : '$no$t';
  }
}

/// नोट्स-स्लॉट: k = alfa (ALFA स्टडी नोट्स) | ncert (NCERT आधारित स्टडी नोट्स)
class NoteRef {
  NoteRef(this.kind, this.id, this.title, this.lang);
  final String kind, id, title, lang;
  String get path => 'notes/$kind/$id.json.gz';
  String name(String l) => MasterNames.of(title, l);
  static List<NoteRef> list(Object? v) =>
      [for (final n in (v as List? ?? const [])) NoteRef('${n['k']}', '${n['id']}', '${n['title'] ?? ''}', '${n['l'] ?? 'hi'}')];
}

/// PDF-से-निकले नोट्स (जैसे सिपाही ALFA स्टडी नोट्स) में चित्र की जगह "> [चित्र: मूल PDF देखें]" पंक्ति है; ऐप में PDF नहीं,
/// इसलिए पढ़ने में नहीं दिखाते (डेटा वैसा ही)। PR 16 → मास्टर रीडर (MasterBookReader) और पढ़ाई टैब के NotesScreen दोनों।
final _pdfFigureLine = RegExp(r'^>\s*\[चित्र:[^\]]*\]\s*$', multiLine: true);
String noteMdForReading(String md) => md.replaceAll(_pdfFigureLine, '');

class MSub {
  MSub(this.code, this.hi, this.q, this.f, this.notes, this.topic);
  final String code, hi;
  final int q, f;
  final List<NoteRef> notes;
  final MTopic topic;
  String name(String lang) => MasterNames.of(hi, lang);
}

class MTopic {
  MTopic(this.code, this.hi, this.file, this.notes, this.chapter);
  final String code, hi;
  final String? file;
  final List<NoteRef> notes;
  final MChapter chapter;
  final List<MSub> subs = [];
  String name(String lang) => MasterNames.of(hi, lang);
}

class MChapter {
  MChapter(this.code, this.hi, this.subject);
  final String code, hi;
  final MSubject subject;
  final List<MTopic> topics = [];
  String name(String lang) => MasterNames.of(hi, lang);
}

class MSubject {
  MSubject(this.code, this.hi, this.en);
  final String code, hi, en;
  final List<MChapter> chapters = [];
  String name(String lang) => lang == 'en' ? en : hi;
}

class MasterTree {
  MasterTree(this.version, this.subjects, this.noteKinds);
  final String version;
  final List<MSubject> subjects;
  final Map<String, Map<String, String>> noteKinds;
  final Map<String, MSub> subByCode = {};
  final Map<String, MTopic> topicByCode = {};

  MSubject? subject(String code) {
    for (final s in subjects) {
      if (s.code == code) return s;
    }
    return null;
  }

  static MasterTree fromJson(Map<String, dynamic> j) {
    final subs = <MSubject>[];
    final kinds = <String, Map<String, String>>{
      for (final e in ((j['note_kinds'] as Map?) ?? const {}).entries)
        '${e.key}': {for (final x in (e.value as Map).entries) '${x.key}': '${x.value}'},
    };
    final t = MasterTree('${j['v']}', subs, kinds);
    for (final sj in (j['subjects'] as List? ?? const [])) {
      final s = MSubject('${sj['code']}', '${sj['hi']}', '${sj['en']}');
      for (final cj in (sj['chapters'] as List? ?? const [])) {
        final c = MChapter('${cj['code']}', '${cj['hi']}', s);
        for (final tj in (cj['topics'] as List? ?? const [])) {
          final tp = MTopic('${tj['code']}', '${tj['hi']}', _s(tj['file']), NoteRef.list(tj['nt']), c);
          for (final uj in (tj['subs'] as List? ?? const [])) {
            final u = MSub('${uj['code']}', '${uj['hi']}', _i(uj['q']), _i(uj['f']), NoteRef.list(uj['nt']), tp);
            tp.subs.add(u);
            t.subByCode[u.code] = u;
          }
          c.topics.add(tp);
          t.topicByCode[tp.code] = tp;
        }
        s.chapters.add(c);
      }
      subs.add(s);
    }
    return t;
  }
}

/// उप-टॉपिक की परीक्षा-वार गिनती: प्रश्न (भाषा-फ़िल्टर के बाद), इसी परीक्षा के प्रश्न, तथ्य, PYQ-आवृत्ति (सब / 2022+), आख़िरी वर्ष
class NodeCount {
  const NodeCount(this.q, this.own, this.facts, this.freq, this.freq5, this.lastYear);
  final int q, own, facts, freq, freq5, lastYear;
  static const zero = NodeCount(0, 0, 0, 0, 0, 0);
  NodeCount operator +(NodeCount o) =>
      NodeCount(q + o.q, own + o.own, facts + o.facts, freq + o.freq, freq5 + o.freq5, lastYear > o.lastYear ? lastYear : o.lastYear);
}

class ExamProfile {
  ExamProfile(this.id, this.langs, this.subjects, this.nodes, this.lang, this.papers, this.recentFrom);
  final String id;
  final List<String> langs, subjects;
  final Map<String, NodeCount> nodes;
  final Map<String, int> lang;
  final int papers, recentFrom;

  bool has(String code) => nodes.containsKey(code);
  NodeCount sum(Iterable<String> codes) => codes.fold(NodeCount.zero, (a, c) => a + (nodes[c] ?? NodeCount.zero));
  NodeCount forTopic(MTopic t) => sum(t.subs.map((s) => s.code));
  NodeCount forChapter(MChapter c) => sum(c.topics.expand((t) => t.subs).map((s) => s.code));
  NodeCount forSubject(MSubject s) => sum(s.chapters.expand((c) => c.topics).expand((t) => t.subs).map((s) => s.code));

  static ExamProfile fromJson(Map<String, dynamic> j) => ExamProfile(
        '${j['id']}',
        _ls(j['langs']),
        _ls(j['subjects']),
        {
          for (final e in ((j['u'] as Map?) ?? const {}).entries)
            '${e.key}': () {
              final v = e.value as List;
              return NodeCount(_i(v[0]), _i(v[1]), _i(v[2]), _i(v[3]), _i(v[4]), _i(v[5]));
            }(),
        },
        {for (final e in ((j['lang'] as Map?) ?? const {}).entries) '${e.key}': _i(e.value)},
        _i(j['papers']),
        _i(j['recent_from']),
      );
}

/// PYQ की एक occurrence: [परीक्षा-ID, लेबल, वर्ष, तिथि, पाली]
class Occurrence {
  Occurrence(this.exam, this.label, this.year, this.date, this.shift);
  final String? exam, date, shift;
  final String label;
  final int? year;
  static Occurrence fromJson(List v) =>
      Occurrence(v[0] as String?, '${v[1]}', (v[2] as num?)?.toInt(), v.length > 3 ? v[3] as String? : null, v.length > 4 ? v[4] as String? : null);

  /// "SSC CGL Tier-I · 2017 · 09.08.2017 · पाली 2"
  String text(String shiftWord) => [
        label,
        if (date == null && year != null) '$year',
        ?date,
        if (shift != null) '$shiftWord $shift',
      ].join(' · ');
}

/// मास्टर प्रश्न (कच्चा JSON) — परीक्षा के हिसाब से [Question] बनता है
class MQuestion {
  MQuestion(this.raw)
      : id = raw['id'] as String,
        sub = raw['u'] as String,
        lang = (raw['l'] as String?) ?? 'hi',
        occ = [for (final o in (raw['oc'] as List? ?? const [])) Occurrence.fromJson(o as List)];
  final Map<String, dynamic> raw;
  final String id, sub, lang;
  final List<Occurrence> occ;
  bool get isPyq => raw['or'] == 'pyq';
  int? get year => (raw['y'] as num?)?.toInt();
  List<Occurrence> ownFor(String exam) => [for (final o in occ) if (o.exam == exam) o];
  bool ownIn(String exam) => occ.any((o) => o.exam == exam);
  bool hasLang(String l) => l == 'hi' ? lang == 'hi' : (lang == 'en' || raw['qe'] != null);

  /// इस परीक्षा में दिखने वाला PYQ-लेबल: अपनी परीक्षा की occurrence, वरना "दूसरी परीक्षा से — …"
  String? labelFor(String exam, {required String shiftWord, required String otherExam}) {
    if (!isPyq) return null;
    final own = ownFor(exam);
    if (own.isNotEmpty) return own.first.text(shiftWord);
    if (occ.isNotEmpty) return '$otherExam — ${occ.first.text(shiftWord)}';
    return year == null ? null : '$year';
  }

  Question toQuestion(String exam, {required String shiftWord, required String otherExam}) {
    final r = raw;
    final p = _s(r['p']);
    String? withPassage(String? q) => q == null || p == null || r['ml'] != null || r['mle'] != null ? q : '$p\n\n$q';
    return Question(
      id: id,
      subject: r['s'] as String,
      chapter: _s(r['c']),
      topic: _s(r['t']),
      qHi: withPassage(_s(r['q'])),
      qEn: lang == 'en' ? withPassage(_s(r['qe'])) : _s(r['qe']),
      oHi: r['o'] is List ? _ls(r['o']) : null,
      oEn: r['oe'] is List ? _ls(r['oe']) : null,
      answer: (r['a'] as num).toInt(),
      xHi: _s(r['x']),
      xEn: _s(r['xe']),
      origin: isPyq ? 'pyq' : 'bank',
      year: year,
      pyqLabel: labelFor(exam, shiftWord: shiftWord, otherExam: otherExam),
      difficulty: _s(r['d']),
      facts: _ls(r['f']),
      img: _s(r['img']),
      qt: (r['qt'] as String?) ?? 'simple',
      df: (r['df'] as num?)?.toInt() ?? 2,
      timeSensitive: r['ts'] == 1,
      ml: r['ml'] is Map ? (r['ml'] as Map).cast<String, dynamic>() : null,
      mle: r['mle'] is Map ? (r['mle'] as Map).cast<String, dynamic>() : null,
    );
  }
}

/// तथ्य (वन-लाइनर): n = कुल कितनी बार पूछा गया; ex = परीक्षा-वार गिनती
class MFact {
  MFact(this.raw);
  final Map<String, dynamic> raw;
  String get id => raw['id'] as String;
  String get sub => raw['u'] as String;
  String get text => raw['x'] as String;
  int get asked => _i(raw['n']);
  int askedIn(String exam) => _i((raw['ex'] as Map?)?[exam]);
  bool get timeSensitive => raw['ts'] == 1;
  List<String> get questions => _ls(raw['qs']);
}

class TopicPack {
  TopicPack(this.topic, this.questions, this.facts);
  final String topic;
  final List<MQuestion> questions;
  final List<MFact> facts;
  static TopicPack fromJson(Map<String, dynamic> j) => TopicPack(
        '${j['topic']}',
        [for (final q in (j['q'] as List? ?? const [])) MQuestion((q as Map).cast<String, dynamic>())],
        [for (final f in (j['f'] as List? ?? const [])) MFact((f as Map).cast<String, dynamic>())],
      );

  /// परीक्षा के लिए उप-टॉपिक के प्रश्न: भाषा-फ़िल्टर, फिर इसी परीक्षा के PYQ (नए पहले) → दूसरी परीक्षाओं के PYQ → ALFA अभ्यास
  List<MQuestion> questionsFor(String sub, ExamProfile p) {
    final qs = [for (final q in questions) if (q.sub == sub && p.langs.contains(q.lang)) q];
    int rank(MQuestion q) => q.ownIn(p.id) ? 0 : (q.isPyq ? 1 : 2);
    qs.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      final y = (b.year ?? 0).compareTo(a.year ?? 0);
      return y != 0 ? y : a.id.compareTo(b.id);
    });
    return qs;
  }

  /// तथ्य: इस परीक्षा में पूछे गए पहले, फिर कुल पूछे गए — सिर्फ़-हिंदी परीक्षा में भी सब (तथ्य हिंदी में हैं)
  List<MFact> factsFor(String sub, ExamProfile p) {
    if (!p.langs.contains('hi')) return const [];
    final fs = [for (final f in facts) if (f.sub == sub) f];
    fs.sort((a, b) {
      final r = b.askedIn(p.id).compareTo(a.askedIn(p.id));
      if (r != 0) return r;
      final n = b.asked.compareTo(a.asked);
      return n != 0 ? n : a.id.compareTo(b.id);
    });
    return fs;
  }
}

class MasterNote {
  MasterNote(this.id, this.kind, this.title, this.md, this.source, [this.mdEn]);
  final String id, kind, title, md;
  final String? source;

  /// अंग्रेज़ी प्रति (जहाँ बनी हो); null = केवल हिंदी
  final String? mdEn;
  static MasterNote fromJson(Map<String, dynamic> j) =>
      MasterNote('${j['id']}', '${j['kind']}', '${j['title'] ?? ''}', '${j['md'] ?? ''}', _s(j['source']), _s(j['md_en']));
}

class MasterPaperMeta {
  MasterPaperMeta(this.raw);
  final Map<String, dynamic> raw;
  String get id => raw['id'] as String;
  /// बैंक की आंतरिक टिप्पणी ("अस्पष्ट, पुस्तक में केवल परीक्षा") छात्र को नहीं दिखती
  String title(String lang) {
    final t = (raw['hi'] as String).replaceAll(' · अस्पष्ट (पुस्तक में केवल "परीक्षा")', '');
    return lang == 'en' ? pyqLabelEn(t) : t;
  }

  String? markingNote(String lang) {
    final n = marking?['note'] as String?;
    if (n == null || lang != 'en') return n;
    final cut = RegExp(r'^हर गलत उत्तर पर ([\d./]+) अंक कटेगा$').firstMatch(n)?.group(1);
    if (cut != null) return '$cut mark is deducted for every wrong answer';
    return n == 'विज्ञापन में negative marking का उल्लेख नहीं' ? 'The advertisement does not mention negative marking' : n;
  }

  int? get year => (raw['year'] as num?)?.toInt();
  int get n => _i(raw['n']);
  int get totalQ => _i(raw['total_q']);
  int? get durationMin => (raw['duration_min'] as num?)?.toInt();
  Map<String, dynamic>? get marking => raw['marking'] as Map<String, dynamic>?;
  bool get ordered => raw['ordered'] == true;
}

extension MSubjectRank on MSubject {
  /// इस विषय के सारे अध्यायों में टॉपिक का क्रम (0 से) — "पहले 2 टॉपिक मुफ़्त" के लिए
  int topicRank(MTopic t) {
    var i = 0;
    for (final c in chapters) {
      for (final x in c.topics) {
        if (identical(x, t) || x.code == t.code) return i;
        i++;
      }
    }
    return i;
  }
}
