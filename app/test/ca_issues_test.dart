// करंट अफ़ेयर्स (निदेशक, 25 दिसं 2026): अंक का ड्रॉप-डाउन + पिछले अंकों तक लगातार स्क्रोल।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/current_affairs.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, loadImages, teardown;

Finder _k(String k) => find.byKey(ValueKey(k));

/// संपत्ति (assets) असली समय में उतरती है
Future<void> _tick(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<AppState> _open(WidgetTester t, {String lang = 'hi', double w = 360, int tab = 1}) async {
  t.view.physicalSize = Size(w, 720);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final st = await seeded(t, lang: lang);
  await t.pumpWidget(app(st, CurrentAffairsScreen(initialTab: tab)));
  await _tick(t);
  return st;
}

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await _tick(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ca_issues/$name.png'));
}

ScrollableState _list(WidgetTester t) => t.state<ScrollableState>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);

  for (final (lang, w) in const [('hi', 320.0), ('hi', 360.0), ('en', 360.0)]) {
    testWidgets('$lang ${w.toInt()}: पट्टी से पिछला अंक चुनें; तीनों टैब वही अंक दिखाएँ', (t) async {
      final st = await _open(t, lang: lang, w: w);
      final all = st.feeds.caIssues;
      expect(all.length, greaterThanOrEqualTo(5));
      expect(all.first.ank, greaterThan(all[1].ank), reason: 'नया पहले');
      await t.tap(_k('ca_issue_dd'));
      await _tick(t);
      for (final i in all) {
        expect(_k('ca_issue_${i.id}'), findsOneWidget);
      }
      await _shot(t, '${lang}_${w.toInt()}_menu');
      await t.tap(_k('ca_issue_${all[2].id}'));
      await _tick(t);
      final b = st.feeds.caIssue(all[2].id)!;
      expect(t.widget<CaHeader>(find.byType(CaHeader)).issue.id, all[2].id);
      expect(find.text(caOneLiners(b, null).first.$2, findRichText: true), findsNothing);
      expect(find.textContaining(caOneLiners(b, null).first.$1, findRichText: true), findsWidgets);
      await _shot(t, '${lang}_${w.toInt()}_old');
      await t.tap(_k('ca_tab_0'));
      await _tick(t);
      expect(t.widget<CaCardView>(find.byType(CaCardView).first).card.title, b.cards.first.title);
      await t.tap(_k('ca_tab_2'));
      await _tick(t);
      expect(find.text(st.s.f('ca_mcq_t', {'n': b.practice!.mcq.length})), findsOneWidget);
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }

  testWidgets('वन-लाइनर: अंक ख़त्म → पट्टी → पिछला अंक, एक बार में एक; ऊपर की पट्टी साथ बदले; अंत में साफ़ सूचना', (t) async {
    final st = await _open(t);
    final all = st.feeds.caIssues;
    expect(st.feeds.caIssue(all[1].id), isNull, reason: 'ऊपर रहते पिछला अंक नहीं उतरता');
    final seen = <String>[];
    var shot = false;
    for (var i = 0; i < 400 && _k('ca_all_done').evaluate().isEmpty; i++) {
      await t.drag(find.byType(CustomScrollView), const Offset(0, -420));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(const Duration(milliseconds: 60));
      final id = t.widget<CaHeader>(find.byType(CaHeader)).issue.id;
      if (seen.isEmpty || seen.last != id) seen.add(id);
      final at = all.indexWhere((x) => x.id == id);
      if (at + 2 < all.length) expect(st.feeds.caIssue(all[at + 2].id), isNull, reason: 'दो अंक आगे का पहले से नहीं उतरता');
      if (!shot && _k('ca_div_${all[1].id}').evaluate().isNotEmpty && t.getRect(_k('ca_div_${all[1].id}')).top < 600) {
        shot = true;
        await _shot(t, 'hi_360_divider');
      }
    }
    expect(shot, isTrue);
    expect(_k('ca_all_done'), findsOneWidget);
    expect(seen, [for (final i in all) i.id], reason: 'पट्टी हर अंक पर क्रम से');
    _list(t).position.jumpTo(0);
    await _tick(t);
    expect(t.widget<CaHeader>(find.byType(CaHeader)).issue.id, all.first.id);
    expect(t.takeException(), isNull);
    await teardown(t);
  });

  testWidgets('तथ्य-कार्ड भी पिछले अंक तक चलते हैं; भाषा बदलने पर जगह बनी रहे', (t) async {
    final st = await _open(t, tab: 0);
    final all = st.feeds.caIssues;
    for (var i = 0; i < 200 && t.widget<CaHeader>(find.byType(CaHeader)).issue.id == all.first.id; i++) {
      await t.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await _tick(t);
    }
    expect(t.widget<CaHeader>(find.byType(CaHeader)).issue.id, all[1].id);
    st.setLang('en');
    await _tick(t);
    expect(t.widget<CaHeader>(find.byType(CaHeader)).issue.id, all[1].id);
    expect(t.takeException(), isNull);
    await teardown(t);
  });
}
