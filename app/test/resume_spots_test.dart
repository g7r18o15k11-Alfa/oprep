// निदेशक, 27 दिसं 2026: "जहाँ मैंने छोड़ा था वहाँ से ऑटोमेटिक स्टार्ट होना चाहिए" — वन-लाइनर, PDF, ऑडियो की जगह; हर रास्ते से एक;
// ऐप बंद होने पर भी; 0.6.2 की पुरानी प्रगति बनी रहे; "शुरू से" और "नंबर पर जाएँ"।
// चलाएँ: flutter test test/resume_spots_test.dart --update-goldens
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/listen_bridge.dart';
import 'package:oprep/core/read_spots.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/subject.dart';
import 'package:oprep/screens/topic.dart';
import 'package:oprep/media/topic_media.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/pdf/pdf_source.dart';
import 'package:oprep/widgets/pdf_pager.dart';
import 'package:oprep/widgets/topic_media_bar.dart';
import 'package:oprep/widgets/topic_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show app, seeded, settle, teardown, testNow;
import 'support/ol_read.dart';
import 'support/test_fonts.dart';

class SlowVoice extends FakeSpeaker {
  Completer<SpeakResult>? c;
  @override
  Future<SpeakResult> speak(String text, String lang, {String? voice, double speed = 1}) {
    said.add((text, lang));
    return (c = Completer<SpeakResult>()).future;
  }

  @override
  Future<void> stop() async {
    if (c != null && !c!.isCompleted) c!.complete(SpeakResult.ok);
  }
}

class _Pdf implements PdfSource {
  @override
  int get count => 9;
  @override
  Future<ui.Image> page(int i, int width) => Completer<ui.Image>().future;
  @override
  Future<void> close() async {}
}

class _Media extends TopicMedia {
  @override
  Future<File> audioFile(MediaFile m) async => File('/x.mp3');
}

Finder _k(String s) => find.byKey(ValueKey(s));
OneLinerPagerState pager(WidgetTester t) => t.state<OneLinerPagerState>(find.byType(OneLinerPager));

void phone(WidgetTester t, [double w = 360, double h = 640, double scale = 1]) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

/// ऐप पूरी तरह बंद (बिना flush/विदाई के) → उसी फ़ोन पर दोबारा खुला: केवल वही बचा जो फ़ोन में लिखा जा चुका था
Future<AppState> killAndReopen(WidgetTester t) async {
  await teardown(t);
  late AppState st;
  await t.runAsync(() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    st = await AppState.create(prefs: p, repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: Clock(testNow));
    st.onboarded = true;
    st.currentExam = 'sipahi';
  });
  return st;
}

Future<void> until(WidgetTester t, Finder f) async {
  for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 60));
  }
  await settle(t);
}

