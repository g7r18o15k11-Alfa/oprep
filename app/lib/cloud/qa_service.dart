import '../core/safe_notifier.dart';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import 'cloud_service.dart';
import 'doc_store.dart';
import 'qa_logic.dart';
import 'sync_logic.dart';

/// सवाल-जवाब — Firestore पर सवाल, जवाब, "सही है" वोट, शिकायत, फ़ोटो। ढाँचा: FIREBASE.md §13। नियम: qa_logic.dart।
class QaQuestion {
  const QaQuestion({
    required this.id,
    required this.uid,
    required this.name,
    required this.exam,
    required this.subj,
    required this.text,
    this.img = false,
    this.at,
    this.ans = 0,
    this.ok = false,
    this.reports = 0,
    this.hidden = false,
  });
  final String id, uid, name, exam, subj, text;
  final bool img, ok, hidden;
  final DateTime? at;
  final int ans, reports;
  bool get deletedUser => uid == 'deleted';

  static QaQuestion from(String id, Map<String, dynamic> d) => QaQuestion(
        id: id,
        uid: '${d['uid'] ?? ''}',
        name: '${d['name'] ?? ''}',
        exam: '${d['exam'] ?? ''}',
        subj: '${d['subj'] ?? ''}',
        text: '${d['text'] ?? ''}',
        img: d['img'] == true,
        at: d['at'] as DateTime?,
        ans: (d['ans'] as num? ?? 0).toInt(),
        ok: d['ok'] == true,
        reports: (d['reports'] as num? ?? 0).toInt(),
        hidden: d['hidden'] == true,
      );
}

class QaAnswer {
  const QaAnswer({required this.uid, required this.name, required this.text, this.at, this.votes = 0, this.ok = false, this.byAsker = false, this.reports = 0});
  final String uid, name, text;
  final DateTime? at;
  final int votes, reports;
  final bool ok, byAsker;
  bool get deletedUser => uid == 'deleted';

  static QaAnswer from(String id, Map<String, dynamic> d) => QaAnswer(
        uid: id,
        name: '${d['name'] ?? ''}',
        text: '${d['text'] ?? ''}',
        at: d['at'] as DateTime?,
        votes: (d['votes'] as num? ?? 0).toInt(),
        ok: d['ok'] == true,
        byAsker: d['byAsker'] == true,
        reports: (d['reports'] as num? ?? 0).toInt(),
      );
}

final _inst = Expando<QaService>();

class QaService extends ChangeNotifier with SafeNotifier {
  QaService._(this.cloud);
  static QaService of(CloudService c) => _inst[c] ??= QaService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  DocStore get db => cloud.store!;
  String? get me => cloud.uid;
  DateTime get _now => st.now;
  Random rnd = Random.secure();

  // ------------------------------------------------------------ इस फ़ोन में: वोट दिए, रोके गए, जाँचने बाकी जवाब, आज के सिक्के
  static const localKey = 'oprep_qa_v1';
  Map<String, dynamic> get _local => st.store.read(localKey) ?? {};
  void _save(Map<String, dynamic> m) => st.store.write(localKey, m);
  Set<String> get voted => {for (final x in (_local['voted'] as List? ?? const [])) '$x'};
  Set<String> get blocked => {for (final x in (_local['bl'] as List? ?? const [])) '$x'};
  Set<String> get reported => {for (final x in (_local['rep'] as List? ?? const [])) '$x'};

  void _addTo(String k, String v, {int keep = 500}) {
    final l = _local;
    final list = [...((l[k] as List?) ?? const []).map((e) => '$e').where((e) => e != v), v];
    _save({...l, k: list.length > keep ? list.sublist(list.length - keep) : list});
  }

  /// इस फ़ोन के उत्तर-आँकड़े (सब परीक्षाएँ): कुल उत्तर, सही
  QaStats get stats {
    var n = 0, c = 0;
    for (final s in st.progress.qa.values) {
      n += s.n;
      c += s.c;
    }
    return QaStats(n, c);
  }

  QaGate get gate => qaGate(stats, earned: st.coins.rankEarned);
  bool get eligible => gate == QaGate.ok;

