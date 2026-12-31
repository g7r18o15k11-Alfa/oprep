// 30 दिसंबर 2026: 11 नई परीक्षाएँ। हर टॉपिक में नोट, वन-लाइनर, MCQ; अंक, समय और कटौती info.json (स्रोत) वाली; असली पेपर पूरे; English पूरी।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/exam_shelf.dart';
import 'package:oprep/screens/game_practice.dart' show kCommissionMarking;

/// परीक्षा → (टॉपिक, असली पेपर, अभ्यास मॉक के प्रश्न)
const exams = <String, (int, int, int)>{
  'nda': (239, 24, 150), 'cds': (271, 25, 120), 'upsc_prelims': (234, 23, 100), 'vidhan_parishad': (125, 3, 100), 'patna_high_court': (119, 3, 100), //
  'bihar_fireman_homeguard': (152, 3, 100), 'bssc_office_attendant': (93, 3, 100), 'bssc_field_assistant': (95, 1, 150), 'bssc_ldc_welfare': (33, 1, 50), //
  'ssc_matric': (232, 23, 100), 'ssc_steno': (231, 18, 200),
};
final _dev = RegExp('[\u0904-\u0963]');

dynamic _gz(String p) => jsonDecode(utf8.decode(gzip.decode(File('assets/content/$p.json.gz').readAsBytesSync())));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: exam, value: (topics, papers, size)) in exams.entries) {
    test('$exam: टॉपिक, प्रश्न, English और असली पेपर', () async {
      expect(allExams, contains(exam));
      expect(examShown(exam), isTrue);
      final m = await ContentRepo(const AssetContentSource(), decoder: syncDecoder).manifest(exam);
      expect(m.topicById.length, topics);
      final ids = <String>{}, bad = <String>[];
      for (final s in m.subjects) {
        final ol = (_gz('$exam/ol/${s.id}') as List).cast<Map>();
        expect(ol.length, s.topics.fold(0, (a, t) => a + t.ol), reason: s.id);
        for (final r in ol) {
          if ('${r['x']}'.isEmpty || '${r['xe'] ?? ''}'.isEmpty) bad.add('वन-लाइनर ${r['id']}');
        }
        for (var i = 0; i < s.parts; i++) {
          for (final q in (_gz('$exam/q/${s.id}/$i') as List).cast<Map>()) {
            expect(ids.add('${q['id']}'), isTrue, reason: 'दोहराया ${q['id']}');
            expect((q['o'] as List).length, 4, reason: '${q['id']}');
            expect(m.topicById, contains(q['t']));
            if (s.id != 'hindi' && ((q['qe'] ?? '') == '' || (q['xe'] ?? '') == '')) bad.add('English ${q['id']}');
            if (s.id != 'hindi' && s.id != 'english' && _dev.hasMatch('${q['qe']}'.replaceAll(RegExp("['‘“\"][^'’”\"]*['’”\"]"), ''))) bad.add('देवनागरी ${q['id']}');
            if ('${q['x']}'.isEmpty) bad.add('व्याख्या ${q['id']}');
          }
        }
      }
      for (final t in m.topicById.values) {
        if (!t.hasNotes || t.ol == 0 || t.q == 0) bad.add('${t.id}: नोट ${t.hasNotes}, वन-लाइनर ${t.ol}, MCQ ${t.q}');
      }
      expect(bad, isEmpty);
      final index = (_gz('$exam/mocks/index') as List).cast<Map>();
      expect(index.length, papers);
      // अलग आकार के पर्चे (NDA गणित, CSAT, एक खंड वाली पालियाँ) भी सूची में दिखें, अपने ही आकार से
      final shown = await ContentRepo(const AssetContentSource(), decoder: syncDecoder).mocks(exam);
      expect(shown.length, papers);
      for (final k in index) {
        expect(shown.firstWhere((x) => x.id == k['id']).totalQ, k['total_q'], reason: '${k['id']}');
      }
      for (final k in index) {
        final qs = ((_gz('$exam/mocks/${k['id']}') as Map)['questions'] as List).cast<Map>();
        expect(qs.length, k['n'], reason: '${k['id']}');
        expect(k['n'], greaterThanOrEqualTo((k['total_q'] as int) * .8), reason: '${k['id']}');
        expect(ids.containsAll(qs.map((q) => '${q['id']}')), isTrue, reason: '${k['id']}');
        expect(qs.every((q) => q['or'] == 'pyq'), isTrue, reason: '${k['id']}');
        expect(k['duration_min'], lessThanOrEqualTo(k['orig_duration_min'] as int), reason: '${k['id']}');
      }
    });

    test('$exam: अंक, समय, कटौती एक ही स्रोत से', () {
      final w = ((_gz('$exam/info') as Map)['rules'] as Map)['written'] as Map;
      final b = _gz('$exam/blueprint') as Map;
      expect(b['total_q'], size);
      expect((b['counts'] as Map).values.fold<int>(0, (a, v) => a + (v as int)), size);
      expect((w['questions'], w['duration_min']), (b['total_q'], b['duration_min']));
      expect(b['marks_per_q'], closeTo((w['marks_per_q'] as num).toDouble(), .001));
      expect(b['negative'], closeTo((w['negative'] as num).toDouble(), .001));
      final (mark, neg) = kCommissionMarking[exam]!;
      expect(mark, closeTo((w['marks_per_q'] as num).toDouble(), .001));
      expect(neg, closeTo((w['negative'] as num).toDouble(), .001));
      expect('${w['source_url']}', startsWith('http'));
    });
  }

  test('manifest की गिनती ऋण में नहीं (सामग्री-कड़ी दोबारा चलने पर न खिसके)', () {
    for (final e in allExams) {
      for (final s in ((_gz('$e/manifest') as Map)['subjects'] as List).cast<Map>()) {
        expect(s['loose'] ?? 0, greaterThanOrEqualTo(0), reason: '$e ${s['id']}');
        for (final MapEntry(:key, :value) in ((s['pyc'] ?? const {}) as Map).entries) {
          expect((value as List).every((n) => (n as int) >= 0), isTrue, reason: '$e ${s['id']} pyc $key $value');
        }
      }
    }
  });
}
