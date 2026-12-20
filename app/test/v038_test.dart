// v0.3.8 (निदेशक की v0.3.7 पर राय): "आज" की पढ़ाई का डिब्बा और 1–7 क्रमांक वाला मिशन, नोट्स (सुनहरी पट्टी, justify,
// A−/A+, 2 नाप छोटे), वन-लाइनर (उत्तर अलग पंक्ति), रिकॉर्डिंग-सेटिंग (एक खिड़की), सेल्फ़ स्टडी रूम की घड़ी,
// प्रगति में बिल्ले नहीं, खेल के बाद का लाइव-मैच सुझाव (बीच में, 1 s)।
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/record_prefs.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/gfx/game.dart';
import 'package:oprep/widgets/rec_visuals.dart';
import 'package:oprep/widgets/today/today_tasks.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v38/$name.png'));
}

Future<void> pumpTab(WidgetTester t, AppState st, Widget tab) async {
  await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: tab))));
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ================================================================== A + B. आज
  group('आज: पढ़ाई का डिब्बा + 1–7 मिशन', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} आज', (t) async {
          phone(t, w: w, h: 1700);
          final st = await seeded(t, lang: lang);
          await pumpTab(t, st, const TodayTab());
          // A (गेम-रूप, 19 दिसं 2026): पतला डिब्बा — "आज की पढ़ाई" + "पढ़े / 4 घं" एक पंक्ति, तिरछी HUD-पट्टी; कोई शुरू/टाइमर बटन नहीं
          expect(find.byKey(const ValueKey('study_today_line')), findsOneWidget);
          expect(find.text('${hmShort(st, st.tracker.todaySeconds)} / ${hmShort(st, 4 * 3600)}'), findsOneWidget);
          expect(find.byKey(const ValueKey('study_today_bar')), findsOneWidget);
          expect(find.text(st.s.t('td_open_room')), findsNothing);
          // B: हर काम एक क्रमांक, सब दिखते, कोई तह नहीं
          final items = st.mission();
          for (var i = 0; i < items.length; i++) {
            expect(find.descendant(of: find.byKey(const ValueKey('mission_list')), matching: find.byKey(ValueKey('home_mnum_${i + 1}'))), findsOneWidget);
            expect(find.byKey(ValueKey('mission_bar_${items[i].id}')), findsOneWidget);
          }
          expect(find.byKey(const ValueKey('home_more')), findsNothing);
          expect(find.byKey(const ValueKey('home_done_fold')), findsNothing);
          await shot(t, '${lang}_${w.toInt()}_today');
          await teardown(t);
        });
      }
    }


    testWidgets('प्रगति-पट्टी: काम जितना हुआ उतनी भरी (30/50 = 60%), पूरा = भरी + ✓', (t) async {
      phone(t);
      final st = await seeded(t);
      st.progress.doneByDay.clear();
      await pumpTab(t, st, const TodayTab());
      final ol = st.mission().firstWhere((m) => m.id == 'ol');
      final bar = t.widget<GameStrip>(find.byKey(const ValueKey('mission_bar_ol')));
      expect(bar.progress, closeTo(ol.progress / ol.target, 1e-9));
      expect(hmLong(st, 8 * 60), '8 मिनट');
      expect(hmLong(st, 3 * 3600 + 51 * 60), '3 घंटे 51 मिनट');
      await teardown(t);
    });

    testWidgets('नोट्स का काम सीधे अगले न-पढ़े टॉपिक के नोट्स खोलता है (audit T1)', (t) async {
      phone(t);
      final st = await seeded(t);
      st.progress.doneByDay.clear();
      final m = st.repo.manifestIfLoaded(st.exam)!;
      final want = nextUnreadTopic(st, st.exam, m);
      expect(want, isNotNull);
      expect(st.progress.noteRead(st.exam, want!.id), isFalse);
      await pumpTab(t, st, const TodayTab());
      await t.ensureVisible(find.byKey(const ValueKey('mission_notes')));
      await t.tap(find.byKey(const ValueKey('mission_notes')));
      for (var i = 0; i < 3; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await settle(t);
      }
      final notes = t.widget<NotesScreen>(find.byType(NotesScreen));
      expect(notes.topic.id, want.id);
      await teardown(t);
    });
  });

  // ================================================================== C + D. नोट्स, वन-लाइनर
  group('नोट्स और वन-लाइनर', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang नोट्स: सुनहरी पट्टी "स्टडी नोट्स", अलग A− / A+, justify, पहले से 2 नाप छोटे', (t) async {
        phone(t);
        final st = await seeded(t, lang: lang);
        expect(ReadSize.steps[ReadSize.defaultIndex], 13.5);
        expect(st.readSize, ReadSize.defaultIndex);
        final m = st.repo.manifestIfLoaded('sipahi')!;
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: m.topicById['history-1-1']!)));
        for (var i = 0; i < 3; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await settle(t);
        }
        // चरण A: सुनहरी शीर्षक-पट्टी की जगह एक-पंक्ति पट्टी (घड़ी · फ़ॉन्ट · A− A+ · थीम · रोशनी)
        expect(find.descendant(of: find.byKey(const ValueKey('notes_gold_bar')), matching: find.byKey(const ValueKey('reader_clock'))), findsOneWidget);
        expect(find.byKey(const ValueKey('read_smaller')), findsOneWidget);
        expect(find.byKey(const ValueKey('read_bigger')), findsOneWidget);
        final justified = t.widgetList<RichText>(find.byType(RichText)).where((r) => r.textAlign == TextAlign.justify);
        expect(justified, isNotEmpty);
        await shot(t, '${lang}_notes');
        await teardown(t);
      });
    }

    testWidgets('hi वन-लाइनर: उत्तर अपनी अलग पंक्ति में (नोट्स से 2 नाप बड़ा = पुराना नाप)', (t) async {
      phone(t);
      final st = await seeded(t);
      expect(st.oneLinerScale, closeTo(1.0, 1e-9));
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: m.subject('bio')!, topic: m.topicById['bio-1-1']!)));
      for (var i = 0; i < 3; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await settle(t);
      }
      expect(find.byKey(const ValueKey('ol_a')), findsWidgets);
      expect(find.byKey(const ValueKey('ol_q')), findsWidgets);
      await shot(t, 'hi_oneliners');
      await teardown(t);
    });
  });

  // ================================================================== G. रिकॉर्डिंग-सेटिंग
  group('रिकॉर्डिंग-सेटिंग: एक खिड़की', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} सुनहरी पट्टी; थीम/पंक्ति/रंग/कोना/गिनती नहीं', (t) async {
          phone(t, w: w, h: 1500);
          final st = await seeded(t, lang: lang);
          final p = RecordPrefs();
          await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
          await settle(t);
          showModalBottomSheet<bool>(
              context: navigatorKey.currentContext!, isScrollControlled: true, showDragHandle: true, builder: (c) => RecordSetupSheet(prefs: p, mode: RecMode.game, firstTime: true));
          await settle(t);
          expect(find.text(st.s.t('t8_rs_title')), findsOneWidget);
          expect(find.text(st.s.t('rs_title')), findsNothing);
          expect(find.text(st.s.t('rs_sub')), findsNothing);
          for (final k in ['rs_box_theme', 'rs_box_line', 'rs_box_count', 'rs_ring_0', 'rs_corner_topRight']) {
            expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
          }
          for (final k in ['rs_box_show', 'rs_who_user', 'rs_who_name', 'rs_district', 'rs_face', 'rs_small', 'rs_mic', 'rs_game_snd', 'rs_music', 'rec_safety']) {
            expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
          }
          await shot(t, '${lang}_${w.toInt()}_rec_setup');
          await teardown(t);
        });
      }
    }

    test('outro: दोनों पर्दे 3-3 सेकंड', () {
      const d = RecOutroData(mode: RecMode.game, theme: RecTheme.gold, points: 10, correct: 5, total: 10, seconds: 40, bestStreak: 3);
      expect(outroDuration(d), const Duration(seconds: 6));
      expect(outroDuration(const RecOutroData(mode: RecMode.app, theme: RecTheme.gold)), const Duration(seconds: 3));
    });
  });

  // ================================================================== H. सेल्फ़ स्टडी रूम की घड़ी
  group('सेल्फ़ स्टडी रूम: आड़ी घड़ी', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} बंद / चलती / रुकी', (t) async {
          phone(t, w: w, h: 1500);
          final st = await seeded(t, lang: lang);
          await pumpTab(t, st, const RoomTab());
          expect(find.byKey(const ValueKey('room_digits')), findsOneWidget);
          // 19 दिसं 2026: घड़ी = असली स्टॉप-वॉच MM:SS.cc (RoomSession.clockMs), पढ़ाई-समय नहीं — room_b_test देखें
          expect(find.text('00:00'), findsOneWidget);
          expect(find.text('.000'), findsOneWidget);
          await shot(t, '${lang}_${w.toInt()}_room_idle');
          st.room.start(50 * 60);
          st.clock.advance(const Duration(minutes: 5, seconds: 7));
          await settle(t);
          expect(find.text('05:07'), findsOneWidget);
          await shot(t, '${lang}_${w.toInt()}_room_running');
          await t.tap(find.byKey(const ValueKey('room_pause')));
          await settle(t);
          expect(st.room.paused, isTrue);
          await shot(t, '${lang}_${w.toInt()}_room_paused');
          await teardown(t);
        });
      }
    }

    testWidgets('रोकें = गिनती रुकी; जारी रखें = आगे; एंड = सार + घड़ी शून्य (रीसेट बटन नहीं)', (t) async {
      phone(t, h: 1500);
      final st = await seeded(t);
      st.progress.doneByDay.clear();
      st.room.start(50 * 60);
      st.tracker.creditStudy(60, 'notes');
      expect(st.room.studiedSec, 60);
      st.room.pause();
      st.tracker.creditStudy(120, 'notes');
      expect(st.room.studiedSec, 60, reason: 'रुकी घड़ी नहीं बढ़ती');
      st.room.resume();
      st.tracker.creditStudy(30, 'notes');
      expect(st.room.studiedSec, 90);
      await pumpTab(t, st, const RoomTab());
      expect(find.byKey(const ValueKey('room_reset')), findsNothing);
      await t.ensureVisible(find.byKey(const ValueKey('room_finish')));
      await t.tap(find.byKey(const ValueKey('room_finish')));
      await settle(t);
      expect(find.byKey(const ValueKey('room_summary')), findsOneWidget);
      expect(st.room.active, isFalse);
      expect(st.progress.doneToday('room'), isFalse, reason: 'लक्ष्य पूरा नहीं हुआ');
      await teardown(t);
    });
  });

  // ================================================================== I. प्रगति
  testWidgets('प्रगति: बिल्ले कहीं नहीं दिखते', (t) async {
    phone(t, h: 4000);
    final st = await seeded(t);
    ProgressTab.tipsEnabled = false;
    addTearDown(() => ProgressTab.tipsEnabled = true);
    await pumpTab(t, st, const ProgressTab());
    expect(find.text(st.s.t('badges')), findsNothing);
    expect(find.text(st.s.t('pg_badges_short')), findsNothing);
    expect(find.byKey(const ValueKey('pg_badges_all')), findsNothing);
    await teardown(t);
  });
}
