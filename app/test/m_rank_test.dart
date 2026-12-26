// दौर 2 — लीडर बोर्ड पन्ना + साझा प्रोफ़ाइल पन्ना (निदेशक, दूसरा फ़ीडबैक भाग 2 "लीडर बोर्ड पन्ना")।
// जाँच: पन्ने में अपना शीर्षक/🔊/घंटी नहीं (शेल देता है); "नया हफ़्ता: …" + पट्टी शीर्षक के नीचे; खंड-पट्टियाँ ≤ 40 dp, चुनी सुनहरी;
// हर खिलाड़ी-पट्टी ≤ 48 dp और साझा PlayerBadge(small); पुराने 2D बिल्ले नहीं; पन्ना खुलते ही एक बार उपलब्धि-धुन (आवाज़ बंद = नहीं);
// नाम छूने पर पूरा साझा प्रोफ़ाइल पन्ना (PlayerBadge large, शिमर आँकड़े, ज़िला/परीक्षा पट्टियाँ, हरा दोस्ती-बटन, लाल ब्लॉक-रिपोर्ट)।
// चलाएँ: flutter test test/m_rank_test.dart   (goldens: --update-goldens → test/goldens/m_rank/, gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart' show weekKeyIST;
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/leaderboard.dart';
import 'package:oprep/screens/person_sheet.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/player/player.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, loadImages;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (□ न आए)
  await loadHandFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/m_rank/$name.png'));
}

const _names = ['priya_sipahi', 'rohit_bpsc', 'neha_2026', 'amit_kne', 'sana_br', 'vikas_99', 'ritu_ssc', 'manoj_k', 'pooja_s', 'arjun_x', 'kiran_y'];

/// साइन-इन खाता + इस हफ़्ते/अब तक के बोर्ड (11 खिलाड़ी + मैं)
Future<AppState> _board(WidgetTester t, {String lang = 'hi', double w = 360, double h = 640, bool sound = true}) async {
  _phone(t, w: w, h: h);
  late MemoryDocStore db;
  final st = await seeded(t, lang: lang, cloud: (c) {
    db = MemoryDocStore(now: c.now);
    return CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me'));
  });
  final dist = lang == 'hi' ? 'किशनगंज' : 'Kishanganj';
  st.profile.district = dist;
  st.soundOn = sound;
  await t.runAsync(() async {
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_kne');
  });
  final week = weekKeyIST(st.now);
  for (var i = 0; i < _names.length; i++) {
    final e = {'username': _names[i], 'district': i.isEven ? dist : (lang == 'hi' ? 'पटना' : 'Patna'), 'level': 7 - i ~/ 2, 'coins': 2600 - i * 170, 'studyMin': 600, 'at': st.now};
    db.docs['boards/sipahi_$week/entries/x$i'] = e;
    db.docs['boards/sipahi_all/entries/x$i'] = {...e, 'coins': 26000 - i * 1900};
  }
  db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'district': dist, 'level': 2, 'coins': 700, 'studyMin': 420, 'at': st.now};
  db.docs['boards/sipahi_all/entries/u_me'] = {'username': 'aarav_kne', 'district': dist, 'level': 2, 'coins': 5200, 'studyMin': 420, 'at': st.now};
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  return st;
}

Future<void> _openBoard(WidgetTester t) async {
  t.state<HomeShellState>(find.byType(HomeShell)).setTab(5);
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await settle(t);
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  await settle(t);
}

void _checkBoard(WidgetTester t, AppState st, double w, String why) {
  expect(t.takeException(), isNull, reason: why);
  // पन्ना अपना शीर्षक/🔊 नहीं दिखाता (शेल का एक ही)
  expect(find.descendant(of: find.byType(LeaderboardTab), matching: find.text(st.s.t('leaderboard'))), findsNothing, reason: why);
  expect(find.descendant(of: find.byType(LeaderboardTab), matching: _k('voice_replay')), findsNothing, reason: why);
  // "नया हफ़्ता: …" शीर्षक-औज़ार पंक्ति के नीचे, खंड-पट्टी से ऊपर
  final cd = t.getRect(_k('lb_countdown'));
  expect(cd.top, greaterThanOrEqualTo(t.getRect(_k('page_tools')).bottom - .5), reason: why);
  expect(cd.bottom, lessThanOrEqualTo(t.getRect(_k('lb_seg')).top + .5), reason: why);
  expect(_k('lb_week_bar'), findsOneWidget);
  // खंड-पट्टी पतली
  expect(t.getRect(_k('seg_0')).height, lessThanOrEqualTo(40), reason: why);
  // खिलाड़ी-पट्टियाँ पतली + साझा PlayerBadge(small)
  for (final r in [1, 2, 3, 4]) {
    final f = _k('rank_$r');
    expect(f, findsOneWidget, reason: '$why rank $r');
    expect(t.getSize(f).height, lessThanOrEqualTo(48), reason: '$why rank $r');
    final b = find.descendant(of: f, matching: find.byType(PlayerBadge));
    expect(b, findsOneWidget, reason: '$why rank $r');
    expect(t.widget<PlayerBadge>(b).size, PlayerBadgeSize.small);
    expect(t.getRect(f).right, lessThanOrEqualTo(w + .5));
  }
  expect(_k('lb_crown'), findsOneWidget);
}

