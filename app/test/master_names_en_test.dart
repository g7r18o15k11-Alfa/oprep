import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/label_en.dart';
import 'package:oprep/master/master_models.dart';

final _dev = RegExp(r'[\u0900-\u097F]');
Object? _gz(String p) => jsonDecode(utf8.decode(gzip.decode(File(p).readAsBytesSync())));

/// निदेशक, 25 दिसं: English मोड में विषय, भाग, टॉपिक के नाम हिंदी में न आएँ। मास्टर बैंक का हर नाम जाँचता है।
void main() {
  setUpAll(() => MasterNames.en = (jsonDecode(File('assets/master/names_en.json').readAsStringSync()) as Map).cast<String, String>());
  tearDownAll(() => MasterNames.en = const {});

  test('मास्टर बैंक: हर विषय, अध्याय, टॉपिक, उप-टॉपिक और नोट का नाम English में', () {
    final t = MasterTree.fromJson(_gz('assets/master/tree.json.gz') as Map<String, dynamic>);
    final bad = <String>[];
    var n = 0;
    void see(String s) {
      n++;
      if (s.trim().isEmpty || _dev.hasMatch(s)) bad.add(s);
    }

    for (final s in t.subjects) {
      see(s.name('en'));
      for (final c in s.chapters) {
        see(c.name('en'));
        for (final tp in c.topics) {
          see(tp.name('en'));
          tp.notes.map((x) => x.name('en')).forEach(see);
          for (final u in tp.subs) {
            see(u.name('en'));
            u.notes.map((x) => x.name('en')).forEach(see);
          }
        }
      }
    }
    expect(bad, isEmpty);
    expect(n, greaterThan(1800));
  });

  test('क्रम-संख्या बनी रहती है, हिंदी मोड में नाम जैसा था वैसा', () {
    expect(MasterNames.of('1.1 इतिहास के स्रोत और कालक्रम', 'en'), startsWith('1.1 Sources'));
    expect(MasterNames.of('इतिहास के स्रोत', 'hi'), 'इतिहास के स्रोत');
    expect(MasterNames.of('ऐसा नाम जो नहीं है', 'en'), 'ऐसा नाम जो नहीं है');
  });

  test('साथ आए मास्टर प्रश्नों के PYQ-लेबल English में', () {
    final bad = <String>{};
    for (final f in Directory('assets/master/subjects').listSync(recursive: true).whereType<File>()) {
      for (final q in ((_gz(f.path) as Map)['q'] as List)) {
        for (final o in MQuestion((q as Map).cast<String, dynamic>()).occ) {
          if (_dev.hasMatch(pyqLabelEn(o.label))) bad.add(o.label);
        }
      }
    }
    expect(bad, isEmpty);
  });

  test('पेपर का नाम: अंदर की टिप्पणी नहीं, English पूरी', () {
    final p = MasterPaperMeta({'hi': 'BPSSC बिहार पुलिस दरोगा (SI) · पुलिस अवर निरीक्षक · अस्पष्ट (पुस्तक में केवल "परीक्षा") — 17.12.2023, पाली 2'});
    expect(p.title('hi'), 'BPSSC बिहार पुलिस दरोगा (SI) · पुलिस अवर निरीक्षक — 17.12.2023, पाली 2');
    expect(p.title('en'), 'BPSSC Bihar Police Daroga (SI) · Police SI — 17.12.2023, Shift 2');
  });
}
