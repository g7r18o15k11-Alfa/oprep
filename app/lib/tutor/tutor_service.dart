// शिक्षक का ग्रुप (चरण 1): ग्रुप, न्योता, काम, नतीजे। अनुमति, सीट, 18+ और "एक काम एक बार" के ताले सर्वर के नियमों में हैं
// (firebase/firestore.rules, "tutors" वाला भाग); यहाँ की जाँच केवल साफ़ संदेश के लिए है।
import 'dart:async';
import 'dart:math';

import '../cloud/cloud_service.dart';
import '../cloud/doc_store.dart';
import '../cloud/sync_logic.dart' show makeGroupCode, maskMessage;
import '../content/models.dart';
import '../core/premium.dart' show proAccount;
import '../core/app_state.dart';
import '../core/safe_notifier.dart';
import '../screens/launchers.dart';
import '../screens/test_runner.dart';
import 'package:flutter/foundation.dart';

/// स्विच: निदेशक की हाँ और Firestore नियम लगने तक बंद। बंद = ऐप में कोई पट्टी नहीं।
/// परख: flutter run --dart-define=TUTOR=true
const tutorOn = bool.fromEnvironment('TUTOR');

/// सर्वर की दी अनुमति (परख या पैक); फ़ोन इसे लिख नहीं सकता
class TutorPlan {
  const TutorPlan({required this.cap, required this.until, this.used = 0, this.stop = false});
  final int cap, used;
  final DateTime until;
  final bool stop;
  bool activeAt(DateTime now) => !stop && until.isAfter(now);
  int daysLeft(DateTime now) => max(0, (until.difference(now).inMinutes / 1440).ceil());
}

class Batch {
  const Batch({required this.id, required this.owner, required this.tname, required this.name, required this.exam, required this.code, this.open = true, this.say = 'all', this.ban = const []});
  final String id, owner, tname, name, exam, code;

  /// चैट में कौन लिखे: 'all' या 'owner' (केवल शिक्षक)
  final String say;
  final bool open;
  final List<String> ban;
  static Batch from(String id, Map<String, dynamic> d) => Batch(
        id: id,
        owner: '${d['owner'] ?? ''}',
        tname: '${d['tname'] ?? ''}',
        name: '${d['name'] ?? ''}',
        exam: '${d['exam'] ?? ''}',
        code: '${d['code'] ?? ''}',
        open: d['open'] != false,
        say: d['say'] == 'owner' ? 'owner' : 'all',
        ban: [for (final x in (d['ban'] as List? ?? const [])) '$x'],
      );
}

class TutorTask {
  const TutorTask({required this.id, required this.kind, required this.title, required this.exam, required this.ref, required this.n, required this.due, this.at});
  final String id, kind, title, exam, ref;
  final int n;
  final DateTime due;
  final DateTime? at;
  static TutorTask? from(String id, Map<String, dynamic> d) {
    final due = d['due'];
    if (due is! DateTime || d['n'] is! num) return null;
    return TutorTask(id: id, kind: '${d['kind']}', title: '${d['title']}', exam: '${d['exam']}', ref: '${d['ref']}', n: (d['n'] as num).toInt(), due: due, at: d['at'] as DateTime?);
  }
}

/// एक बच्चे का एक काम का नतीजा: सही, कुल, सेकंड, ग़लत या छूटे प्रश्नों की पहचान
class TaskResult {
  const TaskResult({required this.s, required this.n, required this.sec, this.w = const [], this.at});
  final int s, n, sec;
  final List<String> w;
  final DateTime? at;
  int get pct => n == 0 ? 0 : (s * 100 / n).round();
  static TaskResult? from(Object? d) => d is! Map || d['s'] is! num || d['n'] is! num
      ? null
      : TaskResult(
          s: (d['s'] as num).toInt(),
          n: (d['n'] as num).toInt(),
          sec: (d['sec'] as num? ?? 0).toInt(),
          w: [for (final x in (d['w'] as List? ?? const [])) '$x'],
          at: d['at'] is DateTime ? d['at'] as DateTime : null,
        );
}

