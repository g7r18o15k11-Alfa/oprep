// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B: MCQ बीच में छोड़ा → प्रगति रिकॉर्ड; अगली बार वही MCQ खुलने पर
// "आप प्रश्न 5 तक कर चुके हैं, प्रश्न 6 से आगे करें" [आगे करें] [नए सिरे से]। पूरा होने पर रिकॉर्ड मिटता है,
// एक सप्ताह से पुराने रिकॉर्ड अपने-आप। भंडारण host का ([McqResumeStore]; ऐप = SharedPreferences का Store)।

/// एक हल किया प्रश्न: id, चुना उत्तर (पाठ — विकल्प-क्रम हर बार बदल सकता है) और सही/ग़लत। [chosen] null = समय ख़त्म / छोड़ा।
class McqResumeEntry {
  const McqResumeEntry({required this.id, this.chosen, required this.ok, this.ms = 0});
  final String id;
  final String? chosen;
  final bool ok;

  /// प्रश्न सामने रहने का समय (ms); 0 = पुराना रिकॉर्ड, पता नहीं
  final int ms;

  Map<String, Object?> toJson() => {'i': id, if (chosen != null) 'c': chosen, 'k': ok ? 1 : 0, if (ms > 0) 't': ms};

  static McqResumeEntry? fromJson(Object? j) {
    if (j is! Map || j['i'] is! String) return null;
    return McqResumeEntry(id: j['i'] as String, chosen: j['c'] is String ? j['c'] as String : null, ok: j['k'] == 1 || j['k'] == true, ms: (j['t'] as num?)?.toInt() ?? 0);
  }
}

/// एक अधूरा MCQ: [key] = अनुरोध-id (+ परीक्षा, host तय करता है) · [ids] = इस राउंड के प्रश्न क्रम से · [answers] = हल किए
/// (क्रम से) · [ts] = आख़िरी बार कब (ms) · [extra] = host का अपना (जैसे परीक्षा-runner का सूचकांक, बचा समय)।
class McqResume {
  const McqResume({required this.key, required this.ids, required this.answers, required this.ts, this.extra = const {}});
  final String key;
  final List<String> ids;
  final List<McqResumeEntry> answers;
  final int ts;
  final Map<String, Object?> extra;

  /// पुराने रिकॉर्ड इतने समय बाद अपने-आप मिटते हैं
  static const maxAge = Duration(days: 7);

  int get done => answers.length;
  int get total => ids.length;

  /// कम-से-कम एक उत्तर, और अभी पूरा नहीं
  bool get resumable => done >= 1 && done < total;

  bool expired(DateTime now) => now.millisecondsSinceEpoch - ts > maxAge.inMilliseconds;

  McqResume copyWith({int? ts, Map<String, Object?>? extra}) =>
      McqResume(key: key, ids: ids, answers: answers, ts: ts ?? this.ts, extra: extra ?? this.extra);

  Map<String, Object?> toJson() => {
    'ids': ids,
    'a': [for (final a in answers) a.toJson()],
    'ts': ts,
    if (extra.isNotEmpty) 'x': extra,
  };

  static McqResume? fromJson(String key, Object? j) {
    if (j is! Map || j['ids'] is! List) return null;
    return McqResume(
      key: key,
      ids: [for (final x in j['ids'] as List) if (x is String) x],
      answers: [
        if (j['a'] is List)
          for (final x in j['a'] as List) ?McqResumeEntry.fromJson(x),
      ],
      ts: (j['ts'] as num?)?.toInt() ?? 0,
      extra: j['x'] is Map ? Map<String, Object?>.from(j['x'] as Map) : const {},
    );
  }
}

/// host का भंडार। [write] का समय host अपनी घड़ी से लगाए; [read] पुराने (एक सप्ताह+) रिकॉर्ड न लौटाए (मिटा दे)।
abstract class McqResumeStore {
  McqResume? read(String key);
  void write(McqResume r);
  void clear(String key);
}

/// स्मृति में (टेस्ट / बिना host-भंडार)
class MemoryMcqResumeStore implements McqResumeStore {
  MemoryMcqResumeStore({DateTime Function()? now}) : _now = now ?? DateTime.now;
  final DateTime Function() _now;
  final Map<String, McqResume> records = {};

  @override
  McqResume? read(String key) {
    final r = records[key];
    if (r != null && r.expired(_now())) {
      records.remove(key);
      return null;
    }
    return r;
  }

  @override
  void write(McqResume r) => records[r.key] = r.copyWith(ts: _now().millisecondsSinceEpoch);

  @override
  void clear(String key) => records.remove(key);
}
