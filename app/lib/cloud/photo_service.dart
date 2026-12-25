// v0.3.7 प्रोफ़ाइल फ़ोटो (वैकल्पिक, निदेशक: "हो सके तो") — छात्र नाबालिग भी हैं, इसलिए असली फ़ोटो कभी सार्वजनिक नहीं:
// • photo/{uid} = {b: JPEG bytes (256×256, ≤ 60 KB), at} — पढ़ सकें सिर्फ़ ख़ुद और आपसी मित्र (नियम: mutualFriend)।
//   लीडरबोर्ड, "अभी क्या हो रहा", Coin Loot/ग्रुप में अनजान छात्र — हर सार्वजनिक जगह कार्टून-अवतार ही।
// • चुनना = सिस्टम Photo Picker (कोई नई अनुमति नहीं); फ़ोन में ही छोटा करके भेजा जाता है।
// • हटाना: कभी भी (दस्तावेज़ मिटता है)। दोस्त की फ़ोटो ग़लत लगे: "शिकायत करें" (reports/ में) + इस फ़ोन में छिपाएँ।
// • खाता मिटाने पर मिटती है।
import '../core/safe_notifier.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import 'cloud_service.dart';
import 'doc_store.dart';

class PhotoRules {
  static const px = 256;
  static const maxBytes = 61440;
}

/// बीच से चौकोर, 256 px, ≤ 60 KB JPEG (null = तस्वीर पढ़ी नहीं गई)
Uint8List? compressAvatar(Uint8List input) {
  img.Image? src;
  try {
    src = img.decodeImage(input);
  } catch (_) {
    src = null;
  }
  if (src == null) return null;
  src = img.bakeOrientation(src);
  final sq = img.copyResizeCropSquare(src, size: PhotoRules.px, interpolation: img.Interpolation.average);
  for (final q in const [82, 70, 60, 50, 40]) {
    final out = img.encodeJpg(sq, quality: q);
    if (out.length <= PhotoRules.maxBytes) return Uint8List.fromList(out);
  }
  return null;
}

final _inst = Expando<PhotoService>();

class PhotoService extends ChangeNotifier with SafeNotifier {
  PhotoService._(this.cloud);
  static PhotoService of(CloudService c) => _inst[c] ??= PhotoService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  String? get me => cloud.uid;

  static const localKey = 'oprep_photo_v1';
  Map<String, dynamic> get _local => st.store.read('$localKey.${me ?? ''}') ?? {};
  void _save(Map<String, dynamic> m) => st.store.write('$localKey.${me ?? ''}', m);

  /// मेरी फ़ोटो (इसी फ़ोन में भी — हेडर में तुरंत)
  Uint8List? get mine {
    final b = _local['me'];
    return b is String ? base64Decode(b) : null;
  }

  /// इस फ़ोन में छिपाई गई दोस्तों की फ़ोटो
  Set<String> get hidden => {for (final x in (_local['hide'] as List? ?? const [])) '$x'};

  final Map<String, Future<Uint8List?>> _cache = {};

  /// null = ठीक; वरना l10n key
  Future<String?> setMine(Uint8List jpg) async {
    final db = cloud.store, u = me;
    if (db == null || u == null || !cloud.signedIn) return 'cl_not_signed';
    if (jpg.isEmpty || jpg.length > PhotoRules.maxBytes) return 's7_ph_big';
    try {
      await db.commit([WriteOp.set('photo/$u', {'b': jpg, 'at': const ServerTime()})]);
    } on CloudError catch (e) {
      logCloudError('photo.set', e);
      return cloudErrorKey(e);
    }
    _save({..._local, 'me': base64Encode(jpg)});
    notifyListeners();
    return null;
  }

  Future<String?> removeMine() async {
    final db = cloud.store, u = me;
    if (db == null || u == null) return 'cl_not_signed';
    try {
      await db.commit([WriteOp.delete('photo/$u')]);
    } on CloudError catch (e) {
      logCloudError('photo.remove', e);
      return cloudErrorKey(e);
    }
    _save({..._local}..remove('me'));
    notifyListeners();
    return null;
  }

  /// आपसी मित्र की फ़ोटो (नियम बाकी सबको मना करते हैं → null = कार्टून-अवतार)
  Future<Uint8List?> photoOf(String uid) {
    if (uid == me) return Future.value(mine);
    if (hidden.contains(uid)) return Future.value();
    return _cache[uid] ??= () async {
      final db = cloud.store;
      if (db == null || !cloud.signedIn) return null;
      try {
        final d = await db.get('photo/$uid');
        final b = d?['b'];
        return b is Uint8List ? b : (b is List<int> ? Uint8List.fromList(b) : null);
      } on CloudError {
        return null;
      }
    }();
  }

  /// दोस्त की फ़ोटो: शिकायत (reports/) + इस फ़ोन में छिपाएँ
  Future<void> reportAndHide(String uid, String username) async {
    _save({..._local, 'hide': {...hidden, uid}.toList()});
    _cache.remove(uid);
    notifyListeners();
    await cloud.report(kind: 'photo', target: uid, text: '@$username');
  }

  void unhide(String uid) {
    _save({..._local, 'hide': [for (final x in hidden) if (x != uid) x]});
    _cache.remove(uid);
    notifyListeners();
  }

  /// खाता मिटाना
  static Future<void> deleteMine(DocStore db, String uid) async {
    try {
      await db.commit([WriteOp.delete('photo/$uid')]);
    } on CloudError catch (e) {
      logCloudError('photo.delete', e);
    }
  }
}