class Kid {
  const Kid({required this.uid, required this.name, this.r = const {}});
  final String uid, name;
  final Map<String, TaskResult> r;
  static Kid from(String uid, Map<String, dynamic> d) => Kid(uid: uid, name: '${d['name'] ?? ''}', r: {
        for (final e in ((d['r'] as Map?) ?? const {}).entries)
          if (TaskResult.from(e.value) case final TaskResult x) '${e.key}': x,
      });

  /// [tasks] में से किए कामों का औसत; कोई न किया हो तो null
  int? avg(Iterable<TutorTask> tasks) {
    final l = [for (final t in tasks) ?r[t.id]?.pct];
    return l.isEmpty ? null : (l.reduce((a, b) => a + b) / l.length).round();
  }
}

/// शिक्षक के पन्ने का सारा डेटा
class BatchView {
  const BatchView(this.b, this.tasks, this.kids);
  final Batch b;
  final List<TutorTask> tasks;
  final List<Kid> kids;
  List<Kid> done(TutorTask t) => [for (final k in kids) if (k.r.containsKey(t.id)) k];
  List<Kid> left(TutorTask t) => [for (final k in kids) if (!k.r.containsKey(t.id)) k];
  int? avg(TutorTask t) {
    final l = [for (final k in done(t)) k.r[t.id]!.pct];
    return l.isEmpty ? null : (l.reduce((a, b) => a + b) / l.length).round();
  }

  /// सबसे ज़्यादा ग़लत हुए प्रश्न: (प्रश्न id, कितनों से), ज़्यादा पहले
  List<(String, int)> worst(TutorTask t, {int top = 5}) {
    final c = <String, int>{};
    for (final k in done(t)) {
      for (final q in k.r[t.id]!.w) {
        c[q] = (c[q] ?? 0) + 1;
      }
    }
    final l = [for (final e in c.entries) (e.key, e.value)]..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
    return l.take(top).toList();
  }
}

/// हर फ़ोन पर वही [n] प्रश्न: क्रम काम और प्रश्न की पहचान से बनता है, इसलिए बैंक में कुछ प्रश्न जुड़ें तो भी लगभग वही सेट
List<Question> pickForTask(String tid, List<Question> pool, int n) {
  int h(String s) {
    var x = 0x811c9dc5;
    for (final c in s.codeUnits) {
      x = ((x ^ c) * 0x01000193) & 0xffffffff;
    }
    return x;
  }

  final l = [for (final q in pool) (h('$tid|${q.id}'), q)]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.id.compareTo(b.$2.id));
  return [for (final e in l.take(n)) e.$2];
}

final _inst = Expando<TutorService>();

class TutorService extends ChangeNotifier with SafeNotifier {
  TutorService._(this.cloud) {
    onTutorRun = (st, spec, qs, answers, sec) => unawaited(of(st.cloud).finished(spec, qs, answers, sec));
  }
  static TutorService of(CloudService c) => _inst[c] ??= TutorService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  DocStore? get _db => cloud.store;
  String get _me => cloud.uid ?? '';

  /// null = अभी पता नहीं या अनुमति नहीं
  TutorPlan? plan;
  List<Batch> mine = const [], joined = const [];
  bool loaded = false;
  String? error;

  bool get canTeach => plan?.activeAt(st.now) ?? false;

  Future<T?> _try<T>(Future<T> Function() f) async {
    try {
      error = null;
      return await f();
    } on CloudError catch (e) {
      logCloudError('tutor', e);
      error = e.code == 'permission-denied' ? 'denied' : 'offline';
    } catch (e) {
      logCloudError('tutor', e);
      error = 'offline';
    }
    return null;
  }

