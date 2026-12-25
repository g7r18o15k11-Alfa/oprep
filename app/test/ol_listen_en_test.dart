// निदेशक, 24 दिसं 2026: (1) हर टॉपिक के वन-लाइनर का एक ही "ऑडियो सुनिए" बटन (फ़ोन की आवाज़), पूरा टॉपिक क्रम से;
// (2) English न हो तो EN बटन धुंधला + "English उपलब्ध नहीं"। चलाएँ: flutter test test/ol_listen_en_test.dart --update-goldens
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/engine/builder.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/widgets/common.dart' show AppScope;

import 'screens_test.dart' show seeded, app, teardown;
import 'support/test_fonts.dart';

/// हर पंक्ति तब पूरी होती है जब टेस्ट [finish] कहे
class _Manual extends FakeSpeaker {
  Completer<SpeakResult>? c;
  @override
  Future<SpeakResult> speak(String text, String lang, {String? voice, double speed = 1}) {
    said.add((text, lang));
    if (result != SpeakResult.ok) return Future.value(result);
    return (c = Completer<SpeakResult>()).future;
  }

  void finish() => c!.complete(SpeakResult.ok);
  @override
  Future<void> stop() async {
    stops++;
    if (c != null && !c!.isCompleted) c!.complete(SpeakResult.ok); // असली इंजन की तरह: रोकने पर बोल "पूरा"
  }
}

