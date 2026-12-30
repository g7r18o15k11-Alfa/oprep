// "+" वाले अभ्यास मॉक: पैटर्न, कोई प्रश्न दोबारा नहीं (बने-बनाए मॉक सहित), प्रश्न ख़त्म होने पर अधूरा पेपर नहीं, और गिनती।
//   flutter test test/papergen/practice_mocks_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';
import 'package:oprep/screens/question_peek.dart' show findQuestion;

import '../screens_test.dart' show seeded;

/// नए छात्र के लिए कम-से-कम इतने नए मॉक (25 दिसं 2026 की सामग्री पर गिने हुए से थोड़ा कम)
const least = {'sipahi': 1, 'daroga': 1, 'ntpc': 1, 'sscgd': 1, 'agniveer': 1, 'bssc': 1, 'ssc_chsl': 1, 'ssc_cgl': 1, 'capf': 1, 'rpf': 1, 'alp': 1, 'rrb_groupd': 1, 'ntpc_cbt2': 1, 'ssc_mts': 1, 'ssc_cpo': 1, 'bpsc': 1, 'bpsc_ldc': 1, 'bpsc_aedo': 1, 'bihar_civil_court': 1, 'nda': 1, 'cds': 1, 'upsc_prelims': 1, 'vidhan_parishad': 1, 'patna_high_court': 1, 'bihar_fireman_homeguard': 1, 'bssc_office_attendant': 1, 'bssc_field_assistant': 1, 'bssc_ldc_welfare': 1, 'ssc_matric': 1, 'ssc_steno': 1};

/// हर परीक्षा के असली पेपरों से करंट अफेयर्स की गिनती (n) और क्षेत्रों का भार
final real = jsonDecode(File('../content/fixes/mock_ca.json').readAsStringSync()) as Map;

