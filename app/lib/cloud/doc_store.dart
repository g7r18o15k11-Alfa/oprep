import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

/// Firestore का छोटा, बदला जा सकने वाला रूप — ऐप का domain-code (CloudService) इसी से बात करता है।
/// असली: FirebaseDocStore (firebase_store.dart)। टेस्ट/goldens: MemoryDocStore (नीचे; सुरक्षा-नियम नहीं जाँचता —
/// वे firebase/tests में emulator पर जाँचे जाते हैं)।

/// लिखते समय विशेष मान
sealed class FieldOp {
  const FieldOp();
}

/// सर्वर का समय (request.time) — नियम इसी से दर-सीमा जाँचते हैं
class ServerTime extends FieldOp {
  const ServerTime();
}

class ArrayUnion extends FieldOp {
  const ArrayUnion(this.values);
  final List<Object?> values;
}

class ArrayRemove extends FieldOp {
  const ArrayRemove(this.values);
  final List<Object?> values;
}

/// सर्वर पर जोड़ (FieldValue.increment) — एक साथ कई फ़ोन गिनती बढ़ाएँ तो भी सही (Coin Loot पॉट, सवाल-जवाब की गिनती)
class Increment extends FieldOp {
  const Increment(this.by);
  final int by;
}

class Where {
  const Where(this.field, this.op, this.value);
  final String field;
  final String op; // == > >= < <= array-contains
  final Object? value;
}

class Q {
  const Q(this.collection, {this.where = const [], this.orderBy, this.desc = false, this.limit, this.byId = false, this.after});
  final String collection;
  final List<Where> where;
  final String? orderBy;
  final bool desc;
  final int? limit;

  /// दस्तावेज़-id के क्रम में (पन्नों वाली सूची); [after] = पिछले पन्ने का आख़िरी id
  final bool byId;
  final String? after;
}

class Doc {
  const Doc(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
}

enum WriteKind { set, merge, update, delete }

class WriteOp {
  const WriteOp.set(this.path, Map<String, Object?> this.data) : kind = WriteKind.set;
  const WriteOp.merge(this.path, Map<String, Object?> this.data) : kind = WriteKind.merge;
  const WriteOp.update(this.path, Map<String, Object?> this.data) : kind = WriteKind.update;
  const WriteOp.delete(this.path)
      : kind = WriteKind.delete,
        data = null;
  final WriteKind kind;
  final String path;
  final Map<String, Object?>? data;
}

/// नियम ने मना किया / नेटवर्क नहीं — ऐप चुपचाप आगे चलता है
class CloudError implements Exception {
  const CloudError(this.code, [this.message, this.op]);
  final String code; // permission-denied | unavailable | not-found | requires-recent-login | cancelled | other
  final String? message;

  /// v0.3.7: कौन-सा काम/path विफल हुआ ("get duel/ab12…_cd34…", "commit set duel/…, set duel/…/p/…") — debug के लिए
  final String? op;
  CloudError withOp(String o) => CloudError(code, message, op ?? o);
  @override
  String toString() => 'CloudError($code${op == null ? '' : ' @ $op'}${message == null ? '' : ': $message'})';
}

/// path छोटा (uid/id के पहले 6 अक्षर) — debug-पंक्ति में पढ़ने लायक
String shortPath(String path) => [
      for (final x in path.split('/'))
        x.length > 14 ? x.split('_').map((y) => y.length > 8 ? '${y.substring(0, 6)}…' : y).join('_') : x,
    ].join('/');

/// batch का सार: "set duel/ab12…_cd34…, set duel/ab12…_cd34…/p/ab12…"
String describeOps(List<WriteOp> ops) => ops.map((o) => '${o.kind.name} ${shortPath(o.path)}').join(', ');

/// छात्र के लिए नहीं — हमारी जाँच के लिए छोटी पंक्ति: "live.send · get duel/… · permission-denied"
String cloudErrorDetail(String where, CloudError e) => [where, ?e.op, e.code].join(' · ');

/// CloudError → संदेश-key (v0.3.2)। नियम: अनुमति/नियम की ग़लती कभी "इंटरनेट नहीं" नहीं दिखती।
/// • unavailable / network / deadline-exceeded → 'cl_offline'
/// • permission-denied → 'cl_rules' ("सर्वर ने अनुमति नहीं दी — ऐप के नए नियम सर्वर पर लगने बाकी हैं")
/// • बाकी → 'cl_failed_code:<code>' (S.t इसे "… (<code>)" बनाता है)
String cloudErrorKey(CloudError e) => switch (e.code) {
      'unavailable' || 'network' || 'network-request-failed' || 'deadline-exceeded' => 'cl_offline',
      'permission-denied' => 'cl_rules',
      _ => 'cl_failed_code:${e.code}',
    };

/// debug-log में असली कारण (उपयोगकर्ता को सादा संदेश, यहाँ code + message)
void logCloudError(String where, Object e) {
  developer.log('$where: $e', name: 'oprep.cloud');
}

abstract class DocStore {
  Future<Map<String, dynamic>?> get(String path);
  Future<List<Doc>> query(Q q);
  Future<int> count(Q q);
  Stream<List<Doc>> watch(Q q);

