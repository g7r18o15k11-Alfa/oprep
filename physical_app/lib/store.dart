import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

String _two(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// इसी फ़ोन में डेटा (SharedPreferences, JSON)
class Store {
  Store(this.prefs);
  final SharedPreferences prefs;

  static const profileKey = 'alfa_physical_profile_v1', logKey = 'alfa_physical_log_v1';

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
