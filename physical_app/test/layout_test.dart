// 320×640, अक्षर 1.3 गुना: तीनों थीम, दोनों भाषाएँ; कुछ कटे नहीं, बटन पतले।
import 'package:alfa_physical/app_state.dart';
import 'package:alfa_physical/menu.dart';
import 'package:alfa_physical/onboarding.dart';
import 'package:alfa_physical/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  setUpApp();
  for (final look in kLooks) {
    for (final lang in ['hi', 'en']) {
      testWidgets('320×640 @1.3: $look, $lang', (t) async {
        Future<void> at(AppState st) => show(t, st, w: 320, h: 640, scale: 1.3);
        final st = await open();
        st
          ..setLang(lang)
          ..setLook(look);
        await at(st);
        expect(find.byType(OnboardingScreen), findsOneWidget);
        expectClean(t, 'पहला पन्ना');
        await tap(t, key('slab_T'));
        await tap(t, key('exam_sscgd'));
        await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -600));
        await settle(t);
        expectClean(t, 'पहला पन्ना, नीचे');

        fill(st, lang: lang, look: look);
        await at(st);
        expectClean(t, 'शीर्ष पट्टी', within: find.byType(LangButtons));
        // शीर्ष पट्टी के अक्षर पढ़ने लायक रहें
        final title = t.getRect(find.text('ALFA').first), langs = t.getRect(find.byType(LangButtons));
        expect(title.right <= langs.left, isTrue);
        expect(t.takeException(), isNull);

        await tap(t, key('hd_menu'));
        expectClean(t, 'मेनू', within: find.byType(AppMenu));
        for (final s in find.descendant(of: find.byType(AppMenu), matching: find.byType(Strip)).evaluate()) {
          expect(t.getSize(find.byWidget(s.widget)).height, inInclusiveRange(38, 44.5));
        }
        await tap(t, key('m_backup'));
        expectClean(t, 'बैकअप');
        await t.tapAt(const Offset(160, 20));
        await settle(t);
        await tap(t, key('hd_menu'));
        await tap(t, key('m_wipe'));
        expectClean(t, 'मिटाना');
        await tap(t, key('confirm_no'));
        await tap(t, key('hd_menu'));
        await tap(t, key('m_me'));
        expectClean(t, 'मेरी जानकारी');
        t.state<NavigatorState>(find.byType(Navigator).first).pop();
        await settle(t);
        await tap(t, key('hd_menu'));
        await tap(t, key('m_about'));
        expectClean(t, 'ऐप के बारे में');
        await t.drag(find.byType(ListView).last, const Offset(0, -900));
        await settle(t);
        expectClean(t, 'ऐप के बारे में, नीचे');
        await t.pump(const Duration(seconds: 5));
      });
    }
  }
}
