// OPrep — भाषा (हिंदी + English)।
// नियम: ऐप में कोई भी शब्द सीधे code में नहीं; हर शब्द strings_hi.dart / strings_en.dart से key द्वारा।
import 'package:oprep_style/oprep_style.dart' show isCountOne, singularAfterCount;
import 'package:oprep_style/plain.dart' show Plain;

import 'strings_en.dart';
import 'strings_hi.dart';

class S {
  const S(this.lang);
  final String lang;

  static Map<String, String> map(String lang) => lang == 'en' ? stringsEn : stringsHi;

  String t(String key) {
    final v = map(lang)[key] ?? stringsHi[key];
    if (v != null) return Plain.words(v);
    // "cl_failed_code:permission" जैसी key: पहला हिस्सा संदेश, बाकी {c} में (v0.3.2 — सर्वर का असली code दिखे)
    final i = key.indexOf(':');
    if (i > 0) {
      final base = map(lang)[key.substring(0, i)] ?? stringsHi[key.substring(0, i)];
      if (base != null) return base.replaceAll('{c}', key.substring(i + 1));
    }
    return key;
  }

  /// {n}, {m} जैसे खानों को भरता है
  /// गिनती `{n}` = 1 हो तो एकवचन (समीक्षा 12): पहले key का `_one` रूप (इसी भाषा में), नहीं तो
  /// `{n}` के बाद के जाने-पहचाने बहुवचन शब्द एकवचन ("1 time", "1 पूरा पेपर")
  String f(String key, Map<String, Object> args) {
    var out = t(key);
    if (args.containsKey('n') && isCountOne(args['n'])) {
      out = map(lang)['${key}_one'] ?? singularAfterCount(out, en: lang == 'en');
    }
    args.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
    return out;
  }

  bool has(String key) => map(lang).containsKey(key) || stringsHi.containsKey(key);
}
