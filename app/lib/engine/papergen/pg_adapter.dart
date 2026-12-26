import '../../content/models.dart';
import 'pg_engine.dart';

const _exName = {
  'CSBC': 'बिहार पुलिस सिपाही', 'BPSSC': 'बिहार दरोगा', 'BPSSCM': 'दरोगा मुख्य', 'GD': 'SSC GD', 'CGL1': 'SSC CGL', 'CH': 'SSC CHSL',
  'MTS': 'SSC MTS', 'CPO': 'SSC CPO', 'NT1': 'RRB NTPC', 'NT2': 'RRB NTPC CBT-2', 'GRD': 'RRB Group-D', 'UPC': 'UP पुलिस', 'UPSI': 'UP SI',
};

/// जनरेटर का रिकॉर्ड → OPrep का [Question] (विकल्प paper की perm के क्रम में; उत्तर उसी हिसाब से)।
/// भाषा: रिकॉर्ड की अपनी भाषा (r[11] 'hi'/'en') वाले खाने में पाठ; दूसरी भाषा का पाठ नहीं गढ़ा जाता।
Question pgToQuestion(PgData d, PgRec r, List<int> perm, String examKey) {
  final isEn = r[11] == 'en';
  final opts = [for (final k in perm) '${(r[3] as List)[k]}'];
  final ex = (r[7] as Map?) ?? const {};
  final yr = (ex[examKey] as num?)?.toInt() ?? 0;
  final latest = (r[8] as num?)?.toInt() ?? 0;
  final label = yr != 0 ? '${_exName[examKey] ?? examKey} $yr' : (latest != 0 ? 'PYQ $latest' : null);
  final x = (r[10] as String?)?.isNotEmpty == true ? r[10] as String : null;
  final dd = (r[5] as num?)?.toInt() ?? 0;
  final t = d.tax[r[1] as String];
  return Question(
    id: 'pg:${r[0]}',
    subject: d.subjName(r[1] as String),
    chapter: t != null && t.length > 1 ? t[1] : null,
    topic: t != null && t.length > 2 ? t[2] : null,
    qHi: isEn ? null : '${r[2]}',
    qEn: isEn ? '${r[2]}' : null,
    oHi: isEn ? null : opts,
    oEn: isEn ? opts : null,
    answer: perm.indexOf((r[4] as num).toInt()),
    xHi: isEn ? null : x,
    xEn: isEn ? x : null,
    origin: ((r[9] as int) & PgF.alfa) != 0 ? 'bank' : 'pyq',
    year: latest != 0 ? latest : null,
    pyqLabel: label,
    df: dd == 0 ? 2 : dd,
    timeSensitive: ((r[9] as int) & PgF.ca) != 0,
  );
}

/// पेपर → क्रम में प्रश्न
List<Question> pgQuestions(PgData d, PgPaper p) => [
      for (var i = 0; i < p.order.length; i++) pgToQuestion(d, p.base[p.order[i]], p.perm[i], p.exam.key),
    ];