  Future<void> load() async {
    if (!cloud.social) return;
    await _try(() async {
      final p = await _db!.get('tutors/${proAccount(_me)}');
      final seats = p == null ? null : await _db!.get('tutorSeats/${proAccount(_me)}');
      plan = p == null || p['until'] is! DateTime
          ? null
          : TutorPlan(cap: (p['cap'] as num? ?? 0).toInt(), until: p['until'] as DateTime, used: (seats?['n'] as num? ?? 0).toInt(), stop: p['stop'] == true);
      mine = [for (final d in await _db!.query(Q('batches', where: [Where('owner', '==', _me)], limit: 30))) Batch.from(d.id, d.data)];
      final meta = await _db!.get('users/$_me/private/meta');
      final out = <Batch>[];
      for (final id in (meta?['batches'] as List? ?? const [])) {
        // हटाए गए ग्रुप का पढ़ना नियम मना करता है: वह चुपचाप सूची से बाहर, बाकी ग्रुप दिखते रहें
        try {
          final d = await _db!.get('batches/$id');
          if (d != null && await _db!.get('batches/$id/members/$_me') != null) out.add(Batch.from('$id', d));
        } on CloudError catch (e) {
          if (e.code != 'permission-denied') rethrow;
        }
      }
      joined = out;
      loaded = true;
    });
    if (loaded) await flush();
    notifyListeners();
  }

  // ------------------------------------------------------------ शिक्षक

  /// null = बना ([mine] में सबसे आगे); वरना [TutorText] की key
  Future<String?> create(String name, String tname, String exam) async {
    final n = name.trim(), t = tname.trim();
    if (n.isEmpty || n.length > 40 || t.isEmpty || t.length > 40) return 'e_name';
    if (maskMessage(n).phone || maskMessage(t).phone) return 'e_contact';
    if (RegExp('alfa|oprep|अल्फ़ा|अल्फा').hasMatch(t.toLowerCase())) return 'e_brand';
    if (!canTeach) return 'e_plan';
    final bid = _db!.newId(), code = makeGroupCode(Random.secure());
    final ok = await _try(() async {
      final seats = await _db!.get('tutorSeats/${proAccount(_me)}');
      await _db!.commit([
        if (seats == null) WriteOp.set('tutorSeats/${proAccount(_me)}', {'own': _me, 'n': 0, 'ever': <String>[], 'last': <String>[]}),
        WriteOp.set('batches/$bid', {'owner': _me, 'tname': t, 'name': n, 'exam': exam, 'code': code, 'open': true, 'ban': <String>[], 'createdAt': const ServerTime()}),
        WriteOp.set('batchCodes/$code', {'bid': bid, 'owner': _me, 'name': n, 'tname': t, 'exam': exam}),
      ]);
      return true;
    });
    if (ok != true) return 'e_$error';
    mine = [Batch(id: bid, owner: _me, tname: t, name: n, exam: exam, code: code), ...mine];
    notifyListeners();
    return null;
  }

  Future<BatchView?> view(Batch b) => _try(() async {
        final t = await _db!.query(Q('batches/${b.id}/tasks', orderBy: 'at', desc: true, limit: 60));
        final k = await _db!.query(Q('batches/${b.id}/members', limit: 100));
        return BatchView(b, [for (final d in t) ?TutorTask.from(d.id, d.data)], [for (final d in k) Kid.from(d.id, d.data)]..sort((a, b) => a.name.compareTo(b.name)));
      });

  /// आख़िरी तारीख़ पैक के अंत से आगे नहीं जाती (नियम भी यही जाँचता है)
  DateTime dueFor(int days) {
    final n = st.now, d = DateTime(n.year, n.month, n.day + days, 23, 59);
    final u = plan?.until;
    return u != null && u.isBefore(d) ? u : d;
  }

  Future<String?> assign(Batch b, {required String kind, required String title, required String ref, required int n, required DateTime due}) async {
    if (!canTeach) return 'e_plan';
    final ok = await _try(() async {
      await _db!.commit([
        WriteOp.set('batches/${b.id}/tasks/${_db!.newId()}', {
          'kind': kind, 'title': title.length > 100 ? title.substring(0, 100) : title, 'exam': b.exam, 'ref': ref, 'n': n, 'due': due, 'at': const ServerTime(), //
        }),
      ]);
      return true;
    });
    return ok == true ? null : 'e_$error';
  }

  Future<String?> dropTask(Batch b, TutorTask t) async => await _try(() async {
            await _db!.commit([WriteOp.delete('batches/${b.id}/tasks/${t.id}')]);
            return true;
          }) ==
          true
      ? null
      : 'e_$error';

