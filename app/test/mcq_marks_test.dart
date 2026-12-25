// निदेशक, 25 दिसं 2026: "जिस आयोग में जितना नंबर देता है उतना ही दे" — ऐप के अंक = परीक्षा-पैक के असली नियम
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/screens/game_practice.dart';

Map<String, dynamic> _j(String p) => jsonDecode(utf8.decode(gzip.decode(File(p).readAsBytesSync()))) as Map<String, dynamic>;

void main() {
  test('हर परीक्षा: सही और ग़लत के अंक = आयोग का नियम (info.json और मॉक-नियम दोनों से)', () {
    final exams = [for (final d in Directory('assets/content').listSync().whereType<Directory>()) if (File('${d.path}/info.json.gz').existsSync()) d.path.split('/').last]..sort();
    expect(kCommissionMarking.keys.toList()..sort(), exams, reason: 'नई परीक्षा जुड़े तो उसका नियम भी लिखें');
    for (final e in exams) {
      final (r, w) = kCommissionMarking[e]!;
      final pr = _j('assets/content/$e/practice.json.gz');
      expect(r, (pr['mark'] as num).toDouble(), reason: '$e मॉक सही');
      expect(w, closeTo((pr['neg'] as num).toDouble(), 1e-9), reason: '$e मॉक ग़लत');
      final x = (_j('assets/content/$e/info.json.gz')['rules'] as Map)['written'];
      if (x is Map) {
        expect(r, (x['marks_per_q'] as num).toDouble(), reason: '$e info');
        expect(w, closeTo((x['negative'] as num).toDouble(), 1e-9), reason: '$e info ग़लत');
      }
      expect(mcqMarking(e, 'topic'), (r, w));
      expect(mcqMarking(e, 'master_practice'), (1.0, 0.0));
      expect(mcqMarking(e, 'ca_quiz'), (1.0, 0.0));
    }
  });
}
