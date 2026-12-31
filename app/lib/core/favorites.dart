// ⭐ पसंदीदा (निदेशक, 27 दिसं 2026): प्रश्न, वन-लाइनर और नोट्स के टॉपिक, एक ही सूची। केवल पहचान सहेजते हैं (परीक्षा, विषय, टॉपिक, id),
// सामग्री ऐप से: इसलिए प्रश्न सुधरे तो यहाँ भी सुधरा दिखे, और प्रीमियम का ताला वही रहे। परीक्षा बदलने या ऐप के नए संस्करण से नहीं मिटता।
// Store `oprep_fav_v1` = {id: {k, e, s, t, h, at, x?}}; खाते के backup में, दो फ़ोन की सूची पंक्ति-दर-पंक्ति मिलती है ([union])।
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'safe_notifier.dart';
import 'storage.dart';

enum FavKind { q, ol, note }

class Fav {
  const Fav({required this.kind, required this.ref, required this.exam, required this.subject, this.topic, this.head = '', this.at = 0, this.off = false, this.body});
  final FavKind kind;

  /// प्रश्न-id / वन-लाइनर-id / टॉपिक-id
  final String ref;
  final String exam, subject;
  final String? topic;

  /// सूची में दिखने वाली पंक्ति (सामग्री न मिले तब भी पहचान रहे)
  final String head;
  final int at;
  final bool off;

  /// पूरा प्रश्न, केवल तब जब वह परीक्षा-पैक में न हो (मास्टर बैंक, करंट अफ़ेयर्स): वहाँ id से दोबारा नहीं मिलता
  final Map<String, dynamic>? body;

  String get key => keyOf(kind, ref);
  static String keyOf(FavKind k, String ref) => '${k.name}:$ref';

  Map<String, Object?> toJson() => {'k': kind.name, 'r': ref, 'e': exam, 's': subject, 't': ?topic, if (!off) 'h': head, if (!off) 'b': ?body, 'at': at, if (off) 'x': 1};
  static Fav? from(Object? v) {
    if (v is! Map || v['r'] is! String || v['e'] is! String || v['s'] is! String) return null;
    final k = FavKind.values.where((x) => x.name == v['k']).firstOrNull;
    if (k == null) return null;
    return Fav(kind: k, ref: v['r'] as String, exam: v['e'] as String, subject: v['s'] as String, topic: v['t'] as String?, head: '${v['h'] ?? ''}', at: (v['at'] as num?)?.toInt() ?? 0, off: v['x'] == 1, body: v['b'] is Map ? Map<String, dynamic>.from(v['b'] as Map) : null);
  }
}

class Favorites extends ChangeNotifier with SafeNotifier {
  Favorites(this._store, this._clock) {
    load();
  }
  final Store _store;
  final Clock _clock;
  static const key = Store.favKey;

  /// इतने से ज़्यादा नहीं (फ़ोन और खाते की जगह); पूरे हों तो पुराना हटाने को कहते हैं
  static const maxCount = 3000;

  final Map<String, Fav> _m = {};

  void load() {
    _m.clear();
    (_store.read(key) ?? const {}).forEach((k, v) {
      final f = Fav.from(v);
      if (f != null) _m[k] = f;
    });
    notifyListeners();
  }

  bool has(FavKind k, String ref) => _m[Fav.keyOf(k, ref)]?.off == false;
  int get count => _m.values.where((f) => !f.off).length;

  /// नई ऊपर
  List<Fav> list({FavKind? kind, String? subject}) =>
      [for (final f in _m.values) if (!f.off && (kind == null || f.kind == kind) && (subject == null || f.subject == subject)) f]..sort((a, b) => b.at.compareTo(a.at));

  /// true = अब पसंदीदा में; null = सूची भरी
  bool? toggle(Fav f) {
    final on = !has(f.kind, f.ref);
    if (on && count >= maxCount) return null;
    // पिछले रूप से हमेशा आगे: दूसरे फ़ोन की घड़ी आगे हो तब भी यहाँ का ताज़ा बदलाव मिलाते समय न हारे
    final now = _clock.now().millisecondsSinceEpoch, was = _m[f.key]?.at ?? 0;
    final at = now > was ? now : was + 1;
    _m[f.key] = Fav(kind: f.kind, ref: f.ref, exam: f.exam, subject: f.subject, topic: f.topic, head: f.head.length > 160 ? f.head.substring(0, 160) : f.head, at: at, off: !on, body: on ? f.body : null);
    // 120 दिन पुराने "हटाया" निशान छाँटें
    _m.removeWhere((_, x) => x.off && now - x.at > const Duration(days: 120).inMilliseconds);
    _store.write(key, {for (final e in _m.entries) e.key: e.value.toJson()});
    notifyListeners();
    return on;
  }

  /// खाते और फ़ोन की सूची: हर पंक्ति का बाद वाला रूप
  static String union(String local, String remote) {
    Map<String, dynamic> dec(String s) {
      try {
        final v = jsonDecode(s);
        return v is Map ? Map<String, dynamic>.from(v) : {};
      } catch (_) {
        return {};
      }
    }

    int at(Object? v) => v is Map && v['at'] is num ? (v['at'] as num).toInt() : 0;
    final out = dec(remote);
    dec(local).forEach((k, v) {
      if (at(v) >= at(out[k])) out[k] = v;
    });
    return jsonEncode(out);
  }
}
