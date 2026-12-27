// AI टीचर तक पहुँच (निदेशक, 19 दिसं): साइड पैनल में सबसे ऊपर ("ग़लतियाँ और सुधार" के ठीक नीचे) टीचर के असली चेहरे वाली
// स्पेशल पट्टी + हर मुख्य टैब के ऊपर छोटा चेहरा-बटन (AiTeacherButton)। 320/360 पर कुछ कटे/छिपे नहीं। नोट्स-पाठक में नहीं।
// चलाएँ: flutter test test/ai_teacher_button_test.dart   (goldens: --update-goldens → test/goldens/ai_teacher_btn/, gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart' show AitKeys;
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/ai_teacher_button.dart';
import 'package:oprep/widgets/app_drawer.dart';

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
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_teacher_btn/$name.png'));
}

Future<AppState> _shell(WidgetTester t, {String lang = 'hi', double w = 360, String? teacher}) async {
  _phone(t, w: w);
  final st = await seeded(t, lang: lang);
  if (teacher != null) await t.runAsync(() => st.store.prefs.setString(AitKeys.teacher, teacher));
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  return st;
}

String _faceAsset(WidgetTester t, Finder within) {
  final img = t.widget<Image>(find.descendant(of: within, matching: find.byType(Image)).first);
  return (img.image as ResizeImage).imageProvider is AssetImage ? ((img.image as ResizeImage).imageProvider as AssetImage).assetName : '';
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

  group('ऊपरी बटन: हर मुख्य टैब पर, 320/360 पर पूरा दिखे, कुछ न छिपे', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()}', (t) async {
          await _shell(t, lang: lang, w: w);
          for (final i in [0, 1, 2, 3, 5, 4]) {
            t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
            await settle(t);
            expect(t.takeException(), isNull, reason: 'tab $i');
            // निदेशक (दूसरा फ़ीडबैक भाग 2): बटन हर टैब पर शीर्षक के नीचे की साझा औज़ार-पंक्ति (PageToolsRow) में
            // स्टडी एरिया में AI टीचर तीन वाली पट्टी में है (निदेशक, 27 दिसं)
            final btn = i == 1 ? _k('study_ai_teacher').hitTestable() : find.descendant(of: _k('page_tools'), matching: _k('ai_teacher_btn')).hitTestable();
            expect(btn, findsOneWidget, reason: 'tab $i');
            final r = t.getRect(btn);
            // शीर्षक पूरा (… से कटा नहीं) — 320 पर बटन ठीक नीचे वाली पंक्ति में चला जाता है
            final title = _k('tab_title').hitTestable();
            if (title.evaluate().isNotEmpty) {
              final rt = t.widget<RichText>(find.descendant(of: title, matching: find.byType(RichText)).first);
              final tp = TextPainter(text: rt.text, textDirection: TextDirection.ltr, maxLines: 1, textScaler: rt.textScaler)
                ..layout(maxWidth: t.getSize(find.descendant(of: title, matching: find.byType(RichText)).first).width + .5);
              expect(tp.didExceedMaxLines, isFalse, reason: 'tab $i: शीर्षक कटा');
            }
            expect(r.left, greaterThanOrEqualTo(0), reason: 'tab $i');
            expect(r.right, lessThanOrEqualTo(w), reason: 'tab $i');
            expect(r.width, greaterThanOrEqualTo(44), reason: 'tab $i: छूने का क्षेत्र');
            expect(r.height, greaterThanOrEqualTo(40), reason: 'tab $i: छूने का क्षेत्र ("आज" की पतली पट्टी 40)');
            // बाकी बटन भी पूरे और आपस में नहीं चढ़े
            final menu = t.getRect(_k('menu_button').hitTestable());
            final bell = t.getRect(_k('notify_bell').hitTestable());
            final chip = t.getRect(_k('lang_chip').hitTestable());
            expect(chip.right, lessThanOrEqualTo(w + .5), reason: 'tab $i chip');
            expect(menu.left, greaterThanOrEqualTo(0), reason: 'tab $i menu');
            expect(r.overlaps(bell.deflate(1)), isFalse, reason: 'tab $i bell');
            expect(r.overlaps(chip.deflate(1)), isFalse, reason: 'tab $i chip');
            expect(r.overlaps(menu.deflate(1)), isFalse, reason: 'tab $i menu');
            if (i == 1) {
              // पढ़ाई: परीक्षा-नाम 320 पर भी दिखे (बटन उसकी जगह न खाए) — बटन बड़े शीर्षक की पंक्ति में
              final name = find.descendant(of: _k('study_exam_badge'), matching: find.byType(Text)).first;
              expect(t.getSize(name).width, greaterThan(30), reason: 'परीक्षा-नाम छिपा');
            }
            if (title.evaluate().isNotEmpty) {
              final tr = t.getRect(title);
              expect(tr.bottom <= r.top + .5, isTrue, reason: 'tab $i: बटन शीर्षक के नीचे की पंक्ति में');
            }
            await _shot(t, 'tab${i}_${lang}_${w.toInt()}');
          }
          await teardown(t);
        });
      }
    }
  });

  testWidgets('ऊपरी बटन: चुने टीचर का चेहरा; छूने पर AI टीचर पन्ना; मैम चुनकर लौटें तो मैम का चेहरा', (t) async {
    final st = await _shell(t);
    expect(_faceAsset(t, _k('ai_teacher_btn').hitTestable()), 'assets/ai_teacher/avatar_128.png');
    await t.tap(_k('ai_teacher_btn').hitTestable());
    await settle(t);
    expect(find.byType(AiTeacherScreen), findsOneWidget);
    await t.runAsync(() => st.store.prefs.setString(AitKeys.teacher, 'rf'));
    Navigator.of(t.element(find.byType(AiTeacherScreen))).pop();
    await settle(t);
    expect(find.byType(AiTeacherScreen), findsNothing);
    expect(_faceAsset(t, _k('ai_teacher_btn').hitTestable()), 'assets/ai_teacher/avatar_128_f.png');
    expect(_k('ait_face_rf').hitTestable(), findsOneWidget);
    await teardown(t);
  });

  testWidgets('aiTeacherOf: "rf" = मैम, बाकी सब सर (AI टीचर पन्ने वाला नियम)', (t) async {
    final st = await seeded(t);
    expect(aiTeacherOf(st), 'r');
    await t.runAsync(() => st.store.prefs.setString(AitKeys.teacher, 'rf'));
    expect(aiTeacherOf(st), 'rf');
    await t.runAsync(() => st.store.prefs.setString(AitKeys.teacher, 'x'));
    expect(aiTeacherOf(st), 'r');
    await teardown(t);
  });

  group('साइड पैनल: AI टीचर पट्टी सबसे ऊपर, "ग़लतियाँ और सुधार" के ठीक नीचे, टीचर के चेहरे के साथ', () {
    for (final (lang, w, teacher) in [('hi', 360.0, 'r'), ('hi', 320.0, 'rf'), ('en', 360.0, 'r'), ('en', 320.0, 'r')]) {
      testWidgets('$lang ${w.toInt()} $teacher', (t) async {
        await _shell(t, lang: lang, w: w, teacher: teacher);
        t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
        await settle(t);
        expect(t.takeException(), isNull);
        final ai = _k('dr_ai_teacher');
        final mk = _k('dr_mistakes');
        expect(ai.hitTestable(), findsOneWidget, reason: 'बिना scroll के पहली स्क्रीन पर');
        final ra = t.getRect(ai), rm = t.getRect(mk);
        expect(ra.top, greaterThanOrEqualTo(rm.bottom - .5), reason: 'ग़लतियों के नीचे');
        expect(ra.top - rm.bottom, lessThan(16), reason: 'ठीक नीचे');
        expect(ra.bottom, lessThanOrEqualTo(t.getRect(_k('dr_sec_material')).top + .5), reason: 'खंडों से ऊपर');
        expect(ra.height, inInclusiveRange(44, 56), reason: 'पतली पट्टी');
        expect(_k('ait_face_$teacher'), findsWidgets);
        // पट्टी के शब्द पूरे (… से कटे नहीं)
        for (final e in find.descendant(of: ai, matching: find.byType(RichText)).evaluate()) {
          final rt = e.widget as RichText;
          final tp = TextPainter(text: rt.text, textDirection: TextDirection.ltr, maxLines: rt.maxLines, textScaler: rt.textScaler)
            ..layout(maxWidth: (e.renderObject! as RenderBox).size.width + .5);
          expect(tp.didExceedMaxLines, isFalse, reason: 'कटा: ${rt.text.toPlainText()}');
        }
        expect(_faceAsset(t, ai), teacher == 'rf' ? 'assets/ai_teacher/avatar_128_f.png' : 'assets/ai_teacher/avatar_128.png');
        // पुरानी school-आइकन वाली बीच की पट्टी नहीं रही (एक ही AI टीचर पट्टी)
        expect(find.byKey(const ValueKey('dr_ai_teacher'), skipOffstage: false), findsOneWidget);
        expect(find.descendant(of: ai, matching: find.byIcon(Icons.school_rounded)), findsNothing);
        await _shot(t, 'drawer_${lang}_${w.toInt()}_$teacher');
        await t.tap(ai);
        await settle(t);
        expect(find.byType(AiTeacherScreen), findsOneWidget);
        await teardown(t);
      });
    }
  });

  testWidgets('पूर्ण-स्क्रीन पढ़ाई (AI टीचर पन्ना, ऊपर कोई पन्ना) पर ऊपरी बटन नहीं दिखता — सिर्फ़ मुख्य टैबों में', (t) async {
    await _shell(t);
    await t.tap(_k('ai_teacher_btn').hitTestable());
    await settle(t);
    expect(find.byType(AiTeacherScreen), findsOneWidget);
    expect(_k('ai_teacher_btn').hitTestable(), findsNothing);
    await teardown(t);
  });
}
