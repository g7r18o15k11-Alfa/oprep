// पूरे पैक की पहरेदारी (स्वतंत्र जाँच, 26 दिसंबर 2026): English में विकल्पों का क्रम हिंदी वाला ही हो, और कोई नोट एक भाषा में कटा न हो।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Object? _gz(File f) => jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync())));

void main() {
  final files = Directory('assets/content').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json.gz')).toList();

  test('अंकों वाले विकल्प दोनों भाषाओं में एक ही क्रम में (नहीं तो English में ग़लत उत्तर सही दिखता है)', () {
    final bad = <String>{};
    var n = 0;
    List<String> digits(List l) => [for (final o in l) '$o'.replaceAll(RegExp(r'[^\d.]'), '')];
    for (final f in files.where((f) => f.path.contains('/q/') || f.path.contains('/mocks/'))) {
      final d = _gz(f);
      final qs = d is Map ? d['questions'] as List? ?? const [] : d as List;
      for (final q in qs.whereType<Map>()) {
        final o = q['o'] as List?, oe = q['oe'] as List?;
        if (o == null || oe == null || oe.isEmpty) continue;
        n++;
        final a = digits(o), b = digits(oe);
        if (a.join('|') != b.join('|') && (a.toList()..sort()).join('|') == (b.toList()..sort()).join('|')) bad.add('${q['id']}');
      }
    }
    expect(bad, isEmpty);
    expect(n, greaterThan(100000));
  });

  test('हर नोट दोनों भाषाओं में बराबर खंडों का', () {
    final bad = <String>[];
    int heads(Object? md) => RegExp('^## ', multiLine: true).allMatches('$md').length;
    for (final f in files.where((f) => f.path.contains('/notes/'))) {
      final d = _gz(f) as Map;
      // English अभी नहीं आई: कितने और किन नोटों में छूट है, यह study_notes_pack_test देखता है
      if (d['md_en'] == null) continue;
      if (heads(d['md']) != heads(d['md_en'])) bad.add('${f.path} ${heads(d['md'])} ${heads(d['md_en'])}');
    }
    expect(bad, isEmpty);
  });

  // छात्र की शिकायत (30 दिसंबर 2026): एक मॉक के करंट अफेयर्स एक ही टॉपिक से थे। पूरे नियम: tools/content_pack/mock_topics.py
  test('बने मॉक: टॉपिक लिखे हों, करंट अफेयर्स में एक घटना से एक प्रश्न, बाकी में एक टॉपिक से अधिकतम 2', () {
    final src = jsonDecode(File('../content/fixes/mock_topics.json').readAsStringSync()) as Map;
    final tagged = src['mocks'] as Map, untagged = (src['untagged'] as List).toSet();
    final bad = <String>[];
    var n = 0;
    for (final f in files.where((f) => f.path.contains('/mocks/') && !f.path.endsWith('index.json.gz'))) {
      final d = _gz(f) as Map;
      if (d['kind'] == 'pyq_paper' || untagged.contains(d['id'])) continue;
      final rows = tagged[d['id']] as List?;
      if (rows == null) {
        bad.add('${d['id']}: टॉपिक नहीं लिखे');
        continue;
      }
      n++;
      expect([for (final q in d['questions'] as List) q['id']], [for (final r in rows) (r as List).first], reason: '${d['id']}');
      expect(d['questions'], hasLength(d['total_q'] as int), reason: '${d['id']}');
      final event = <String, int>{}, topic = <String, int>{}, area = <String, int>{};
      for (final r in rows.cast<List>()) {
        if (r.length == 3) {
          event.update('${r[1]}', (v) => v + 1, ifAbsent: () => 1);
          area.update('${r[2]}', (v) => v + 1, ifAbsent: () => 1);
        }
        if (r.length == 2) topic.update('${r[1]}', (v) => v + 1, ifAbsent: () => 1);
      }
      event.forEach((k, v) => v > 1 ? bad.add('${d['id']}: "$k" से $v') : null);
      topic.forEach((k, v) => v > 2 ? bad.add('${d['id']}: "$k" से $v') : null);
      area.forEach((k, v) => v > 2 ? bad.add('${d['id']}: क्षेत्र "$k" से $v') : null);
    }
    expect(bad, isEmpty);
    expect(n, greaterThanOrEqualTo(7));
  });
}
