// "जहाँ छोड़ा था वहीं से" (निदेशक, 27 दिसं 2026): पढ़ने-सुनने की जगह का एक ही भंडार, पूरे ऐप के लिए।
//
// • जगह = एक "दायरा" (परीक्षा + विषय / भाग / टॉपिक, नोट-PDF, रिकॉर्ड ऑडियो…) → आख़िरी चीज़ की **id** और क्रम। कौन-से पन्ने से
//   खोला (प्रोग्रेस, पढ़ाई टैब, मेनू, "आगे क्या"), इससे फ़र्क़ नहीं: वही दायरा, वही जगह। id इसलिए कि सामग्री में पंक्तियाँ जुड़ें
//   या हटें तब भी वही पंक्ति खुले; id ही न रहे तो सहेजा क्रम।
// • हर परीक्षा की अपनी जगह (सूचियाँ अलग हैं); भाषा बदलने से जगह नहीं बदलती (दोनों भाषाओं में id एक)।
// • हर पंक्ति पर तुरंत लिखा जाता है (2 सेकंड वाली देरी नहीं): कॉल, ऐप बंद, फ़ोन बंद — जगह नहीं जाती।
// • खाते के backup में: नए फ़ोन पर भी वहीं से। दो फ़ोन की जगहें [union] से मिलती हैं (हर दायरे में जो नई हो)।
// • 'r' = टॉपिक की कौन-कौन सी पंक्तियाँ सच में देखीं (नंबर से आगे कूदने पर बीच की पंक्तियाँ "देखी" न गिनी जाएँ)।
import 'dart:convert';

import 'storage.dart';

class Spot {
  const Spot(this.id, this.i, this.n, this.at, [this.stamp]);
  final String id;

  /// क्रम (0 से), कुल, और कब (ms)
  final int i, n, at;

  /// सूची की पहचान, जहाँ सूची रोज़/हर अंक पर बदलती है (अलग पहचान = पुरानी जगह लागू नहीं)
  final String? stamp;

  static Spot? from(Object? v) {
    if (v is! Map) return null;
    final i = v['i'], n = v['n'], t = v['t'];
    if (i is! num || i < 0) return null;
    return Spot('${v['id'] ?? ''}', i.toInt(), n is num ? n.toInt() : 0, t is num ? t.toInt() : 0, v['k'] as String?);
  }

  Map<String, Object?> toJson() => {'id': id, 'i': i, 'n': n, 't': at, 'k': ?stamp};
}

class ReadSpots {
  ReadSpots(this._store, this._clock);
  final Store _store;
  final Clock _clock;
  static const key = 'oprep_spots_v1';

  static String topic(String exam, String t) => '$exam|t:$t';
  static String chapter(String exam, String c) => '$exam|c:$c';
  static String subject(String exam, String s) => '$exam|s:$s';

  Map<String, dynamic> _all() => _store.read(key) ?? {};
  Map<String, dynamic> _part(Map<String, dynamic> m, String p) => m[p] is Map ? Map<String, dynamic>.from(m[p] as Map) : {};

  Spot? read(String scope, {String? stamp}) {
    final s = Spot.from(_part(_all(), 's')[scope]);
    return s == null || s.stamp != stamp ? null : s;
  }

  void put(String scope, String id, int i, int n, {String? stamp}) => putAll({scope: (id: id, i: i, n: n)}, stamp: stamp);

  /// एक ही बार में लिखना (पूरा विषय पढ़ते समय उस टॉपिक की जगह भी साथ)
  void putAll(Map<String, ({String id, int i, int n})> spots, {String? stamp}) {
    final m = _all();
    final s = _part(m, 's');
    final at = _clock.now().millisecondsSinceEpoch;
    spots.forEach((k, v) => s[k] = Spot(v.id, v.i, v.n, at, stamp).toJson());
    m['s'] = s;
    _store.write(key, m);
  }

  /// खुलने की जगह: id मिले तो उसका क्रम, न मिले तो सहेजा क्रम (सूची की हद में); null = यह दायरा पहले नहीं खुला
  int? indexIn(String scope, List<String> ids, {String? stamp}) {
    final s = read(scope, stamp: stamp);
    if (s == null || ids.isEmpty) return null;
    final at = ids.indexOf(s.id);
    return at >= 0 ? at : s.i.clamp(0, ids.length - 1);
  }

  /// टॉपिक की [from]–[to) पंक्तियाँ देखीं → अब तक कुल कितनी अलग पंक्तियाँ देखी हैं।
  /// [before] = 0.6.2 तक की गिनती (शुरू की इतनी पंक्तियाँ देखी मानी जाती हैं)
  int markSeen(String topicScope, int from, int to, {int before = 0}) {
    final m = _all();
    final all = _part(m, 'r');
    final old = all[topicScope];
    final r = <(int, int)>[
      if (old is List)
        for (var k = 0; k + 1 < old.length; k += 2) ((old[k] as num).toInt(), (old[k + 1] as num).toInt())
      else if (before > 0)
        (0, before),
    ];
    final had = _sum(r);
    if (to > from) r.add((from, to));
    final out = _merge(r);
    final n = _sum(out);
    if (n != had || old is! List) {
      all[topicScope] = [for (final (a, b) in out) ...[a, b]];
      m['r'] = all;
      _store.write(key, m);
    }
    return n;
  }

  static List<(int, int)> _merge(List<(int, int)> r) {
    final l = [...r]..sort((a, b) => a.$1.compareTo(b.$1));
    final out = <(int, int)>[];
    for (final (a, b) in l) {
      if (out.isNotEmpty && a <= out.last.$2) {
        if (b > out.last.$2) out[out.length - 1] = (out.last.$1, b);
      } else {
        out.add((a, b));
      }
    }
    return out;
  }

  static int _sum(List<(int, int)> r) => r.fold(0, (a, e) => a + e.$2 - e.$1);

  /// खाते और फ़ोन की जगहें मिलाना: हर दायरे में जो बाद की हो; देखी पंक्तियाँ दोनों की जुड़कर। [newerLocal] = फ़ोन वाली फ़ाइल
  /// बाद में बदली (जिन भंडारों में हर जगह का अपना समय नहीं, जैसे नोट्स का पन्ना, वहाँ बराबरी यही तोड़ता है)।
  static String union(String storeKey, String local, String remote, {required bool newerLocal}) {
    Map<String, dynamic> dec(String s) {
      try {
        final v = jsonDecode(s);
        return v is Map ? Map<String, dynamic>.from(v) : {};
      } catch (_) {
        return {};
      }
    }

    final l = dec(local), r = dec(remote);
    if (storeKey != key) return jsonEncode(newerLocal ? {...r, ...l} : {...l, ...r});
    Map<String, dynamic> part(Map<String, dynamic> m, String p) => m[p] is Map ? Map<String, dynamic>.from(m[p] as Map) : {};
    final s = part(r, 's');
    part(l, 's').forEach((k, v) {
      final a = Spot.from(v), b = Spot.from(s[k]);
      if (b == null || (a != null && a.at >= b.at)) s[k] = v;
    });
    final seen = part(r, 'r');
    part(l, 'r').forEach((k, v) {
      List<(int, int)> pairs(Object? x) => [
            if (x is List)
              for (var i = 0; i + 1 < x.length; i += 2) ((x[i] as num).toInt(), (x[i + 1] as num).toInt()),
          ];
      seen[k] = [for (final (a, b) in _merge([...pairs(v), ...pairs(seen[k])])) ...[a, b]];
    });
    return jsonEncode({'s': s, 'r': seen});
  }
}
