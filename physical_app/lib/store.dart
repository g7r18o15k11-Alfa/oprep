import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

String _two(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// इसी फ़ोन में डेटा (SharedPreferences, JSON)
class Store {
  Store(this.prefs);
  final SharedPreferences prefs;

  static const profileKey = 'alfa_physical_profile_v1', logKey = 'alfa_physical_log_v1';

  /// चलती दौड़ की प्रति; ऐप बीच में बंद हो गया तो अगली बार इतिहास में जाती है। और: बैटरी की छूट पूछी जा चुकी
  static const liveKey = 'alfa_physical_live_v1', batteryKey = 'alfa_physical_battery_asked';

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

  Future<void> write(String key, Object value) => prefs.setString(key, jsonEncode(value));
  Future<void> remove(String key) => prefs.remove(key);
}
