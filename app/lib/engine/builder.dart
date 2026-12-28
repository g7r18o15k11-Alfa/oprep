import 'dart:math';

import '../content/models.dart';
import '../content/repo.dart';
import '../core/storage.dart';
import 'paper.dart';
import 'qfilter.dart';
import 'progress.dart';

/// वन-लाइनर सूची की एक पंक्ति — असली वन-लाइनर, या छात्र का ग़लत प्रश्न (प्रश्न → सही उत्तर)।
class OneLinerItem {
  OneLinerItem.ol(OneLiner o)
      : oneLiner = o,
        question = null,
        subject = o.subject,
        topic = o.topic;
  OneLinerItem.mistake(Question q)
      : oneLiner = null,
        question = q,
        subject = q.subject,
        topic = q.topic;
  final OneLiner? oneLiner;
  final Question? question;
  final String subject;
  final String? topic;
  bool get isMistake => question != null;
  String text(String lang) {
    if (oneLiner != null) return oneLiner!.text(lang);
    final q = question!;
    final opts = q.options(lang);
    return '${q.text(lang)} → ${q.answer < opts.length ? opts[q.answer] : ''}';
  }
}

/// क्विज़/पेपर/वन-लाइनर जोड़ने वाला इंजन — कमज़ोरी और ग़लती-डायरी के हिसाब से।
class StudyBuilder {
  StudyBuilder(this.repo, this.progress);
  final ContentRepo repo;
  final Progress progress;

  static const dailyQuizSize = 45; // निदेशक: 40–50 प्रश्न, परीक्षा-सिलेबस से मिक्स
  static const dailyOneLiners = 50;
  static const maxMistakesInQuiz = 10;
  static const maxWeakNew = 10;

  Future<Map<String, int>> _counts(String exam, String lang) async {
    final bp = await repo.blueprint(exam);
    if (bp != null) return bp.countsFor(lang);
    final m = await repo.manifest(exam);
    return {for (final s in m.subjects.where((s) => s.q > 0)) s.id: 1};
  }

  /// किसी विषय के कुछ भाग (seed से) — कम-से-कम [want] प्रश्न मिलें
  Future<List<Question>> _pool(String exam, Subject s, int want, Random rnd) async {
    if (s.parts == 0) return const [];
    final order = List.generate(s.parts, (i) => i)..shuffle(rnd);
    final out = <Question>[];
    for (final p in order) {
      out.addAll(await repo.questionPart(exam, s.id, p));
      if (out.length >= want * 3) break;
    }
    return out;
  }

  Future<Map<String, List<Question>>> _pools(String exam, Map<String, int> counts, Random rnd) async {
    final m = await repo.manifest(exam);
    final pools = <String, List<Question>>{};
    for (final e in counts.entries) {
      final s = m.subject(e.key);
      if (s != null) pools[e.key] = await _pool(exam, s, e.value, rnd);
    }
    return pools;
  }

  /// रोज़ का पूरा पेपर — blueprint के विषय-अनुपात, परीक्षा की असली अवधि/negative marking (info.json)।
  Future<List<Question>> dailyPaper(String exam, DateTime now, String lang) async {
    final counts = await _counts(exam, lang);
    final seed = seedFor(exam, dayKey(now), 'paper');
    final pools = await _pools(exam, counts, Random(seed));
    return composePaper(counts, pools, seed, avoid: progress.qa.keys.toSet());
  }

  /// ग़लती-डायरी के प्रश्न खोजें (उनके टॉपिक/विषय के भाग खोलकर)
  Future<List<Question>> resolveMistakes(List<Mistake> ms) async {
    final out = <Question>[];
    final byExamSubject = <String, List<Mistake>>{};
    for (final m in ms) {
      byExamSubject.putIfAbsent('${m.exam}|${m.subject}', () => []).add(m);
    }
    for (final e in byExamSubject.entries) {
      final exam = e.key.split('|')[0];
      final man = await repo.manifest(exam);
      final s = man.subject(e.key.split('|')[1]);
      if (s == null) continue;
      final want = {for (final m in e.value) m.qid};
      final parts = <int>{};
      for (final m in e.value) {
        final t = m.topic == null ? null : man.topicById[m.topic];
        if (t != null) {
          parts.addAll(t.parts);
        } else {
          parts.addAll(List.generate(s.parts, (i) => i));
        }
      }
      for (final p in parts) {
        for (final q in await repo.questionPart(exam, s.id, p)) {
          if (want.remove(q.id)) out.add(q);
        }
        if (want.isEmpty) break;
      }
      // बचे हुए (जैसे मॉक-प्रश्न जिनका टॉपिक नहीं) — पूरा विषय
      if (want.isNotEmpty) {
        for (var p = 0; p < s.parts && want.isNotEmpty; p++) {
          if (parts.contains(p)) continue;
          for (final q in await repo.questionPart(exam, s.id, p)) {
            if (want.remove(q.id)) out.add(q);
          }
        }
      }
      // SSC GD के अभ्यास मॉक की अंग्रेज़ी सिपाही के बैंक से आती है: ID का पहला शब्द उसी परीक्षा का नाम
      final other = {for (final id in want) id.split('-').first}..remove(exam);
      for (final x in other.where((x) => x == 'sipahi')) {
        final os = (await repo.manifest(x)).subject(s.id);
        for (var p = 0; p < (os?.parts ?? 0) && want.isNotEmpty; p++) {
          for (final q in await repo.questionPart(x, s.id, p)) {
            if (want.remove(q.id)) out.add(q);
          }
        }
      }
    }
    return out;
  }

