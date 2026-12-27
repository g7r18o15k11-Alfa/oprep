// AI के जवाब की शिकायत (Play की "AI से बनी सामग्री" नीति) और निजता पन्ने की AI वाली पंक्ति।
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/screens/ai_lesson.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/privacy.dart';
import 'package:oprep/widgets/ai_report.dart';

import 'ai_teacher_test.dart' show FakeRelay, answer;
import 'screens_test.dart' show seeded, app, teardown;
import 'support/test_fonts.dart';

Finder _k(String k) => find.byKey(ValueKey(k));
Future<void> _pump(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : null);
    await loadAppFonts();
  });
  tearDown(() {
    Flavor.debugOverride = null;
    PenLine.instant = false;
    AiLessonScreen.debugWebOverride = null;
    AiLessonScreen.debugJs = null;
  });

  Future<(AppState, MemoryDocStore)> start(WidgetTester t, String lang, double w, {bool login = true}) async {
    t.view
      ..physicalSize = Size(w * 2, 1280)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = w == 320 ? 1.3 : 1;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    Flavor.debugOverride = Flavor.oprep;
    late MemoryDocStore db;
    final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: db = MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_aarav')));
    if (login) {
      await t.runAsync(() async {
        expect(await st.cloud.signIn(), isNull);
        expect(await st.cloud.createAccount('aarav_bihar'), isNull);
      });
    }
    return (st, db);
  }

  Iterable<Map> sent(MemoryDocStore db) => [for (final e in db.docs.entries) if (e.key.startsWith('reports/')) e.value];

  test('सबूत का पाठ: 500 अक्षर के भीतर, जवाब का अंत बचे', () {
    final x = aiReportText('क' * 900, '${'ख' * 900} अंत');
    expect(x.length, lessThanOrEqualTo(500));
    expect(x, endsWith('अंत'));
  });

  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 320.0)]) {
    testWidgets('$lang $w: जवाब के नीचे शिकायत → कारण → reports में दर्ज', (t) async {
      final (st, db) = await start(t, lang, w);
      PenLine.instant = true;
      await t.runAsync(() => st.store.prefs.setString(AitKeys.mode, 'fast'));
      final r = FakeRelay()..asks.add((200, answer()));
      await t.pumpWidget(app(st, AiTeacherScreen(http: r.call, appId: 'ABCD2345')));
      await _pump(t);
      expect(_k('air_link'), findsNothing, reason: 'जवाब से पहले नहीं');
      await t.enterText(_k('ait_input'), '240 का 15%?');
      await t.pump();
      await t.tap(_k('ait_send'));
      await _pump(t, 30);
      await t.dragUntilVisible(_k('air_link'), _k('ait_board_list'), const Offset(0, -120));
      await _pump(t, 3);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_report/link_${lang}_${w.toInt()}.png'));
      await t.tap(_k('air_link'));
      await _pump(t, 6);
      await t.tap(_k('air_bad'));
      await _pump(t, 3);
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ai_report/sheet_${lang}_${w.toInt()}.png'));
      await t.tap(_k('air_send'));
      await _pump(t, 6);
      final x = sent(db).single;
      expect((x['kind'], x['target'], x['why'], x['mid']), ('ai', 'ai_teacher', 'bad', 'd_7f3a'));
      expect(x['text'], contains('240 का 15%?'));
      expect(find.text(st.s.t('air_ok')), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await teardown(t);
    });
  }

  testWidgets('पाठ में पूछा डाउट: जवाब के बाद ही शिकायत की पंक्ति', (t) async {
    final (st, db) = await start(t, 'hi', 320);
    AiLessonScreen.debugWebOverride = (_) => const SizedBox.expand();
    AiLessonScreen.debugJs = (_) {};
    final r = FakeRelay()..asks.add((200, answer()));
    await t.pumpWidget(app(st, AiLessonScreen(http: r.call, appId: 'ABCD2345')));
    await _pump(t, 4);
    expect(_k('air_link'), findsNothing);
    await t.runAsync(() => t.state<AiLessonScreenState>(find.byType(AiLessonScreen)).handleMessage(jsonEncode({'t': 'ask', 'id': 1, 'q': '15% कैसे?', 'd': 2})));
    await _pump(t, 4);
    await t.tap(_k('air_link'));
    await _pump(t, 6);
    await t.tap(_k('air_wrong'));
    await _pump(t, 2);
    await t.tap(_k('air_send'));
    await _pump(t, 6);
    expect(sent(db).single['why'], 'wrong');
    await t.pump(const Duration(seconds: 5));
    await teardown(t);
  });

  testWidgets('निजता: AI की पंक्ति हर रूप में; हर पंक्ति का अपना चिह्न', (t) async {
    final (st, _) = await start(t, 'hi', 360, login: false);
    expect(privacyText(st.s), contains('Gemini'));
    expect(privacyText(st.s), isNot(contains(st.s.t('privacy_phone'))));
    Flavor.debugOverride = Flavor.direct;
    expect(privacyText(st.s), allOf(contains('Gemini'), contains(st.s.t('privacy_phone'))));
    await teardown(t);
  });
}
