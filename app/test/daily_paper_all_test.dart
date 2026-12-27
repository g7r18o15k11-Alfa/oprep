// "आज का मिशन: पूरा पेपर दो" हर परीक्षा में सच में खुले, उसी परीक्षा के समय और अंकों से (27 दिसं: अग्निवीर में बटन मरा हुआ था)।
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/screens/game_practice.dart' show kCommissionMarking;
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/test_runner.dart';

import 'screens_test.dart' show seeded, teardown;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final exam in kCommissionMarking.keys) {
    for (final lang in ['hi', 'en']) {
      testWidgets('$exam $lang: रोज़ का पूरा पेपर', (t) async {
        final st = await seeded(t, lang: lang);
        TestSpec? spec;
        await t.runAsync(() async => spec = await Launch.dailyPaper(st, exam));
        expect(spec, isNotNull);
        final n = spec!.questions.length;
        expect(n, greaterThanOrEqualTo(exam == 'agniveer' ? 50 : 40));
        expect({for (final q in spec!.questions) q.id}.length, n, reason: 'कोई प्रश्न दो बार नहीं');
        expect(spec!.perCorrect, kCommissionMarking[exam]!.$1);
        expect(spec!.perWrong, closeTo(kCommissionMarking[exam]!.$2, .01));
        expect(spec!.durationSec! / n, inInclusiveRange(30, 130));
        if (exam == 'agniveer') expect(spec!.durationSec, 3600);
        await teardown(t);
      });
    }
  }
}
