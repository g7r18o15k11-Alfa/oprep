/// सामग्री के ढाँचे — tools/content_pack/build.py के gzip JSON से।
library;

import 'label_en.dart';

String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;

/// प्रकार × स्तर गिनती: {"statement": [l1, l2, l3], …} (build.py)
typedef TypeCounts = Map<String, List<int>>;

TypeCounts _tc(Object? v) {
  if (v is! Map) return const {};
  return {
    for (final e in v.entries)
      if (e.value is List && (e.value as List).length == 3) '${e.key}': [for (final x in e.value as List) (x as num).toInt()],
  };
}
List<String>? _ls(Object? v) => v is List ? v.map((e) => '$e').toList() : null;

class ExamEntry {
  ExamEntry(this.id, this.nameHi, this.nameEn, this.available, this.counts);
  final String id, nameHi, nameEn;
  final bool available;
  final Map<String, int> counts;
  static ExamEntry fromJson(Map<String, dynamic> j) => ExamEntry(
        j['exam'] as String,
        j['name_hi'] as String,
        j['name_en'] as String,
        j['available'] == true,
        {for (final e in ((j['counts'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
      );
}

class Topic {
  Topic(this.id, this.hi, this.en, this.notes, this.ol, this.q, this.parts, this.chapter,
      {this.qtc = const {}, this.pyc = const {}, this.pyq = 0, this.pyq5 = 0, this.rec, this.mt, this.noteKinds = const []});

  /// खंड K (exam_coverage.py): इस टॉपिक का मास्टर-बैंक टॉपिक-कोड (जैसे HIS-ANC-01) — NCERT/ALFA मास्टर नोट्स यहीं से
  final String? mt;

  /// मास्टर नोट्स के प्रकार: 'ncert' और/या 'alfa' (ख़ाली = मास्टर में नोट्स नहीं)
  final List<String> noteKinds;

  /// नोट्स पढ़ने लायक़: पैक का ALFA नोट या मास्टर बैंक का NCERT/ALFA नोट (उसी मौजूदा रीडर में)
  bool get hasNotes => notes || noteKinds.isNotEmpty;

  /// "ALFA" स्रोत: पैक का नोट, वरना मास्टर बैंक का ALFA नोट
  bool get alfaNotes => notes || noteKinds.contains('alfa');

  /// प्रकार × स्तर गिनती (सब प्रश्न / सिर्फ़ PYQ)
  final TypeCounts qtc, pyc;

  /// हमारे बैंक में इस टॉपिक के PYQ (कुल / पिछले 5 साल)
  final int pyq, pyq5;

  /// "परीक्षा के लिए ज़रूरी" क्रम (1 = सबसे ज़्यादा पूछा) — null = ज़रूरी सूची में नहीं
  final int? rec;
  final String id, hi;
  final String? en;
  final bool notes;
  final int ol, q;
  final List<int> parts;
  final Chapter chapter;
  String name(String lang) => lang == 'en' && en != null ? en! : hi;

  /// कितने ⭐ संभव: नोट्स 1, वन-लाइनर 2, क्विज़ 80%+ 3 (जो सामग्री है उसी के)
  int get maxStars => (hasNotes ? 1 : 0) + (ol > 0 ? 1 : 0) + (q > 0 ? 1 : 0);
}

class Chapter {
  Chapter(this.id, this.hi, this.en, this.pro, this.q, this.subject, {this.qtc = const {}, this.pyq = 0, this.rec});
  final TypeCounts qtc;
  final int pyq;
  final int? rec;
  final String id, hi;
  final String? en;
  final bool pro;
  final int q;
  final Subject subject;
  final List<Topic> topics = [];
  String name(String lang) => lang == 'en' && en != null ? en! : hi;
}

class Subject {
  Subject(this.id, this.hi, this.en, this.q, this.ol, this.parts, this.loose,
      {this.qtc = const {}, this.pyc = const {}, this.recBasis = 'none', this.bp = 0});
  final TypeCounts qtc, pyc;

  /// "ज़रूरी" किस आधार पर: topic | chapter | none (build.py — PYQ में टॉपिक-टैगिंग कितनी है)
  final String recBasis;

  /// blueprint में इस विषय के प्रश्न (असली पेपर में)
  final int bp;
  final String id, hi, en;
  final int q, ol, parts, loose;
  final List<Chapter> chapters = [];
  String name(String lang) => lang == 'en' ? en : hi;
  Iterable<Topic> get topics => chapters.expand((c) => c.topics);
}

class Manifest {
  Manifest(this.exam, this.available, this.subjects, this.counts, {this.qtc = const {}, this.pyqRecentFrom = 0});
  final TypeCounts qtc;
  final int pyqRecentFrom;
  final String exam;
  final bool available;
  final List<Subject> subjects;
  final Map<String, int> counts;
  final Map<String, Topic> topicById = {};
  final Map<String, Chapter> chapterById = {};

  Subject? subject(String id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  static Manifest fromJson(Map<String, dynamic> j) {
    final subs = <Subject>[];
    final m = Manifest(j['exam'] as String, j['available'] == true, subs,
        {for (final e in ((j['counts'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
        qtc: _tc(j['qtc']), pyqRecentFrom: (j['pyq_recent_from'] as num?)?.toInt() ?? 0);
    for (final sj in (j['subjects'] as List? ?? const [])) {
      final s = Subject(sj['id'] as String, sj['hi'] as String, (sj['en'] as String?) ?? sj['id'] as String, (sj['q'] as num).toInt(),
          (sj['ol'] as num).toInt(), (sj['parts'] as num).toInt(), (sj['loose'] as num?)?.toInt() ?? 0,
          qtc: _tc(sj['qtc']), pyc: _tc(sj['pyc']), recBasis: (sj['rec_basis'] as String?) ?? 'none', bp: (sj['bp'] as num?)?.toInt() ?? 0);
      for (final cj in (sj['chapters'] as List? ?? const [])) {
        final c = Chapter(cj['id'] as String, cj['hi'] as String, _s(cj['en']), cj['pro'] == true, (cj['q'] as num?)?.toInt() ?? 0, s,
            qtc: _tc(cj['qtc']), pyq: (cj['pyq'] as num?)?.toInt() ?? 0, rec: (cj['rec'] as num?)?.toInt());
        for (final tj in (cj['topics'] as List? ?? const [])) {
          final t = Topic(tj['id'] as String, tj['hi'] as String, _s(tj['en']), tj['notes'] == true, (tj['ol'] as num).toInt(),
              (tj['q'] as num).toInt(), [for (final p in (tj['parts'] as List? ?? const [])) (p as num).toInt()], c,
              qtc: _tc(tj['qtc']), pyc: _tc(tj['pyc']), pyq: (tj['pyq'] as num?)?.toInt() ?? 0, pyq5: (tj['pyq5'] as num?)?.toInt() ?? 0,
              rec: (tj['rec'] as num?)?.toInt(), mt: _s(tj['mt']), noteKinds: _ls(tj['nk']) ?? const []);
          c.topics.add(t);
          m.topicById[t.id] = t;
        }
        s.chapters.add(c);
        m.chapterById[c.id] = c;
      }
      subs.add(s);
    }
    return m;
  }
}

final _dev = RegExp(r'[ऀ-ॿ]');

/// पेपर के नाम में 2025-03-02 आए तो छात्र को 02-03-2025 दिखे
final _iso = RegExp(r'\b(\d{4})-(\d\d)-(\d\d)\b');

class Question {
  Question({
    required this.id,
    required this.subject,
    this.chapter,
    this.topic,
    this.type = 'mcq',
    this.qHi,
    this.qEn,
    this.oHi,
    this.oEn,
    required this.answer,
    this.xHi,
    this.xEn,
    this.origin = 'bank',
    this.year,
    this.pyqLabel,
    this.difficulty,
    this.facts = const [],
    this.factsEn = const [],
    this.img,
    this.perm,
    this.qt = 'simple',
    this.df = 2,
    this.timeSensitive = false,
    this.ml,
    this.mle,
  });

  /// सुमेलन की दो सूचियाँ (build.py, qlayout.py): [ml] हिंदी पाठ (`q`) से, [mle] English पाठ (`qe`) से।
  /// न हों तो ऐप पाठ से parse करता है (lib/content/qlayout.dart); वह भी न टूटे तो मूल पाठ।
  final Map<String, dynamic>? ml, mle;

  /// समसामयिक (2025–26 की घटनाएँ) — "समसामयिक — तारीख़ जाँचें"
  final bool timeSensitive;

  /// प्रश्न का प्रकार (टैग): simple | statement | negative | match | assertion | sequence | numeric
  final String qt;

  /// स्तर 1 आसान · 2 मध्यम · 3 कठिन (टैग)
  final int df;
  final String id, subject, type, origin;
  final String? chapter, topic, qHi, qEn, xHi, xEn, pyqLabel, difficulty;
  final List<String>? oHi, oEn;
  final int answer;
  final int? year;

  /// जुड़े तथ्य (ALFA के वन-लाइनर/नोट्स से, build.py) — हिंदी; English जहाँ स्रोत में हो
  final List<String> facts;
  final List<String?> factsEn;

  /// चित्र (diagram id) — जहाँ ज़रूरी
  final String? img;

  /// इस attempt का क्रम: perm[दिखने की जगह] = मूल index (null = मूल क्रम)
  final List<int>? perm;

  /// भाषा के अनुसार पाठ; जो भाषा न हो उसमें दूसरी भाषा का पाठ।
  String text(String lang) => (lang == 'en' ? (qEn ?? qHi) : (qHi ?? qEn)) ?? '';
  List<String> options(String lang) => (lang == 'en' ? (oEn ?? oHi) : (oHi ?? oEn)) ?? const [];
  String? explanation(String lang) => lang == 'en' ? (xEn ?? xHi) : (xHi ?? xEn);

  /// क्या प्रश्न का पाठ सच में इस भाषा में है? (हिंदी = देवनागरी; English = देवनागरी नहीं)
  bool hasText(String lang) {
    if (lang == 'en') {
      if (qEn != null) return !_dev.hasMatch(qEn!);
      return qHi != null && !_dev.hasMatch(qHi!);
    }
    if (qHi != null && _dev.hasMatch(qHi!)) return true;
    return qEn != null && _dev.hasMatch(qEn!);
  }

  bool hasExplanation(String lang) {
    final x = lang == 'en' ? xEn : xHi;
    if (x != null) return lang == 'en' ? !_dev.hasMatch(x) : true;
    return false;
  }

  /// जिस भाषा में दिखाएँ: माँगी भाषा हो तो वही, नहीं तो जो उपलब्ध
  String showLang(String want) => hasText(want) ? want : (want == 'en' ? 'hi' : 'en');

  List<String> factsIn(String lang) => [
        for (var i = 0; i < facts.length; i++) lang == 'en' && i < factsEn.length && factsEn[i] != null ? factsEn[i]! : facts[i],
      ];

  /// वही प्रश्न दूसरे विषय-नाम में (दूसरी परीक्षा के बैंक से आया प्रश्न इस परीक्षा के विषय में गिना जाए)
  Question inSubject(String s) => s == subject
      ? this
      : Question(
          id: id, subject: s, chapter: chapter, topic: topic, type: type, qHi: qHi, qEn: qEn, oHi: oHi, oEn: oEn, answer: answer, xHi: xHi, xEn: xEn, //
          origin: origin, year: year, pyqLabel: pyqLabel, difficulty: difficulty, facts: facts, factsEn: factsEn, img: img, perm: perm, qt: qt, df: df, //
          timeSensitive: timeSensitive, ml: ml, mle: mle,
        );

  /// विकल्पों का नया क्रम (p[दिखने की जगह] = मूल index); उत्तर-index और व्याख्या के (a)…(d) उसी हिसाब से
  Question permuted(List<int> p) {
    final n = (oHi ?? oEn ?? const []).length;
    final identity = p.length != n || [for (var i = 0; i < p.length; i++) p[i] == i].every((x) => x);
    if (identity) return this;
    List<String>? re(List<String>? o) => o == null || o.length != n ? o : [for (final i in p) o[i]];
    String letter(Match m, int g) {
      final orig = m.group(g)!.toLowerCase().codeUnitAt(0) - 97;
      if (orig < 0 || orig >= n) return m.group(g)!;
      final ch = String.fromCharCode(65 + p.indexOf(orig));
      return m.group(g)!.toUpperCase() == m.group(g) ? ch : ch.toLowerCase();
    }

    // प्रश्न की अपनी सूची "(a) …" / "A. …" हो तो व्याख्या का "(a)" उस सूची का भी हो सकता है — तब सिर्फ़ उत्तर वाले
    // अक्षर बदलें (शुरू का "(d)", "सही उत्तर: (B)", "विकल्प (c)", "Ans (b)")
    final letterList = RegExp(r'(^|[\s,;:/])(\([a-hA-H]\)|[a-hA-H][.)])\s*\S').hasMatch('${qHi ?? ''}\n${qEn ?? ''}');
    String? fix(String? x) {
      if (x == null) return null;
      if (!letterList) {
        // व्याख्या में "(a)" / "(D)" जैसे विकल्प-अक्षर → दिखने वाला अक्षर
        return x.replaceAllMapped(RegExp(r'\(([a-hA-H])\)'), (m) => '(${letter(m, 1)})');
      }
      var y = x.replaceFirstMapped(RegExp(r'^(\s*(?:✅\s*)?)\(([a-hA-H])\)'), (m) => '${m.group(1)}(${letter(m, 2)})');
      y = y.replaceAllMapped(
          RegExp(r'((?:सही\s*)?उत्तर|विकल्प|[Aa]ns(?:wer)?|[Oo]ption|[Cc]orrect)(\s*(?:है|is)?\s*[:：\-–—]?\s*)\(([a-hA-H])\)'),
          (m) => '${m.group(1)}${m.group(2)}(${letter(m, 3)})');
      return y;
    }

    return Question(
      id: id,
      subject: subject,
      chapter: chapter,
      topic: topic,
      type: type,
      qHi: qHi,
      qEn: qEn,
      oHi: re(oHi),
      oEn: re(oEn),
      answer: p.indexOf(answer),
      xHi: fix(xHi),
      xEn: fix(xEn),
      origin: origin,
      year: year,
      pyqLabel: pyqLabel,
      difficulty: difficulty,
      facts: facts,
      factsEn: factsEn,
      img: img,
      perm: p,
      qt: qt,
      df: df,
      timeSensitive: timeSensitive,
      ml: ml,
      mle: mle,
    );
  }

  static Question fromJson(Map<String, dynamic> j) => Question(
        id: j['id'] as String,
        subject: j['s'] as String,
        chapter: _s(j['c']),
        topic: _s(j['t']),
        type: (j['ty'] as String?) ?? 'mcq',
        qHi: _s(j['q']),
        qEn: _s(j['qe']),
        oHi: _ls(j['o']),
        oEn: _ls(j['oe']),
        answer: (j['a'] as num).toInt(),
        xHi: _s(j['x']),
        xEn: _s(j['xe']),
        origin: (j['or'] as String?) ?? 'bank',
        year: (j['y'] as num?)?.toInt(),
        pyqLabel: _s(j['pl'])?.replaceAllMapped(_iso, (m) => '${m[3]}-${m[2]}-${m[1]}'),
        difficulty: _s(j['d']),
        facts: _ls(j['f']) ?? const [],
        factsEn: j['fe'] is List ? [for (final x in j['fe'] as List) _s(x)] : const [],
        img: _s(j['img']),
        qt: (j['qt'] as String?) ?? 'simple',
        df: (j['df'] as num?)?.toInt() ?? 2,
        timeSensitive: j['ts'] == 1,
        ml: j['ml'] is Map ? (j['ml'] as Map).cast<String, dynamic>() : null,
        mle: j['mle'] is Map ? (j['mle'] as Map).cast<String, dynamic>() : null,
      );
}

class OneLiner {
  OneLiner(this.id, this.subject, this.chapter, this.topic, this.hi, this.en, this.tier, {this.facts = const [], this.factsEn = const []});
  final String id, subject, hi;
  final String? chapter, topic, en;
  final int tier; // 3 अति आवश्यक, 2 महत्वपूर्ण, 1 सामान्य, 0 —

  /// जुड़े तथ्य (v0.3.1, build.py — उसी टॉपिक के वन-लाइनर/नोट्स से, सख़्त मिलान; कभी गढ़े नहीं)
  final List<String> facts;
  final List<String?> factsEn;
  String text(String lang) => lang == 'en' && en != null ? en! : hi;
  List<String> factsIn(String lang) => [
        for (var i = 0; i < facts.length; i++) lang == 'en' && i < factsEn.length && factsEn[i] != null ? factsEn[i]! : facts[i],
      ];
  static OneLiner fromJson(Map<String, dynamic> j) => OneLiner(j['id'] as String, j['s'] as String, _s(j['c']), _s(j['t']),
      j['x'] as String, _s(j['xe']), (j['tier'] as num?)?.toInt() ?? 0,
      facts: _ls(j['f']) ?? const [], factsEn: j['fe'] is List ? [for (final x in j['fe'] as List) _s(x)] : const []);
}

class Note {
  Note(this.topic, this.title, this.kind, this.source, this.md, [this.mdEn]);
  final String topic, title, kind, md;
  final String? source;

  /// अंग्रेज़ी प्रति (ol_english.py apply; न हो तो null — पाठ हिंदी में, EN बटन धुंधला)
  final String? mdEn;
  static Note fromJson(Map<String, dynamic> j) =>
      Note(j['topic'] as String, (j['title'] as String?) ?? '', (j['kind'] as String?) ?? 'alfa', _s(j['source']), j['md'] as String, _s(j['md_en']));
}

class Marking {
  Marking(this.correct, this.wrong, this.basis, this.note);
  final double correct, wrong; // wrong = हर ग़लत पर कटने वाले अंक (धनात्मक)
  final String basis; // 'mock_file' | 'info_json'
  final String? note;
  static Marking fromJson(Map<String, dynamic> j) => Marking((j['correct'] as num?)?.toDouble() ?? 1,
      (j['wrong'] as num?)?.toDouble().abs() ?? 0, (j['basis'] as String?) ?? 'info_json', _s(j['note']));
}

class MockMeta {
  MockMeta(this.id, this.kind, this.hi, this.en, this.year, this.date, this.n, this.totalQ, this.dropped, this.durationMin,
      this.marking, this.complete, [this.noteHi, this.noteEn, int? origDurationMin, this.ownTotal = false]) : origDurationMin = origDurationMin ?? durationMin;

  /// स्रोत-फ़ाइल से पहले का पूरा समय (कटौती से पहले)
  final int origDurationMin;

  /// असली परीक्षा का पूरा पेपर कितने प्रश्नों का है: स्रोत का total_q या परीक्षा का blueprint (जो बड़ा हो)।
  /// स्रोत में अधूरा पेपर (जैसे CSBC 09-12-2012 — केवल 14 प्रश्न मिले) total_q=14 बताता है, जबकि असली पेपर 100 का था।
  int fullQ(int? examTotalQ) => !ownTotal && examTotalQ != null && examTotalQ > totalQ ? examTotalQ : totalQ;

  /// परीक्षा के अलग-अलग आकार के पर्चे (NDA गणित 120 और GAT 150, UPSC CSAT 80, SSC का एक खंड): total_q ही उस पर्चे का पूरा आकार है
  final bool ownTotal;

  /// "पूरा पेपर" कहलाने लायक़: असली पेपर के कम-से-कम 80% प्रश्न बचे हों (समीक्षा 08)
  static const minUsableShare = 0.8;
  bool usable(int? examTotalQ) => n >= (fullQ(examTotalQ) * minUsableShare).ceil();

  /// असली पेपर के अनुसार हटे प्रश्न और उतना ही घटा समय (ceil, कम-से-कम 1 मिनट)
  MockMeta scaledTo(int? examTotalQ) {
    final full = fullQ(examTotalQ);
    if (full == totalQ) return this;
    final dur = (origDurationMin * n / full).ceil().clamp(1, origDurationMin);
    return MockMeta(id, kind, hi, en, year, date, n, full, full - n, dur, marking, complete && n == full, noteHi, noteEn, origDurationMin);
  }
  /// स्रोत-सावधानी (जैसे दारोगा P29/P30: उत्तर प्रकाशित संकलन से)
  final String? noteHi, noteEn;
  String? note(String lang) => lang == 'en' ? (noteEn ?? noteHi) : noteHi;
  final String id, kind, hi;
  final String? en, date;
  final int? year;
  final int n, totalQ, dropped, durationMin;
  final Marking marking;
  final bool complete;
  bool get isPyq => kind == 'pyq_paper';

  /// सेना का जारी किया नमूना पेपर (अग्निवीर): असली परीक्षा का पेपर नहीं
  bool get isSample => kind == 'sample_paper';
  String title(String lang) => lang == 'en' ? (en ?? pyqLabelEn(hi)) : hi;
  static MockMeta fromJson(Map<String, dynamic> j) => MockMeta(
        j['id'] as String,
        j['kind'] as String,
        j['hi'] as String,
        _s(j['en']),
        (j['year'] as num?)?.toInt(),
        _s(j['date']),
        (j['n'] as num).toInt(),
        (j['total_q'] as num?)?.toInt() ?? (j['n'] as num).toInt(),
        (j['dropped'] as num?)?.toInt() ?? 0,
        (j['duration_min'] as num).toInt(),
        Marking.fromJson(j['marking'] as Map<String, dynamic>),
        j['complete'] == true,
        _s(j['note_hi']),
        _s(j['note_en']),
        (j['orig_duration_min'] as num?)?.toInt(),
        j['own_total'] == true,
      );
}

class Mock {
  Mock(this.meta, this.questions);
  final MockMeta meta;
  final List<Question> questions;
}

class Blueprint {
  Blueprint(this.exam, this.totalQ, this.durationMin, this.marksPerQ, this.negative, this.counts, this.basis, this.partD);
  final String exam;
  final int totalQ, durationMin;
  final double marksPerQ, negative;
  final Map<String, int> counts;
  final String? basis;
  final Map<String, String>? partD;
  static Blueprint fromJson(Map<String, dynamic> j) => Blueprint(
        j['exam'] as String,
        (j['total_q'] as num).toInt(),
        (j['duration_min'] as num).toInt(),
        (j['marks_per_q'] as num).toDouble(),
        (j['negative'] as num).toDouble(),
        {for (final e in ((j['counts'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
        _s(j['basis']),
        (j['part_d'] as Map?)?.map((k, v) => MapEntry('$k', '$v')),
      );

  /// SSC GD भाग-D: हिंदी या अंग्रेज़ी (ऐप की भाषा के अनुसार)
  Map<String, int> countsFor(String lang) {
    if (partD == null) return counts;
    final want = partD![lang] ?? partD!['hi']!;
    final other = partD!.values.firstWhere((v) => v != want, orElse: () => want);
    final c = Map.of(counts);
    if (c.containsKey(other) && !c.containsKey(want)) c[want] = c.remove(other)!;
    return c;
  }
}

/// info.json + build.py का "rules" भाग
class ExamInfo {
  ExamInfo(this.raw);
  final Map<String, dynamic> raw;
  String get exam => raw['exam'] as String;
  String name(String lang) => (lang == 'en' ? raw['name_en'] : raw['name_hi']) as String;
  String get checked => (raw['checked'] as String?) ?? '';
  String? get basis => _s(raw['basis']);
  Map<String, dynamic> get sections => (raw['sections'] as Map<String, dynamic>?) ?? const {};
  List get conflicts => (raw['conflicts'] as List?) ?? const [];
  Map<String, dynamic>? get written => (raw['rules'] as Map?)?['written'] as Map<String, dynamic>?;
  List<Map<String, dynamic>> get eligibility =>
      [for (final e in ((raw['rules'] as Map?)?['eligibility'] as List? ?? const [])) e as Map<String, dynamic>];
  bool get hasPet {
    final p = sections['pet'];
    if (p is! Map) return false;
    final v = p['value'];
    if (v is String && (v.contains('कोई PET नहीं') || v.contains('PET नहीं'))) return false;
    return true;
  }
}
