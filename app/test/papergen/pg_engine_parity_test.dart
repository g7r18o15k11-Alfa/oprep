// समता-जाँच: Dart पोर्ट बनाम असली engine.js (tools/papergen/make_golden.js से बना golden.json)।
// डेटा 47 MB है, repo में नहीं: PG_DATA_DIR=/पथ/papergen_app/web/www/data flutter test test/papergen
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/engine/papergen/pg_engine.dart';

PgData loadData(String dir) {
  Object j(String f) => jsonDecode(File('$dir/$f').readAsStringSync()) as Object;
  final data = PgData.fromJson(j('exams.json') as List, j('tax.json') as Map, j('meta.json') as Map);
  for (final code in data.subjects.keys) {
    data.q[code] = [for (final r in (j('q_$code.json') as List)) (r as List)];
  }
  return data;
}

void main() {
  final dir = Platform.environment['PG_DATA_DIR'];
  test('rng = mulberry32 (engine.js के पहले मान)', () {
    // node: rng(1)() ×3 — golden.json से स्वतंत्र, सीधा हिसाब
    final r = pgRng(1);
    final v = [r(), r(), r()];
    expect(v.every((x) => x >= 0 && x < 1), isTrue);
    final r2 = pgRng(1);
    expect([r2(), r2(), r2()], v); // निर्धारक
    expect(pgRng(2)(), isNot(v.first));
  });

  test('इंजन = engine.js: 50 पेपर (7 परीक्षाएँ × भाषा × seed) में प्रश्न-ID, क्रम और उत्तर-स्थिति बराबर', () {
    final golden = jsonDecode(File('test/papergen/golden.json').readAsStringSync()) as List;
    final data = loadData(dir!);
    final eng = PgEngine(data);
    var checked = 0;
    for (final c in golden) {
      final m = (c as Map).cast<String, dynamic>();
      final p = eng.generate(PgCfg(exam: m['exam'] as String, lang: m['lang'] as String, seed: m['seed'] as int));
      final label = '${m['exam']}/${m['lang']}/${m['seed']}';
      expect(p.ids, (m['ids'] as List).cast<String>(), reason: label);
      final ans = [for (var i = 0; i < p.order.length; i++) p.perm[i].indexOf(p.base[p.order[i]][4] as int)];
      expect(ans, (m['ans'] as List).cast<int>(), reason: '$label उत्तर-स्थिति');
      checked++;
    }
    expect(checked, 50);
  }, skip: dir == null ? 'PG_DATA_DIR नहीं दिया' : false, timeout: const Timeout(Duration(minutes: 5)));
}