String norm(String s) => s.replaceAll(RegExp(r'[^\w\u0900-\u097f]+'), '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true));

  for (final exam in least.keys) {
    for (final lang in ['hi', 'en']) {
      testWidgets('$exam $lang: प्रश्न ख़त्म होने तक मॉक', (t) async {
        final st = await seeded(t, lang: lang);
        await t.runAsync(() async {
          final pm = PracticeMocks(st);
          final (list, short) = await pm.exhaust(exam, lang);
          final shape = (await pm.shape(exam))!;
          // ignore: avoid_print
          print('गिनती $exam $lang ${list.length} (ख़त्म: $short)');
          expect(list.length, greaterThanOrEqualTo(least[exam]!));
          final built = <String>{}, seen = <String>{}, texts = <String>{};
          for (final m in await st.repo.mocks(exam)) {
            if (!m.isPyq) built.addAll([for (final q in (await st.repo.mock(exam, m.id))!.questions) q.id]);
          }
          Map<String, int>? first;
          final pool = jsonDecode(utf8.decode(gzip.decode(File('assets/content/$exam/practice.json.gz').readAsBytesSync()))) as Map;
          final byId = {for (final r in pool['q'] as List) (r as List)[0]: r}, topics = pool['topics'] as List;
          final need = (real[exam] as Map)['n'] as int;
          final weight = <String, double>{};
          for (final t in topics) {
            if ((t as List).length > 2) weight.update('${t[2]}', (v) => v + (t[1] as num), ifAbsent: () => (t[1] as num).toDouble());
          }
          final whole = weight.values.fold(0.0, (a, b) => a + b);
          for (final m in list) {
            final qs = await pm.questions(exam, m);
            expect(qs.length, shape.n, reason: 'मॉक ${m.n} ${{for (final x in m.ids) x[3]}.difference({for (final q in qs) q.id})}');
            // करंट अफेयर्स: असली पेपर जितने, एक घटना से एक, और पहले 5 मॉक में किसी क्षेत्र से उसके भार से ज़्यादा नहीं
            final ca = [for (final x in m.ids) if (byId[x[3]]![1] == 'current_affairs') byId[x[3]]!];
            expect(ca.length, need, reason: 'मॉक ${m.n}: करंट अफेयर्स');
            final events = [for (final r in ca) if (r.length > 11) ...r[11] as List];
            expect(events.toSet().length, events.length, reason: 'मॉक ${m.n}: एक घटना से दो प्रश्न');
            final area = <String, int>{};
            for (final r in ca) {
              area.update('${topics[r[2] as int][2]}', (v) => v + 1, ifAbsent: () => 1);
            }
            if (m.n <= 5) area.forEach((a, c) => expect(c, lessThanOrEqualTo(math.max(1, (need * weight[a]! / whole).ceil())), reason: 'मॉक ${m.n}: $a से $c'));
            final count = <String, int>{};
            for (final q in qs) {
              expect(seen.add(q.id), isTrue, reason: 'दोबारा: ${q.id}');
              expect(built.contains(q.id), isFalse, reason: 'बने मॉक का: ${q.id}');
              expect(texts.add('${{'maths', 'reasoning'}.contains(q.subject) ? q.text(lang) : norm(q.text(lang))}|${q.options(lang)[q.answer]}'), isTrue, reason: 'वही सवाल: ${q.id} ${q.text(lang)}');
              expect(q.options(lang).length, 4);
              if (!{'hindi', 'english'}.contains(q.subject)) expect(q.hasText(lang), isTrue, reason: q.id);
              count[q.subject] = (count[q.subject] ?? 0) + 1;
            }
            if (exam != 'agniveer') {
              first ??= count;
              expect(count, first, reason: 'पैटर्न ${m.n}');
            }
          }
        });
      }, timeout: const Timeout(Duration(minutes: 3)));
    }
  }

  testWidgets('दूसरी परीक्षा के बैंक से आए प्रश्न: इसी परीक्षा के विषय में गिने जाएँ और ग़लती-डायरी में मिलें', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      for (final exam in ['sscgd', 'daroga', 'rrb_groupd', 'ntpc_cbt2']) {
        final pm = PracticeMocks(st);
        final man = await st.repo.manifest(exam);
        var lent = 0;
        for (var i = 0; i < 3; i++) {
          final m = await pm.make(exam);
          for (final q in await pm.questions(exam, m)) {
            expect(man.subject(q.subject), isNotNull, reason: '$exam ${q.id}: ${q.subject}');
            if (!m.ids.any((x) => x[3] == q.id && x[0] != exam)) continue;
            lent++;
            final found = await findQuestion(st.repo, exam: exam, subject: q.subject, topic: q.topic, id: q.id);
            expect(found?.id, q.id);
            expect(found!.subject, q.subject);
          }
        }
        expect(lent, greaterThan(0), reason: exam);
      }
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('सहेजना, दोबारा वही पेपर, हल किए प्रश्न और दिए PYQ पेपर के प्रश्न बाहर', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      final pm = PracticeMocks.of(st);
      final a = await pm.make('sipahi');
      final b = await pm.make('sipahi');
      expect([a.n, b.n], [1, 2]);
      expect({for (final x in a.ids) x[3]}.intersection({for (final x in b.ids) x[3]}), isEmpty);
      final again = PracticeMocks(st).made('sipahi');
      expect([for (final m in again) m.ids], [a.ids, b.ids]);
      // अभ्यास में हल किए: अगले मॉक में नहीं
      final done = <String>{};
      final man = await st.repo.manifest('sipahi');
      for (final s in man.subjects.take(3)) {
        for (final Question q in (await st.repo.subjectQuestions('sipahi', s)).take(400)) {
          st.progress.answer('sipahi', q, true, save: false);
          done.add(q.id);
        }
      }
      final c = await pm.make('sipahi');
      expect({for (final x in c.ids) '${x[3]}'}.intersection(done), isEmpty);
      final spec = (await pm.spec('sipahi', c))!;
      expect(spec.questions.length, 100);
      expect(spec.ref, 'pm:sipahi:3');
    });
  });
}
