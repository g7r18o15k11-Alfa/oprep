// नीचे का टैब-बार + "चुना = सुनहरा, बाक़ी = डिम" (निदेशक, 20 दिसं 2026 — APK v0.5.0 फ़ीडबैक):
// "नीचे का टैब बार एकदम अंधेरे में डार्क कलर का है, अक्षर भी डार्क — चमकदार, हाई-क्वालिटी बनाइए (जैसे 'आज' के ऊपर नाम-ID
// सुनहरे-काले में); जो बटन सेलेक्ट हो वह गोल्डन, बाक़ी डिम (गोल्डन नहीं)"। साथ में साझा चयन-बटन (SegToggle, MCQ की भाषा,
// नोट्स का स्रोत, Choice, OpChip, ChipX) — चुना सुनहरा, ओवल नहीं।
// चलाएँ: flutter test test/u_tabbar_test.dart   (goldens: --update-goldens → test/goldens/u_tabbar/, gitignored)
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/screens/notes.dart' show NoteSourceToggle;
import 'package:oprep/screens/oneliners.dart' show OlLangChip;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart' show McqLangToggle;
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/progress/sections.dart' show SegToggle;
import 'package:oprep_style/oprep_style.dart' show G, OpChip, SlantBorder;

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
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (मिशन-पट्टियों में □ न आए)
}

void _phone(WidgetTester t, {double w = 360, double h = 800, bool still = true}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
}

Finder _k(String k) => find.byKey(ValueKey(k));

/// WCAG कंट्रास्ट अनुपात
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + .05 : lb + .05) / (la > lb ? lb + .05 : la + .05);
}

