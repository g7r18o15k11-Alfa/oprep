// फ़ोन-जाँच 3, लहर 2, खंड F2 (पन्ने) — निदेशक, 20 दिसं 2026:
// 1 कम्युनिटी का "Google से जुड़ें" कार्ड (चमकीली किनार, "वैकल्पिक" पट्टी, फ़ायदे पंक्तियों में + divider, 3D disclaimer)
// 2 "स्टोर रूम / परचेज़िंग रूम" (सुनहरी शीर्षक-पट्टी, सुनहरी हेडिंग, कमाने के नियम तिरछी पट्टियों में)
// 3 ALFA Academy: खुलने-बंद होने वाली पट्टियाँ (एक समय में एक), रंगीन संपर्क-पट्टियाँ, "⚠ खतरा" + पूरा लाल बटन
// 4 आज: परीक्षा-पट्टी के दाएँ लाल "रिकॉर्ड और शेयर"
// 5 प्रगति/रैंक: "स्क्रीनशॉट शेयर" — नाम-पट्टी + "OPrep · ALFA Academy" वॉटरमार्क, अपना नाम/ID धुंधला
// चलाएँ: flutter test test/f2_pages_test.dart   (goldens: --update-goldens → test/goldens/f2/, gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart' show weekKeyIST;
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart' show CoinRules;
import 'package:oprep/screens/about.dart';
import 'package:oprep/screens/cloud_ui.dart' show DeleteAccountScreen;
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/home.dart' show RecordShareButton;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/share_card.dart' as sc;
import 'package:oprep/widgets/shot_share.dart';
import 'package:oprep/widgets/gfx/game.dart' show GameStrip;
import 'package:share_plus/share_plus.dart' show XFile;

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
  await loadAppFonts();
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
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/f2/$name.png'));
}

/// खाता-सेवा उपलब्ध, पर लॉग-इन नहीं (कम्युनिटी में "Google से जुड़ें" कार्ड)
Future<AppState> _guest(WidgetTester t, {String lang = 'hi', double w = 360, double h = 640}) async {
  _phone(t, w: w, h: h);
  return seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u1')));
}

const _names = ['priya_sipahi', 'rohit_bpsc', 'neha_2026', 'amit_kne', 'sana_br', 'vikas_99'];

