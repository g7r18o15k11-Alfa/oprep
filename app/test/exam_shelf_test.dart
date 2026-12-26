// निदेशक, 26 दिसंबर 2026: जिस परीक्षा का नाम दिखे उसके हर टॉपिक में उसका अपना ALFA नोट, वन-लाइनर और MCQ हों;
// अभी केवल केंद्र और बिहार, बाकी राज्य छिपे रहें (मिटें नहीं)।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/exam_shelf.dart';
import 'package:oprep/master/master_models.dart';

/// पहले से चालू पाँच परीक्षाओं की बची कमी (सामग्री बन रही है)। यह संख्या केवल घटे। नई परीक्षा यहाँ कभी न जोड़ें: उसमें कमी 0 हो।
const known = <String, ({int alfa, int ol, int mcq})>{
  'sipahi': (alfa: 0, ol: 0, mcq: 0),
  'daroga': (alfa: 0, ol: 0, mcq: 1), // MCQ: "आकृति वर्गीकरण" को चित्र चाहिए
  'ntpc': (alfa: 0, ol: 0, mcq: 0),
  'sscgd': (alfa: 0, ol: 0, mcq: 0),
  'agniveer': (alfa: 0, ol: 0, mcq: 0),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final reg = MasterRegistry.fromJson(jsonDecode(utf8.decode(gzip.decode(File('assets/master/registry.json.gz').readAsBytesSync()))) as Map<String, dynamic>);
  final shown = [for (final e in reg.exams) if (examShown(e.id)) e.id];

  test('मास्टर बैंक की हर परीक्षा का राज्य तय है; दूसरे राज्यों की परीक्षा छिपी, पर बैंक में मौजूद', () {
    for (final e in reg.exams) {
      expect(examShelf, contains(e.id));
    }
    for (final id in ['up_constable', 'up_si', 'upsssc', 'uppsc', 'mppsc', 'rpsc', 'state_psc']) {
      expect(reg.exam(id), isNotNull);
      expect(examShown(id), isFalse, reason: id);
    }
    expect(shown, unorderedEquals(allExams)); // ऊपर का ड्रॉपडाउन और मास्टर बैंक एक ही सूची दिखाएँ
  });

  test('दिखने वाली हर परीक्षा के हर टॉपिक में ALFA नोट, वन-लाइनर, MCQ', () async {
    final repo = ContentRepo(const AssetContentSource(), decoder: syncDecoder);
    final over = <String>[];
    for (final id in allExams) {
      final m = await repo.manifest(id);
      expect([for (final s in m.subjects) if (s.topics.isEmpty) '$id ${s.id}'], isEmpty, reason: 'ख़ाली विषय सूची में न दिखे');
      final tps = m.subjects.expand((s) => s.topics).toList();
      final k = known[id] ?? (alfa: 0, ol: 0, mcq: 0);
      final alfa = tps.where((t) => !t.notes).toList(), ol = tps.where((t) => t.ol == 0).toList(), mcq = tps.where((t) => t.q == 0).toList();
      // ignore: avoid_print
      print('$id: टॉपिक ${tps.length}, बिना ALFA नोट ${alfa.length}, बिना वन-लाइनर ${ol.length}, बिना MCQ ${mcq.length}');
      if (alfa.length > k.alfa) over.add('$id ALFA नोट: ${alfa.map((t) => t.id)}');
      if (ol.length > k.ol) over.add('$id वन-लाइनर: ${ol.map((t) => t.id)}');
      if (mcq.length > k.mcq) over.add('$id MCQ: ${mcq.map((t) => t.id)}');
    }
    expect(over, isEmpty);
  });
}