  /// कमज़ोर टॉपिक से **नए** प्रश्न (जो अभी तक नहीं किए)
  Future<List<Question>> newFromTopic(String exam, String topicId, int n, Random rnd) async {
    final man = await repo.manifest(exam);
    final t = man.topicById[topicId];
    if (t == null) return const [];
    final all = await repo.topicQuestions(exam, t);
    final fresh = all.where((q) => !progress.qa.containsKey(q.id)).toList()..shuffle(rnd);
    return fresh.take(n).toList();
  }

  /// दैनिक मिक्स क्विज़ (45): ग़लती-डायरी के due प्रश्न + कमज़ोर टॉपिक के नए प्रश्न + बाकी blueprint-अनुपात से
  Future<List<Question>> dailyQuiz(String exam, DateTime now, String lang,
      {int total = dailyQuizSize, StudentLevel level = StudentLevel.intermediate}) async {
    final seed = seedFor(exam, dayKey(now), 'quiz');
    final rnd = Random(seed);
    final out = <Question>[];
    final ids = <String>{};
    void add(Iterable<Question> qs) {
      for (final q in qs) {
        if (out.length < total && ids.add(q.id)) out.add(q);
      }
    }

    add(await resolveMistakes(progress.dueMistakes(exam).take(maxMistakesInQuiz).toList()));
    final weak = progress.weakTopics(exam: exam).take(3).toList();
    for (final w in weak) {
      add(await newFromTopic(exam, w.$2, (maxWeakNew / max(weak.length, 1)).ceil(), rnd));
    }
    final rest = total - out.length;
    if (rest > 0) {
      final counts = scaleCounts(await _counts(exam, lang), rest);
      final pools = await _pools(exam, counts, rnd);
      final avoid = progress.qa.keys.toSet();
      for (final e in pools.entries) {
        e.value.removeWhere((q) => ids.contains(q.id));
        // छात्र के स्तर का अनुपात (शुरुआत 70/25/5 · मध्यम 30/50/20 · एडवांस 10/40/50); एडवांस में कथन/जोड़ी… ज़्यादा
        pools[e.key] = mixPick(e.value, counts[e.key] ?? 0, levelMix(level), rnd, avoid: avoid, preferComplex: level == StudentLevel.advanced);
      }
      add(composePaper(counts, pools, seed, avoid: avoid));
    }
    // मिलाएँ ताकि ग़लती वाले प्रश्न एक साथ न आएँ
    out.shuffle(rnd);
    return out;
  }

  /// कमज़ोर टॉपिक का अभ्यास: उस टॉपिक के due ग़लत प्रश्न + नए प्रश्न
  Future<List<Question>> weakPractice(String exam, String topicId, {int n = 20}) async {
    final rnd = Random(DateTime.now().millisecondsSinceEpoch);
    final due = progress.openMistakes(exam).where((m) => m.topic == topicId).toList();
    final out = <Question>[...await resolveMistakes(due.take(10).toList())];
    final ids = out.map((q) => q.id).toSet();
    for (final q in await newFromTopic(exam, topicId, n, rnd)) {
      if (out.length >= n) break;
      if (ids.add(q.id)) out.add(q);
    }
    return out;
  }

  /// साप्ताहिक टेस्ट (निदेशक, 27 दिसं): केवल इसी हफ़्ते पढ़े टॉपिकों से, और केवल नए (न देखे) प्रश्न; इस हफ़्ते के ग़लत हुए
  /// अधिकतम 2। टॉपिकों में बँटवारा परीक्षा-विश्लेषण के वज़न [weight] से (जहाँ से ज़्यादा पूछा जाता है, वहाँ से ज़्यादा),
  /// हर टॉपिक से कम से कम 1। नए प्रश्न कम हों तो टेस्ट छोटा, देखे हुए से नहीं भरता।
  static const weekTestSize = 25, weekWrongMax = 2, weekSmallTopics = 3, weekPerTopicSmall = 6;

