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
}
