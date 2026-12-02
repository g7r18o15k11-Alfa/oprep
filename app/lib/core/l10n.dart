// OPrep — भाषा (हिंदी + English)।
// नियम: ऐप में कोई भी शब्द सीधे code में नहीं; हर शब्द strings_hi.dart / strings_en.dart से key द्वारा।
import 'strings_en.dart';
import 'strings_hi.dart';

class S {
  const S(this.lang);
  final String lang;

  static Map<String, String> map(String lang) => lang == 'en' ? stringsEn : stringsHi;

  String t(String key) {
    final v = map(lang)[key] ?? stringsHi[key];
    if (v != null) return v;
    // "cl_failed_code:permission" जैसी key: पहला हिस्सा संदेश, बाकी {c} में (v0.3.2 — सर्वर का असली code दिखे)
    final i = key.indexOf(':');
    if (i > 0) {
      final base = map(lang)[key.substring(0, i)] ?? stringsHi[key.substring(0, i)];
      if (base != null) return base.replaceAll('{c}', key.substring(i + 1));
    }
    return key;
  }

  /// {n}, {m} जैसे खानों को भरता है
  String f(String key, Map<String, Object> args) {
    var out = t(key);
    args.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
    return out;
  }

  bool has(String key) => map(lang).containsKey(key) || stringsHi.containsKey(key);
}
