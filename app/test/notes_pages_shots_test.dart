// समीक्षा 08: नोट्स के पन्ने — हर पन्ना भरा (लंबा अनुच्छेद पन्ने की सीमा पर किताब की तरह टूटे),
// कोई पन्ना अंदर से कटा/खिसकने वाला नहीं, अकेला शीर्षक पन्ने के आख़िर में नहीं।
// PNG: test/goldens/notes_pages/ (gitignored) — flutter test --update-goldens test/notes_pages_shots_test.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart' show ReadTheme;
import 'package:oprep/screens/notes.dart';
import 'package:oprep/widgets/paged_reader.dart';

import 'package:oprep_style/oprep_style.dart' show Duo;

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts(); // समीक्षा 13 🔴2: Tiro (नोट्स का डिफ़ॉल्ट) भी — पहले □□□
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);
  for (final (w, h) in [(360.0, 800.0), (320.0, 640.0)]) {
    testWidgets('${w.toInt()}×${h.toInt()}: हर पन्ना बिना कटे; लंबा अनुच्छेद पन्नों में टूटता है', (t) async {
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3.0;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      final st = await seeded(t);
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await settle(t);
      }
      final rd = t.state<PagedReaderState>(find.byType(PagedReader));
      expect(rd.ready, isTrue);
      final n = rd.pages;
      var cut = 0;
      for (var p = 0; p < n; p++) {
        rd.goTo(p, animate: false);
        await settle(t);
        final sc = find.descendant(of: find.byKey(ValueKey('reader_page_$p')), matching: find.byType(Scrollable));
        final pos = t.state<ScrollableState>(sc.first).position;
        // अकेला लंबा हिस्सा (बड़ी तालिका) ही अंदर खिसक सकता है; बाकी कोई पन्ना नहीं
        if (pos.maxScrollExtent > 1) cut++;
        if (p < 6 || p == n - 1) {
          await expectLater(find.byType(NotesScreen), matchesGoldenFile('goldens/notes_pages/${w.toInt()}_p${p + 1}.png'));
        }
      }
      expect(cut, lessThanOrEqualTo(1), reason: 'पन्ने अंदर से कटे: $cut');
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }

  // दौर 7 (निदेशक): 🎨 छूते ही रंगों का पत्रक — "गहरा काला" पहले; सब नमूने 320×640 पर पूरे दिखें, ≥40dp
  for (final (w, h) in [(360.0, 800.0), (320.0, 640.0)]) {
    testWidgets('${w.toInt()}×${h.toInt()}: पढ़ने के रंग का पत्रक + "गहरा काला" पन्ना', (t) async {
      t.view.physicalSize = Size(w * 3, h * 3);
      t.view.devicePixelRatio = 3.0;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      final st = await seeded(t);
      expect(st.readTheme, Duo.light ? ReadTheme.light : ReadTheme.dark, reason: 'डिफ़ॉल्ट: ऐप की थीम जैसा');
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await settle(t);
      }
      await t.tap(find.byKey(const ValueKey('reader_theme')));
      await settle(t);
      expect(find.byKey(const ValueKey('reader_theme_sheet')), findsOneWidget);
      final screen = Offset.zero & Size(w, h);
      double? firstTop;
      for (final th in ReadTheme.values) {
        final r = t.getRect(find.byKey(ValueKey('reader_theme_${th.name}')));
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight - const Offset(.5, .5)), isTrue, reason: '${th.name} पूरा दिखे: $r');
        expect(r.height, greaterThanOrEqualTo(40), reason: th.name);
        expect(r.width, greaterThanOrEqualTo(40), reason: th.name);
        firstTop ??= r.top;
      }
      // गहरा काला सबसे पहले (ऊपर-बाएँ)
      final amo = t.getRect(find.byKey(const ValueKey('reader_theme_amoled')));
      for (final th in ReadTheme.values) {
        final r = t.getRect(find.byKey(ValueKey('reader_theme_${th.name}')));
        expect(r.top >= amo.top - .5 && (r.top > amo.top + .5 || r.left >= amo.left - .5), isTrue, reason: th.name);
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/notes_pages/${w.toInt()}_रंग_पत्रक.png'));
      await t.tap(find.byKey(const ValueKey('reader_theme_amoled')));
      await settle(t);
      expect(st.readTheme, ReadTheme.amoled);
      expect(find.byKey(const ValueKey('reader_theme_sheet')), findsOneWidget, reason: 'पत्रक खुला रहे — और रंग आज़माएँ');
      Navigator.of(t.element(find.byKey(const ValueKey('reader_theme_sheet')))).pop();
      await settle(t);
      expect(find.byKey(const ValueKey('reader_surface_amoled')), findsOneWidget);
      await expectLater(find.byType(NotesScreen), matchesGoldenFile('goldens/notes_pages/${w.toInt()}_गहरा_काला_p1.png'));
      // नए रंग भी सहेजे नाम से लौटें
      for (final th in ReadTheme.values) {
        st.setReadTheme(th);
        expect(ReadTheme.values.asNameMap()[th.name], th);
      }
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