/// साइन-इन खाता + इस हफ़्ते का बोर्ड
Future<AppState> _signed(WidgetTester t, {String lang = 'hi', double w = 360, double h = 640}) async {
  _phone(t, w: w, h: h);
  late MemoryDocStore db;
  final st = await seeded(t, lang: lang, cloud: (c) {
    db = MemoryDocStore(now: c.now);
    return CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me'));
  });
  st.soundOn = false;
  await t.runAsync(() async {
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_kne');
  });
  final week = weekKeyIST(st.now);
  for (var i = 0; i < _names.length; i++) {
    db.docs['boards/sipahi_$week/entries/x$i'] = {'username': _names[i], 'district': 'Patna', 'level': 6 - i ~/ 2, 'coins': 2600 - i * 170, 'studyMin': 600, 'at': st.now};
  }
  db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'district': 'Patna', 'level': 2, 'coins': 700, 'studyMin': 420, 'at': st.now};
  return st;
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

  // ---------------------------------------------------------------- 1 कम्युनिटी: Google कार्ड
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    testWidgets('F2.1 $lang $w कम्युनिटी: Google कार्ड — वैकल्पिक-पट्टी, 3 पंक्ति + 2 divider, 3D disclaimer', (t) async {
      final st = await _guest(t, lang: lang, w: w, h: 760);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(3);
      await settle(t);
      expect(_k('account_login'), findsOneWidget);
      expect(find.descendant(of: _k('acct_optional'), matching: find.text(st.s.t('cl_optional'))), findsOneWidget);
      for (final k in ['cl_why_board', 'cl_why_groups', 'cl_why_backup']) {
        expect(find.descendant(of: _k('acct_why'), matching: find.text(st.s.t(k))), findsOneWidget, reason: k);
      }
      expect(find.descendant(of: _k('acct_why'), matching: find.byType(Divider)), findsNWidgets(2));
      expect(find.descendant(of: _k('acct_privacy'), matching: find.text(st.s.t('cl_privacy_line'))), findsOneWidget);
      // पंक्तियाँ ऊपर से नीचे क्रम में, बीच में divider
      final a = t.getRect(_k('acct_why_cl_why_board')), d = t.getRect(_k('acct_div_1')), b = t.getRect(_k('acct_why_cl_why_groups'));
      expect(a.bottom, lessThanOrEqualTo(d.top + .5));
      expect(d.bottom, lessThanOrEqualTo(b.top + .5));
      expect(_k('google_login'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, 'comm_${lang}_${w.toInt()}');
      await teardown(t);
    });
  }

  // ---------------------------------------------------------------- 2 स्टोर रूम
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    testWidgets('F2.2 $lang $w स्टोर रूम: सुनहरी शीर्षक-पट्टी + कमाने के नियम तिरछी पट्टियों में', (t) async {
      final st = await _guest(t, lang: lang, w: w);
      await t.pumpWidget(app(st, const CoinsHubScreen()));
      await settle(t);
      expect(find.descendant(of: _k('hub_title'), matching: find.text(st.s.t('f2_hub_title'))), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(t.takeException(), isNull);
      await _shot(t, 'hub_${lang}_${w.toInt()}_top');
      await t.scrollUntilVisible(_k('hub_earn_${CoinRules.table.length - 1}'), 300, scrollable: find.byType(Scrollable).first);
      await settle(t);
      expect(find.descendant(of: _k('hub_earn_table'), matching: find.byType(GameStrip)), findsNWidgets(CoinRules.table.length));
      expect(t.takeException(), isNull);
      await _shot(t, 'hub_${lang}_${w.toInt()}_earn');
      // ← वापस काम करे
      await teardown(t);
    });
  }

  // ---------------------------------------------------------------- 3 ALFA Academy
  testWidgets('F2.3 ALFA Academy: पट्टी छूने पर वही खुले, एक समय में एक; दोबारा छूने पर बंद', (t) async {
    final st = await _guest(t, h: 1400);
    await t.pumpWidget(app(st, const AboutScreen()));
    await settle(t);
    for (final (id, _, _) in AboutScreen.sections) {
      expect(_k('about_sec_$id'), findsOneWidget);
      expect(_k('about_body_$id'), findsNothing);
    }
    await t.tap(_k('about_sec_courses'));
    await settle(t);
    expect(_k('about_body_courses'), findsOneWidget);
    expect(find.text('₹1,200'), findsOneWidget);
    await t.tap(_k('about_sec_director'));
    await settle(t);
    expect(_k('about_body_courses'), findsNothing);
    expect(_k('about_body_director'), findsOneWidget);
    expect(find.text(st.s.t('f2_al_dir_name')), findsOneWidget);
    await t.tap(_k('about_sec_director'));
    await settle(t);
    expect(_k('about_body_director'), findsNothing);
    expect(t.takeException(), isNull);
    await teardown(t);
  });

  testWidgets('F2.3 "⚠ खतरा": पूरा लाल बटन → खाता मिटाने का पन्ना (वहाँ भी ⚠ खतरा); वेब-पन्ना पंक्ति अलग', (t) async {
    final st = await _guest(t, h: 1400);
    await t.pumpWidget(app(st, const AboutScreen()));
    await settle(t);
    expect(find.text(st.s.t('f2_al_danger')), findsOneWidget);
    expect(find.descendant(of: _k('about_danger'), matching: _k('about_legal_2')), findsOneWidget);
    expect(find.descendant(of: _k('about_danger'), matching: find.text(st.s.t('legal_delete'))), findsOneWidget);
    await t.ensureVisible(_k('about_delete_btn'));
    await t.tap(_k('about_delete_btn'));
    await settle(t);
    expect(find.byType(DeleteAccountScreen), findsOneWidget);
    expect(_k('del_danger'), findsOneWidget);
    await teardown(t);
  });

  for (final (lang, w, open, h, tag) in [
    ('hi', 360.0, null, 640.0, 'top'),
    ('hi', 360.0, 'courses', 640.0, 'courses'),
    ('hi', 360.0, 'director', 640.0, 'director'),
    ('hi', 360.0, 'facilities', 760.0, 'facilities'),
    ('hi', 320.0, 'study', 640.0, 'study'),
    ('en', 360.0, 'courses', 640.0, 'courses'),
  ]) {
    testWidgets('F2.3 shot $lang $w $tag', (t) async {
      final st = await _guest(t, lang: lang, w: w, h: h);
      await t.pumpWidget(app(st, AboutScreen(initialOpen: open)));
      await settle(t);
      expect(t.takeException(), isNull);
      await _shot(t, 'about_${lang}_${w.toInt()}_$tag');
      await teardown(t);
    });
  }

  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    testWidgets('F2.3 shot $lang $w संपर्क + खतरा (नीचे)', (t) async {
      final st = await _guest(t, lang: lang, w: w);
      await t.pumpWidget(app(st, const AboutScreen()));
      await settle(t);
      await t.scrollUntilVisible(_k('about_danger'), 300, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await settle(t);
      expect(t.takeException(), isNull);
      await _shot(t, 'about_${lang}_${w.toInt()}_bottom');
      await teardown(t);
    });
  }

  // ---------------------------------------------------------------- 4 आज: रिकॉर्ड और शेयर
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    testWidgets('F2.4 $lang $w आज: परीक्षा-पट्टी के दाएँ लाल "रिकॉर्ड और शेयर" → रिकॉर्डिंग', (t) async {
      final st = await _guest(t, lang: lang, w: w);
      var started = 0;
      RecordShareButton.debugStart = (_) async => started++;
      addTearDown(() => RecordShareButton.debugStart = null);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      final bar = t.getRect(find.byKey(const ValueKey('aaj_exam_bar')));
      final rec = t.getRect(_k('aaj_rec_share'));
      expect(rec.left, greaterThan(bar.right), reason: 'परीक्षा-पट्टी के दाएँ');
      expect((rec.center.dy - bar.center.dy).abs(), lessThan(3), reason: 'उसी पंक्ति में');
      expect(rec.right, lessThanOrEqualTo(w), reason: 'स्क्रीन के अंदर');
      expect(rec.height, lessThanOrEqualTo(44), reason: 'कॉम्पैक्ट');
      final recText = find.descendant(of: _k('aaj_rec_share'), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').join(' ');
      expect(recText.replaceAll(RegExp(r'\s+'), ' ').trim(), st.s.t('f2_rec_share'), reason: 'पूरा नाम, चाहे दो पंक्ति में टूटे');
      // परीक्षा का नाम अब भी पूरा दिखे (कटे नहीं — FittedBox)
      expect(find.byKey(const ValueKey('aaj_exam_name')), findsOneWidget);
      await t.tap(_k('aaj_rec_share'));
      await t.pump();
      expect(started, 1);
      expect(t.takeException(), isNull);
      await _shot(t, 'today_${lang}_${w.toInt()}');
      await teardown(t);
    });
  }

  // ---------------------------------------------------------------- 5 स्क्रीनशॉट शेयर
  for (final (tab, tag) in [(4, 'progress'), (5, 'rank')]) {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
      testWidgets('F2.5 $tag $lang $w: "स्क्रीनशॉट शेयर" → नाम-पट्टी + वॉटरमार्क, अपना नाम/ID धुंधला → PNG share sheet को', (t) async {
        final st = await _signed(t, lang: lang, w: w);
        final shared = <List<XFile>>[];
        final oldShare = sc.shareFiles, oldDir = ShotFrame.tempDir;
        sc.shareFiles = (files, text) async => shared.add(files);
        final tmp = Directory.systemTemp.createTempSync('f2shot');
        ShotFrame.tempDir = () async => tmp;
        addTearDown(() {
          sc.shareFiles = oldShare;
          ShotFrame.tempDir = oldDir;
        });
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(tab);
        await settle(t);
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await settle(t);
        final btn = find.byKey(const ValueKey('shot_share')).hitTestable();
        expect(btn, findsOneWidget);
        // बटन ऊपर (शेल के शीर्षक के ठीक नीचे, पन्ने की पहली पंक्ति में)
        expect(t.getRect(btn).top, lessThan(230));
        expect(t.getRect(btn).right, lessThanOrEqualTo(w));
        expect(_k('shot_watermark'), findsNothing);
        await _shot(t, '${tag}_${lang}_${w.toInt()}');
        await t.tap(btn);
        await t.pump();
        // शूट-रूप: नाम-पट्टी + वॉटरमार्क, निजी हिस्से धुंधले
        expect(_k('shot_header'), findsOneWidget);
        expect(find.text(shotWatermark), findsOneWidget);
        expect(ShotMask.active.value, isTrue);
        expect(find.byKey(const ValueKey('sensitive_masked')), findsWidgets);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/f2/${tag}_${lang}_${w.toInt()}_shooting.png'));
        for (var i = 0; i < 12 && shared.isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
          await t.pump();
        }
        expect(shared, hasLength(1));
        final f = File(shared.single.single.path);
        expect(f.existsSync(), isTrue);
        final bytes = f.readAsBytesSync();
        expect(bytes.sublist(1, 4), [0x50, 0x4E, 0x47], reason: 'PNG');
        // असली बना चित्र भी सबूत में
        Directory('test/goldens/f2').createSync(recursive: true);
        f.copySync('test/goldens/f2/${tag}_${lang}_${w.toInt()}_captured.png');
        await settle(t);
        expect(ShotMask.active.value, isFalse);
        expect(_k('shot_watermark'), findsNothing);
        expect(find.byKey(const ValueKey('sensitive_masked')), findsNothing);
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }
  }
}
