// खंड K (निदेशक, फ़ोन-जाँच 3, 20 दिसं): "हमारे पास NCERT बेस्ड नोट्स और वन-लाइनर हैं, तो NTPC में क्यों नहीं? बाकी परीक्षाओं
// में भी नहीं होगा।" — मिलान-टेस्ट: असली ऐप-पैक (assets/content + assets/master) से हर परीक्षा × (नोट्स, वन-लाइनर, MCQ, PYQ)।
//
// पुराने पैक पर यह fail होता: NTPC/SSC GD में नोट्स 0, वन-लाइनर 0, अध्याय 0 (भाग/टॉपिक ख़ाली); अग्निवीर available=false;
// दरोगा के 746 टॉपिक में 1 नोट।
// अब नियम: (1) हर परीक्षा उपलब्ध, (2) हर विषय में भाग/टॉपिक, (3) परीक्षा-स्तर पर चारों गिनतियाँ > 0 (केवल लिखे अपवाद),
// (4) हर टॉपिक × (नोट्स, वन-लाइनर, MCQ) बटन चालू — अपनी सामग्री या fallbackTabs का रास्ता; बंद केवल तब जब पूरे विषय में
// वह सामग्री होती ही नहीं (साफ़ कारण-पंक्ति, alfaSoonKey) या मास्टर बैंक में उस टॉपिक का नोट नहीं — दोनों गिने जाते हैं।
//
// तालिका: COVERAGE_TABLE=<पथ> flutter test test/k_exam_coverage_test.dart → markdown उस पथ पर (और stdout में)।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/master/master_models.dart';
import 'package:oprep/screens/alfa_soon.dart' show alfaSoonKey;
import 'package:oprep/screens/study.dart' show manifestPyq;

/// परीक्षा-स्तर पर जानबूझकर 0 (कारण सहित) — इसके अलावा कोई 0 = fail
const allowedZero = {
  ('agniveer', 'pyq'): 'असली पिछले पेपर सार्वजनिक नहीं; MCQ = 45 GD + 31 WMP मॉडल पेपर (kcov_no_pyq_model)',
};