  // ------------------------------------------------------------ qaUser (दैनिक गिनती; सिर्फ़ अपना)
  Map<String, dynamic>? _user;

  QaCounter? get counter {
    final u = _user;
    if (u == null) return null;
    return QaCounter(
      dayStart: u['dayStart'] as DateTime? ?? _now,
      qN: (u['qN'] as num? ?? 0).toInt(),
      aN: (u['aN'] as num? ?? 0).toInt(),
      iN: (u['iN'] as num? ?? 0).toInt(),
      lastQ: u['lastQ'] as DateTime?,
      lastA: u['lastA'] as DateTime?,
    );
  }

  /// पहली बार बनाएँ; आँकड़े (acc/att) ताज़ा करें। null = ठीक; वरना असली कारण की key (v0.3.2: पहले हर
  /// CloudError — नियम न लगे होने का permission-denied भी — "इंटरनेट नहीं" बन जाता था)
  Future<String?> ensureUser() async {
    if (!cloud.signedIn || me == null) return 'cl_not_signed';
    final path = 'qaUser/$me';
    final s = stats;
    try {
      _user ??= await db.get(path);
      if (_user == null) {
        final zero = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        await db.commit([
          WriteOp.set(path, {'dayStart': const ServerTime(), 'qN': 0, 'aN': 0, 'iN': 0, 'lastQ': zero, 'lastA': zero, 'lastI': zero, 'acc': s.pct, 'att': s.attempted}),
        ]);
        _user = await db.get(path);
      } else {
        final att = max(s.attempted, (_user!['att'] as num? ?? 0).toInt());
        if (_user!['acc'] != s.pct || _user!['att'] != att) {
          await db.commit([WriteOp.update(path, {'acc': s.pct, 'att': att})]);
          _user = {..._user!, 'acc': s.pct, 'att': att};
        }
        final bl = (_user!['bl'] as List?) ?? const [];
        for (final b in bl) {
          if (!blocked.contains('$b')) _addTo('bl', '$b');
        }
      }
      return null;
    } on CloudError catch (e) {
      logCloudError('qa.ensureUser', e);
      _user = null;
      return cloudErrorKey(e);
    }
  }

  /// भेजने के लिए दैनिक-गिनती के बदलाव (नया दिन = शून्य से)
  Map<String, Object?> _bump(String field, String ts, {bool photo = false, String? qid}) {
    final c = counter!;
    if (c.newDay(_now)) {
      return {
        'dayStart': const ServerTime(),
        'qN': field == 'qN' ? 1 : 0,
        'aN': field == 'aN' ? 1 : 0,
        'iN': photo ? 1 : 0,
        ts: const ServerTime(),
        if (photo) 'lastI': const ServerTime(),
        if (qid != null) 'aq': ArrayUnion([qid]),
      };
    }
    return {field: const Increment(1), ts: const ServerTime(), if (photo) 'iN': const Increment(1), if (photo) 'lastI': const ServerTime(), if (qid != null) 'aq': ArrayUnion([qid])};
  }

  void _afterWrite(Map<String, Object?> sent) {
    final u = {..._user!};
    for (final e in sent.entries) {
      final v = e.value;
      if (v is ServerTime) {
        u[e.key] = _now;
      } else if (v is Increment) {
        u[e.key] = ((u[e.key] as num?) ?? 0).toInt() + v.by;
      } else if (v is! ArrayUnion) {
        u[e.key] = v;
      }
    }
    _user = u;
  }

  String? _consent() {
    final age = st.profile.ageOn(_now);
    if (age != null && age < minAppAge) return underAgeKey;
    if (age != null && age < 18 && !st.profile.guardianConsent) return 'cl_need_consent';
    return null;
  }

  String _err(CloudError e, [String where = 'qa']) {
    logCloudError(where, e);
    return cloudErrorKey(e);
  }

  // ------------------------------------------------------------ सूची
  /// आख़िरी सूची-पढ़ाई का कारण (null = ठीक) — स्क्रीन "इंटरनेट नहीं" सिर्फ़ असल नेटवर्क-ग़लती पर दिखाए
  String? lastListError;
  final Map<String, (DateTime, List<QaQuestion>)> _cache = {};

