// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B: अधूरा MCQ — इसी फ़ोन में (Store, `oprep_mcq_resume_v1`)।
// रिकॉर्ड = अनुरोध-id (परीक्षा|प्रकार:टॉपिक) → प्रश्न-क्रम, उत्तर-सूची, सूचकांक (+ परीक्षा-runner का बचा समय)।
// पूरा होने पर मिटता है; एक सप्ताह से पुराने हर पढ़ने/लिखने पर अपने-आप मिटते हैं।
import 'package:oprep_arcade/oprep_arcade.dart';

import '../content/models.dart';
import 'app_state.dart';
import 'storage.dart';

class McqResumeBank implements McqResumeStore {
  McqResumeBank(this._store, this._clock);
  factory McqResumeBank.of(AppState st) => McqResumeBank(st.store, st.clock);
  final Store _store;
  final Clock _clock;
  static const key = 'oprep_mcq_resume_v1';

  /// इससे ज़्यादा अधूरे MCQ हों तो सबसे पुराने हटें
  static const maxRecords = 30;

  Map<String, dynamic> _fresh() {
    final m = _store.read(key) ?? <String, dynamic>{};
    final now = _clock.now();
    final before = m.length;
    m.removeWhere((k, v) => McqResume.fromJson(k, v)?.expired(now) ?? true);
    if (m.length != before) _store.write(key, m);
    return m;
  }

  @override
  McqResume? read(String k) => McqResume.fromJson(k, _fresh()[k]);

  @override
  void write(McqResume r) {
    final m = _fresh();
    m[r.key] = r.copyWith(ts: _clock.now().millisecondsSinceEpoch).toJson();
    if (m.length > maxRecords) {
      final byAge = m.keys.toList()..sort((a, b) => ((m[a] as Map)['ts'] as num? ?? 0).compareTo((m[b] as Map)['ts'] as num? ?? 0));
      for (final k in byAge.take(m.length - maxRecords)) {
        m.remove(k);
      }
    }
    _store.write(key, m);
  }

  @override
  void clear(String k) {
    final m = _store.read(key);
    if (m != null && m.remove(k) != null) _store.write(key, m);
  }
}

/// एक MCQ की पहचान (परीक्षा | प्रकार : टॉपिक-id या शीर्षक)
String mcqResumeKey(String exam, String kind, String? ref, String title) => '$exam|$kind:${ref ?? title}';

/// खेल का भंडार: रिकॉर्ड के साथ इस राउंड के प्रश्न (JSON) भी — अगली बार प्रश्न-चयन बदल जाए तब भी वही प्रश्न मिलें
class PracticeResumeStore implements McqResumeStore {
  PracticeResumeStore(this.bank, this.originals);
  final McqResumeBank bank;

  /// id → मूल (विकल्प-क्रम बिना बदले) प्रश्न
  final Map<String, Question> originals;

  @override
  McqResume? read(String k) => bank.read(k);

  @override
  void clear(String k) => bank.clear(k);

  @override
  void write(McqResume r) => bank.write(
    r.copyWith(
      extra: {
        ...r.extra,
        'qs': {
          for (final id in r.ids)
            if (originals[id] case final q?) id: questionToJson(q),
        },
      },
    ),
  );
}

/// रिकॉर्ड में सहेजे प्रश्न (जो [have] में नहीं)
List<Question> savedQuestions(McqResume? r, Set<String> have) {
  final qs = r?.extra['qs'];
  if (qs is! Map) return const [];
  final out = <Question>[];
  for (final e in qs.entries) {
    if (have.contains(e.key) || e.value is! Map) continue;
    try {
      out.add(Question.fromJson(Map<String, dynamic>.from(e.value as Map)));
    } catch (_) {}
  }
  return out;
}

/// [Question.fromJson] का उलटा (मूल प्रश्न — perm के बिना)
Map<String, dynamic> questionToJson(Question q) => {
  'id': q.id,
  's': q.subject,
  'c': ?q.chapter,
  't': ?q.topic,
  if (q.type != 'mcq') 'ty': q.type,
  'q': ?q.qHi,
  'qe': ?q.qEn,
  'o': ?q.oHi,
  'oe': ?q.oEn,
  'a': q.answer,
  'x': ?q.xHi,
  'xe': ?q.xEn,
  if (q.origin != 'bank') 'or': q.origin,
  'y': ?q.year,
  'pl': ?q.pyqLabel,
  'd': ?q.difficulty,
  if (q.facts.isNotEmpty) 'f': q.facts,
  if (q.factsEn.isNotEmpty) 'fe': q.factsEn,
  'img': ?q.img,
  if (q.qt != 'simple') 'qt': q.qt,
  'df': q.df,
  if (q.timeSensitive) 'ts': 1,
  'ml': ?q.ml,
  'mle': ?q.mle,
};
