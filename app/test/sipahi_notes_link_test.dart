// सिपाही ALFA स्टडी नोट्स ↔ मास्टर-बैंक टॉपिक कड़ियाँ (tools/master_pack/link_sipahi_notes.py)।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tree: हर सिपाही नोट किसी टॉपिक से जुड़ा, शीर्षक पर क्रम-संख्या, नोट-फ़ाइल catalog में', () {
    final tree = jsonDecode(utf8.decode(gzip.decode(File('assets/master/tree.json.gz').readAsBytesSync()))) as Map<String, dynamic>;
    final cat = jsonDecode(File('assets/master/catalog.json').readAsStringSync()) as Map<String, dynamic>;
    final files = (cat['files'] as Map).keys.toSet();
    final ids = <String>{};
    for (final s in tree['subjects']) {
      for (final c in s['chapters']) {
        for (final t in c['topics']) {
          for (final n in (t['nt'] as List).where((n) => n['k'] == 'alfa')) {
            ids.add(n['id'] as String);
            expect(RegExp(r'^\d+\.\d+ \S').hasMatch(n['title'] as String), isTrue, reason: '${n['id']} शीर्षक: ${n['title']}');
            expect(files.contains('notes/alfa/${n['id']}.json.gz'), isTrue, reason: '${n['id']} catalog में नहीं');
          }
        }
      }
    }
    expect(ids.length, 201);
    expect(cat['v'], 'mb12.3');
  });
}