  Future<List<QaQuestion>?> list({required String exam, String subj = 'all', bool refresh = false}) async {
    if (!cloud.signedIn) return null;
    final key = '$exam|$subj';
    final c = _cache[key];
    if (!refresh && c != null && _now.difference(c.$1) < QaRules.listTtl) return _visible(c.$2);
    try {
      lastListError = null;
      final ds = await db.query(Q('qa', where: [Where('exam', '==', exam), const Where('hidden', '==', false), if (subj != 'all') Where('subj', '==', subj)], limit: QaRules.listPage));
      final l = [for (final d in ds) QaQuestion.from(d.id, d.data)]..sort((a, b) => (b.at ?? _now).compareTo(a.at ?? _now));
      _cache[key] = (_now, l);
      return _visible(l);
    } on CloudError catch (e) {
      lastListError = _err(e, 'qa.list');
      return c == null ? null : _visible(c.$2);
    }
  }

  List<QaQuestion> _visible(List<QaQuestion> l) {
    final b = blocked;
    return [for (final q in l) if (!q.hidden && !b.contains(q.uid)) q];
  }

  // ------------------------------------------------------------ पूछना
  /// null = पूछ लिया; वरना (key, सेकंड)
  Future<(String, int)?> ask({required String exam, required String subj, required String text, Uint8List? photo}) async {
    if (cloud.isMinor) return ('cl_minor', 0);
    if (!cloud.signedIn || me == null) return ('cl_not_signed', 0);
    final con = _consent();
    if (con != null) return (con, 0);
    final m = maskMessage(text);
    if (m.text.length < QaRules.questionMin) return ('qa_short', 0);
    if (m.text.length > QaRules.questionMax) return ('qa_long', 0);
    if (photo != null && photo.length > QaRules.photoMaxBytes) return ('qa_photo_big', 0);
    final ue = await ensureUser();
    if (ue != null) return (ue, 0);
    final why = counter!.canAsk(_now, photo: photo != null);
    if (why != null) return why;
    final id = qaId(_now, rnd);
    final u = _bump('qN', 'lastQ', photo: photo != null);
    try {
      await db.commit([
        WriteOp.set('qa/$id', {
          'uid': me, 'name': cloud.username ?? '', 'exam': exam, 'subj': subj, 'text': m.text, 'img': photo != null,
          'at': const ServerTime(), 'ans': 0, 'ok': false, 'reports': 0, 'hidden': false,
        }),
        WriteOp.update('qaUser/$me', u),
        if (photo != null) WriteOp.set('qa/$id/img/0', {'b': photo, 'uid': me, 'at': const ServerTime(), 'exp': _now.add(QaRules.photoLife)}),
      ]);
    } on CloudError catch (e) {
      _user = null; // सर्वर का रूप अलग — अगली बार ताज़ा पढ़ें
      return (e.code == 'permission-denied' ? (await cloud.banKey() ?? _err(e)) : _err(e), 0);
    }
    _afterWrite(u);
    _cache.clear();
    notifyListeners();
    return null;
  }

  // ------------------------------------------------------------ जवाब
  Future<List<QaAnswer>> answers(String qid) async {
    try {
      final ds = await db.query(Q('qa/$qid/ans', where: [const Where('hidden', '==', false)], limit: 50));
      final b = blocked;
      final l = [for (final d in ds) if (!b.contains(d.id)) QaAnswer.from(d.id, d.data)];
      // सत्यापित पहले, फिर ज़्यादा वोट, फिर पुराने पहले
      l.sort((a, c) {
        final v = (c.ok ? 1 : 0).compareTo(a.ok ? 1 : 0);
        if (v != 0) return v;
        final w = c.votes.compareTo(a.votes);
        if (w != 0) return w;
        return (a.at ?? _now).compareTo(c.at ?? _now);
      });
      return l;
    } on CloudError {
      return const [];
    }
  }

