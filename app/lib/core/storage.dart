import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// समय का स्रोत — टेस्ट में तारीख़/समय तय करने के लिए।
class Clock {
  Clock([this._fixed]);
  DateTime? _fixed;
  DateTime now() => _fixed ?? DateTime.now();

  /// टेस्ट: घड़ी को किसी समय पर रोकें / आगे बढ़ाएँ।
  void set(DateTime t) => _fixed = t;
  void advance(Duration d) => _fixed = now().add(d);
}

String _two(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime parseDay(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// इसी फ़ोन में डेटा (SharedPreferences, JSON)। बड़ी चीज़ें (प्रगति) थोड़ी देर बाद लिखी जाती हैं
/// ताकि हर उत्तर पर पूरी फ़ाइल न लिखनी पड़े; ऐप पीछे जाते ही [flush]।
class Store {
  Store(this.prefs);
  final SharedPreferences prefs;
  final Map<String, Object Function()> _pending = {};
  Timer? _timer;

  static const keys = [
    'oprep_state_v2', 'oprep_coins_v2', 'oprep_study_v2', 'oprep_progress_v2', 'oprep_room_v2', 'oprep_physical_v2',
    'oprep_arcade_v1', 'oprep_essentials_v1', mtimeKey, 'oprep_cloud_v1', 'oprep_loot_v1', 'oprep_qa_v1',
    // आवाज़ से मार्गदर्शन (चालू/बंद, सुनी गई स्क्रीनें) — "सारा डेटा मिटाएँ" पर नए जैसा
    'oprep_voice_v1',
    // मॉक टेस्ट (प्रश्न-पत्र जनरेटर): कौन-से पेपर नंबर खुले और उनके प्रश्न-ID
    'oprep_papergen_v1',
    // अधूरे MCQ (फ़ोन-जाँच 3, खंड B): "आप प्रश्न 5 तक कर चुके हैं…"
    'oprep_mcq_resume_v1',
    // खंड G: MY PROFILE की सज्जा और अपनी फ़ोटो (केवल इसी फ़ोन में; backup में नहीं)
    'oprep_profile_look_v1', 'oprep_my_photo_v1',
    // गुरुजी की नींव (चरण 1): टॉपिक-वार समय, नोट-पूरा, ऑडियो/वीडियो, फ़ीचर-छुअन, परीक्षा-तारीख़
    'oprep_guru_v1',
    // इस फ़ोन पर चुनी भाषा (AppState.langPickKey)
    'oprep_lang_pick_v1',
    // पढ़ने की जगह: वन-लाइनर, PDF, ऑडियो (core/read_spots.dart) और नोट्स का पन्ना (screens/notes.dart)
    ...placeKeys,
    favKey,
  ];

  /// ⭐ पसंदीदा (core/favorites.dart); backup में पंक्ति-दर-पंक्ति मिलती है
  static const favKey = 'oprep_fav_v1';

  /// Google-backup में जाने वाली keys (फ़िज़िकल नहीं: दौड़ का रास्ता कभी server पर नहीं — निजता नीति)
  static const backupKeys = [
    'oprep_state_v2', 'oprep_coins_v2', 'oprep_study_v2', 'oprep_progress_v2', 'oprep_room_v2', 'oprep_arcade_v1', 'oprep_essentials_v1', 'oprep_guru_v1',
    ...placeKeys,
    favKey,
  ];

  /// "जहाँ छोड़ा वहीं से" वाले भंडार: backup में पूरी फ़ाइल एक-दूसरे को नहीं दबाती, हर जगह अलग मिलती है ([ReadSpots.union])
  static const placeKeys = ['oprep_spots_v1', 'oprep_read_pos_v1'];

  /// हर key कब बदली (ms) — backup के विलय में "नया जीतता है"
  static const mtimeKey = 'oprep_mtime_v1';

  Map<String, int> get mtimes => intMap(read(mtimeKey));
  void _touch(Iterable<String> ks) {
    if (ks.isEmpty) return;
    final m = mtimes;
    // हमेशा पिछले से आगे: उसी मिलीसेकंड में हुआ बदलाव भी "बदला" गिना जाए (वरना अपने-आप backup उसे छोड़ देता)
    final last = m.values.fold<int>(0, (a, b) => b > a ? b : a);
    final wall = DateTime.now().millisecondsSinceEpoch;
    final now = wall > last ? wall : last + 1;
    for (final k in ks) {
      if (k != mtimeKey) m[k] = now;
    }
    prefs.setString(mtimeKey, jsonEncode(m));
  }

  /// कच्चा पाठ (backup/restore)
  String? raw(String key) {
    flush();
    return prefs.getString(key);
  }

  /// restore: पाठ और समय, बिना "अभी बदला" छाप के
  Future<void> putRaw(String key, String value, int mtime) async {
    await prefs.setString(key, value);
    final m = mtimes..[key] = mtime;
    await prefs.setString(mtimeKey, jsonEncode(m));
  }

  Map<String, dynamic>? read(String key) {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      final v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  void write(String key, Object value) {
    _pending.remove(key);
    prefs.setString(key, jsonEncode(value));
    _touch([key]);
  }

  /// थोड़ी देर (2 सेकंड) बाद लिखें; उसी key का नया अनुरोध पुराने की जगह लेता है।
  void writeLater(String key, Object Function() build) {
    _pending[key] = build;
    _timer ??= Timer(const Duration(seconds: 2), flush);
  }

  void flush() {
    _timer?.cancel();
    _timer = null;
    final p = Map.of(_pending);
    _pending.clear();
    p.forEach((k, b) => prefs.setString(k, jsonEncode(b())));
    _touch(p.keys);
  }

  Future<void> clearAll() async {
    _timer?.cancel();
    _timer = null;
    _pending.clear();
    for (final k in keys) {
      await prefs.remove(k);
    }
    // v0.1 का पुराना डेटा भी
    await prefs.remove('oprep_state_v1');
  }
}

Map<String, int> intMap(Object? v) {
  if (v is! Map) return {};
  return v.map((k, val) => MapEntry('$k', (val as num).toInt()));
}
