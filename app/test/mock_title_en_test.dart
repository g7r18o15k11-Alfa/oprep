// निदेशक, 25 दिसं 2026: English मोड में मॉक/पेपर के नाम में एक भी हिंदी अक्षर नहीं।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';

void main() {
  test('हर परीक्षा के हर मॉक/PYQ पेपर का English नाम', () {
    var n = 0;
    final bad = <String>[];
    for (final d in Directory('assets/content').listSync().whereType<Directory>()) {
      final f = File('${d.path}/mocks/index.json.gz');
      if (!f.existsSync()) continue;
      for (final j in jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))) as List) {
        final m = MockMeta.fromJson(j as Map<String, dynamic>);
        n++;
        if (RegExp('[\u0900-\u097F]').hasMatch(m.title('en'))) bad.add(m.title('en'));
        expect(m.title('hi'), m.hi);
      }
    }
    expect(n, greaterThan(300));
    expect(bad, isEmpty);
  });
}