  Future<(String, int)?> answer(QaQuestion q, String text) async {
    if (cloud.isMinor) return ('cl_minor', 0);
    if (!cloud.signedIn || me == null) return ('cl_not_signed', 0);
    final con = _consent();
    if (con != null) return (con, 0);
    if (!eligible) return ('qa_not_eligible', 0);
    final m = maskMessage(text);
    if (m.text.length < QaRules.answerMin) return ('qa_short', 0);
    if (m.text.length > QaRules.answerMax) return ('qa_long', 0);
    final ue = await ensureUser();
    if (ue != null) return (ue, 0);
    final why = counter!.canAnswer(_now);
    if (why != null) return why;
    final u = _bump('aN', 'lastA', qid: q.id);
    try {
      await db.commit([
        WriteOp.set('qa/${q.id}/ans/$me', {
          'uid': me, 'name': cloud.username ?? '', 'text': m.text, 'at': const ServerTime(), 'votes': 0, 'ok': false, 'byAsker': false, 'reports': 0, 'hidden': false,
        }),
        WriteOp.update('qa/${q.id}', {'ans': const Increment(1)}),
        WriteOp.update('qaUser/$me', u),
      ]);
    } on CloudError catch (e) {
      _user = null;
      return (e.code == 'permission-denied' ? (await cloud.banKey() ?? 'qa_answer_denied') : _err(e), 0);
    }
    _afterWrite(u);
    // सत्यापित होने पर सिक्के — बाद में जाँचेंगे
    final l = _local;
    _save({...l, 'pend': {...((l['pend'] as Map?) ?? const {}), q.id: _now.millisecondsSinceEpoch}});
    _cache.clear();
    notifyListeners();
    return null;
  }

  /// "सही है" (योग्य छात्र; अपना नहीं; एक बार)
  Future<String?> vote(QaQuestion q, QaAnswer a) async {
    if (!eligible) return 'qa_not_eligible';
    if (a.uid == me) return 'qa_own';
    if (voted.contains('${q.id}/${a.uid}')) return 'qa_voted';
    final ue = await ensureUser();
    if (ue != null) return ue;
    final next = qaAfterVote(votes: a.votes, ok: a.ok);
    try {
      await db.commit([
        WriteOp.update('qa/${q.id}/ans/${a.uid}', {'votes': const Increment(1), 'ok': next.ok}),
        WriteOp.set('qa/${q.id}/ans/${a.uid}/v/$me', {'at': const ServerTime()}),
        if (next.ok && !a.ok) WriteOp.update('qa/${q.id}', {'ok': true, 'okBy': a.uid}),
      ]);
    } on CloudError catch (e) {
      return e.code == 'permission-denied' ? 'qa_vote_failed' : _err(e);
    }
    _addTo('voted', '${q.id}/${a.uid}');
    return null;
  }

  /// पूछने वाला: "यही सही है"
  Future<String?> markCorrect(QaQuestion q, QaAnswer a) async {
    if (q.uid != me || a.uid == me) return 'qa_denied';
    try {
      await db.commit([
        WriteOp.update('qa/${q.id}/ans/${a.uid}', {'byAsker': true, 'ok': true}),
        WriteOp.update('qa/${q.id}', {'ok': true, 'okBy': a.uid}),
      ]);
      _cache.clear();
      return null;
    } on CloudError catch (e) {
      return _err(e);
    }
  }

  // ------------------------------------------------------------ शिकायत / रोकें
  static const reportReasons = ['abuse', 'personal', 'spam', 'wrong'];

  Future<String?> report({required QaQuestion q, QaAnswer? a, required String why}) async {
    final key = a == null ? q.id : '${q.id}/${a.uid}';
    if (reported.contains(key)) return 'qa_reported_already';
    final base = a == null ? 'qa/${q.id}' : 'qa/${q.id}/ans/${a.uid}';
    final next = qaAfterReport(a?.reports ?? q.reports);
    try {
      await db.commit([
        WriteOp.update(base, {'reports': const Increment(1), 'hidden': next.hidden}),
        WriteOp.set('$base/rep/$me', {'at': const ServerTime(), 'why': why}),
        // संचालन के लिए (console में): कौन-सा, किसका, क्या लिखा था
        WriteOp.set('reports/${db.newId()}', {
          'reporter': me, 'kind': a == null ? 'qa_q' : 'qa_a', 'target': a?.uid ?? q.uid, 'gid': q.id, 'mid': ?a?.uid,
          'text': '[$why] ${(a?.text ?? q.text).length > 480 ? (a?.text ?? q.text).substring(0, 480) : (a?.text ?? q.text)}', 'at': const ServerTime(),
        }),
      ]);
    } on CloudError catch (e) {
      return _err(e);
    }
    _addTo('rep', key);
    _cache.clear();
    return null;
  }

