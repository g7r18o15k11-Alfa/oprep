// निदेशक, 24 दिसं 2026: (1) हर टॉपिक के वन-लाइनर का एक ही "ऑडियो सुनिए" बटन (फ़ोन की आवाज़), पूरा टॉपिक क्रम से;
// (2) English न हो तो EN बटन धुंधला + "English उपलब्ध नहीं"। चलाएँ: flutter test test/ol_listen_en_test.dart --update-goldens
import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/listen_bridge.dart';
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
  final awake = <String>[], bridge = <String>[];
  setUp(() {
    sp = _Manual();
    Speaker.instance = sp;
    awake.clear();
    bridge.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ListenBridge.channel, (c) async {
      bridge.add(c.method);
      return true;
    });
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

  /// सूचना/ब्लूटूथ का बटन (Kotlin → Dart)
  Future<void> cmd(WidgetTester t, String c) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage('oprep/listen', const StandardMethodCodec().encodeMethodCall(MethodCall('cmd', c)), (_) {});
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> pick(WidgetTester t, String lang) async {
    await t.tap(find.byKey(ValueKey('lang_seg_$lang')).last);
    await tick(t);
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

  testWidgets('एक बटन, हर पंक्ति पर नहीं; पूरा टॉपिक क्रम से, सूची ख़ुद खिसके, अंत में रुके', (t) async {
    await open(t, [for (var i = 1; i <= 12; i++) _o(i)]);
    expect(find.byKey(const ValueKey('ol_listen')), findsOneWidget);
    expect(find.text('सुनिए'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('ol_listen')));
    await tick(t);
    expect(awake.where((c) => c.startsWith('awake')), ['awake_on']);
    for (var i = 1; i <= 12; i++) {
      expect(sp.said.length, i);
      expect(sp.said.last, ('प्रश्न $i क्या है? → उत्तर $i ★ 2021', 'hi'));
      expect(find.text('$i / कुल 12'), findsOneWidget);
      expect(find.text('रोकें'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(ValueKey('ol_${i - 1}')).hitTestable(), findsOneWidget, reason: 'बोली जा रही पंक्ति दिखे');
      if (i == 1) await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ol_listen/playing_360.png'));
      sp.finish();
      await tick(t);
    }
    expect(pager(t).listening, isFalse);
    expect(awake.last, 'awake_off');
    expect(find.text('सुनिए'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('रोकें → उसी पंक्ति से आगे; नंबर पर जाने पर वहाँ से; स्क्रीन बंद/ऐप पीछे हो तो भी चलता रहे, पन्ना बंद हो तो चुप', (t) async {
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
    expect(find.text('2 / कुल 25'), findsOneWidget);
    await t.tap(b);
    await tick(t);
    expect(sp.said.last.$1, startsWith('प्रश्न 2 '));
    pager(t).goToLine(10);
    await tick(t);
    expect(sp.said.last.$1, startsWith('प्रश्न 11 '));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tick(t);
    expect(pager(t).listening, isTrue, reason: 'निदेशक, 25 दिसं: ब्लूटूथ पर स्क्रीन बंद करके भी सुने');
    var n = sp.said.length;
    sp.finish();
    await t.pump(const Duration(milliseconds: 400));
    expect(sp.said.length, n + 1, reason: 'बंद स्क्रीन पर अगली पंक्ति ख़ुद');
    // सूचना के बटन: रोकें → चलाएँ (वही पंक्ति) → अगली → बंद
    n = sp.said.length;
    final line = sp.said.last.$1;
    await cmd(t, 'pause');
    expect(pager(t).listening, isFalse);
    expect(bridge.last, 'update', reason: 'रुकने पर सूचना बनी रहे, ताकि "चलाएँ" दबाया जा सके');
    await cmd(t, 'play');
    expect(sp.said.last.$1, line);
    await cmd(t, 'next');
    expect(sp.said.last.$1, startsWith('प्रश्न 13 '));
    await cmd(t, 'stop');
    expect(pager(t).listening, isFalse);
    expect(bridge.last, 'stop');
    for (final x in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(x);
    }
    await tick(t);
    n = sp.said.length;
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

  testWidgets('A−/A+: पंक्तियों का अक्षर सच में छोटा-बड़ा हो (सुनते समय भी, पूरी स्क्रीन में भी)', (t) async {
    final st = await open(t, [for (var i = 1; i <= 12; i++) _o(i)]);
    double size() {
      final p = t.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const ValueKey('ol_1')), matching: find.byType(RichText)).first);
      return p.textScaler.scale(16);
    }

    for (final full in [false, true]) {
      if (full) {
        pager(t).setFullscreen(true);
        await tick(t);
        await t.tap(find.byKey(const ValueKey('ol_listen')));
        await tick(t);
      }
      final a = size();
      await t.tap(find.byKey(const ValueKey('read_bigger')));
      await tick(t);
      expect(size(), greaterThan(a), reason: 'A+ पूरी स्क्रीन $full');
      await t.tap(find.byKey(const ValueKey('read_smaller')));
      await tick(t);
      expect(size(), a);
      await t.tap(find.byKey(const ValueKey('read_smaller')));
      await tick(t);
      expect(size(), lessThan(a), reason: 'A−');
      st.stepReadSize(1);
      await tick(t);
    }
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
      await pick(t, 'en');
      // English नहीं है: भाषा हिंदी ही रहे और वजह बताई जाए
      expect(st.lang, lang);
      expect(find.textContaining(st.s.t('en_missing')), findsWidgets);
      await t.pump(const Duration(seconds: 5));
      await teardown(t);
    });
  }

  testWidgets('English है: दबाने पर English, बटन धुंधला नहीं', (t) async {
    final st = await open(t, [_o(1, en: true)]);
    await pick(t, 'en');
    expect(st.lang, 'en');
    expect(find.text('What is 1?'), findsOneWidget);
    expect(AppScope.read(t.element(find.byType(OneLinerPager))).lang, 'en');
    await teardown(t);
  });

  for (final (w, lang) in [(320.0, 'hi'), (360.0, 'hi'), (360.0, 'en')]) {
    testWidgets('पूरी स्क्रीन $w $lang: नीचे केवल सूची, ऑडियो ऊपर, बटन और फ़ोन का बैक दोनों से बाहर', (t) async {
      await open(t, [for (var i = 1; i <= 25; i++) _o(i, en: true)], lang: lang, w: w);
      Finder k(String x) => find.byKey(ValueKey(x));
      double listH() => t.getSize(find.byType(CustomScrollView)).height;
      final before = listH();
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ol_listen/normal_${lang}_${w.toInt()}.png'));
      await t.tap(k('ol_full'));
      await tick(t);
      expect(find.byType(AppBar), findsNothing);
      for (final b in ['ol_full_exit', 'ol_listen', 'ol_lang']) {
        expect(k(b).hitTestable(), findsOneWidget, reason: b);
      }
      expect(listH(), greaterThan(before + 20));
      // ignore: avoid_print
      print('सूची की ऊँचाई $lang $w: $before → ${listH()}');
      pager(t).goToLine(12);
      await tick(t);
      expect(pager(t).currentLine, 12);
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
      expect(pager(t).currentLine, 12);
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
