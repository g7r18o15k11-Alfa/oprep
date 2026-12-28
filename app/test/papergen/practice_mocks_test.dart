// "+" वाले अभ्यास मॉक: पैटर्न, कोई प्रश्न दोबारा नहीं (बने-बनाए मॉक सहित), प्रश्न ख़त्म होने पर अधूरा पेपर नहीं, और गिनती।
//   flutter test test/papergen/practice_mocks_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';

import '../screens_test.dart' show seeded;

/// नए छात्र के लिए कम-से-कम इतने नए मॉक (25 दिसं 2026 की सामग्री पर गिने हुए से थोड़ा कम)
const least = {'sipahi': 1, 'daroga': 1, 'ntpc': 1, 'sscgd': 1, 'agniveer': 1, 'bssc': 1, 'ssc_chsl': 1, 'ssc_cgl': 1, 'capf': 1, 'rpf': 1, 'alp': 1, 'rrb_groupd': 1, 'ntpc_cbt2': 1, 'ssc_mts': 1, 'ssc_cpo': 1, 'bpsc': 1, 'bpsc_ldc': 1, 'bpsc_aedo': 1, 'bihar_civil_court': 1};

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
          for (final m in list) {
            final qs = await pm.questions(m);
            expect(qs.length, shape.n, reason: 'मॉक ${m.n} ${{for (final x in m.ids) x[3]}.difference({for (final q in qs) q.id})}');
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
