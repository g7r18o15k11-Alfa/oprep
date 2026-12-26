// v0.3.8 "नौकरी की पूरी जानकारी" और "सिलेबस" का डेटा (assets/info/jobs.json, assets/info/syllabus.json)।
// हर तथ्य आधिकारिक सूचना-पत्र से मिलाकर अपने शब्दों में लिखा है (हिंदी + English); हर हिस्से का स्रोत-URL साथ में।
// दूसरे स्रोत वाला हिस्सा `sec: true` — UI में "दूसरा स्रोत — सरकारी पुष्टि बाकी"।
import 'dart:convert';

import 'package:flutter/services.dart';

/// हिंदी + English पाठ
class Bi {
  const Bi(this.hi, this.en);
  final String hi, en;
  String of(String lang) => lang == 'en' && en.isNotEmpty ? en : hi;
  static Bi? from(Object? j) => j is List && j.length >= 2 ? Bi('${j[0]}', '${j[1]}') : null;
}

/// एक पंक्ति: (शीर्षक) + मान
class InfoRow {
  const InfoRow(this.value, {this.label});
  final Bi value;
  final Bi? label;
  static InfoRow from(Map<String, dynamic> j) => InfoRow(Bi.from(j['v'])!, label: Bi.from(j['l']));
}

/// खंड का एक हिस्सा — अपने स्रोत के साथ (एक खंड में आधिकारिक और दूसरा स्रोत अलग-अलग हिस्से हो सकते हैं)
class InfoPart {
  const InfoPart({required this.id, required this.rows, this.src, this.secondary = false});
  final String id;
  final List<InfoRow> rows;
  final String? src;
  final bool secondary;
  static InfoPart from(Map<String, dynamic> j) => InfoPart(
        id: j['id'] as String,
        rows: [for (final r in j['rows'] as List) InfoRow.from(r as Map<String, dynamic>)],
        src: j['src'] as String?,
        secondary: j['sec'] == true,
      );
}

class JobInfo {
  const JobInfo({
    required this.id,
    required this.exam,
    required this.name,
    required this.body,
    required this.notice,
    required this.site,
    required this.pdf,
    required this.checked,
    required this.secondary,
    required this.parts,
  });
  final String id, exam, site, pdf, checked;
  final Bi name, body, notice;

  /// पूरी भर्ती की जानकारी दूसरे स्रोत से (सरकारी वेबसाइट नहीं खुली)
  final bool secondary;
  final List<InfoPart> parts;

  static JobInfo from(Map<String, dynamic> j) => JobInfo(
        id: j['id'] as String,
        exam: j['exam'] as String,
        name: Bi.from(j['name'])!,
        body: Bi.from(j['body'])!,
        notice: Bi.from(j['notice'])!,
        site: j['site'] as String,
        pdf: j['pdf'] as String,
        checked: j['checked'] as String,
        secondary: j['sec'] == true,
        parts: [for (final p in j['sections'] as List) InfoPart.from(p as Map<String, dynamic>)],
      );

  /// एक ही id वाले हिस्से एक डिब्बे में, [order] के क्रम में (बाकी आख़िर में)
  List<(String, List<InfoPart>)> groups(List<String> order) {
    final by = <String, List<InfoPart>>{};
    for (final p in parts) {
      by.putIfAbsent(p.id, () => []).add(p);
    }
    final ids = [...order.where(by.containsKey), ...by.keys.where((k) => !order.contains(k))];
    return [for (final k in ids) (k, by[k]!)];
  }
}

class SylSubject {
  const SylSubject({required this.name, required this.topicsHi, required this.topicsEn, this.questions});
  final Bi name;
  final List<String> topicsHi, topicsEn;

  /// "15 प्रश्न · 30 अंक"
  final Bi? questions;
  List<String> topics(String lang) => lang == 'en' && topicsEn.isNotEmpty ? topicsEn : topicsHi;
  static SylSubject from(Map<String, dynamic> j) {
    final t = j['topics'] as List;
    return SylSubject(
      name: Bi.from(j['name'])!,
      topicsHi: [for (final x in t[0] as List) '$x'],
      topicsEn: [for (final x in t[1] as List) '$x'],
      questions: Bi.from(j['q']),
    );
  }
}

class SylInfo {
  const SylInfo({required this.id, required this.exam, required this.name, required this.checked, required this.src, required this.secondary, required this.basis, required this.subjects});
  final String id, exam, checked, src;
  final Bi name, basis;
  final bool secondary;
  final List<SylSubject> subjects;
  static SylInfo from(Map<String, dynamic> j) => SylInfo(
        id: j['id'] as String,
        exam: j['exam'] as String,
        name: Bi.from(j['name'])!,
        checked: j['checked'] as String,
        src: j['src'] as String,
        secondary: j['sec'] == true,
        basis: Bi.from(j['basis'])!,
        subjects: [for (final s in j['subjects'] as List) SylSubject.from(s as Map<String, dynamic>)],
      );
}

class InfoData {
  InfoData(this.jobs, this.syllabus);
  final List<JobInfo> jobs;
  final List<SylInfo> syllabus;

  static const jobsAsset = 'assets/info/jobs.json';
  static const syllabusAsset = 'assets/info/syllabus.json';

  /// एक बार पढ़ा डेटा (पन्ना दोबारा खुले तो तुरंत)
  static InfoData? cached;
  static Future<InfoData>? _loading;

  static Future<InfoData> load({AssetBundle? bundle}) {
    final c = cached;
    if (c != null) return Future.value(c);
    return _loading ??= () async {
      final b = bundle ?? rootBundle;
      final d = parse(await b.loadString(jobsAsset), await b.loadString(syllabusAsset));
      cached = d;
      return d;
    }()
        .whenComplete(() => _loading = null);
  }

  static InfoData parse(String jobsJson, String syllabusJson) {
    final j = jsonDecode(jobsJson) as Map<String, dynamic>;
    final s = jsonDecode(syllabusJson) as Map<String, dynamic>;
    return InfoData(
      [for (final x in j['jobs'] as List) JobInfo.from(x as Map<String, dynamic>)],
      [for (final x in s['exams'] as List) SylInfo.from(x as Map<String, dynamic>)],
    );
  }

  /// चुनी परीक्षा (app की exam id) से पहली मिलती नौकरी; न मिले तो पहली
  bool hasJob(String exam) => jobs.any((e) => e.exam == exam);
  bool hasSyllabus(String exam) => syllabus.any((e) => e.exam == exam);
  String jobFor(String exam) => (jobs.where((e) => e.exam == exam).firstOrNull ?? jobs.first).id;
  String syllabusFor(String exam) => (syllabus.where((e) => e.exam == exam).firstOrNull ?? syllabus.first).id;
  JobInfo job(String id) => jobs.firstWhere((e) => e.id == id, orElse: () => jobs.first);
  SylInfo syl(String id) => syllabus.firstWhere((e) => e.id == id, orElse: () => syllabus.first);
}

/// "2026-12-01" → "1 दिसंबर 2026" / "1 Dec 2026" (महीने के नाम strings के mo_N से)
String infoDate(String iso, String Function(String) t) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${t('mo_${d.month}')} ${d.year}';
}

/// "https://www.csbc.bihar.gov.in/Advt/x.pdf" → "csbc.bihar.gov.in"
String infoHost(String url) {
  final h = Uri.tryParse(url)?.host ?? url;
  return h.startsWith('www.') ? h.substring(4) : h;
}