  /// नए बच्चों का दरवाज़ा
  Future<String?> setOpen(Batch b, bool v) => _set(b, {'open': v});

  /// चैट में बच्चे भी लिखें या केवल शिक्षक
  Future<String?> setSay(Batch b, bool all) => _set(b, {'say': all ? 'all' : 'owner'});

  Future<String?> _set(Batch b, Map<String, Object?> d) async {
    final ok = await _try(() async {
      await _db!.commit([WriteOp.update('batches/${b.id}', d)]);
      return true;
    });
    await load();
    return ok == true ? null : 'e_$error';
  }

  List<WriteOp> _out(Batch b, String uid) => [
        WriteOp.delete('batches/${b.id}/members/$uid'),
        WriteOp.update('tutorSeats/${proAccount(b.owner)}', {'n': const Increment(-1), 'last': [b.id, uid]}),
      ];

  /// हटाया बच्चा उसी कोड से वापस नहीं आ सकता
  Future<String?> removeKid(Batch b, String uid) async {
    final ok = await _try(() async {
      await _db!.commit([WriteOp.update('batches/${b.id}', {'ban': ArrayUnion([uid])}), ..._out(b, uid)]);
      return true;
    });
    return ok == true ? null : 'e_$error';
  }

  // ------------------------------------------------------------ छात्र

