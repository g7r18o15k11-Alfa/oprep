// सेना का नमूना पेपर: चित्र वाला प्रश्न चित्र सहित खुले, छोटे फ़ोन पर भी; उत्तर और व्याख्या दोनों भाषाओं में।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep/widgets/question_body.dart' show QuestionFigure;

import 'screens_test.dart' show app, seeded, settle, teardown;
import 'support/test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  for (final (w, lang) in [(360.0, 'hi'), (320.0, 'en')]) {
    testWidgets('चित्र वाले 12 प्रश्न ${w.toInt()} $lang', (t) async {
      t.view.physicalSize = Size(w * 2, 1480);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final st = await seeded(t, lang: lang);
      final qs = (await t.runAsync(() async => [
            for (final m in (await st.repo.mocks('agniveer')).where((m) => m.isSample))
              for (final q in (await st.repo.mock('agniveer', m.id))!.questions)
                if (q.img != null) q,
          ]))!;
      expect(qs, hasLength(12));
      for (final q in qs) {
        expect([q.xHi, q.xEn, q.qEn], everyElement(isNotEmpty), reason: q.id);
        await t.runAsync(() => precacheImage(st.repo.diagram(q.img!)!.image, t.binding.rootElement ?? t.element(find.byType(View).first)));
      }
      await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: TestSpec(kind: 'full_paper', exam: 'agniveer', title: 'सेना नमूना पेपर', questions: qs, examMode: true, durationSec: 3600))));
      await settle(t);
      final s = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < qs.length; i++) {
        s.goTo(i);
        await t.runAsync(() => precacheImage(st.repo.diagram(qs[i].img!)!.image, t.element(find.byType(TestScreen))));
        await settle(t);
        expect(find.byType(QuestionFigure), findsOneWidget, reason: qs[i].id);
        expect(t.takeException(), isNull, reason: qs[i].id);
        if (const [1, 4, 8].contains(i)) await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/army_fig_${i}_${w.toInt()}.png'));
      }
      await teardown(t);
    });
  }
}
