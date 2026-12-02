import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'doc_store.dart';

/// असली Firestore (asia-south1, मुंबई) — DocStore का adapter। Analytics/Crashlytics नहीं जोड़े गए (निजता नीति)।
class FirebaseDocStore implements DocStore {
  FirebaseDocStore([FirebaseFirestore? db]) : db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;

  static Object? _out(Object? v) => switch (v) {
        ServerTime() => FieldValue.serverTimestamp(),
        ArrayUnion(:final values) => FieldValue.arrayUnion(values),
        ArrayRemove(:final values) => FieldValue.arrayRemove(values),
        Increment(:final by) => FieldValue.increment(by),
        DateTime() => Timestamp.fromDate(v),
        // सवाल-जवाब की फ़ोटो (JPEG bytes) — Firestore का bytes प्रकार
        Uint8List() => Blob(v),
        Map() => {for (final e in v.entries) '${e.key}': _out(e.value)},
        _ => v,
      };

  static Object? _in(Object? v) => switch (v) {
        Timestamp() => v.toDate(),
        Blob() => v.bytes,
        Map() => {for (final e in v.entries) '${e.key}': _in(e.value)},
        List() => [for (final x in v) _in(x)],
        _ => v,
      };

  static Map<String, dynamic> _map(Map<String, dynamic>? d) => {for (final e in (d ?? const {}).entries) e.key: _in(e.value)};

  static CloudError _err(Object e, [String? op]) {
    if (e is CloudError) return op == null ? e : e.withOp(op);
    if (e is FirebaseException) {
      return CloudError(switch (e.code) {
        'permission-denied' => 'permission-denied',
        'unavailable' || 'deadline-exceeded' => 'unavailable',
        'not-found' => 'not-found',
        'requires-recent-login' => 'requires-recent-login',
        _ => e.code,
      }, e.message, op);
    }
    return CloudError('other', '$e', op);
  }

  Query<Map<String, dynamic>> _q(Q q) {
    Query<Map<String, dynamic>> r = db.collection(q.collection);
    for (final w in q.where) {
      final v = _out(w.value);
      r = switch (w.op) {
        '==' => r.where(w.field, isEqualTo: v),
        '>' => r.where(w.field, isGreaterThan: v),
        '>=' => r.where(w.field, isGreaterThanOrEqualTo: v),
        '<' => r.where(w.field, isLessThan: v),
        '<=' => r.where(w.field, isLessThanOrEqualTo: v),
        'array-contains' => r.where(w.field, arrayContains: v),
        _ => r,
      };
    }
    if (q.orderBy != null) r = r.orderBy(q.orderBy!, descending: q.desc);
    if (q.limit != null) r = r.limit(q.limit!);
    return r;
  }

  @override
  String newId() => db.collection('_').doc().id;

  @override
  Future<Map<String, dynamic>?> get(String path) async {
    try {
      final s = await db.doc(path).get();
      return s.exists ? _map(s.data()) : null;
    } catch (e) {
      throw _err(e, 'get ${shortPath(path)}');
    }
  }

  @override
  Future<List<Doc>> query(Q q) async {
    try {
      final s = await _q(q).get();
      return [for (final d in s.docs) Doc(d.id, _map(d.data()))];
    } catch (e) {
      throw _err(e, 'query ${shortPath(q.collection)}${q.where.isEmpty ? '' : ' where ${q.where.map((w) => '${w.field}${w.op}').join(',')}'}');
    }
  }

  @override
  Future<int> count(Q q) async {
    try {
      final s = await _q(Q(q.collection, where: q.where)).count().get();
      return s.count ?? 0;
    } catch (e) {
      throw _err(e, 'count ${shortPath(q.collection)}');
    }
  }

  @override
  Stream<Map<String, dynamic>?> watchDoc(String path) =>
      db.doc(path).snapshots().map((s) => s.exists ? _map(s.data()) : null).handleError((Object e) => throw _err(e, 'listen ${shortPath(path)}'));

  @override
  Stream<List<Doc>> watch(Q q) =>
      _q(q).snapshots().map((s) => [for (final d in s.docs) Doc(d.id, _map(d.data()))]).handleError((Object e) => throw _err(e, 'listen ${shortPath(q.collection)}'));

  @override
  Future<void> commit(List<WriteOp> ops) async {
    try {
      final b = db.batch();
      for (final o in ops) {
        final ref = db.doc(o.path);
        final data = o.data == null ? null : {for (final e in o.data!.entries) e.key: _out(e.value)};
        switch (o.kind) {
          case WriteKind.set:
            b.set(ref, data!);
          case WriteKind.merge:
            b.set(ref, data!, SetOptions(merge: true));
          case WriteKind.update:
            b.update(ref, data!);
          case WriteKind.delete:
            b.delete(ref);
        }
      }
      await b.commit();
    } catch (e) {
      throw _err(e, 'commit ${describeOps(ops)}');
    }
  }
}

/// Google login → Firebase Auth. google_sign_in 7 (Credential Manager); idToken के लिए web client id।
class FirebaseAuthPort implements AuthPort {
  FirebaseAuthPort({required this.serverClientId});

  /// google-services.json का client_type 3 (web) OAuth client
  final String serverClientId;
  bool _init = false;

  FirebaseAuth get _a => FirebaseAuth.instance;

  Future<void> _ensure() async {
    if (_init) return;
    await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
    _init = true;
  }

  @override
  String? get uid => _a.currentUser?.uid;
  @override
  String? get email => _a.currentUser?.email;
  @override
  String? get displayName => _a.currentUser?.displayName;
  @override
  Stream<String?> get changes => _a.authStateChanges().map((u) => u?.uid);

  Future<OAuthCredential?> _credential() async {
    await _ensure();
    try {
      final acc = await GoogleSignIn.instance.authenticate();
      final tok = acc.authentication.idToken;
      if (tok == null) throw const CloudError('other', 'no idToken');
      return GoogleAuthProvider.credential(idToken: tok);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw CloudError('other', e.description);
    }
  }

  @override
  Future<String?> signInWithGoogle() async {
    final c = await _credential();
    if (c == null) return null;
    try {
      final r = await _a.signInWithCredential(c);
      return r.user?.uid;
    } on FirebaseAuthException catch (e) {
      throw CloudError(e.code, e.message);
    }
  }

  @override
  Future<void> signOut() async {
    await _a.signOut();
    try {
      await _ensure();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  @override
  Future<bool> reauthenticate() async {
    final c = await _credential();
    if (c == null || _a.currentUser == null) return false;
    try {
      await _a.currentUser!.reauthenticateWithCredential(c);
      return true;
    } on FirebaseAuthException catch (e) {
      throw CloudError(e.code, e.message);
    }
  }

  @override
  Future<void> deleteUser() async {
    try {
      await _a.currentUser?.delete();
      try {
        await GoogleSignIn.instance.disconnect();
      } catch (_) {}
    } on FirebaseAuthException catch (e) {
      throw CloudError(e.code == 'requires-recent-login' ? 'requires-recent-login' : e.code, e.message);
    }
  }
}