PersonData _top3(String lang) => PersonData(
    profile: PublicProfile(uid: 'u_top', username: 'priya_sipahi', district: lang == 'hi' ? 'गया' : 'Gaya', state: 'BR', exams: const ['sipahi', 'daroga'], level: 6, earned: 8420, streak: 21,
        badges: const ['first_step', 'hours_10']),
    rank: 1, weekCoins: 1260, myRank: 14, myWeekCoins: 1000);

PersonData _ordinary(String lang, {String? fs}) => PersonData(
    profile: PublicProfile(uid: 'u_ord', username: 'rohit_x', district: lang == 'hi' ? 'दरभंगा' : 'Darbhanga', state: 'BR', exams: const ['sipahi'], level: 1, earned: 940, streak: 3),
    friend: fs == null ? null : FriendRow(uid: 'u_ord', username: 'rohit_x', status: fs),
    rank: 22, weekCoins: 960, myRank: 14, myWeekCoins: 1000);

Future<void> _openProfile(WidgetTester t, PersonData d) async {
  showPersonSheet(navigatorKey.currentContext!, uid: d.profile.uid, data: d);
  await settle(t);
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('oprep/device'),
      (call) async => call.method == 'simCountry' ? 'in' : true,
    );
    await _fonts();
  });
  setUp(AppDrawer.resetSections);

  for (final (lang, w, h) in [('hi', 360.0, 640.0), ('hi', 320.0, 640.0), ('en', 360.0, 640.0), ('hi', 360.0, 800.0)]) {
    final tag = '${lang}_${w.toInt()}${h == 800 ? 'x800' : ''}';
    testWidgets('लीडर बोर्ड: तीनों टैब, पतली पट्टियाँ, PlayerBadge, उलटी-गिनती — $tag', (t) async {
      final st = await _board(t, lang: lang, w: w, h: h);
      await _openBoard(t);
      _checkBoard(t, st, w, 'week');
      expect(t.widget<Text>(_k('lb_countdown_text')).data, startsWith(lang == 'hi' ? 'नया हफ़्ता:' : 'New week:'));
      await _shot(t, 'board_week_$tag');
      await t.tap(_k('seg_1'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await settle(t);
      _checkBoard(t, st, w, 'all');
      await _shot(t, 'board_all_$tag');
      await t.tap(_k('seg_2'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await settle(t);
      expect(t.takeException(), isNull);
      expect(_k('rank_1'), findsOneWidget);
      await _shot(t, 'board_district_$tag');
      await teardown(t);
    });
  }

  testWidgets('बग: Home की top-3 झलक का cache पूरे लीडरबोर्ड (top 50) को न लौटे', (t) async {
    final st = await _board(t);
    late BoardView? small, full;
    await t.runAsync(() async {
      small = await st.cloud.board(exam: 'sipahi', top: 3);
      full = await st.cloud.board(exam: 'sipahi', top: 50);
    });
    expect(small!.rows.length, 3);
    expect(full!.rows.length, 12, reason: 'पहले cache से 3 ही लौटते थे');
    // बड़ा cache छोटे अनुरोध को चलता है (दोबारा query नहीं, पर उतनी ही पंक्तियाँ काफ़ी)
    late BoardView? again;
    await t.runAsync(() async => again = await st.cloud.board(exam: 'sipahi', top: 3));
    expect(identical(again, full), isTrue);
    await teardown(t);
  });

  testWidgets('पन्ना खुलते ही एक बार उपलब्धि-धुन; आवाज़ बंद पर नहीं', (t) async {
    LeaderboardTab.debugCheers = 0;
    await _board(t);
    expect(LeaderboardTab.debugCheers, 0, reason: 'छिपे टैब पर नहीं');
    await _openBoard(t);
    expect(LeaderboardTab.debugCheers, 1);
    await t.tap(_k('seg_1'));
    await settle(t);
    expect(LeaderboardTab.debugCheers, 1, reason: 'उसी बार दोबारा नहीं');
    t.state<HomeShellState>(find.byType(HomeShell)).setTab(0);
    await settle(t);
    await _openBoard(t);
    expect(LeaderboardTab.debugCheers, 2, reason: 'फिर खोलने पर फिर एक बार');
    await teardown(t);

    LeaderboardTab.debugCheers = 0;
    await _board(t, sound: false);
    await _openBoard(t);
    expect(LeaderboardTab.debugCheers, 0, reason: 'आवाज़ बंद');
    await teardown(t);
  });

  testWidgets('पट्टी छूने पर साझा प्रोफ़ाइल पन्ना (पूरा पन्ना, bottom-sheet नहीं)', (t) async {
    await _board(t);
    await _openBoard(t);
    await t.tap(_k('rank_2'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
    expect(_k('player_profile'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
    expect(find.descendant(of: _k('ps_name_strip'), matching: find.byType(PlayerBadge)), findsOneWidget);
    await t.tap(_k('ps_back'));
    await settle(t);
    expect(_k('player_profile'), findsNothing);
    await teardown(t);
  });

  for (final (lang, w, h) in [('hi', 360.0, 640.0), ('hi', 320.0, 640.0), ('en', 360.0, 640.0), ('hi', 360.0, 800.0)]) {
    final tag = '${lang}_${w.toInt()}${h == 800 ? 'x800' : ''}';
    testWidgets('प्रोफ़ाइल पन्ना: टॉप-3, सामान्य, दोस्त, निवेदन आया, मैं — $tag', (t) async {
      _phone(t, w: w, h: h);
      final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_me')));
      await t.runAsync(() async {
        await st.cloud.signIn();
        await st.cloud.createAccount('aarav_kne');
      });
      await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
      await settle(t);
      final me = PersonData(
          profile: PublicProfile(uid: st.cloud.uid!, username: 'aarav_kne', district: lang == 'hi' ? 'किशनगंज' : 'Kishanganj', state: 'BR', exams: const ['sipahi'], level: 2, earned: 2100, streak: 5),
          rank: 14, weekCoins: 1000, myRank: 14, myWeekCoins: 1000);
      final kinds = {'top3': _top3(lang), 'ordinary': _ordinary(lang), 'friend': _ordinary(lang, fs: 'ok'), 'incoming': _ordinary(lang, fs: 'in'), 'me': me};
      for (final e in kinds.entries) {
        await _openProfile(t, e.value);
        expect(t.takeException(), isNull, reason: e.key);
        final strip = _k('ps_name_strip');
        expect(find.descendant(of: strip, matching: find.byType(PlayerBadge)), findsOneWidget);
        expect(t.widget<PlayerBadge>(find.descendant(of: strip, matching: find.byType(PlayerBadge))).size, PlayerBadgeSize.large);
        expect(_k('ps_badges'), findsNothing, reason: '2D बिल्ले नहीं');
        expect(_k('ps_stat_all'), findsOneWidget);
        expect(_k('ps_place'), findsOneWidget);
        expect(_k('ps_exam'), findsOneWidget);
        expect(t.getRect(strip).right, lessThanOrEqualTo(w + .5));
        if (e.key == 'me') {
          expect(_k('ps_me'), findsOneWidget);
          expect(_k('fs_block'), findsNothing);
        } else {
          expect(_k('ps_friend'), findsOneWidget);
          expect(_k('fs_block'), findsOneWidget);
          final blk = t.getRect(_k('fs_block'));
          expect(blk.height, inInclusiveRange(40, 48));
        }
        if (e.key == 'top3') expect(_k('ps_rank'), findsOneWidget);
        if (e.key == 'ordinary') {
          expect(find.text(st.s.f('ps_cmp_ahead', {'n': 40})), findsOneWidget);
          expect(find.descendant(of: _k('ps_friend'), matching: find.text(st.s.t('mrk_fr_send'))), findsOneWidget);
        }
        await _shot(t, 'profile_${e.key}_$tag');
        if (e.key == 'ordinary' && w == 360 && h == 800) {
          // नीचे स्क्रॉल: दोस्ती/ब्लॉक-रिपोर्ट के रूप
          await t.scrollUntilVisible(_k('fs_block'), 200, scrollable: find.byType(Scrollable).last);
          await settle(t);
          await _shot(t, 'profile_${e.key}_buttons_$tag');
          await t.tap(_k('fs_block'));
          await settle(t);
          expect(find.byType(AlertDialog).evaluate().isNotEmpty || find.byType(BottomSheet).evaluate().isNotEmpty, isTrue, reason: 'ब्लॉक/रिपोर्ट का चुनाव खुला');
          await _shot(t, 'profile_block_$tag');
          Navigator.of(navigatorKey.currentContext!).pop();
          await settle(t);
        }
        Navigator.of(navigatorKey.currentContext!).pop();
        await settle(t);
      }
      await teardown(t);
    });
  }
}
