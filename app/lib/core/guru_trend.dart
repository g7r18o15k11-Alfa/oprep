import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// सिपाही का ट्रेंड ऐप के लायक रूप में — `assets/guru/sipahi_trend.json`, जिसे `tools/guru/gen_sipahi_trend.py` बनाती है
/// (स्रोत: analysis/परीक्षा-ट्रेंड_v2/SIP/ की दो फ़ाइलें)। यहाँ केवल पढ़ना; आँकड़े हाथ से कभी नहीं बदलते।
class GuruTrend {
  GuruTrend(
      {required this.exam,
      required this.papers,
      required this.questions,
      required this.basis,
      required this.subjects,
      required this.subtopics,
      required this.recent,
      required this.before});
  final String exam, basis;
  final int papers, questions;

  /// सारे वर्ष मिलाकर (47 पाली)
  final List<TrendSubject> subjects;

  /// ताज़ा पालियाँ (2024–26) — गुरुजी यही मुख्य रूप से बोले (निदेशक का नियम "ताज़ा बनाम पहले")
  final TrendWindow recent;

  /// पहले की पालियाँ (2010–23): विषय → प्रति 100
  final TrendBefore before;
  final List<TrendSubtopic> subtopics;

  static const asset = 'assets/guru/sipahi_trend.json';

  static Future<GuruTrend> load({AssetBundle? bundle}) async => parse(await (bundle ?? rootBundle).loadString(asset));

  static GuruTrend parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return GuruTrend(
      exam: j['exam'] as String,
      papers: (j['papers'] as num).toInt(),
      questions: (j['questions'] as num).toInt(),
      basis: j['basis'] as String,
      subjects: [for (final r in j['subjects'] as List) TrendSubject.fromRow(r as List)],
      subtopics: [for (final r in j['subtopics'] as List) TrendSubtopic.fromRow(r as List)],
      recent: TrendWindow.fromJson(j['recent'] as Map<String, dynamic>),
      before: TrendBefore.fromJson(j['before'] as Map<String, dynamic>),
    );
  }

  TrendSubject? subject(String name) {
    for (final s in subjects) {
      if (s.name == name) return s;
    }
    return null;
  }

  /// "100 प्रश्न में इतने" — ताज़ा पालियों (2024–26) में; विषय न हो तो 0
  double per100(String name) {
    for (final s in recent.subjects) {
      if (s.name == name) return s.per100;
    }
    return 0;
  }

  /// पहले (2010–23) में प्रति 100; न हो तो 0
  double per100Before(String name) => before.per100[name] ?? 0;

  /// किसी विषय के उप-टॉपिक, स्कोर में ऊपर से (tier A पहले)
  List<TrendSubtopic> topSubtopics(String subject, {int n = 5}) {
    final l = subtopics.where((s) => s.subject == subject).toList()..sort((a, b) => b.score.compareTo(a.score));
    return l.take(n).toList();
  }
}

class TrendWindow {
  TrendWindow(this.from, this.to, this.papers, this.questions, this.subjects);
  final int from, to, papers, questions;
  final List<TrendShare> subjects;
  static TrendWindow fromJson(Map<String, dynamic> j) => TrendWindow((j['from'] as num).toInt(), (j['to'] as num).toInt(), (j['papers'] as num).toInt(),
      (j['questions'] as num).toInt(), [for (final r in j['subjects'] as List) TrendShare((r as List)[0] as String, (r[1] as num).toInt(), (r[2] as num).toDouble())]);
}

class TrendShare {
  TrendShare(this.name, this.questions, this.per100);
  final String name;
  final int questions;
  final double per100;
}

class TrendBefore {
  TrendBefore(this.papers, this.questions, this.per100);
  final int papers, questions;
  final Map<String, double> per100;
  static TrendBefore fromJson(Map<String, dynamic> j) => TrendBefore((j['papers'] as num).toInt(), (j['questions'] as num).toInt(),
      {for (final e in (j['per100'] as Map).entries) '${e.key}': (e.value as num).toDouble()});
}

class TrendSubject {
  TrendSubject(this.name, this.questions, this.sharePct, this.perPaper);
  final String name;
  final int questions;
  final double sharePct, perPaper;
  static TrendSubject fromRow(List r) => TrendSubject(r[0] as String, (r[1] as num).toInt(), (r[2] as num).toDouble(), (r[3] as num).toDouble());
}

class TrendSubtopic {
  TrendSubtopic(this.subject, this.chapter, this.topic, this.id, this.name, this.total, this.recent, this.before, this.score, this.expPerPaper, this.trend, this.tier);
  final String subject, chapter, topic, id, name, trend, tier;
  final int total, recent, before;
  final double score, expPerPaper;
  static TrendSubtopic fromRow(List r) => TrendSubtopic(r[0] as String, r[1] as String, r[2] as String, r[3] as String, r[4] as String,
      (r[5] as num).toInt(), (r[6] as num).toInt(), (r[7] as num).toInt(), (r[8] as num).toDouble(), (r[9] as num).toDouble(), r[10] as String, r[11] as String);
}
