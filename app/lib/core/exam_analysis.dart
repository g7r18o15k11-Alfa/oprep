import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// परीक्षा का विश्लेषण: एक पेपर में किस विषय और टॉपिक से औसत कितने प्रश्न, ताज़ा बनाम पहले (असली पेपरों की गिनती)।
/// आँकड़े `tools/guru/gen_exam_analysis.py` बनाती है; यहाँ केवल पढ़ना, हाथ से कभी नहीं बदलते।
class ExamAnalysis {
  ExamAnalysis._(Map<String, dynamic> j)
      : size = j['size'] as int,
        recent = PaperWindow._(j['recent'] as Map<String, dynamic>),
        before = PaperWindow._(j['before'] as Map<String, dynamic>),
        subjects = [for (final r in (j['subjects'] as List).cast<List>()) AnalysisRow._(r, 2)],
        topics = [for (final r in (j['topics'] as List).cast<List>()) AnalysisRow._(r, 4)],
        _note = (j['note'] as List?)?.cast<String>();

  /// एक पेपर में कुल प्रश्न
  final int size;
  final PaperWindow recent, before;
  final List<AnalysisRow> subjects, topics;
  final List<String>? _note;

  /// विषय-वार ताज़ा औसत का जोड़
  double get total => subjects.fold(0, (t, r) => t + r.now);
  String? note(String lang) => _note?[lang == 'en' ? 1 : 0];

  static const asset = 'assets/guru/exam_analysis.json';

  /// null = इस परीक्षा का विश्लेषण नहीं
  static Future<ExamAnalysis?> load(String exam) async {
    final j = (jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>)[exam];
    return j == null ? null : ExamAnalysis._(j as Map<String, dynamic>);
  }
}

class PaperWindow {
  PaperWindow._(Map<String, dynamic> j)
      : from = j['from'] as int,
        to = j['to'] as int,
        papers = j['papers'] as int,
        questions = j['questions'] as int;
  final int from, to, papers, questions;

  /// 2024–26, 2026
  String get years => from == to ? '$from' : '$from–${to % 100}';
}

class AnalysisRow {
  AnalysisRow._(List r, int k)
      : _hi = r[0] as String,
        _en = r[1] as String,
        _subject = k == 4 ? (r[2] as String, r[3] as String) : null,
        now = (r[k] as num).toDouble(),
        before = (r[k + 1] as num).toDouble(),
        trend = r[k + 2] as int;
  final String _hi, _en;
  final (String, String)? _subject;
  final double now, before;

  /// 1 = बढ़ा, -1 = घटा, 0 = लगभग वही (संयोग से बड़ा फ़र्क हो तभी 1 / -1)
  final int trend;
  String name(String lang) => lang == 'en' ? _en : _hi;
  String? subject(String lang) => lang == 'en' ? _subject?.$2 : _subject?.$1;
}
