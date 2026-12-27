// पहरेदार (निदेशक, 27 दिसं 2026): हर परीक्षा का हर दो-सूची वाला मिलान-प्रश्न दोनों भाषाओं में तालिका बने,
// कूट-विकल्प तालिका के ही अक्षर बोलें, सही जोड़ियाँ आमने-सामने दिख सकें, और बचे टुकड़ों ("कूट: A B C D") का कचरा न दिखे।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/qlayout.dart';
import 'package:oprep/widgets/question_body.dart';

/// सही विकल्प ही कूट नहीं ("इनमें से कोई नहीं"): तालिका नहीं, सादा उत्तर
const _plainAnswer = {'daroga-q-001463'};

/// दो सूचियाँ दिखाने वाला पाठ (सूची-I … सूची-II / List-I … List-II)
final _two = RegExp(r'(सूची|स्तंभ|कॉलम|List|Column)[\s\-–(]*(?:I|1|A|क|अ)\b[\s\S]+(सूची|स्तंभ|कॉलम|List|Column)[\s\-–(]*(?:II|2|B|ख|ब)\b', caseSensitive: false);

void main() {
  final root = Directory('assets/content');
  final exams = [for (final d in root.listSync().whereType<Directory>()) if (Directory('${d.path}/q').existsSync()) d.uri.pathSegments.lastWhere((x) => x.isNotEmpty)]..sort();

  test('17 परीक्षाएँ मिलीं', () => expect(exams.length, greaterThanOrEqualTo(17)));

  for (final exam in exams) {
    test(exam, () {
      var tables = 0, coded = 0;
      final noTable = <String>[], badCode = <String>[], noAnswer = <String>[], junk = <String>[];
      for (final f in Directory('assets/content/$exam/q').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.json.gz') || f.path.endsWith('index.json.gz')) continue;
        final j = jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync())));
        final list = j is List ? j : (j is Map ? (j['questions'] ?? j['q'] ?? const []) as List : const []);
        for (final r in list.whereType<Map>()) {
          if (r['id'] is! String || r['a'] == null || (r['qt'] != 'match' && r['ml'] == null && r['mle'] == null)) continue;
          final q = Question.fromJson(r.cast<String, dynamic>());
          for (final lang in [if (r['q'] != null) 'hi', if (r['qe'] != null) 'en']) {
            final at = '${q.id}/$lang';
            final lay = questionLayout(q, lang);
            if (lay is! MatchLayout) {
              if (_two.hasMatch(q.text(lang)) && r['qt'] == 'match') noTable.add(at);
              continue;
            }
            tables++;
            if (lay.l1.any((x) => x.text.trim().isEmpty) || lay.l2.any((x) => x.text.trim().isEmpty)) junk.add('$at ख़ाली खाना');
            if (RegExp(r'^(कूट|codes?)\s*[:ः]?[\sA-Da-d,]*$', caseSensitive: false).hasMatch(lay.tail) || lay.tail.contains('‖') || lay.stem.contains('‖')) junk.add('$at ${lay.tail}');
            final codes = codeOptions(q, lang);
            if (codes == null) continue;
            coded++;
            final a = {for (final x in lay.l1) x.label}, b = {for (final x in lay.l2) x.label};
            for (final (i, c) in codes.indexed) {
              final p = c?.pairs;
              if (c == null) continue;
              if (p == null || p.any((e) => !a.contains(e.$1) || !b.contains(e.$2)) || {for (final e in p) e.$1}.length != p.length) badCode.add('$at #$i ${q.options(lang)[i]}');
            }
            if (!_plainAnswer.contains(q.id) && !MatchAnswerTable.canShow(q, lang)) noAnswer.add('$at ${q.options(lang)[q.answer]}');
          }
        }
      }
      // ignore: avoid_print
      print('$exam: तालिका $tables, कूट-विकल्प वाले $coded, बिना तालिका ${noTable.length}, कूट-दोष ${badCode.length}, उत्तर-तालिका नहीं ${noAnswer.length}');
      expect(noTable, isEmpty, reason: 'दो सूचियाँ हैं पर तालिका नहीं');
      expect(junk, isEmpty);
      expect(badCode, isEmpty, reason: 'विकल्प का अक्षर तालिका में नहीं');
      expect(noAnswer, isEmpty);
    });
  }
}
