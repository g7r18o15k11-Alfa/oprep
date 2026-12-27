// निदेशक (27 दिसं 2026): "हर टैब टच करते ही पहले डाटा दिखाएगी … उसी डाटा के नीचे में बटन दे दीजिए"
// प्रगति पन्ने की हर छूने वाली चीज़: पहले वहीं डेटा (पन्ना नहीं बदलता), फिर बटन से सही जगह; एक समय में एक ही खुली।
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/progress/compact.dart';
import 'package:oprep/widgets/progress/details.dart';

import 'progress_fx_test.dart' show makeState, Level;
import 'screens_test.dart' show app, settle, teardown, loadImages;
import 'support/test_fonts.dart';

Finder _k(String k) => find.byKey(ValueKey(k));

const _rows = ['today', 'week', 'q', 'coins', 'mistakes', 'tests'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });

  Future<AppState> open(WidgetTester t, {String lang = 'hi', double w = 360, double h = 760, double font = 1, Level level = Level.adv}) async {
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    t.view.physicalSize = Size(w * 2, h * 2);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = font;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    ProgressTab.tipsEnabled = false;
    addTearDown(() => ProgressTab.tipsEnabled = true);
    ProgressTab.lastRoute = null;
    final st = await makeState(t, lang: lang, level: level);
    st.streakCelebrated = 1000;
    await t.runAsync(() => st.repo.manifest(st.exam));
    await t.pumpWidget(app(st, const HomeShell()));
    await settle(t);
    t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
    await settle(t);
    await t.pump(const Duration(seconds: 9));
    await settle(t);
    return st;
  }

  Future<void> touch(WidgetTester t, Finder f) async {
    final list = find.descendant(of: find.byType(ProgressTab), matching: find.byType(Scrollable)).first;
    if (f.evaluate().isEmpty) {
      t.state<ScrollableState>(list).position.jumpTo(0);
      await t.pump();
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 150, scrollable: list);
    }
    await t.ensureVisible(f);
    await settle(t);
    await t.tap(f);
    await t.pump(); // पट्टी खुले
    await t.pump(const Duration(milliseconds: 400));
    await settle(t);
  }

  /// खुला डिब्बा पूरा दिखे (या उससे लंबा हो तो ऊपर से), बटन न छिपे
  void whole(WidgetTester t, String id, double w) {
    final r = t.getRect(_k('pgd_$id'));
    final view = t.getRect(find.byType(ProgressTab));
    expect(r.left, greaterThanOrEqualTo(0), reason: id);
    expect(r.right, lessThanOrEqualTo(w), reason: id);
    if (r.height < view.height - 60) expect(r.top, greaterThanOrEqualTo(view.top - 1), reason: '$id: ऊपर से कटा');
    // चार्ट वाला डिब्बा अपनी पट्टी समेत स्क्रीन से लंबा हो तो पट्टी ऊपर दिखती रहे, नीचे का हिस्सा खिसकाकर
    final head = const {'level', 'wallet', 'streak'}.contains(id) ? 190 : 60; // छात्र-कार्ड पट्टी से ऊँचा है
    if (r.height < view.height - head) expect(r.bottom, lessThanOrEqualTo(view.bottom + 1), reason: '$id: नीचे कटा');
    expect(find.descendant(of: _k('pgd_$id'), matching: find.byWidgetPredicate((x) => x.key == ValueKey('pgd_go_$id') || x.key == ValueKey('pgd_done_$id'))), findsWidgets, reason: '$id: न बटन, न "सब पूरा"');
  }

  for (final (lang, w, font, level) in [
    ('hi', 360.0, 1.0, Level.adv),
    ('hi', 320.0, 1.3, Level.adv),
    ('en', 320.0, 1.3, Level.adv),
    ('hi', 360.0, 1.0, Level.fresh),
    ('en', 360.0, 1.0, Level.mid),
  ]) {
    testWidgets('$lang ${w.toInt()} x$font ${level.name}: हर पट्टी छूते ही डेटा, पन्ना वही; एक समय में एक', (t) async {
      final st = await open(t, lang: lang, w: w, h: 640, font: font, level: level);
      final tag = '${lang}_${w.toInt()}_${level.name}';
      for (final id in _rows) {
        await touch(t, _k('tile_$id'));
        expect(ProgressTab.lastRoute, isNull, reason: '$id: सीधे कहीं नहीं भेजता');
        expect(find.byType(PgDetail), findsOneWidget, reason: '$id: एक ही खुला');
        expect(t.takeException(), isNull, reason: id);
        whole(t, id, w);
        await loadImages(t);
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/pg_${id}_$tag.png'));
      }
      await touch(t, _k('tile_tests'));
      expect(find.byType(PgDetail), findsNothing, reason: 'दोबारा छूने पर बंद');
      if (level == Level.fresh) {
        await touch(t, _k('tile_today'));
        expect(find.text(st.s.t('pgd_today_none')), findsOneWidget);
        expect(find.text(st.s.t('pgd_start')), findsOneWidget);
      }
      // ऊपर का छात्र-कार्ड
      for (final (k, id) in [('pg_badge', 'level'), ('pg_wallet', 'wallet'), ('pg_streak', 'streak')]) {
        await touch(t, _k(k));
        expect(find.byType(PgDetail), findsOneWidget, reason: k);
        expect(ProgressTab.lastRoute, isNull, reason: k);
        expect(t.takeException(), isNull, reason: k);
        whole(t, id, w);
      }
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/pg_streak_$tag.png'));
      // कमज़ोर टॉपिक (शुरू से खुला खंड)
      final weak = find.byWidgetPredicate((x) => x.key is ValueKey<String> && (x.key! as ValueKey<String>).value.startsWith('pg_weak_'));
      if (weak.evaluate().isNotEmpty) {
        await touch(t, weak.first);
        expect(find.byType(PgDetail), findsOneWidget);
        expect(ProgressTab.lastRoute, isNull);
        expect(find.text(st.s.t('pgd_weak_go')), findsOneWidget);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/pg_weak_$tag.png'));
      }
      // विषय
      await touch(t, _k('pg_sec_subjects'));
      await touch(t, find.byType(SubjectTile).first);
      expect(find.byType(PgDetail), findsOneWidget);
      expect(ProgressTab.lastRoute, isNull);
      expect(t.takeException(), isNull);
      whole(t, 'sub', w);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/pg_sub_$tag.png'));
      await teardown(t);
    });
  }

  testWidgets('बटन सही जगह ले जाते हैं; आज का सब पूरा हो तो बटन नहीं', (t) async {
    final st = await open(t, h: 900);
    Future<void> home() async {
      t.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
      await settle(t);
      await t.pump(const Duration(seconds: 9)); // ऊपर की सूचना हटे
      await settle(t);
    }

    for (final (tile, id, route) in [
      ('tile_today', 'today', 'mission'),
      ('tile_week', 'week', 'week_tasks'),
      ('tile_coins', 'coins', 'coins'),
      ('tile_tests', 'tests', 'papers'),
      ('pg_badge', 'level', 'profile'),
      ('pg_streak', 'streak', 'mission'),
    ]) {
      if (_k('pgd_$id').evaluate().isEmpty) await touch(t, _k(tile));
      expect(_k('pgd_go_$id'), findsOneWidget, reason: tile);
      await touch(t, _k('pgd_go_$id'));
      expect(ProgressTab.lastRoute, route, reason: tile);
      await home();
    }
    await touch(t, _k('tile_mistakes'));
    await touch(t, _k(st.progress.openMistakes(st.exam).isEmpty ? 'pgd_done_mistakes' : 'pgd_go_mistakes'));
    await home();
    for (final i in st.mission(st.exam)) {
      if (i.id == 'ol') st.progress.olByDay[st.today] = 50;
      st.progress.markTask(i.id);
    }
    await settle(t);
    await touch(t, _k('tile_today'));
    final left = st.mission(st.exam).where((i) => !i.optional && !i.done).toList();
    expect(left, isEmpty, reason: '${[for (final i in left) i.id]}');
    expect(_k('pgd_done_today'), findsOneWidget);
    expect(_k('pgd_go_today'), findsNothing);
    await teardown(t);
  });
}
