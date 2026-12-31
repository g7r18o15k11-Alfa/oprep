import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

/// एक टॉपिक का विश्लेषण: असली पेपरों में कितनी बार, किस साल, किस हिस्से से और कैसे पूछा गया।
/// आँकड़े `tools/guru/gen_topic_analysis.py` बनाती है; यहाँ केवल पढ़ना।
class TopicTrend {
  TopicTrend._(Map<String, dynamic> j, this.before, this.recent)
      : old = (j['n'] as List)[0] as int,
        now = (j['n'] as List)[1] as int,
        years = {for (final e in ((j['y'] as Map?) ?? const {}).entries) int.parse('${e.key}'): e.value as int},
        inPapers = j['p'] as int? ?? 0,
        trend = j['t'] as int? ?? 0,
        rank = j['r'] as int? ?? 0,
        of = j['of'] as int? ?? 0,
        level = j['k'] as int,
        inApp = j['q'] as int? ?? 0,
        subs = [for (final r in ((j['sub'] as List?) ?? const []).cast<List>()) (hi: r[0] as String, en: r[1] as String, old: r[2] as int, now: r[3] as int)],
        never = [for (final r in ((j['no'] as List?) ?? const []).cast<List>()) (hi: r[0] as String, en: r[1] as String)],
        forms = [for (final e in ((j['f'] as Map?) ?? const {}).entries) (int.parse('${e.key}'), e.value as int)],
        what = j['w'] as String?;

  final TrendWindow before, recent;

  /// प्रश्न: पहले के और ताज़ा पेपरों में
  final int old, now;
  final Map<int, int> years;

  /// कितने अलग पेपरों में आया
  final int inPapers;

  /// 1 = बढ़ा, -1 = घटा, 0 = लगभग वही (संयोग से बड़ा फ़र्क हो तभी 1 / -1)
  final int trend;

  /// विषय के पूछे गए [of] टॉपिक में क्रम
  final int rank, of;

  /// 1 पहले पढ़ें · 2 इसके बाद · 3 समय बचे तब · 0 अब तक नहीं पूछा
  final int level;

  /// गिनती में नहीं आया, पर ऐप में इस टॉपिक के इतने असली प्रश्न हैं (दूसरे पेपर, या विश्लेषण में पास के टॉपिक में गिने)
  final int inApp;
  String get levelKey => noPapers ? 'tt_nodata' : level == 0 && inApp > 0 ? 'tt_k0q' : 'tt_k$level';
  final List<({String hi, String en, int old, int now})> subs;
  final List<({String hi, String en})> never;

  /// (प्रकार 0–7 → strings tt_f0…, गिनती), ज़्यादा वाला पहले
  final List<(int, int)> forms;

  /// "क्या पूछा गया" (केवल हिंदी)
  final String? what;
  int get total => old + now;
  int get papers => before.papers + recent.papers;

  /// इस खंड का कोई असली पेपर हमारे पास नहीं (CPO तर्क): "नहीं पूछा गया" कहना ग़लत होगा
  bool get noPapers => papers == 0;
  String get allYears => TrendWindow.span(before.from, recent.to);
}

class TrendWindow {
  TrendWindow._(List w)
      : from = w[0] as int,
        to = w[1] as int,
        papers = w[2] as int;
  final int from, to, papers;
  String get years => span(from, to);
  static String span(int a, int b) => a == b ? '$a' : '$a–${'${b % 100}'.padLeft(2, '0')}';
}

class TopicTrends {
  TopicTrends._(this.topics);
  final Map<String, TopicTrend> topics;

  /// जिन परीक्षाओं का टॉपिक-वार विश्लेषण ऐप में है (test/topic_trend_test.dart फ़ाइलों से मिलाता है)
  static const exams = {'sipahi', 'daroga', 'bssc', 'ntpc', 'sscgd', 'agniveer', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno'};
  static bool has(String exam) => exams.contains(exam);
  static final _cache = <String, TopicTrends>{};

  static Future<TopicTrends?> load(String exam) async {
    if (!has(exam)) return null;
    if (_cache[exam] case final t?) return t;
    final d = await rootBundle.load('assets/guru/topics/$exam.json.gz');
    return _cache[exam] = parse(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
  }

  static TopicTrends parse(List<int> gz) {
    final j = jsonDecode(utf8.decode(gzip.decode(gz))) as Map<String, dynamic>;
    final win = {for (final e in (j['win'] as Map).entries) '${e.key}': [for (final w in e.value as List) TrendWindow._(w as List)]};
    return TopicTrends._({
      for (final e in (j['topics'] as Map<String, dynamic>).entries)
        e.key: TopicTrend._(e.value as Map<String, dynamic>, win[(e.value as Map)['s']]![0], win[(e.value as Map)['s']]![1]),
    });
  }
}