  Future<List<Question>> weekTest(String exam, List<String> topics, List<Mistake> wrong, int Function(Topic t) weight, {Random? rnd}) async {
    final r = rnd ?? Random();
    final man = await repo.manifest(exam);
    final list = [for (final id in topics) ?man.topicById[id]]..sort((a, b) => weight(b).compareTo(weight(a)));
    if (list.isEmpty) return const [];
    final total = list.length < weekSmallTopics ? list.length * weekPerTopicSmall : weekTestSize;
    final ids = {for (final t in list) t.id};
    final own = wrong.where((m) => ids.contains(m.topic)).toList()..shuffle(r);
    final out = await resolveMistakes(own.take(weekWrongMax).toList());
    final fresh = <List<Question>>[];
    final ws = <int>[];
    for (final t in list.take(total - out.length)) {
      final qs = (await repo.topicQuestions(exam, t)).where((q) => !progress.qa.containsKey(q.id)).toList()..shuffle(r);
      if (qs.isEmpty) continue;
      // असली पुराने प्रश्न पहले
      fresh.add([...qs.where((q) => q.origin == 'pyq'), ...qs.where((q) => q.origin != 'pyq')]);
      ws.add(max(1, weight(t)));
    }
    final n = shareByWeight(ws, [for (final f in fresh) f.length], total - out.length);
    for (var i = 0; i < fresh.length; i++) {
      out.addAll(fresh[i].take(n[i]));
    }
    return out..shuffle(r);
  }

  /// [total] को वज़न के अनुपात में बाँटें: हर एक को कम से कम 1 (जगह हो तो), किसी को [cap] से ज़्यादा नहीं
  static List<int> shareByWeight(List<int> w, List<int> cap, int total) {
    final n = [for (var i = 0; i < w.length; i++) i < total && cap[i] > 0 ? 1 : 0];
    var left = total - n.fold(0, (a, b) => a + b);
    while (left > 0) {
      // जिसका हिस्सा वज़न के हिसाब से सबसे पीछे है, उसे एक और (D'Hondt)
      var best = -1;
      for (var i = 0; i < w.length; i++) {
        if (n[i] >= cap[i]) continue;
        if (best < 0 || w[i] * (n[best] + 1) > w[best] * (n[i] + 1)) best = i;
      }
      if (best < 0) break;
      n[best]++;
      left--;
    }
    return n;
  }

  /// सहेजे साप्ताहिक टेस्ट के वही प्रश्न ('qid|topic' सूची), उसी क्रम में
  Future<List<Question>> weekTestSaved(String exam, List<String> saved) async {
    final man = await repo.manifest(exam);
    final got = <String, Question>{};
    for (final id in {for (final x in saved) x.substring(x.indexOf('|') + 1)}) {
      final t = man.topicById[id];
      if (t == null) continue;
      for (final q in await repo.topicQuestions(exam, t)) {
        got[q.id] = q;
      }
    }
    return [for (final x in saved) ?got[x.substring(0, x.indexOf('|'))]];
  }

  Future<List<Question>> mistakesReview(String exam, {int n = 30}) async =>
      resolveMistakes(progress.dueMistakes(exam).take(n).toList());

  /// टॉपिक क्विज़ (⭐3 के लिए): अधिकतम 20 प्रश्न, पहले नए
  Future<List<Question>> topicQuiz(String exam, Topic t, {int n = 20}) async {
    final all = await repo.topicQuestions(exam, t);
    final rnd = Random(DateTime.now().millisecondsSinceEpoch);
    all.shuffle(rnd);
    all.sort((a, b) => (progress.qa.containsKey(a.id) ? 1 : 0) - (progress.qa.containsKey(b.id) ? 1 : 0));
    return all.take(n).toList();
  }

  /// बॉस चैलेंज — पूरा अध्याय, 25 प्रश्न
  Future<List<Question>> bossChallenge(String exam, Chapter c, {int n = 25}) async {
    final all = await repo.chapterQuestions(exam, c);
    all.shuffle(Random(DateTime.now().millisecondsSinceEpoch));
    return all.take(n).toList();
  }

  /// PYQ अभ्यास: मिक्स (सभी विषय) या किसी विषय/टॉपिक के सिर्फ़ PYQ प्रश्न
  Future<List<Question>> pyqPractice(String exam, {String? subject, String? topic, int n = 25}) async {
    final man = await repo.manifest(exam);
    final rnd = Random(DateTime.now().millisecondsSinceEpoch);
    final out = <Question>[];
    if (topic != null) {
      final t = man.topicById[topic];
      if (t != null) out.addAll((await repo.topicQuestions(exam, t)).where((q) => q.origin == 'pyq'));
    } else {
      final subs = subject == null ? man.subjects : [if (man.subject(subject) != null) man.subject(subject)!];
      for (final s in subs) {
        out.addAll((await _pool(exam, s, max(4, n ~/ max(subs.length, 1)), rnd)).where((q) => q.origin == 'pyq'));
      }
    }
    out.shuffle(rnd);
    return out.take(n).toList();
  }