/// पट्टी पर दिखने का क्रम (shell.dart): आज, पढ़ाई, सेल्फ़ स्टडी, साथी, रैंक, प्रगति
const _order = [0, 1, 2, 3, 5, 4];
const _names = ['today', 'study', 'room', 'comm', 'rank', 'progress'];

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

  test('कंट्रास्ट: डिम टैब ≥ 4.5:1 काली पट्टी पर; चुना सुनहरा अपने खाने पर ≥ 4.5:1; डिम सुनहरा नहीं', () {
    for (final bg in [GameNavBar.barTop, GameNavBar.barBottom]) {
      expect(contrast(GameNavBar.dimInk, bg), greaterThanOrEqualTo(4.5), reason: 'dim on $bg');
    }
    for (final bg in [GameNavBar.selTop, GameNavBar.selBottom]) {
      expect(contrast(GameNavBar.goldInk, bg), greaterThanOrEqualTo(4.5), reason: 'gold on $bg');
    }
    // सुनहरे आइकन-खाने पर गहरा आइकन
    for (final bg in G.goldGrad) {
      expect(contrast(G.onGold, bg), greaterThanOrEqualTo(4.5), reason: 'onGold on $bg');
    }
    // "डिम" = सुनहरा नहीं: रंग लगभग सलेटी (नीला-सफ़ेद), सुनहरे का पीलापन नहीं
    final d = HSVColor.fromColor(GameNavBar.dimInk);
    expect(d.saturation, lessThan(.2));
    expect(HSVColor.fromColor(GameNavBar.goldInk).saturation, greaterThan(.4));
  });

  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('टैब-बार: चुना सुनहरा, बाक़ी डिम, नाम पूरे — $tag', (t) async {
      _phone(t, w: w);
      final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u1')));
      await t.runAsync(() async {
        await st.cloud.signIn();
        await st.cloud.createAccount('aarav_bihar');
      });
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      for (var k = 0; k < _order.length; k++) {
        final i = _order[k];
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
        await settle(t);
        expect(t.takeException(), isNull, reason: 'tab $i');
        final bar = find.byType(GameNavBar);
        // एक ही चुना-हाइलाइट, उसी टैब में
        expect(find.descendant(of: bar, matching: _k('nav_sel')), findsOneWidget);
        expect(find.descendant(of: _k('nav_$i'), matching: _k('nav_sel')), findsOneWidget, reason: 'tab $i');
        for (final j in _order) {
          final sel = j == i;
          final icon = t.widget<Icon>(find.descendant(of: _k('nav_icon_$j'), matching: find.byType(Icon)));
          expect(icon.color, sel ? G.onGold : GameNavBar.dimInk, reason: 'icon $j (चुना $i)');
          final label = find.descendant(of: _k('nav_$j'), matching: find.byType(Text));
          final txt = t.widget<Text>(label);
          expect(txt.style?.color, sel ? GameNavBar.goldInk : GameNavBar.dimInk, reason: 'label $j');
          // नाम पूरा (कटा/… नहीं), खाने के भीतर
          final para = t.renderObject<RenderParagraph>(find.descendant(of: label, matching: find.byType(RichText)));
          expect(para.didExceedMaxLines, isFalse, reason: '$tag "${txt.data}" कटा');
          final r = t.getRect(label), cell = t.getRect(_k('nav_$j'));
          expect(r.left >= cell.left - .5 && r.right <= cell.right + .5 && r.bottom <= cell.bottom + .5, isTrue, reason: '$tag "${txt.data}" $r ⊄ $cell');
          // आइकन-खाना आयताकार तिरछा (ओवल नहीं)
          final box = t.widget<AnimatedContainer>(_k('nav_icon_$j'));
          expect((box.decoration! as ShapeDecoration).shape, isA<SlantBorder>());
        }
        final hl = t.widget<Container>(_k('nav_sel'));
        expect((hl.decoration! as ShapeDecoration).shape, isA<SlantBorder>());
        await loadImages(t);
        await expectLater(bar, matchesGoldenFile('goldens/u_tabbar/bar_${tag}_${k}_${_names[k]}.png'));
        if (k == 0 || (w == 360 && lang == 'hi')) {
          await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/u_tabbar/full_${tag}_${k}_${_names[k]}.png'));
        }
      }
      await teardown(t);
    });
  }

  testWidgets('चमक: एक ही लूप (चुने टैब पर), "कम एनिमेशन" में स्थिर', (t) async {
    Future<void> pumpBar(bool still) async {
      _phone(t, w: 360, h: 200, still: still);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          bottomNavigationBar: GameNavBar(index: 2, onTap: (_) {}, items: [
            for (final i in _order) (i, Icons.circle_outlined, Icons.circle, 'T$i'),
          ]),
        ),
      ));
      await t.pump(const Duration(milliseconds: 100));
    }

    await pumpBar(false);
    final shine = _k('nav_sel_shine');
    expect(shine, findsOneWidget);
    expect(find.descendant(of: shine, matching: find.byType(CustomPaint)), findsWidgets, reason: 'चलती चमक');
    expect(find.byType(ShimmerSweep), findsOneWidget, reason: 'पूरी पट्टी में एक ही लूप');
    await t.pumpWidget(const SizedBox());
    await pumpBar(true);
    expect(find.descendant(of: _k('nav_sel_shine'), matching: find.byType(CustomPaint)), findsNothing, reason: 'still: कोई लूप नहीं');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('सूचना-बिल्ला तिरछा (ओवल नहीं)', (t) async {
    _phone(t, w: 320, h: 200);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        bottomNavigationBar: GameNavBar(index: 0, onTap: (_) {}, badges: const {3: 4}, items: [
          for (final i in _order) (i, Icons.circle_outlined, Icons.circle, 'T$i'),
        ]),
      ),
    ));
    await t.pump();
    final b = t.widget<Container>(_k('nav_badge_3'));
    expect((b.decoration! as ShapeDecoration).shape, isA<SlantBorder>());
    expect(find.text('4'), findsOneWidget);
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('साझा चयन-बटन: चुना = सुनहरा, बाक़ी डिम, तिरछे — $lang', (t) async {
      _phone(t, w: 360, h: 640);
      final st = await seeded(t, lang: lang);
      var seg = 0;
      await t.pumpWidget(app(
        st,
        Scaffold(
          backgroundColor: C.bg,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('SegToggle', style: ts(12, c: C.muted)),
                StatefulBuilder(builder: (c, set) => SegToggle(key: const ValueKey('seg'), labels: const ['7 दिन', 'हफ़्ते'], index: seg, onChanged: (i) => set(() => seg = i))),
                const SizedBox(height: 10),
                Text('McqLangToggle', style: ts(12, c: C.muted)),
                McqLangToggle(key: const ValueKey('mcq_lang'), value: 'hi', onChanged: (_) {}),
                const SizedBox(height: 10),
                Text('NoteSourceToggle (NCERT)', style: ts(12, c: C.muted)),
                NoteSourceToggle(value: 'ncert', alfaOk: true, ncertOk: true, onPick: (_) {}, onFullscreen: () {}),
                const SizedBox(height: 10),
                Text('OlLangChip', style: ts(12, c: C.muted)),
                const OlLangChip(),
                const SizedBox(height: 10),
                Text('Choice (pill)', style: ts(12, c: C.muted)),
                Row(children: [
                  Choice(key: const ValueKey('choice_on'), label: 'हिंदी', selected: true, pill: true, onTap: () {}),
                  const SizedBox(width: 8),
                  Choice(key: const ValueKey('choice_off'), label: 'English', selected: false, pill: true, onTap: () {}),
                ]),
                const SizedBox(height: 10),
                Text('OpChip · ChipX', style: ts(12, c: C.muted)),
                Wrap(spacing: 8, children: [
                  OpChip(label: 'इतिहास', selected: true, onTap: () {}),
                  OpChip(label: 'भूगोल', selected: false, onTap: () {}),
                  ChipX('सभी', selected: true, onTap: () {}),
                  ChipX('मेरे लिए', onTap: () {}),
                ]),
              ]),
            ),
          ),
        ),
      ));
      await settle(t);
      expect(t.takeException(), isNull);
      // SegToggle: चुना सुनहरी ढाल
      final segBoxes = t.widgetList<AnimatedContainer>(find.descendant(of: _k('seg'), matching: find.byType(AnimatedContainer))).toList();
      expect((segBoxes[0].decoration! as ShapeDecoration).gradient?.colors, contains(isSameColorAs(G.gold1)));
      expect((segBoxes[1].decoration! as ShapeDecoration).gradient, isNull);
      // MCQ भाषा: चुना सुनहरा (पहले नीला)
      final mcq = t.widgetList<Container>(find.descendant(of: _k('mcq_lang'), matching: find.byType(Container))).where((c) => c.decoration is ShapeDecoration && (c.decoration! as ShapeDecoration).color?.toARGB32() == G.gold2.toARGB32());
      expect(mcq, hasLength(1));
      // नोट्स-स्रोत: NCERT चुना = सुनहरी ढाल (पहले हरी)
      final ncert = t.widget<AnimatedContainer>(find.descendant(of: _k('note_src_ncert'), matching: find.byType(AnimatedContainer)));
      expect((ncert.decoration! as ShapeDecoration).gradient?.colors, G.goldGrad);
      // Choice(pill) अब तिरछा आयत, ओवल नहीं
      for (final k in ['choice_on', 'choice_off']) {
        final m = t.widget<Material>(find.descendant(of: _k(k), matching: find.byType(Material)).first);
        expect(m.shape, isA<SlantBorder>(), reason: k);
        expect(m.borderRadius, isNull, reason: k);
      }
      await loadImages(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/u_tabbar/chips_$lang.png'));
      await teardown(t);
    });
  }
}