  /// इस छात्र के सवाल/जवाब मुझे न दिखें (DM वैसे भी नहीं हैं)
  Future<void> block(String uid) async {
    if (uid == me || uid == 'deleted') return;
    _addTo('bl', uid, keep: 300);
    try {
      if (await ensureUser() == null) await db.commit([WriteOp.update('qaUser/$me', {'bl': ArrayUnion([uid])})]);
    } on CloudError {/* फ़ोन में तो रुक ही गया */}
    notifyListeners();
  }

  /// फ़ोटो (छूने पर ही — ~150 KB)
  Future<Uint8List?> photo(String qid) async {
    try {
      final d = await db.get('qa/$qid/img/0');
      final b = d?['b'];
      return b is Uint8List ? b : (b is List ? Uint8List.fromList(b.cast<int>()) : null);
    } on CloudError {
      return null;
    }
  }

  // ------------------------------------------------------------ अपने जवाब सत्यापित? → सिक्के (दिन में सीमा)
  /// सिक्के मिले तो कुल संख्या
  Future<int> checkMyAnswers({bool force = false}) async {
    if (!cloud.signedIn || me == null) return 0;
    final l = _local;
    final last = (l['chk'] as num?)?.toInt();
    if (!force && last != null && _now.difference(DateTime.fromMillisecondsSinceEpoch(last)) < QaRules.myAnswersEvery) return 0;
    final pend = ((l['pend'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', (v as num).toInt()));
    var day = l['cday'] == st.today ? (l['cn'] as num? ?? 0).toInt() : 0;
    var got = 0;
    final keep = <String, int>{};
    for (final e in pend.entries) {
      if (_now.difference(DateTime.fromMillisecondsSinceEpoch(e.value)) > QaRules.myAnswersKeep) continue;
      try {
        final d = await db.get('qa/${e.key}/ans/$me');
        if (d == null) continue;
        if (d['ok'] == true) {
          if (day + QaRules.answerCoins <= QaRules.answerCoinsPerDay) {
            st.coins.earn('qa_ok', QaRules.answerCoins, ref: e.key);
            day += QaRules.answerCoins;
            got += QaRules.answerCoins;
          } else {
            keep[e.key] = e.value; // आज की सीमा पूरी — कल
          }
        } else {
          keep[e.key] = e.value;
        }
      } on CloudError {
        keep[e.key] = e.value;
      }
    }
    _save({..._local, 'pend': keep, 'chk': _now.millisecondsSinceEpoch, 'cday': st.today, 'cn': day});
    return got;
  }
}

/// खाता मिटाते समय (cloud_service.deleteAccount): मेरे सवाल/जवाब गुमनाम ("हटाया गया उपयोगकर्ता"), मेरी फ़ोटो मिटें, qaUser मिटे।
/// "सही है"/शिकायत के निशान (doc id = पुराना uid, अंदर सिर्फ़ समय) रह जाते हैं — उनके पीछे अब कोई खाता नहीं।
Future<void> deleteMyQaData(DocStore db, String uid) async {
  final mine = await db.query(Q('qa', where: [Where('uid', '==', uid)], limit: 500));
  for (final d in mine) {
    await db.commit([
      if (d.data['img'] == true) WriteOp.delete('qa/${d.id}/img/0'),
      WriteOp.update('qa/${d.id}', {'uid': 'deleted', 'name': '', 'img': false}),
    ]);
  }
  final u = await db.get('qaUser/$uid');
  for (final qid in (u?['aq'] as List? ?? const [])) {
    try {
      await db.commit([WriteOp.update('qa/$qid/ans/$uid', {'uid': 'deleted', 'name': ''})]);
    } on CloudError {/* जवाब नहीं मिला / पहले से गुमनाम */}
  }
  if (u != null) await db.commit([WriteOp.delete('qaUser/$uid')]);
}
