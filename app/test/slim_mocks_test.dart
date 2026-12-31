// बिल्ड में मॉक छोटे रूप में जाते हैं (tools/ci/slim_mocks.py): ऐप उन्हें खोले तो हर प्रश्न पूरी फ़ाइल वाले जैसा ही हो।
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/repo.dart';

class _Dir implements ContentSource {
  _Dir(this.root);
  final String root;
  @override
  bool get isLocal => true;
  @override
  Future<Uint8List> load(String path) => File('$root/$path').readAsBytes();
}

void main() {
  test('हर परीक्षा का हर मॉक: छोटा रूप खोलने पर वही प्रश्न, वही क्रम', () async {
    final tmp = Directory.systemTemp.createTempSync('slim');
    addTearDown(() => tmp.deleteSync(recursive: true));
    expect(Process.runSync('cp', ['-r', 'assets/content/.', tmp.path]).exitCode, 0);
    final r = Process.runSync('python3', ['-I', '../tools/ci/slim_mocks.py', tmp.path]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    final full = ContentRepo(_Dir('assets/content'), decoder: syncDecoder), slim = ContentRepo(_Dir(tmp.path), decoder: syncDecoder);
    var n = 0, refs = 0;
    for (final d in tmp.listSync().whereType<Directory>()) {
      final exam = d.path.split('/').last;
      final dir = Directory('${d.path}/mocks');
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync().whereType<File>()) {
        final id = f.path.split('/').last.replaceAll('.json.gz', '');
        if (id == 'index') continue;
        final raw = File('assets/content/$exam/mocks/$id.json.gz').readAsBytesSync();
        final want = ((jsonDecode(utf8.decode(gzip.decode(raw))) as Map)['questions'] as List).cast<Map>();
        final a = (await full.mock(exam, id))!, b = (await slim.mock(exam, id))!;
        expect([for (final q in b.questions) q.id], [for (final q in want) q['id']], reason: '$exam $id');
        for (final (i, q) in a.questions.indexed) {
          final p = b.questions[i];
          expect([p.subject, p.chapter, p.topic, p.answer, p.year], [q.subject, q.chapter, q.topic, q.answer, q.year], reason: q.id);
            expect([p.qHi, p.qEn, p.xHi, p.xEn, p.pyqLabel, ...?p.oHi, '|', ...?p.oEn, p.qt, p.df, p.origin], [q.qHi, q.qEn, q.xHi, q.xEn, q.pyqLabel, ...?q.oHi, '|', ...?q.oEn, q.qt, q.df, q.origin], reason: q.id);
        }
        n++;
        refs += ((jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))) as Map)['questions'] as List).where((e) => e is String || (e as Map).containsKey('@')).length;
      }
    }
    // ignore: avoid_print
    print('मॉक $n, पते $refs');
    expect(refs, greaterThan(30000));
  });
}
