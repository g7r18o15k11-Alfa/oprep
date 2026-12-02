// v0.3.3 ऐप बंद हो तब भी सूचना (FCM)। ऐप सिर्फ़ अपना token users/{uid}/private/push में रखता है (वहाँ सिर्फ़ ख़ुद पढ़/लिख
// सकता है — मौजूदा नियम); भेजने का काम Cloud Functions (firebase/functions, Blaze के बाद deploy) करते हैं।
// Functions न हों तो कुछ नहीं बिगड़ता: ऐप खुला/पीछे ज़िंदा रहने पर notify_service.dart की सूचनाएँ चलती रहती हैं।
// निजता: token सिर्फ़ login के बाद बनता है (manifest: firebase_messaging_auto_init_enabled = false), logout/खाता
// मिटाने पर doc से हटता है और फ़ोन पर भी मिटता है। कोई analytics/विज्ञापन नहीं।
import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'doc_store.dart';
import 'notify_service.dart';

/// FCM (असली) — टेस्ट में null (कुछ नहीं करता)
abstract class PushPort {
  Future<String?> token();
  Stream<String> get onRefresh;
  Future<void> deleteToken();
}

// getToken/onTokenRefresh/deleteToken: firebase-admin का messaging().send({token}) इन्हीं registration tokens से भेजता है
// (नया register()/FID रास्ता अभी Functions के लिए नहीं) — इसलिए जान-बूझकर यही।
// ignore_for_file: deprecated_member_use
class FirebasePushPort implements PushPort {
  @override
  Future<String?> token() => FirebaseMessaging.instance.getToken();
  @override
  Stream<String> get onRefresh => FirebaseMessaging.instance.onTokenRefresh;
  @override
  Future<void> deleteToken() => FirebaseMessaging.instance.deleteToken();
}

class PushService {
  PushService._();
  static final instance = PushService._();

  /// main.dart असली Firebase होने पर FirebasePushPort देता है; टेस्ट/ऑफ़लाइन में null
  PushPort? port;
  DocStore? _db;
  String? _uid, _token, _lang;
  StreamSubscription<String>? _sub;

  static String path(String uid) => 'users/$uid/private/push';

  /// login के बाद / ऐप खुलने पर: token लिखें (भाषा और बंद प्रकारों के साथ — Functions उसी भाषा में भेजें)
  Future<void> register(DocStore db, String uid, {required String lang, required List<String> off}) async {
    final p = port;
    if (p == null) return;
    if (_uid == uid && _token != null && _db == db) {
      setLang(lang);
      return;
    }
    _db = db;
    _uid = uid;
    _lang = lang;
    PushServiceHook.onPrefs = (o) => _write(off: o);
    try {
      _token = await p.token();
      await _write(off: off);
      await _sub?.cancel();
      _sub = p.onRefresh.listen((t) {
        _token = t;
        unawaited(_write());
      });
    } catch (e) {
      logCloudError('push.register', e);
    }
  }

  List<String>? _off;
  Future<void> _write({List<String>? off}) async {
    final db = _db, uid = _uid, t = _token;
    if (db == null || uid == null || t == null) return;
    if (off != null) _off = off;
    try {
      await db.commit([
        WriteOp.merge(path(uid), {'t': ArrayUnion([t]), 'lang': _lang ?? 'hi', 'off': _off ?? const <String>[], 'at': const ServerTime()}),
      ]);
    } on CloudError catch (e) {
      logCloudError('push.write', e);
    }
  }

  void setLang(String lang) {
    if (_lang == lang) return;
    _lang = lang;
    unawaited(_write());
  }

  /// logout से पहले (अभी अनुमति है): इस फ़ोन का token हटे + फ़ोन पर भी मिटे
  Future<void> signOut() async {
    final db = _db, uid = _uid, t = _token;
    if (db != null && uid != null && t != null) {
      try {
        await db.commit([WriteOp.merge(path(uid), {'t': ArrayRemove([t])})]);
      } on CloudError catch (e) {
        logCloudError('push.signout', e);
      }
    }
    await _clear();
  }

  /// खाता मिटाना: पूरा push-doc + फ़ोन का token
  Future<void> forget(DocStore db, String uid) async {
    try {
      await db.commit([WriteOp.delete(path(uid))]);
    } on CloudError catch (e) {
      logCloudError('push.forget', e);
    }
    await _clear();
  }

  Future<void> _clear() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await port?.deleteToken();
    } catch (_) {}
    _token = null;
    _uid = null;
    PushServiceHook.onPrefs = null;
  }
}