  /// "प्रश्न कैसे चाहिए?" वाला अभ्यास। दायरा: टॉपिक(सूची) / विषय / सभी विषय; [pyqOnly] = सिर्फ़ PYQ;
  /// [mistakes] = ग़लती-डायरी के खुले प्रश्न। स्तर × प्रकार कम हों तो पास का स्तर जोड़ता है (Picked.addedLevels)।
  Future<Picked> filteredPractice(String exam,
      {String? subject, List<String>? topics, String? chapter, bool pyqOnly = false, bool mistakes = false,
      required QFilter filter, required StudentLevel level, int n = 25, int? seed}) async {
    final rnd = Random(seed ?? DateTime.now().millisecondsSinceEpoch);
    final man = await repo.manifest(exam);
    var pool = <Question>[];
    if (mistakes) {
      pool = await resolveMistakes(progress.openMistakes(exam));
    } else if (topics != null) {
      for (final id in topics) {
        final t = man.topicById[id];
        if (t != null) pool.addAll(await repo.topicQuestions(exam, t));
      }
    } else if (chapter != null) {
      // "पूरा भाग": टॉपिक से न जुड़े प्रश्न भी (v0.3.1)
      final c = man.chapterById[chapter];
      if (c != null) pool = await repo.chapterQuestions(exam, c);
    } else if (subject != null) {
      final s = man.subject(subject);
      if (s != null) pool = await repo.subjectQuestions(exam, s);
    } else if (filter.isDefault && !pyqOnly) {
      // सभी विषय, बिना फ़िल्टर: blueprint-अनुपात वाले हिस्से (पूरा बैंक खोलने की ज़रूरत नहीं)
      final pools = await _pools(exam, scaleCounts(await _counts(exam, 'hi'), n), rnd);
      pool = [for (final p in pools.values) ...p];
    } else {
      for (final s in man.subjects.where((s) => s.parts > 0)) {
        pool.addAll(await repo.subjectQuestions(exam, s));
      }
    }
    if (pyqOnly) pool = pool.where((q) => q.origin == 'pyq').toList();
    return pickFiltered(pool, filter, level, n, rnd, avoid: mistakes ? const {} : progress.qa.keys.toSet());
  }

  /// रोज़ के 50 वन-लाइनर: पहले छात्र के ग़लत प्रश्न ("यह आपसे नहीं बना था"), फिर कमज़ोर टॉपिक, फिर मिक्स
  Future<List<OneLinerItem>> dailyOneLinerList(String exam, DateTime now, String lang, {int total = dailyOneLiners}) async {
    final man = await repo.manifest(exam);
    final rnd = Random(seedFor(exam, dayKey(now), 'ol'));
    final out = <OneLinerItem>[];
    for (final q in await resolveMistakes(progress.dueMistakes(exam).take(15).toList())) {
      out.add(OneLinerItem.mistake(q));
    }
    final subjects = man.subjects.where((s) => s.ol > 0).toList();
    if (subjects.isEmpty) return out;
    final seen = <String>{}; // पाठ से: वही पंक्ति दो टॉपिकों में हो सकती है
    final weakTopics = progress.weakTopics(exam: exam).map((w) => w.$2).toSet();
    final bySubject = <String, List<OneLiner>>{};
    for (final s in subjects) {
      bySubject[s.id] = (await repo.oneliners(exam, s.id)).toList()..shuffle(rnd);
    }
    for (final list in bySubject.values) {
      for (final o in list.where((o) => o.topic != null && weakTopics.contains(o.topic)).take(5)) {
        if (out.length < total && seen.add(o.hi)) out.add(OneLinerItem.ol(o));
      }
    }
    final counts = scaleCounts({for (final s in subjects) s.id: (await _counts(exam, lang))[s.id] ?? 1}, max(0, total - out.length));
    for (final e in counts.entries) {
      // पहले "अति आवश्यक"
      final list = (bySubject[e.key] ?? const <OneLiner>[]).toList()..sort((a, b) => b.tier.compareTo(a.tier));
      var k = 0;
      for (final o in list) {
        if (k >= e.value || out.length >= total) break;
        if (seen.add(o.hi)) {
          out.add(OneLinerItem.ol(o));
          k++;
        }
      }
    }
    return out;
  }
}