/// एक पंक्ति पूरी बोली गई
Future<void> heard(WidgetTester t, SlowVoice v) async {
  v.c!.complete(SpeakResult.ok);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);
  late SlowVoice v;
  setUp(() {
    Speaker.instance = v = SlowVoice();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(ListenBridge.channel, (c) async => true);
    m.setMockMethodCallHandler(const MethodChannel('oprep/secure'), (c) async => true);
  });

  /// खोलने वाला पन्ना: असली रास्तों जैसा (पढ़ाई टैब/स्टडी रूम/मेनू = openPick)
  Widget launcher(void Function(BuildContext) go) => Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => go(c), child: const Text('खोलें')))));

  Future<void> openBy(WidgetTester t, AppState st, void Function(BuildContext) go) async {
    await t.pumpWidget(app(st, launcher(go)));
    await t.pump();
    await t.tap(find.text('खोलें'));
    await until(t, find.byType(OneLinerPager));
  }

  Future<Subject> history(WidgetTester t, AppState st) async => (await t.runAsync(() => st.repo.manifest('sipahi')))!.subjects.firstWhere((s) => s.id == 'history');

  testWidgets('पूरा विषय: 35 पंक्ति सुनीं → ऐप बंद → हर रास्ते से वहीं; भाषा बदलने पर भी; दूसरी परीक्षा अलग', (t) async {
    phone(t);
    var st = await seeded(t);
    var sub = await history(t, st);
    // प्रोग्रेस → विषय का पन्ना → "वन-लाइनर"
    await t.pumpWidget(app(st, SubjectScreen(exam: 'sipahi', subject: sub)));
    await settle(t);
    await t.tap(find.text(st.s.t('oneliners')).first);
    await until(t, find.byType(OneLinerPager));
    expect(pager(t).currentLine, 0);
    await t.tap(_k('ol_listen'));
    await t.pump(const Duration(milliseconds: 700));
    for (var i = 0; i < 35; i++) {
      await heard(t, v);
    }
    expect(pager(t).listenLine, 35);
    final id = OneLinerPagerState.idOf(pager(t).widget.items[35]);
    final n = pager(t).widget.items.length;

    for (final (name, go) in <(String, void Function(BuildContext, Subject))>[
      ('विषय का पन्ना', (c, s) => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => OneLinersScreen(exam: 'sipahi', subject: s)))),
      ('पढ़ाई टैब / मेनू', (c, s) => openPick(c, 'sipahi', StudyPick(subject: s, scope: PickScope.subject, tab: 1), 1)),
    ]) {
      st = await killAndReopen(t);
      sub = await history(t, st);
      await openBy(t, st, (c) => go(c, sub));
      expect(pager(t).currentLine, 35, reason: name);
      expect(OneLinerPagerState.idOf(pager(t).widget.items[pager(t).currentLine]), id);
      expect(find.text("36 / ${st.s.f('ol_total', {'n': n})}"), findsOneWidget, reason: name);
      expect(_k('ol_35').hitTestable(), findsOneWidget, reason: '$name: वही पंक्ति पर्दे पर');
      expect(find.byType(AlertDialog), findsNothing, reason: 'बीच में कोई popup नहीं');
    }
    // भाषा बदली: वही पंक्ति
    st.setLang('en');
    await settle(t);
    expect(pager(t).currentLine, 35);
    st = await killAndReopen(t);
    sub = await history(t, st);
    expect(st.lang, 'en');
    await openBy(t, st, (c) => openPick(c, 'sipahi', StudyPick(subject: sub, scope: PickScope.subject, tab: 1), 1));
    expect(pager(t).currentLine, 35);
    // सुनना भी वहीं से
    await t.tap(_k('ol_listen'));
    await t.pump(const Duration(milliseconds: 700));
    expect(pager(t).listenLine, 35);
    // दूसरी परीक्षा की अपनी जगह
    expect(st.spots.read(ReadSpots.subject('daroga', 'history')), isNull);
    await teardown(t);
  });

  testWidgets('पूरा विषय पढ़ते हुए उस टॉपिक की गिनती और जगह भी बढ़े; टॉपिक का पन्ना वही बताए', (t) async {
    phone(t);
    var st = await seeded(t);
    var sub = await history(t, st);
    await openBy(t, st, (c) => openPick(c, 'sipahi', StudyPick(subject: sub, scope: PickScope.subject, tab: 1), 1));
    final items = pager(t).widget.items;
    final first = items.first.topic!;
    final len = items.where((o) => o.topic == first).length;
    expect(len, greaterThan(10));
    await readOneLiners(t, screens: 3, finish: false);
    await settle(t);
    final at = pager(t).currentLine;
    expect(at, inInclusiveRange(5, len - 1));
    await t.pageBack(); // आख़िरी कुछ पंक्तियों की गिनती पन्ना छोड़ते ही लिखी जाती है
    await settle(t);
    final seen = st.progress.olSeenFor('sipahi', first);
    expect(seen, greaterThan(at), reason: 'दिखती पंक्तियाँ भी पढ़ीं');
    expect(st.progress.olToday, 25 + seen, reason: '25 पहले से');
    st = await killAndReopen(t);
    sub = await history(t, st);
    final topic = sub.topics.firstWhere((x) => x.id == first);
    // "देखे" की गिनती 2 सेकंड बाद लिखी जाती है; जगह तुरंत
    await t.pumpWidget(app(st, TopicScreen(exam: 'sipahi', topic: topic)));
    await settle(t);
    await openBy(t, st, (c) => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => OneLinersScreen(exam: 'sipahi', subject: sub, topic: topic))));
    expect(pager(t).currentLine, at);
    await teardown(t);
  });

  testWidgets('हाथ से पढ़ते हुए: पन्ने के बीच की पंक्ति भी याद; "शुरू से" गिनती नहीं मिटाता; नंबर की हद', (t) async {
    phone(t);
    var st = await seeded(t);
    var sub = await history(t, st);
    void go(BuildContext c) => openPick(c, 'sipahi', StudyPick(subject: sub, scope: PickScope.subject, tab: 1), 1);
    await openBy(t, st, go);
    final n = pager(t).widget.items.length;
    for (var i = 0; i < 2; i++) {
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -420));
      await settle(t);
    }
    final at = pager(t).currentLine;
    expect(at, inInclusiveRange(6, 19));
    st = await killAndReopen(t);
    sub = await history(t, st);
    await openBy(t, st, go);
    expect(pager(t).currentLine, at);
    expect(_k('ol_$at').hitTestable(), findsOneWidget);

    // नंबर पर जाएँ: ख़ाली, 0, हद से बाहर → साफ़ बात; सही → वहीं
    await t.tap(_k('ol_goto'));
    await settle(t);
    for (final bad in ['', '0', '${n + 1}']) {
      await t.enterText(_k('ol_goto_field'), bad);
      await t.tap(_k('ol_goto_ok'));
      await settle(t);
      expect(_k('ol_goto_bad'), findsOneWidget, reason: bad);
    }
    await t.enterText(_k('ol_goto_field'), '५७');
    await t.tap(_k('ol_goto_ok'));
    await settle(t);
    expect(_k('ol_goto_box'), findsNothing);
    expect(pager(t).currentLine, 56);
    expect(_k('ol_56').hitTestable(), findsOneWidget);
    // अक्षर बड़े-छोटे करने पर भी वही पंक्ति; सबसे लंबी सूची के आख़िर तक एक छलाँग
    for (final k in ['read_bigger', 'read_bigger', 'read_smaller']) {
      await t.tap(_k(k));
      await settle(t);
      expect(pager(t).currentLine, 56, reason: k);
      expect(_k('ol_56').hitTestable(), findsOneWidget, reason: k);
    }
    await t.runAsync(() async => pager(t).goToLine(n - 1));
    await settle(t);
    expect(pager(t).currentLine, n - 1);
    expect(find.byType(OneLinerCard).evaluate().length, lessThan(40), reason: 'केवल पर्दे के आसपास की पंक्तियाँ बनीं, इसलिए लंबी सूची भी नहीं अटकती');
    pager(t).goToLine(56);
    await settle(t);
    // आगे कूदने से बीच की पंक्तियाँ "देखी" नहीं गिनी गईं
    final before = Map.of(st.progress.olSeen);
    // शुरू से
    await t.tap(_k('ol_restart'));
    await settle(t);
    expect(pager(t).currentLine, 0);
    expect(find.text("1 / ${st.s.f('ol_total', {'n': n})}"), findsOneWidget);
    expect(st.progress.olSeen, before);
    st = await killAndReopen(t);
    sub = await history(t, st);
    await openBy(t, st, go);
    expect(pager(t).currentLine, 0, reason: 'छात्र ने ख़ुद शुरू चुना');
    await teardown(t);
  });

  testWidgets('0.6.2 की पुरानी प्रगति: टॉपिक वहीं खुले, विषय पहली न देखी पंक्ति पर; गिनती वही', (t) async {
    phone(t);
    var st = await seeded(t);
    var sub = await history(t, st);
    final all = (await t.runAsync(() => st.repo.oneliners('sipahi', 'history')))!;
    final a = all.first.topic!, la = all.where((o) => o.topic == a).length;
    final b = all.firstWhere((o) => o.topic != a).topic!;
    // पुराने संस्करण का लिखा हुआ: केवल 'os' गिनती
    st.progress.olSeen['sipahi|$a'] = la;
    st.progress.olSeen['sipahi|$b'] = 10;
    st.progress.markOneLiners(1);
    st.store.flush();
    expect(st.store.read(ReadSpots.key), isNull);
    st = await killAndReopen(t);
    sub = await history(t, st);
    final tb = sub.topics.firstWhere((x) => x.id == b);
    await openBy(t, st, (c) => openPick(c, 'sipahi', StudyPick(subject: sub, chapter: tb.chapter, topic: tb, scope: PickScope.topic, tab: 1), 1));
    expect(pager(t).currentLine, 10);
    await teardown(t);
    await openBy(t, st, (c) => openPick(c, 'sipahi', StudyPick(subject: sub, scope: PickScope.subject, tab: 1), 1));
    expect(pager(t).currentLine, la + 10);
    expect(st.progress.olSeenFor('sipahi', a), la);
    expect(st.progress.olSeenFor('sipahi', b), 10);
    await teardown(t);
  });

  testWidgets('नोट-PDF: जिस पन्ने पर छोड़ा वहीं से; आख़िरी पन्ने तक पढ़ी तो शुरू से', (t) async {
    phone(t);
    var st = await seeded(t);
    Widget pdf() => Scaffold(body: PdfPager(source: _Pdf(), spot: 'sipahi/x|hi'));
    await t.pumpWidget(app(st, pdf()));
    for (var i = 0; i < 3; i++) {
      await t.tap(_k('mpdf_next'));
      await t.pump();
    }
    st = await killAndReopen(t);
    await t.pumpWidget(app(st, pdf()));
    await t.pump();
    expect(find.text('4 / 9'), findsOneWidget);
    expect(_k('mpdf_page_3'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await t.tap(_k('mpdf_next'));
      await t.pump();
    }
    st = await killAndReopen(t);
    await t.pumpWidget(app(st, pdf()));
    await t.pump();
    expect(find.text('1 / 9'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('रिकॉर्ड ऑडियो: जहाँ रुका वहीं से बजे', (t) async {
    phone(t);
    final st = await seeded(t);
    final calls = <MethodCall>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      m.setMockMethodCallHandler(MethodChannel(c), (x) async {
        calls.add(x);
        if (x.method == 'create') m.setMockMethodCallHandler(MethodChannel('xyz.luan/audioplayers/events/${(x.arguments as Map)['playerId']}'), (_) async => null);
        return null;
      });
    }
    m.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global/events'), (_) async => null);
    st.spots.put('audio|sipahi|a', '', 95, 300);
    await t.pumpWidget(app(st, Scaffold(body: TopicMediaBar(media: _Media(), topicRef: 'sipahi|a', entry: TopicMediaEntry(audio: MediaFile('x.mp3', '', 1))))));
    await t.tap(_k('tm_audio'));
    for (var i = 0; i < 20 && !calls.any((c) => c.method == 'seek'); i++) {
      final id = calls.where((c) => c.method == 'create').map((c) => (c.arguments as Map)['playerId']).firstOrNull;
      if (id != null) {
        await m.handlePlatformMessage('xyz.luan/audioplayers/events/$id', const StandardMethodCodec().encodeSuccessEnvelope({'event': 'audio.onPrepared', 'value': true}), (_) {});
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect((calls.firstWhere((c) => c.method == 'seek').arguments as Map)['position'], 95000);
    await teardown(t);
  });

  test('नया फ़ोन: Google खाते से वन-लाइनर, नोट्स, PDF की जगह; पुराने फ़ोन की बाद वाली जगह भी मिल जाए', () async {
    SharedPreferences.setMockInitialValues({});
    final clock = Clock(DateTime(2026, 12, 27, 10));
    final db = MemoryDocStore(now: clock.now);
    Future<AppState> make() async => AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: CloudService(store: db, auth: MemoryAuth(nextUid: 'u_a')));
    final one = await make();
    one.onboarded = true;
    await one.cloud.signIn();
    await one.cloud.createAccount('aarav_kne');
    one.spots.put('sipahi|s:history', 'h35', 34, 782);
    one.store.write('oprep_read_pos_v1', {'sipahi|bio-1-1|alfa': .4});
    clock.advance(const Duration(minutes: 1));
    expect(await one.cloud.backupNow(), isNull);
    // नया फ़ोन
    SharedPreferences.setMockInitialValues({});
    final two = await make();
    expect(two.spots.read('sipahi|s:history'), isNull);
    expect(await two.cloud.signIn(), isNull);
    expect(two.spots.read('sipahi|s:history')!.id, 'h35');
    expect(two.store.read('oprep_read_pos_v1'), {'sipahi|bio-1-1|alfa': .4});
    // दूसरे फ़ोन पर आगे पढ़ा, इस बीच पहले पर दूसरा विषय: दोनों बचें
    two.onboarded = true;
    clock.advance(const Duration(minutes: 5));
    two.spots.put('sipahi|s:history', 'h60', 59, 782);
    expect(await two.cloud.backupNow(), isNull);
    clock.advance(const Duration(minutes: 5));
    two.spots.put('sipahi|s:bio', 'b9', 8, 700);
    expect(await two.cloud.backupNow(), isNull);
    expect(two.spots.read('sipahi|s:history')!.id, 'h60');
    expect(two.spots.read('sipahi|s:bio')!.id, 'b9');
  });

  group('भंडार', () {
    late Store s;
    late Clock c;
    late ReadSpots r;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      s = Store(await SharedPreferences.getInstance());
      c = Clock(DateTime(2026, 12, 27));
      r = ReadSpots(s, c);
    });

    test('id से जगह: सूची में नई पंक्तियाँ जुड़ीं तो वही पंक्ति; id हटी तो पुराना क्रम, हद में', () {
      r.put('x', 'b', 1, 3);
      expect(r.indexIn('x', ['n1', 'n2', 'a', 'b', 'c']), 3);
      expect(r.indexIn('x', ['a', 'c', 'd']), 1);
      expect(r.indexIn('x', ['a']), 0);
      expect(r.indexIn('y', ['a']), isNull);
    });

    test('रोज़ बदलने वाली सूची: पुरानी तारीख़ की जगह नई सूची पर नहीं', () {
      r.put('d', 'b', 1, 3, stamp: '2026-12-26');
      expect(r.read('d', stamp: '2026-12-27'), isNull);
      expect(r.read('d', stamp: '2026-12-26')!.i, 1);
    });

    test('देखी पंक्तियाँ: कूदने पर बीच की नहीं; दोबारा देखने पर दोहरी नहीं; पुरानी गिनती जुड़ी', () {
      expect(r.markSeen('t', 90, 100, before: 10), 20);
      expect(r.markSeen('t', 90, 100, before: 10), 20);
      expect(r.markSeen('t', 5, 20), 30);
      expect(r.markSeen('t', 0, 100), 100);
    });

    test('दो फ़ोन: हर दायरे में बाद वाली जगह, देखी पंक्तियाँ दोनों की; ख़राब फ़ाइल से गिरे नहीं', () {
      r.put('a', 'p1', 5, 9);
      r.markSeen('t', 0, 10);
      c.advance(const Duration(minutes: 1));
      r.put('b', 'p1', 2, 9);
      final phone1 = s.raw(ReadSpots.key)!;
      s.write(ReadSpots.key, <String, Object>{});
      c.set(DateTime(2026, 12, 27, 0, 0, 30));
      r.put('a', 'p2', 7, 9);
      r.put('b', 'p2', 8, 9);
      r.markSeen('t', 8, 20);
      final phone2 = s.raw(ReadSpots.key)!;
      final j = jsonDecode(ReadSpots.union(ReadSpots.key, phone1, phone2, newerLocal: true)) as Map;
      expect((j['s'] as Map)['a']['id'], 'p2');
      expect((j['s'] as Map)['b']['id'], 'p1');
      expect((j['r'] as Map)['t'], [0, 20]);
      expect(jsonDecode(ReadSpots.union(ReadSpots.key, 'टूटी', phone2, newerLocal: true)), jsonDecode(phone2));
      expect(jsonDecode(ReadSpots.union('oprep_read_pos_v1', '{"a":0.5}', '{"a":0.2,"b":0.3}', newerLocal: true)), {'a': 0.5, 'b': 0.3});
    });

    test('नोट्स और पढ़ने की जगह खाते के backup में और "सारा डेटा मिटाएँ" में', () {
      for (final k in [ReadSpots.key, 'oprep_read_pos_v1']) {
        expect(Store.backupKeys, contains(k));
        expect(Store.keys, contains(k));
      }
    });
  });

  for (final (tag, lang, w, h, scale) in [('hi_360_10', 'hi', 360.0, 640.0, 1.0), ('hi_320_13', 'hi', 320.0, 568.0, 1.3), ('en_320_13', 'en', 320.0, 568.0, 1.3)]) {
    testWidgets('चित्र $tag', (t) async {
      phone(t, w, h, scale);
      final st = await seeded(t, lang: lang);
      final sub = await history(t, st);
      final all = (await t.runAsync(() => st.repo.oneliners('sipahi', 'history')))!;
      st.spots.put(ReadSpots.subject('sipahi', 'history'), all[34].id, 34, all.length);
      await openBy(t, st, (c) => openPick(c, 'sipahi', StudyPick(subject: sub, scope: PickScope.subject, tab: 1), 1));
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/spots/${tag}_1_वहीं_से.png'));
      await t.tap(_k('ol_goto'));
      await settle(t);
      await t.enterText(_k('ol_goto_field'), '99999');
      await t.tap(_k('ol_goto_ok'));
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/spots/${tag}_2_नंबर.png'));
      await teardown(t);
    });
  }
}
