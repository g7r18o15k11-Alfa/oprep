// समीक्षा 12 (APK v0.5.0+19 फ़ीडबैक पर) के सुधार — हर बग का टेस्ट (पहले fail, अब pass) + proof-शॉट।
// चलाएँ: flutter test --update-goldens test/f12_review_test.dart   (PNG: test/goldens/f12/, gitignored)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/core/strings_en.dart';
import 'package:oprep/core/strings_hi.dart';
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/progress/compact.dart';
import 'package:oprep/widgets/progress/sections.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeStrings, kArcadeStrings;
import 'package:oprep_style/oprep_style.dart' show SlantBorder, ChamferShape;

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown;

/// छात्र-दृश्य पाठ में डेवलपर-चिह्न
final _dev = RegExp(r'\.py\b|tools/|VALIDATE');

void _phone(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/f12/$name.png'));
}

const _sizes = [('hi', 360.0), ('hi', 320.0), ('en', 360.0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await fonts();
  });

  group('🔴1 डेवलपर-पंक्ति छात्र को नहीं', () {
    test('ऐप और arcade की किसी string में ".py" / "tools/" / "VALIDATE" नहीं', () {
      for (final m in [stringsHi, stringsEn]) {
        for (final e in m.entries) {
          expect(_dev.hasMatch(e.value), isFalse, reason: '${e.key}: ${e.value}');
        }
      }
      for (final e in kArcadeStrings.entries) {
        expect(_dev.hasMatch('${e.value.$1} ${e.value.$2}'), isFalse, reason: e.key);
      }
    });

    test('studentSource: डेवलपर-स्रोत → null, किताब-स्रोत से URL हटे', () {
      expect(studentSource('गणना: Python (tools/build_maths.py), VALIDATE.py द्वारा दोबारा जाँची गई'), isNull);
      expect(studentSource('WordNet 3.0, Princeton University — https://wordnet.princeton.edu/'), 'WordNet 3.0, Princeton University');
      expect(studentSource('https://en.wiktionary.org/wiki/Appendix:English_irregular_verbs'), isNull);
    });

    test('हर परीक्षा के essentials के हर डेक का दिखने वाला स्रोत साफ़', () {
      final files = Directory('assets/content').listSync().whereType<Directory>().map((d) => File('${d.path}/essentials.json.gz')).where((f) => f.existsSync()).toList();
      expect(files, isNotEmpty);
      var devDecks = 0;
      for (final f in files) {
        final cat = EssentialsCatalog.fromJson(jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))));
        for (final d in cat.decks.values) {
          final shown = d.studentSrc;
          if (shown != null) expect(_dev.hasMatch(shown) || shown.contains('http'), isFalse, reason: '${d.id}: $shown');
          if (d.alfaChecked) devDecks++;
        }
      }
      expect(devDecks, greaterThan(0), reason: 'पहाड़े आदि अपनी गणना वाले डेक हैं');
    });
  });

  group('🔴2 हिंदी में "फ़्लैश कार्ड" (बिना "्स")', () {
    test('कोई string "कार्ड्स" नहीं; English "Flash Cards"', () {
      for (final v in stringsHi.values) {
        expect(v.contains('कार्ड्स'), isFalse, reason: v);
      }
      for (final e in kArcadeStrings.values) {
        expect(e.$1.contains('कार्ड्स'), isFalse, reason: e.$1);
      }
      expect(const ArcadeStrings('hi').t('vbx.flash'), 'फ़्लैश कार्ड');
      expect(const ArcadeStrings('en').t('vbx.flash'), 'Flash Cards');
      expect(const S('hi').t('ess_flash'), 'फ़्लैश कार्ड');
      expect(const S('en').t('ess_flash'), 'Flash Cards');
    });
  });

  group('🟠4 एकवचन नियम', () {
    test('English: 1 time / 1 full paper / 1 wrong question; 2 पर बहुवचन', () {
      const en = S('en');
      expect(en.f('mb_asked_here', {'n': 1}), '1 time in this exam');
      expect(en.f('mb_asked_n', {'n': 1}), 'asked 1 time in all');
      expect(en.f('mb_n_papers', {'n': 1}), '1 full paper');
      expect(en.f('tk_fix_t', {'n': 1}), 'Redo your 1 wrong question');
      expect(en.f('topic_weak_s', {'n': 1}), startsWith('1 wrong question of this topic'));
      expect(en.f('submit_left', {'n': 1}), startsWith('1 question is still'));
      expect(en.f('mb_n_papers', {'n': 2}), '2 full papers');
      expect(en.f('mb_asked_here', {'n': 3}), '3 times in this exam');
    });
    test('हिंदी: 1 पूरा पेपर / 1 सिक्का; 2 पर पूरे पेपर', () {
      const hi = S('hi');
      expect(hi.f('mb_n_papers', {'n': 1}), '1 पूरा पेपर');
      expect(hi.f('mb_n_papers', {'n': 2}), '2 पूरे पेपर');
      expect(hi.f('pg_f_newbadges', {'n': 1}), '1 नया बिल्ला मिला!');
      expect(const ArcadeStrings('hi').f('hub.coins', {'n': 1}), '1 सिक्का');
      expect(const ArcadeStrings('en').f('hub.coins', {'n': 1}), '1 coin');
      expect(const ArcadeStrings('en').f('hub.coins', {'n': 5}), '5 coins');
    });
  });

  test('🟠7 English ग्राफ़ के दिन-अक्षर सब अलग (T/T, S/S नहीं)', () {
    final en = {for (var i = 1; i <= 7; i++) stringsEn['wd_s_$i']};
    expect(en.length, 7);
    final hi = {for (var i = 1; i <= 7; i++) stringsHi['wd_s_$i']};
    expect(hi.length, 7);
  });

  testWidgets('🟠6 320 पर संकरे StatChip में आइकन नहीं (मान को न छुए)', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Center(child: SizedBox(width: 94, child: StatChip(icon: Icons.timer_rounded, color: Colors.blue, value: '4 घं 20 मि', label: 'आज पढ़ाई'))),
    ));
    expect(find.byIcon(Icons.timer_rounded), findsNothing);
    await t.pumpWidget(const MaterialApp(
      home: Center(child: SizedBox(width: 130, child: StatChip(icon: Icons.timer_rounded, color: Colors.blue, value: '4 घं 20 मि', label: 'आज पढ़ाई'))),
    ));
    expect(find.byIcon(Icons.timer_rounded), findsOneWidget);
  });

  testWidgets('🟠8 "7 दिन | हफ़्ते" टॉगल ओवल नहीं, तिरछा', (t) async {
    await t.pumpWidget(MaterialApp(home: Center(child: SegToggle(labels: const ['7 दिन', 'हफ़्ते'], index: 0, onChanged: (_) {}))));
    final boxes = t.widgetList<Container>(find.descendant(of: find.byType(SegToggle), matching: find.byType(Container)));
    for (final c in boxes) {
      final d = c.decoration;
      if (d is BoxDecoration) expect(d.borderRadius, isNull, reason: 'गोल कोना बचा');
    }
    expect(boxes.any((c) => c.decoration is ShapeDecoration && (c.decoration as ShapeDecoration).shape is SlantBorder), isTrue);
  });

  for (final (lang, w) in _sizes) {
    final tag = '$lang${w.toInt()}';

    testWidgets('$tag पहाड़े डेक: डेवलपर-पंक्ति नहीं, "ALFA द्वारा जाँचा गया" बैज', (t) async {
      _phone(t, w, 640);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() => st.repo.essentials('sipahi'));
      await t.pumpWidget(app(st, const DeckScreen(exam: 'sipahi', deckId: 'maths-tables-1-10')));
      await _shot(t, '${tag}_ess_deck');
      expect(find.textContaining('build_maths'), findsNothing);
      expect(find.textContaining('Python'), findsNothing);
      expect(find.byKey(const ValueKey('ess_alfa_checked')), findsOneWidget);
      await t.pumpWidget(app(st, const LearnScreen(exam: 'sipahi', deckId: 'maths-tables-1-10')));
      await _shot(t, '${tag}_ess_learn');
      expect(find.textContaining('build_maths'), findsNothing);
      await teardown(t);
    });

    testWidgets('$tag आज का पेपर: पिछला प्रश्न पक्का (Q1 पर बंद), हिं|EN और विकल्प कटे-कोने', (t) async {
      _phone(t, w, 640);
      final st = await seeded(t, lang: lang);
      TestSpec? spec;
      await t.runAsync(() async => spec = await Launch.dailyPaper(st, 'sipahi'));
      await t.pumpWidget(app(st, TestScreen(spec: spec!)));
      await settle(t);
      Color prevInk() => t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('q_prev')), matching: find.byType(Text))).style!.color!;
      final faint = prevInk();
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select(1);
      ts.goTo(1);
      await settle(t);
      expect(prevInk(), Colors.white, reason: 'चालू पिछला = सफ़ेद अक्षर');
      expect(faint, isNot(Colors.white), reason: 'पहले प्रश्न पर बंद');
      await _shot(t, '${tag}_paper_q2');
      // विकल्प-डिब्बे: गोल कोने नहीं
      final opt = find.byType(OptionRow).first;
      final decos = t.widgetList<Container>(find.descendant(of: opt, matching: find.byType(Container))).map((c) => c.decoration).whereType<ShapeDecoration>();
      expect(decos.any((d) => d.shape is ChamferShape), isTrue);
      await teardown(t);
    });
  }

  testWidgets('McqLangToggle तिरछा (ओवल नहीं)', (t) async {
    final st = await seeded(t);
    await t.pumpWidget(app(st, Scaffold(body: Center(child: McqLangToggle(value: 'hi', onChanged: (_) {})))));
    await settle(t);
    final cs = t.widgetList<Container>(find.descendant(of: find.byType(McqLangToggle), matching: find.byType(Container)));
    for (final c in cs) {
      final d = c.decoration;
      if (d is BoxDecoration) expect(d.borderRadius, isNull);
    }
    expect(cs.any((c) => c.decoration is ShapeDecoration), isTrue);
    await teardown(t);
  });
}