OneLinerItem _o(int i, {bool en = false}) =>
    OneLinerItem.ol(OneLiner('t$i', 'physics', null, null, 'प्रश्न $i क्या है? → उत्तर $i ★ 2021', en ? 'What is $i? → Answer $i ★ 2021' : null, 3));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);
  late _Manual sp;
  final awake = <String>[];
  setUp(() {
    sp = _Manual();
    Speaker.instance = sp;
    awake.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/secure'), (c) async {
      awake.add(c.method);
      return true;
    });
  });

  void phone(WidgetTester t, [double w = 360, double h = 640]) {
    t.view.physicalSize = Size(w * 3, h * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> tick(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<AppState> open(WidgetTester t, List<OneLinerItem> items, {String lang = 'hi', double w = 360}) async {
    phone(t, w);
    final st = await seeded(t);
    st.setLang(lang);
    await t.pumpWidget(app(st, OneLinerPager(exam: 'sipahi', title: 'भौतिकी', items: items)));
    await tick(t);
    return st;
  }

  OneLinerPagerState pager(WidgetTester t) => t.state<OneLinerPagerState>(find.byType(OneLinerPager));

  testWidgets('एक बटन, हर पंक्ति पर नहीं; पूरा टॉपिक क्रम से, पन्ना ख़ुद पलटे, अंत में रुके', (t) async {
    await open(t, [for (var i = 1; i <= 12; i++) _o(i)]);
    expect(find.byKey(const ValueKey('ol_listen')), findsOneWidget);
    expect(find.text('ऑडियो सुनिए'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('ol_listen')));
    await tick(t);
    expect(awake, ['awake_on']);
    for (var i = 1; i <= 12; i++) {
      expect(sp.said.length, i);
      expect(sp.said.last, ('प्रश्न $i क्या है? → उत्तर $i ★ 2021', 'hi'));
      expect(pager(t).pageIndex, i <= 10 ? 0 : 1);
      expect(find.text('रोकें · $i/12'), findsOneWidget);
      if (i == 1) await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ol_listen/playing_360.png'));
      sp.finish();
      await tick(t);
    }
    expect(pager(t).listening, isFalse);
    expect(awake.last, 'awake_off');
    expect(find.text('ऑडियो सुनिए'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('रोकें → उसी पंक्ति से आगे; अगला पन्ना दबाने पर वहाँ से; ऐप पीछे जाए या पन्ना बंद हो तो चुप', (t) async {
    await open(t, [for (var i = 1; i <= 25; i++) _o(i)]);
    final b = find.byKey(const ValueKey('ol_listen'));
    await t.tap(b);
    await tick(t);
    sp.finish();
    await tick(t); // पंक्ति 2
    await t.tap(b);
    await tick(t);
    expect(pager(t).listening, isFalse);
    expect(sp.said.length, 2, reason: 'रोकने के बाद अगली पंक्ति न बोले');
    expect(find.text('आगे सुनिए · 2/25'), findsOneWidget);
    await t.tap(b);
    await tick(t);
    expect(sp.said.last.$1, startsWith('प्रश्न 2 '));
    await t.tap(find.byKey(const ValueKey('ol_next')));
    await tick(t);
    expect(sp.said.last.$1, startsWith('प्रश्न 11 '));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tick(t);
    expect(pager(t).listening, isFalse);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tick(t);
    final n = sp.said.length;
    await t.tap(b);
    await tick(t);
    expect(sp.said.length, n + 1);
    final stops = sp.stops;
    await teardown(t);
    expect(sp.stops, greaterThan(stops), reason: 'पन्ना बंद = आवाज़ बंद');
    expect(sp.said.length, n + 1);
    expect(awake.last, 'awake_off');
  });

  testWidgets('ऊपर दूसरी स्क्रीन खुली → पीछे-पीछे न बोले; पॉपअप से कटी पंक्ति दोबारा', (t) async {
    final st = await open(t, [for (var i = 1; i <= 5; i++) _o(i)]);
    expect(st.lang, 'hi');
    await t.tap(find.byKey(const ValueKey('ol_listen')));
    await tick(t);
    // पॉपअप बंद होते समय SpeechStopObserver ने आवाज़ रोकी → वही पंक्ति फिर
    Speaker.hushes++;
    await sp.stop();
    await tick(t);
    expect(sp.said.map((e) => e.$1.substring(0, 8)).toList(), ['प्रश्न 1', 'प्रश्न 1']);
    unawaited(Navigator.of(t.element(find.byType(OneLinerPager))).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('दूसरा पन्ना')))));
    await tick(t);
    await sp.stop();
    await tick(t);
    expect(sp.said.length, 2);
    await teardown(t);
  });

  testWidgets('English मोड: English पाठ en आवाज़ में, जिसका English नहीं वह hi में; भाषा बदलते ही वही पंक्ति नई भाषा में', (t) async {
    final st = await open(t, [_o(1, en: true), _o(2)], lang: 'en');
    await t.tap(find.byKey(const ValueKey('ol_listen')));
    await tick(t);
    expect(sp.said.last, ('What is 1? → Answer 1 ★ 2021', 'en'));
    st.setLang('hi');
    await tick(t);
    expect(sp.said.last, ('प्रश्न 1 क्या है? → उत्तर 1 ★ 2021', 'hi'));
    st.setLang('en');
    await tick(t);
    sp.finish();
    await tick(t);
    expect(sp.said.last, ('प्रश्न 2 क्या है? → उत्तर 2 ★ 2021', 'hi'));
    await teardown(t);
  });

  testWidgets('फ़ोन में आवाज़ नहीं → साफ़ उपाय, बटन वापस', (t) async {
    await open(t, [_o(1)]);
    sp.result = SpeakResult.noVoice;
    await t.tap(find.byKey(const ValueKey('ol_listen')));
    await tick(t);
    expect(find.text('आवाज़ नहीं मिली'), findsOneWidget);
    expect(pager(t).listening, isFalse);
    await teardown(t);
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('English नहीं ($lang UI): EN धुंधला, हिंदी में दबाने पर संदेश और भाषा वही', (t) async {
      final st = await open(t, [_o(1), _o(2)], lang: lang, w: 320);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ol_listen/no_english_${lang}_320.png'));
      final en = t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('ol_lang')), matching: find.text('EN')));
      expect(en.style!.color!.a, lessThan(.5));
      await t.tap(find.byKey(const ValueKey('ol_lang')));
      await tick(t);
      expect(st.lang, 'hi');
      if (lang == 'hi') expect(find.text('English उपलब्ध नहीं'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await teardown(t);
    });
  }

  testWidgets('English है: दबाने पर English, बटन धुंधला नहीं', (t) async {
    final st = await open(t, [_o(1, en: true)]);
    await t.tap(find.byKey(const ValueKey('ol_lang')));
    await tick(t);
    expect(st.lang, 'en');
    expect(find.text('What is 1?'), findsOneWidget);
    expect(AppScope.read(t.element(find.byType(OneLinerPager))).lang, 'en');
    await teardown(t);
  });

  for (final (w, lang) in [(320.0, 'hi'), (360.0, 'hi'), (360.0, 'en')]) {
    testWidgets('पूरी स्क्रीन $w $lang: पिछले/अगले नीचे, ऑडियो ऊपर, बटन और फ़ोन का बैक दोनों से बाहर', (t) async {
      await open(t, [for (var i = 1; i <= 25; i++) _o(i, en: true)], lang: lang, w: w);
      Finder k(String x) => find.byKey(ValueKey(x));
      double listH() => t.getSize(find.byType(ListView)).height;
      final before = listH();
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ol_listen/normal_${lang}_${w.toInt()}.png'));
      await t.tap(k('ol_full'));
      await tick(t);
      expect(find.byType(AppBar), findsNothing);
      for (final b in ['ol_full_exit', 'ol_listen', 'ol_prev', 'ol_next', 'ol_lang']) {
        expect(k(b).hitTestable(), findsOneWidget, reason: b);
      }
      expect(listH(), greaterThan(before + 60));
      // ignore: avoid_print
      print('सूची की ऊँचाई $lang $w: $before → ${listH()}');
      await t.tap(k('ol_next'));
      await tick(t);
      expect(pager(t).pageIndex, 1);
      expect(pager(t).fullscreen, isTrue);
      await t.pump(const Duration(seconds: 3));
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ol_listen/full_${lang}_${w.toInt()}.png'));
      await t.binding.handlePopRoute(); // फ़ोन का बैक
      await tick(t);
      expect(find.byType(OneLinerPager), findsOneWidget);
      expect(pager(t).fullscreen, isFalse);
      await t.tap(k('ol_full'));
      await tick(t);
      await t.tap(k('ol_full_exit'));
      await tick(t);
      expect(pager(t).fullscreen, isFalse);
      expect(pager(t).pageIndex, 1);
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