  /// एक दस्तावेज़ का listener (null = नहीं है / मिट गया) — Coin Loot का कमरा
  Stream<Map<String, dynamic>?> watchDoc(String path);
  Future<void> commit(List<WriteOp> ops);
  String newId();
}

/// Google login (FirebaseAuth + google_sign_in)
abstract class AuthPort {
  String? get uid;
  String? get email;
  String? get displayName;
  Stream<String?> get changes;

  /// null = छात्र ने रद्द किया
  Future<String?> signInWithGoogle();
  Future<void> signOut();

  /// ताज़ा पहचान-token (पे-रिले इसे जाँचती है); login या नेट न हो तो null
  Future<String?> idToken();

  /// इस फ़ोन पर Google login कब हुआ (सर्वर का समय, ms); नई मुहर तक वही रहता है। पता न चले तो null
  Future<int?> loginAt();

  /// खाता मिटाने से पहले (Firebase "recent login" माँगता है)
  Future<bool> reauthenticate();
  Future<void> deleteUser();
}

// ------------------------------------------------------------ टेस्ट/goldens के लिए

class MemoryAuth implements AuthPort {
  MemoryAuth({this.nextUid = 'u_test', this.nextEmail = 'student@example.com', this.nextName = 'Student'});
  String nextUid, nextEmail, nextName;
  @override
  String? uid;
  @override
  String? email;
  @override
  String? displayName;
  bool deleted = false, cancel = false, reauthed = false;

  /// टेस्ट: अगले login का समय
  int nextLoginAt = 1000;
  int? _loginAt;
  final _c = StreamController<String?>.broadcast();
  @override
  Stream<String?> get changes => _c.stream;
  @override
  Future<String?> signInWithGoogle() async {
    if (cancel) return null;
    uid = nextUid;
    email = nextEmail;
    displayName = nextName;
    _loginAt = nextLoginAt;
    _c.add(uid);
    return uid;
  }

  @override
  Future<void> signOut() async {
    uid = null;
    _c.add(null);
  }

  @override
  Future<String?> idToken() async => uid == null ? null : 'token-$uid';
  @override
  Future<int?> loginAt() async => uid == null ? null : _loginAt ??= nextLoginAt;
  @override
  Future<bool> reauthenticate() async => reauthed = true;
  @override
  Future<void> deleteUser() async {
    deleted = true;
    uid = null;
    _c.add(null);
  }
}

class MemoryDocStore implements DocStore {
  MemoryDocStore({DateTime Function()? now}) : _now = now ?? DateTime.now;
  final DateTime Function() _now;
  final Map<String, Map<String, dynamic>> docs = {};
  final _changes = StreamController<void>.broadcast();
  int reads = 0, writes = 0, deletes = 0;
  var _id = 0;

  /// इस path पर लिखना मना (नियम-जैसी विफलता का अभ्यास)
  final Set<String> deny = {};

  /// v0.3.2 टेस्ट: इन path-शुरुआतों (ख़ाली = सब) पर पढ़ना/लिखना [failCode] वाली CloudError फेंके —
  /// 'permission-denied' (नियम न लगे) बनाम 'unavailable' (नेटवर्क) का अभ्यास
  String? failCode;
  final Set<String> failPaths = {};
  void _maybeFail(String path) {
    final c = failCode;
    if (c != null && (failPaths.isEmpty || failPaths.any(path.startsWith))) throw CloudError(c, null, path);
  }

  /// v0.3.7 (production जैसा): इन संग्रहों के *न मौजूद* दस्तावेज़ का get = permission-denied, क्योंकि उनके नियम
  /// `resource.data.a` पढ़ते हैं और न-मौजूद दस्तावेज़ पर resource null होता है (v0.3.6 का "सर्वर ने अनुमति नहीं दी")।
  final Set<String> denyMissingGet = {'duel', 'challenges'};

  @override
  String newId() => 'id${(_id++).toString().padLeft(5, '0')}${Random(_id).nextInt(999)}';