class Row {
  Row(this.exam);
  final String exam;
  int subjects = 0, topics = 0, notesTopics = 0, packNotes = 0, masterNotes = 0, ol = 0, olFiles = 0, mcq = 0, pyq = 0;
  int btnOk = 0;
  final Map<String, int> off = {}; // कारण → (टॉपिक × बटन) गिनती
  final List<String> problems = [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = ContentRepo(const AssetContentSource(), decoder: syncDecoder);
  late List<ExamEntry> index;
  late MasterTree tree;
  final rows = <String, Row>{};

  setUpAll(() async {
    index = await repo.index();
    final raw = gzip.decode(File('assets/master/tree.json.gz').readAsBytesSync());
    tree = MasterTree.fromJson(jsonDecode(utf8.decode(raw)) as Map<String, dynamic>);
    for (final e in index) {
      final r = rows[e.id] = Row(e.id);
      if (!e.available) {
        r.problems.add('available=false');
        continue;
      }
      final m = await repo.manifest(e.id);
      r.subjects = m.subjects.length;
      for (final s in m.subjects) {
        if (s.chapters.isEmpty) r.problems.add('${s.id}: भाग/टॉपिक 0');
        r.olFiles += (await repo.oneliners(e.id, s.id)).length;
      }
      final tps = m.subjects.expand((s) => s.topics).toList();
      r.topics = tps.length;
      r.packNotes = tps.where((t) => t.notes).length;
      r.masterNotes = tps.where((t) => !t.notes && t.noteKinds.isNotEmpty).length;
      r.notesTopics = tps.where((t) => t.hasNotes).length;
      r.ol = m.subjects.fold(0, (a, s) => a + s.ol);
      r.mcq = m.subjects.fold(0, (a, s) => a + s.q);
      r.pyq = manifestPyq(m);
      // मास्टर-लिंक सच्चे हों: mt पेड़ में हो, nk = उस टॉपिक के नोट्स के प्रकार
      for (final t in tps.where((t) => t.mt != null)) {
        final mt = tree.topicByCode[t.mt!];
        if (mt == null) {
          r.problems.add('${t.id}: mt ${t.mt} पेड़ में नहीं');
        } else if (t.noteKinds.any((k) => !mt.notes.any((n) => n.kind == k))) {
          r.problems.add('${t.id}: nk ${t.noteKinds} पर पेड़ में नहीं');
        }
      }
      // हर टॉपिक × 3 बटन
      for (final t in tps) {
        final p = resolvePick(m, sub: t.chapter.subject.id, chapter: t.chapter.id, topic: t.id);
        expect(p.topic, same(t), reason: '${e.id}/${t.id} चुनाव');
        final open = enabledTabs(p);
        final fb = fallbackTabs(p);
        for (var i = 0; i < 3; i++) {
          if (open.contains(i) || fb.containsKey(i)) {
            r.btnOk++;
            continue;
          }
          final why = i < 2 ? alfaSoonKey(m, i, pick: p) : 'pk_no_mcq';
          final k = '${const ['नोट्स', 'वन-लाइनर', 'MCQ'][i]}: $why';
          r.off[k] = (r.off[k] ?? 0) + 1;
        }
      }
    }
  });

  test('हर परीक्षा उपलब्ध, हर विषय में भाग/टॉपिक, मास्टर-लिंक सच्चे', () {
    for (final r in rows.values) {
      expect(r.problems, isEmpty, reason: '${r.exam}: ${r.problems.take(5)}');
    }
  });

  test('परीक्षा × (नोट्स, वन-लाइनर, MCQ, PYQ) > 0 — केवल लिखे अपवाद', () {
    for (final r in rows.values) {
      final v = {'notes': r.notesTopics, 'ol': r.ol, 'mcq': r.mcq, 'pyq': r.pyq};
      for (final e in v.entries) {
        if (allowedZero.containsKey((r.exam, e.key))) continue;
        expect(e.value, greaterThan(0), reason: '${r.exam}: ${e.key} = 0 (बटन ख़ाली)');
      }
      expect(r.olFiles, r.ol, reason: '${r.exam}: manifest की वन-लाइनर गिनती = फ़ाइलों में वन-लाइनर');
    }
  });

  test('हर टॉपिक के तीनों बटन चालू — बंद केवल साफ़ कारण वाले अपवाद (≤ 15%)', () {
    for (final r in rows.values) {
      if (r.topics == 0) continue;
      // MCQ कभी बंद नहीं (विषय के प्रश्न हैं तो fallback)
      expect(r.off.keys.where((k) => k.startsWith('MCQ')), isEmpty, reason: '${r.exam}: ${r.off}');
      // वन-लाइनर बंद केवल "इस विषय के वन-लाइनर नहीं होते" वाले विषय में
      expect(r.off.keys.where((k) => k.startsWith('वन-लाइनर') && !k.endsWith('kcov_no_ol_subject')), isEmpty, reason: '${r.exam}: ${r.off}');
      final offN = r.off.values.fold(0, (a, b) => a + b);
      expect(offN / (r.topics * 3), lessThan(.15), reason: '${r.exam}: बंद बटन बहुत ज़्यादा ${r.off}');
    }
  });

  tearDownAll(() {
    final b = StringBuffer()
      ..writeln('# परीक्षा-वार पढ़ाई-सामग्री मिलान (खंड K, ऐप-पैक से; `test/k_exam_coverage_test.dart`)')
      ..writeln()
      ..writeln('| परीक्षा | विषय | टॉपिक | नोट्स (टॉपिक) = पैक ALFA + मास्टर NCERT/ALFA | वन-लाइनर | MCQ | PYQ | टॉपिक×बटन चालू | बंद (कारण-पंक्ति सहित) |')
      ..writeln('|---|---:|---:|---|---:|---:|---:|---:|---|');
    for (final r in rows.values) {
      final off = r.off.entries.map((e) => '${e.key} ×${e.value}').join('; ');
      final pyq = allowedZero.containsKey((r.exam, 'pyq')) && r.pyq == 0 ? '0 ⚠ ${allowedZero[(r.exam, 'pyq')]}' : '${r.pyq}';
      b.writeln('| ${r.exam} | ${r.subjects} | ${r.topics} | ${r.notesTopics} = ${r.packNotes} + ${r.masterNotes} | ${r.ol} | ${r.mcq} | $pyq | '
          '${r.btnOk}/${r.topics * 3} | ${off.isEmpty ? '—' : off} |');
    }
    final md = b.toString();
    // ignore: avoid_print
    print(md);
    final out = Platform.environment['COVERAGE_TABLE'];
    if (out != null && out.isNotEmpty) File(out).writeAsStringSync(md);
  });
}
