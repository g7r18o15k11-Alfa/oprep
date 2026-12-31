// 25 दिसं 2026: टॉपिक-पन्ने का "इस टॉपिक के PYQ" पूरे बैंक के PYQ खोलता था। अब केवल उसी टॉपिक के, और PYQ न हों तो बटन बंद।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/engine/qfilter.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/topic.dart';

import 'screens_test.dart' show app, seeded, settle, teardown;

void main() {
  for (final exam in const ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
    testWidgets('$exam: हर टॉपिक की PYQ-गिनती असली प्रश्नों से मिलती है; अभ्यास में केवल उसी टॉपिक के', (t) async {
      final st = await seeded(t);
      final bad = <String>[];
      await t.runAsync(() async {
        final m = await st.repo.manifest(exam);
        var i = 0;
        for (final Topic x in m.topicById.values) {
          final real = (await st.repo.topicQuestions(exam, x)).where((q) => q.origin == 'pyq').length;
          if ((countFor(x.pyc) > 0) != (real > 0)) bad.add('${x.id}: ${countFor(x.pyc)}/$real');
          if (real > 0 && i++ % 15 == 0) {
            final spec = await Launch.pyqPractice(st, exam, topic: x.id);
            expect(spec!.questions, isNotEmpty);
            expect(spec.questions.every((q) => q.origin == 'pyq' && q.topic == x.id), isTrue, reason: x.id);
          }
        }
      });
      expect(bad, isEmpty);
      await teardown(t);
    });
  }

  testWidgets('बटन दबाने पर उसी टॉपिक का टेस्ट खुलता है', (t) async {
    final st = await seeded(t);
    final m = (await t.runAsync(() => st.repo.manifest('sipahi')))!;
    final topic = m.topicById.values.firstWhere((x) => countFor(x.pyc) > 2);
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final old = GamePractice.opener;
    GamePractice.opener = (c, {required config, required request, openExamRunner}) async => null;
    addTearDown(() => GamePractice.opener = old);
    await t.pumpWidget(app(st, TopicScreen(exam: 'sipahi', topic: topic)));
    await settle(t);
    final b = find.text(st.s.t('topic_pyq'));
    await t.ensureVisible(b);
    await t.tap(b);
    await settle(t);
    final r = GamePractice.last!;
    expect(r.spec.questions.every((q) => q.topic == topic.id && q.origin == 'pyq'), isTrue);
    await teardown(t);
  });
}