  @override
  Future<Map<String, dynamic>?> get(String path) async {
    _maybeFail(path);
    reads++;
    final d = docs[path];
    final parts = path.split('/');
    if (d == null && parts.length == 2 && denyMissingGet.contains(parts.first)) throw CloudError('permission-denied', null, 'get ${shortPath(path)}');
    return d == null ? null : Map.of(d);
  }

  bool _inCollection(String path, String col) {
    if (!path.startsWith('$col/')) return false;
    return !path.substring(col.length + 1).contains('/');
  }

  bool _match(Map<String, dynamic> d, Where w) {
    final v = w.field.split('.').fold<Object?>(d, (m, k) => m is Map ? m[k] : null);
    int cmp(Object? a, Object? b) {
      if (a is DateTime && b is DateTime) return a.compareTo(b);
      if (a is num && b is num) return a.compareTo(b);
      if (a is String && b is String) return a.compareTo(b);
      return 0;
    }

    return switch (w.op) {
      '==' => v == w.value,
      '>' => v != null && cmp(v, w.value) > 0,
      '>=' => v != null && cmp(v, w.value) >= 0,
      '<' => v != null && cmp(v, w.value) < 0,
      '<=' => v != null && cmp(v, w.value) <= 0,
      'array-contains' => v is List && v.contains(w.value),
      _ => false,
    };
  }

  List<Doc> _run(Q q) {
    var out = [
      for (final e in docs.entries)
        if (_inCollection(e.key, q.collection) && q.where.every((w) => _match(e.value, w))) Doc(e.key.split('/').last, Map.of(e.value)),
    ];
    if (q.orderBy != null) {
      out.sort((a, b) {
        final x = a.data[q.orderBy], y = b.data[q.orderBy];
        final c = (x is Comparable && y is Comparable) ? Comparable.compare(x, y) : 0;
        return q.desc ? -c : c;
      });
    }
    if (q.byId) {
      out.sort((a, b) => a.id.compareTo(b.id));
      if (q.after != null) out.removeWhere((d) => d.id.compareTo(q.after!) <= 0);
    }
    if (q.limit != null && out.length > q.limit!) out = out.sublist(0, q.limit!);
    return out;
  }

  @override
  Future<List<Doc>> query(Q q) async {
    _maybeFail(q.collection);
    final r = _run(q);
    reads += max(1, r.length);
    return r;
  }

  @override
  Future<int> count(Q q) async {
    reads += 1;
    return _run(Q(q.collection, where: q.where)).length;
  }

  /// listener: पहला रूप तुरंत, फिर हर लिखावट पर — बदलाव सुनना listen के साथ ही शुरू (कोई बदलाव छूटे नहीं)
  Stream<T> _live<T>(T Function() read) {
    late final StreamController<T> c;
    StreamSubscription<void>? sub;
    c = StreamController<T>(
      onListen: () {
        c.add(read());
        sub = _changes.stream.listen((_) => c.add(read()));
      },
      onCancel: () => sub?.cancel(),
    );
    return c.stream;
  }

  @override
  Stream<List<Doc>> watch(Q q) => _live(() => _run(q));

  @override
  Stream<Map<String, dynamic>?> watchDoc(String path) => _live(() {
        reads++;
        return docs[path] == null ? null : Map.of(docs[path]!);
      });

  Object? _resolve(Object? v, Object? old) => switch (v) {
        ServerTime() => _now(),
        ArrayUnion(:final values) => [...(old is List ? old : const []), ...values.where((x) => !(old is List && old.contains(x)))],
        ArrayRemove(:final values) => [...(old is List ? old : const [])]..removeWhere(values.contains),
        Increment(:final by) => (old is num ? old.toInt() : 0) + by,
        _ => v,
      };

  @override
  Future<void> commit(List<WriteOp> ops) async {
    for (final o in ops) {
      _maybeFail(o.path);
    }
    for (final o in ops) {
      if (deny.contains(o.path)) throw CloudError('permission-denied', null, 'commit ${describeOps(ops)}');
    }
    for (final o in ops) {
      switch (o.kind) {
        case WriteKind.delete:
          deletes++;
          docs.remove(o.path);
        case WriteKind.set:
          writes++;
          docs[o.path] = {for (final e in o.data!.entries) e.key: _resolve(e.value, null)};
        case WriteKind.merge:
        case WriteKind.update:
          writes++;
          final cur = docs[o.path];
          if (cur == null && o.kind == WriteKind.update) throw const CloudError('not-found');
          final m = Map<String, dynamic>.of(cur ?? {});
          for (final e in o.data!.entries) {
            m[e.key] = _resolve(e.value, m[e.key]);
          }
          docs[o.path] = m;
      }
    }
    _changes.add(null);
  }
}
