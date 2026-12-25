// छिपाए गए प्रश्न (content/fixes/hidden_questions.json) अभ्यास, पेपर और गिनती, तीनों से बाहर; पंक्तियाँ बैकअप में सुरक्षित।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

dynamic gz(String p) => jsonDecode(utf8.decode(gzip.decode(File(p).readAsBytesSync())));

void main() {
  final hidden = (jsonDecode(File('../content/fixes/hidden_questions.json').readAsStringSync()) as List).cast<String>().toSet();
  final paperOnly = {
    for (final r in jsonDecode(File('../content/fixes/verdicts_2026-12-25.json').readAsStringSync()) as List)
      if (r['act'] == 'P') r['id'] as String
  };
  // कुंजी की जाँच तक रुके प्रश्न
  for (final f in Directory('../content/fixes').listSync().whereType<File>().where((f) => f.path.contains('doubt_hold_'))) {
    final h = (jsonDecode(f.readAsStringSync()) as Map)['app'] as Map;
    hidden.addAll((h['hide'] as List).cast<String>());
    paperOnly.addAll((h['paper_only'] as List).cast<String>());
  }
  final store = gz('../content/fixes/hidden_rows.json.gz') as Map;
  final exams = Directory('assets/content').listSync().whereType<Directory>().where((d) => File('${d.path}/manifest.json.gz').existsSync());

  test('सूची का हर प्रश्न बैकअप में है, इसलिए ID हटाते ही लौट सकता है', () {
    final kept = {for (final rows in (store['rows'] as Map).values) for (final r in rows as List) (r as List)[1]['id'] as String};
    expect(kept, {...hidden, ...paperOnly});
  });

  test('शक वाले "केवल असली पेपर" प्रश्न: अभ्यास और बने मॉक में नहीं, पुराने असली पेपर में टिप्पणी के साथ', () {
    var inPaper = 0;
    for (final d in exams) {
      final m = gz('${d.path}/manifest.json.gz') as Map;
      for (final s in m['subjects'] as List) {
        for (var i = 0; i < (s['parts'] as int); i++) {
          for (final q in gz('${d.path}/q/${s['id']}/$i.json.gz') as List) {
            expect(paperOnly, isNot(contains(q['id'])));
          }
        }
      }
      for (final m in gz('${d.path}/mocks/index.json.gz') as List) {
        final p = gz('${d.path}/mocks/${m['id']}.json.gz') as Map;
        for (final q in p['questions'] as List) {
          if (!paperOnly.contains(q['id'])) continue;
          expect(m['kind'], 'pyq_paper', reason: '${m['id']} ${q['id']}');
          expect('${q['x']}'.length, greaterThan(20), reason: '${q['id']}');
          inPaper++;
        }
      }
    }
    expect(inPaper, greaterThan(0));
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