  /// कोड से ग्रुप का नाम (जुड़ने से पहले दिखाने को); null = कोड नहीं मिला
  Future<Batch?> peek(String raw) async {
    final code = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      error = null;
      return null;
    }
    final d = await _try(() => _db!.get('batchCodes/$code'));
    return d == null ? null : Batch(id: '${d['bid']}', owner: '${d['owner']}', tname: '${d['tname']}', name: '${d['name']}', exam: '${d['exam']}', code: code);
  }

  Future<String?> join(Batch b, String name) async {
    final n = name.trim();
    if (n.isEmpty || n.length > 40) return 'e_name';
    if (maskMessage(n).phone) return 'e_contact';
    if (cloud.isMinor) return 'e_minor';
    if (b.owner == _me) return 'e_own';
    if (joined.any((x) => x.id == b.id)) return 'e_already';
    // PRO की असली जाँच सर्वर का नियम करता है; यहाँ पहले पढ़ते हैं ताकि "सीट भरी" जैसा ग़लत कारण न दिखे
    final pro = await _try<bool>(() async {
      final u = (await _db!.get('proUsers/${proAccount(_me)}'))?['until'];
      return u is DateTime && u.isAfter(st.now);
    });
    if (pro != true) return pro == null ? 'e_$error' : 'e_pro';
    final ok = await _try(() async {
      await _db!.commit([
        WriteOp.set('batches/${b.id}/members/$_me', {'name': n, 'ok': true, 'code': b.code, 'at': const ServerTime(), 'r': <String, Object?>{}}),
        WriteOp.update('tutorSeats/${proAccount(b.owner)}', {'n': const Increment(1), 'ever': ArrayUnion([_me]), 'last': [b.id, _me]}),
      ]);
      await _db!.commit([WriteOp.merge('users/$_me/private/meta', {'batches': ArrayUnion([b.id]), 'tutorChats': ArrayUnion([b.id])})]);
      return true;
    });
    final e = error;
    if (ok == true) await load();
    return ok == true ? null : (e == 'denied' ? 'e_full' : 'e_$e');
  }

  Future<String?> leave(Batch b) async {
    final ok = await _try(() async {
      await _db!.commit(_out(b, _me));
      await _db!.commit([WriteOp.merge('users/$_me/private/meta', {'batches': ArrayRemove([b.id])})]);
      return true;
    });
    if (ok == true) await load();
    return ok == true ? null : 'e_$error';
  }

  /// मेरे काम और मेरा नतीजा (न पहुँचा नतीजा भी, ताकि काम दोबारा न खुले)
  Future<(List<TutorTask>, Kid)?> myWork(Batch b) => _try(() async {
        final t = await _db!.query(Q('batches/${b.id}/tasks', orderBy: 'at', desc: true, limit: 60));
        final me = Kid.from(_me, await _db!.get('batches/${b.id}/members/$_me') ?? const {});
        final wait = {
          for (final e in _wait.entries)
            if (e.value is Map && (e.value as Map)['b'] == b.id && (e.value as Map)['u'] == _me) e.key: ?TaskResult.from(e.value),
        };
        return ([for (final d in t) ?TutorTask.from(d.id, d.data)], Kid(uid: me.uid, name: me.name, r: {...wait, ...me.r}));
      });

  /// काम खोलने का टेस्ट: परीक्षा जैसा, सही उत्तर जमा करने के बाद। null = इस फ़ोन में इतने प्रश्न नहीं (पुराना ऐप)
  Future<TestSpec?> spec(Batch b, TutorTask t) async {
    if (!st.examAvailable(t.exam)) return null;
    final m = await st.repo.manifest(t.exam);
    TestSpec make(TestSpec? x, List<Question> qs) =>
        TestSpec(kind: tutorKind, exam: t.exam, title: t.title, questions: qs, examMode: true, durationSec: x?.durationSec, perCorrect: x?.perCorrect ?? 1, perWrong: x?.perWrong ?? 0, markingNote: x?.markingNote, ref: '${b.id}/${t.id}');
    if (t.kind == 'mock') {
      final meta = [for (final x in await st.repo.mocks(t.exam)) if (x.id == t.ref) x].firstOrNull;
      final x = meta == null ? null : await Launch.mock(st, t.exam, meta);
      return x == null || x.questions.length != t.n ? null : make(x, x.questions);
    }
    final topic = m.topicById[t.ref];
    if (topic == null) return null;
    final qs = pickForTask(t.id, await st.repo.topicQuestions(t.exam, topic), t.n);
    return qs.length < t.n ? null : make(null, qs);
  }

  /// शिक्षक के नतीजे वाले पन्ने पर प्रश्न का पाठ
  Future<Map<String, Question>> questionsOf(TutorTask t) async {
    try {
      if (!st.examAvailable(t.exam)) return const {};
      final m = await st.repo.manifest(t.exam), topic = m.topicById[t.ref];
      final l = t.kind == 'mock' ? (await st.repo.mock(t.exam, t.ref))?.questions : topic == null ? null : await st.repo.topicQuestions(t.exam, topic);
      return {for (final q in l ?? const <Question>[]) q.id: q};
    } catch (e) {
      logCloudError('tutor.q', e);
      return const {};
    }
  }

  // ------------------------------------------------------------ नतीजा भेजना (नेट न हो तो फ़ोन में रुका रहे)

  static const waitKey = 'tutor_wait_v1';
  Map<String, dynamic> get _wait => st.store.read(waitKey) ?? {};

  Future<void> finished(TestSpec spec, List<Question> qs, Map<int, int> answers, int sec) async {
    final p = (spec.ref ?? '').split('/');
    if (p.length != 2) return;
    final w = _wait;
    if (w.containsKey(p[1])) return;
    final bad = [for (var i = 0; i < qs.length; i++) if (answers[i] != qs[i].answer) qs[i].id];
    w[p[1]] = {'b': p[0], 'u': _me, 's': qs.length - bad.length, 'n': qs.length, 'sec': sec.clamp(0, 86400), 'w': bad};
    st.store.write(waitKey, w);
    await flush();
    notifyListeners();
  }

  /// इस ग्रुप का कोई नतीजा अभी फ़ोन में रुका है?
  bool waiting(String bid) => _wait.values.any((v) => v is Map && v['b'] == bid && v['u'] == _me);

  bool _flushing = false;
  Future<void> flush() async {
    if (_flushing || !cloud.signedIn) return;
    _flushing = true;
    try {
      for (final e in _wait.entries.toList()) {
        final v = e.value;
        if (v is! Map || v['u'] != _me) continue;
        final path = 'batches/${v['b']}/members/$_me';
        var gone = false;
        await _try(() async {
          final me = await _db!.get(path);
          final r = me?['r'];
          // ग्रुप छोड़ चुका, या नतीजा पहले पहुँच चुका
          if (me == null || (r is Map && r.containsKey(e.key))) {
            gone = true;
            return;
          }
          await _db!.commit([
            WriteOp.update(path, {'r': {...?r as Map?, e.key: {'s': v['s'], 'n': v['n'], 'sec': v['sec'], 'w': v['w'], 'at': const ServerTime()}}, 'last': e.key}),
          ]);
          gone = true;
        });
        // नियम ने मना किया (काम हट चुका): बार-बार न भेजें
        if (gone || error == 'denied') st.store.write(waitKey, _wait..remove(e.key));
      }
    } finally {
      _flushing = false;
    }
  }

  // ------------------------------------------------------------ खाता मिटाना

  /// पैक ख़त्म हो तो शिक्षक सदस्य-सूची नहीं पढ़ सकता (रिपोर्ट पैसे पर है); तब सीट की गिनती वाली पहचानों से, नतीजे देखे बिना
  static Future<List<String>> _memberIds(DocStore db, String bid, String me) async {
    try {
      return [for (final k in await db.query(Q('batches/$bid/members', limit: 100))) k.id];
    } on CloudError catch (e) {
      if (e.code != 'permission-denied') rethrow;
      return [for (final x in ((await db.get('tutorSeats/${proAccount(me)}'))?['ever'] as List? ?? const [])) '$x'];
    }
  }

  /// शिक्षक: अपने ग्रुप, काम, सदस्यों के नतीजे; छात्र: हर ग्रुप से अपना नाम और नतीजे
  static Future<void> deleteMine(DocStore db, String me) async {
    for (final b in await db.query(Q('batches', where: [Where('owner', '==', me)], limit: 50))) {
      final x = Batch.from(b.id, b.data);
      for (final k in await _memberIds(db, b.id, me)) {
        try {
          await db.commit([
            WriteOp.delete('batches/${b.id}/members/$k'),
            WriteOp.update('tutorSeats/${proAccount(me)}', {'n': const Increment(-1), 'last': [b.id, k]}),
          ]);
        } on CloudError catch (e) {
          if (e.code != 'permission-denied') rethrow; // इस ग्रुप में नहीं, या अभी-अभी ख़ुद निकल गया
        }
      }
      while (true) {
        final l = await db.query(Q('batches/${b.id}/messages', limit: 400));
        if (l.isEmpty) break;
        await db.commit([for (final m in l) WriteOp.delete('batches/${b.id}/messages/${m.id}')]);
      }
      await db.commit([
        WriteOp.delete('batches/${b.id}/clock/$me'),
        for (final t in await db.query(Q('batches/${b.id}/tasks', limit: 400))) WriteOp.delete('batches/${b.id}/tasks/${t.id}'),
        WriteOp.delete('batchCodes/${x.code}'),
      ]);
      await db.commit([WriteOp.delete('batches/${b.id}')]);
    }
    final meta = await db.get('users/$me/private/meta');
    // जिन ग्रुप में कभी जुड़ा (छोड़े हुए भी): मेरे संदेशों से नाम हटे, बातचीत बाकी के लिए बनी रहे
    for (final id in (meta?['tutorChats'] as List? ?? const [])) {
      while (true) {
        final l = await db.query(Q('batches/$id/messages', where: [Where('uid', '==', me)], limit: 400));
        if (l.isEmpty) break;
        await db.commit([for (final m in l) WriteOp.update('batches/$id/messages/${m.id}', {'uid': 'deleted', 'name': ''})]);
      }
      await db.commit([WriteOp.delete('batches/$id/clock/$me')]);
    }
    for (final id in (meta?['batches'] as List? ?? const [])) {
      try {
        final b = await db.get('batches/$id');
        if (b == null || await db.get('batches/$id/members/$me') == null) continue;
        await db.commit([
          WriteOp.delete('batches/$id/members/$me'),
          WriteOp.update('tutorSeats/${proAccount('${b['owner']}')}', {'n': const Increment(-1), 'last': ['$id', me]}),
        ]);
      } on CloudError catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }
  }
}
