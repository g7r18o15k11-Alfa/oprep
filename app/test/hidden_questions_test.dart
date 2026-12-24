// छिपाए गए प्रश्न (content/fixes/hidden_questions.json) अभ्यास, पेपर और गिनती, तीनों से बाहर; पंक्तियाँ बैकअप में सुरक्षित।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

dynamic gz(String p) => jsonDecode(utf8.decode(gzip.decode(File(p).readAsBytesSync())));

void main() {
  final hidden = (jsonDecode(File('../content/fixes/hidden_questions.json').readAsStringSync()) as List).cast<String>().toSet();
  final store = gz('../content/fixes/hidden_rows.json.gz') as Map;
  final exams = Directory('assets/content').listSync().whereType<Directory>().where((d) => File('${d.path}/manifest.json.gz').existsSync());

  test('सूची का हर प्रश्न बैकअप में है, इसलिए ID हटाते ही लौट सकता है', () {
    final kept = {for (final rows in (store['rows'] as Map).values) for (final r in rows as List) (r as List)[1]['id'] as String};
    expect(kept, hidden);
  });

  test('अभ्यास और पेपर में छिपा प्रश्न नहीं; manifest की गिनती असली प्रश्नों के बराबर', () {
    for (final d in exams) {
      final m = gz('${d.path}/manifest.json.gz') as Map;
      var total = 0;
      for (final s in m['subjects'] as List) {
        final byTopic = <String?, int>{};
        var n = 0;
        for (var i = 0; i < (s['parts'] as int); i++) {
          for (final q in gz('${d.path}/q/${s['id']}/$i.json.gz') as List) {
            expect(hidden, isNot(contains(q['id'])));
            byTopic.update(q['t'] as String?, (v) => v + 1, ifAbsent: () => 1);
            n++;
          }
        }
        expect(s['q'], n, reason: '${d.path} ${s['id']}');
        for (final c in s['chapters'] as List) {
          for (final t in c['topics'] as List) {
            expect(t['q'] ?? 0, byTopic[t['id']] ?? 0, reason: '${t['id']}');
          }
        }
        total += n;
      }
      expect((m['counts'] as Map)['q'], total, reason: d.path);
    }
  });

  test('पेपर: सूची और फ़ाइल की संख्या एक, छिपा प्रश्न किसी में नहीं, कोई पेपर ख़ाली नहीं', () {
    for (final d in exams) {
      final f = File('${d.path}/mocks/index.json.gz');
      if (!f.existsSync()) continue;
      for (final m in gz(f.path) as List) {
        final p = gz('${d.path}/mocks/${m['id']}.json.gz') as Map;
        final qs = p['questions'] as List;
        expect(qs, isNotEmpty, reason: '${m['id']}');
        expect(m['n'], qs.length, reason: '${m['id']}');
        expect(p['n'], qs.length, reason: '${m['id']}');
        expect(qs.where((q) => hidden.contains(q['id'])), isEmpty, reason: '${m['id']}');
      }
    }
  });
}
