// v0.3.7 "अभी क्या हो रहा है" (निदेशक का फ़ैसला, 1 दिसंबर 2026): दूसरे छात्रों की गतिविधि ऊपर के छोटे पत्ते में —
// सिर्फ़ username से (असली नाम कभी नहीं), जैसे "@neha ने @ravi को स्टडी ग्रुप में बुलाया"।
// • ticker/{uid}_{k}: हर छात्र का हर प्रकार का एक ही दस्तावेज़ (नई घटना पुरानी को बदलती है; नियम: 5 मिनट में एक) —
//   इसलिए संग्रह कभी बेहिसाब नहीं बढ़ता। लिखता सिर्फ़ करने वाला (अपने username के साथ — नियम जाँचते हैं)।
// • निजता: "लीडरबोर्ड में मेरा नाम दिखाएँ" बंद = न मैं लिखूँ, न किसी और की घटना में मेरा नाम आए (दूसरे का नाम तभी जब
//   उसकी लीडरबोर्ड-entry है — वही "दिखाएँ" का निशान); बंद करते ही मेरी पुरानी घटनाएँ मिटती हैं। खाता मिटाने पर भी।
// • दिखाना: हर 3 मिनट (6 reads) (ऐप सामने हो तब) नई घटनाएँ; 3 मिनट में अधिकतम एक पत्ता; 30 मिनट से पुरानी नहीं; अपनी नहीं।
import 'dart:async';

import '../core/app_state.dart';
import 'cloud_service.dart';
import 'doc_store.dart';

const tickerKinds = ['grp', 'loot', 'live', 'tg', 'fr', 'win'];

class TickerEvent {
  const TickerEvent({required this.uid, required this.a, required this.k, this.b, this.at});
  final String uid, a, k;
  final String? b;
  final DateTime? at;
  static TickerEvent? from(Map<String, dynamic> d) {
    final k = '${d['k'] ?? ''}';
    if (!tickerKinds.contains(k)) return null;
    final b = d['b'] as String?;
    return TickerEvent(uid: '${d['uid'] ?? ''}', a: '${d['a'] ?? ''}', k: k, b: (b == null || b.isEmpty) ? null : b, at: d['at'] as DateTime?);
  }

  /// strings key: s7_tk_{k} (साथी के नाम के साथ) या s7_tk_{k}_0 (बिना नाम)
  String get key => b == null ? 's7_tk_${k}_0' : 's7_tk_$k';
}

final _inst = Expando<TickerService>();

class TickerService {
  TickerService._(this.cloud);
  static TickerService of(CloudService c) => _inst[c] ??= TickerService._(c);
  final CloudService cloud;
  AppState get st => cloud.st;
  DocStore? get db => cloud.store;
  String? get me => cloud.uid;

  static const gap = Duration(minutes: 3);
  static const fresh = Duration(minutes: 30);
  static const pollEvery = Duration(minutes: 3);

  /// नया पत्ता दिखाने वाला (NotifyService लगाता है)
  void Function(TickerEvent e)? onEvent;

  /// मेरी घटना — [otherUid] का नाम सिर्फ़ तब जब वह भी लीडरबोर्ड में दिखना चुन चुका हो
  Future<void> post(String k, {String? otherUid, String? otherName}) async {
    final d = db, u = me;
    if (d == null || u == null || !cloud.signedIn || !st.boardVisible || !tickerKinds.contains(k)) return;
    String? b;
    if (otherUid != null && otherName != null && otherName.isNotEmpty) {
      try {
        final e = await d.get('boards/${st.exam}_all/entries/$otherUid');
        if (e != null) b = otherName.length > 20 ? otherName.substring(0, 20) : otherName;
      } on CloudError {/* नाम के बिना */}
    }
    try {
      await d.commit([
        WriteOp.set('ticker/${u}_$k', {'uid': u, 'a': cloud.username ?? '', 'k': k, 'b': ?b, 'exam': st.exam, 'at': const ServerTime()}),
      ]);
    } on CloudError catch (e) {
      logCloudError('ticker.post', e); // 5 मिनट के अंदर दूसरी — कोई बात नहीं
    }
  }

  /// "नाम दिखाएँ" बंद / खाता मिटाना: मेरी सब घटनाएँ हटें
  static Future<void> purge(DocStore db, String uid) async {
    try {
      await db.commit([for (final k in tickerKinds) WriteOp.delete('ticker/${uid}_$k')]);
    } on CloudError catch (e) {
      logCloudError('ticker.purge', e);
    }
  }

  DateTime? _lastPoll, _lastShown;
  int _seenMs = 0;

  /// नई घटनाएँ देखें (ऐप सामने हो तब, हर 2 मिनट से ज़्यादा नहीं)। दिखाई गई घटना लौटाता है (टेस्ट)।
  Future<TickerEvent?> poll({bool force = false}) async {
    final d = db, u = me;
    if (d == null || u == null || !cloud.signedIn) return null;
    final now = st.now;
    if (!force && _lastPoll != null && now.difference(_lastPoll!) < pollEvery) return null;
    _lastPoll = now;
    List<Doc> ds;
    try {
      // दिखता केवल सबसे नया एक है; दो इसलिए कि पहला मेरा अपना हो तो दूसरा। (6 पढ़ना = हर छात्र पर दिन में ~170 फ़ालतू read)
      ds = await d.query(const Q('ticker', orderBy: 'at', desc: true, limit: 2));
    } on CloudError catch (e) {
      logCloudError('ticker.poll', e);
      return null;
    }
    final evs = [
      for (final x in ds)
        if (TickerEvent.from(x.data) case final e?)
          if (e.uid != u && e.at != null && now.difference(e.at!) < fresh && e.at!.millisecondsSinceEpoch > _seenMs) e,
    ]..sort((a, b) => b.at!.compareTo(a.at!));
    if (evs.isEmpty) return null;
    _seenMs = evs.first.at!.millisecondsSinceEpoch;
    if (!force && _lastShown != null && now.difference(_lastShown!) < gap) return null;
    _lastShown = now;
    onEvent?.call(evs.first);
    return evs.first;
  }
}
