// छोटा फ़ोन (320 dp) + बड़े अक्षर (1.0 / 1.15 / 1.3): कम्युनिटी के बटन, परीक्षा का नाम और नीचे के टैब
// "…" से न कटें, किनार पर न चढ़ें, और इतने छोटे भी न हों कि पढ़े न जाएँ।
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/shell.dart';

import 'comm/comm_support.dart' as cs;
import 'screens_test.dart' show app;
import 'support/test_fonts.dart';

/// [f] के भीतर का हर पाठ: कटा नहीं, और दिखने में कम से कम [minPx] dp
void _readable(WidgetTester t, Finder f, String why, {double minPx = 10}) {
  final texts = find.descendant(of: f, matching: find.byType(RichText));
  expect(texts, findsWidgets, reason: why);
  for (final e in texts.evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    final s = p.text.toPlainText();
    if (s.runes.length == 1) continue; // आइकन
    expect(p.didExceedMaxLines, isFalse, reason: '$why: "$s" कट रहा है');
    final size = (p.text.style?.fontSize ?? 14);
    final shown = p.textScaler.scale(size) * p.getTransformTo(null).getMaxScaleOnAxis();
    expect(shown, greaterThanOrEqualTo(minPx), reason: '$why: "$s" बहुत छोटा ($shown)');
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    }
  }

  for (final lang in ['hi', 'en']) {
    for (final scale in [1.0, 1.15, 1.3]) {
      testWidgets('$lang ×$scale: कम्युनिटी बटन (गिनती, ताला, सादा) पूरे नाम', (t) async {
        t.view.physicalSize = const Size(640, 1280);
        t.view.devicePixelRatio = 2;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        final st = await cs.make(t, lang: lang);
        await t.pumpWidget(app(
            st,
            Scaffold(
              body: Wrap(children: [
                for (final k in ['cx_friends', 'cx_play', 'cx_groups', 'cx_loot', 'cx_qa', 'lay_invite'])
                  for (final (badge, locked) in [(0, false), (12, false), (0, true)])
                    SizedBox(
                      width: 144, // 320 पर एक टाइल
                      child: CommTile(key: ValueKey('$k$badge$locked'), icon: Icons.people_rounded, tone: CommTone.values.first, title: st.s.t(k), badge: badge, locked: locked, onTap: () {}),
                    ),
              ]),
            )));
        await t.pump();
        for (final e in find.byType(CommTile).evaluate()) {
          _readable(t, find.byWidget(e.widget), 'टाइल ${e.widget.key}', minPx: 9.5);
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      });

      testWidgets('$lang ×$scale: दोस्त जुड़े हों तब कम्युनिटी, पढ़ाई पन्ने का परीक्षा-नाम और 6 टैब', (t) async {
        t.view.physicalSize = const Size(640, 1280);
        t.view.devicePixelRatio = 2;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        final st = await cs.make(t, lang: lang);
        final sq = [for (final f in cs.friends.where((f) => f.status == 'ok')) (f, cs.statuses(st.now)[f.uid])];
        await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: CommunityTab(phase: .3, squad: sq)))));
        await settle(t);
        expect(find.byKey(const ValueKey('cx_squad_add')), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());

        for (final exam in ['sipahi', 'sscgd']) {
          st.currentExam = exam;
          await t.pumpWidget(app(st, HomeShell(key: ValueKey(exam))));
          await settle(t);
          for (var i = 0; i < 6; i++) {
            // दौड़ वाली परीक्षा में छठा टैब फ़िज़िकल है
            final id = i == 5 && HomeShellState.hasPhysical(st) ? HomeShellState.physicalTab : i;
            t.state<HomeShellState>(find.byType(HomeShell)).setTab(id);
            await settle(t);
            final sel = t.getRect(find.byKey(const ValueKey('nav_sel')));
            final nav = find.byKey(ValueKey('nav_$id'));
            _readable(t, nav, 'टैब $i', minPx: 8.5);
            // अक्षर सुनहरी तिरछी किनार (5 dp झुकाव + 1.3 रेखा) के भीतर
            final label = find.descendant(of: nav, matching: find.byType(FittedBox)).last;
            final r = t.getRect(label);
            expect(r.left - sel.left, greaterThanOrEqualTo(5), reason: 'टैब $i बाएँ किनार पर');
            expect(sel.right - r.right, greaterThanOrEqualTo(5), reason: 'टैब $i दाएँ किनार पर');
            if (i == 1) {
              _readable(t, find.byType(HeaderExamField), '$exam परीक्षा-नाम');
              _readable(t, find.byKey(const ValueKey('study_bot_strip')), 'Study Bot');
            }
          }
          expect(t.takeException(), isNull);
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }
  }
}
