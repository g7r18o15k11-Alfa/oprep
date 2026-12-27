// नोट PDF या टेक्स्ट (निदेशक, 27 दिसं 2026): पहली बार दो बड़े बटन, चुनाव याद, ऊपर से बदलना, बिना इंटरनेट टेक्स्ट, PDF से भी "नोट पूरा"।
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/secure_screen.dart';
import 'package:oprep/master/master_repo.dart';
import 'package:oprep/pdf/notes_pdf_repo.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/notes_pdf.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep/widgets/note_view.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'papergen/mock_list_test.dart' show pumpN, until;
import 'screens_test.dart' show app, seeded, settle, teardown;

class _Bundle extends CachingAssetBundle {
  _Bundle(this.index);
  final Object index;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(utf8.encode(jsonEncode(index)));
}

class _Net implements MasterFetcher {
  bool on = true;
  @override
  Future<Uint8List> get(Uri url) async {
    if (on && '$url'.contains('id=')) return pdf;
    throw const SocketException('बंद');
  }
}

final pdf = Uint8List.fromList(utf8.encode('%PDF-hi'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  final net = _Net();
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(SecureScreen.channel, (call) async => true);
    final r = ui.PictureRecorder();
    Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 120, 214), Paint()..color = const Color(0xFFFFFFFF));
    final png = (await (await r.endRecording().toImage(120, 214)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    m.setMockMethodCallHandler(const MethodChannel('oprep/pdf'), (call) async => switch (call.method) { 'open' => {'id': 7, 'count': 2}, 'render' => png, _ => null });
    await fonts();
  });
  setUp(() async {
    net.on = true;
    tmp = await Directory.systemTemp.createTemp('nv');
    final e = {'hi': {'d': 'X', 's': crypto.sha256.convert(pdf).toString(), 'n': 812345}};
    NotesPdfRepo.instance = NotesPdfRepo(bundle: _Bundle({'v': 1, 'files': {'sipahi/history-1-1': e}}), fetcher: net, dir: tmp);
  });
  tearDown(() => tmp.delete(recursive: true));

  void phone(WidgetTester t, {double w = 360, double h = 740, double font = 1, bool still = true}) {
    t.view.physicalSize = Size(w * 2, h * 2);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = font;
    t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
  }

  Future<void> shot(WidgetTester t, String n) async {
    expect(t.takeException(), isNull, reason: n);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/$n.png'));
  }

  Future<void> open(WidgetTester t, AppState st, String topic) async {
    await t.pumpWidget(app(st, const Scaffold(body: Center(child: Text('पीछे')))));
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => NotesScreen(exam: 'sipahi', topic: st.repo.manifestIfLoaded('sipahi')!.topicById[topic]!)));
    await pumpN(t, 8);
  }

  final page0 = find.byKey(const ValueKey('mpdf_page_0'));
  bool has(Finder f) => f.evaluate().isNotEmpty;

  testWidgets('पहली बार पूछे → PDF; अगली बार सीधे PDF; वापस = बाहर; "टेक्स्ट" याद रहे', (t) async {
    phone(t);
    final st = await seeded(t);
    final pref = NoteViewPref(st.store);
    st.store.write(NoteViewPref.key, {});
    await open(t, st, 'history-1-1');
    await until(t, () => has(find.byKey(const ValueKey('nv_choice'))));
    await pumpN(t, 8);
    await shot(t, 'note_choice');
    await t.tap(find.byKey(const ValueKey('nv_pdf')));
    await until(t, () => has(page0));
    await pumpN(t, 8);
    expect(pref.value, 'pdf');
    await shot(t, 'note_pdf');
    await t.binding.handlePopRoute();
    await pumpN(t, 8);
    expect(find.text('पीछे').hitTestable(), findsOneWidget, reason: 'एक बार वापस = नोट से बाहर');
    await open(t, st, 'history-1-1');
    await until(t, () => has(page0));
    expect(find.byKey(const ValueKey('nv_choice')), findsNothing);
    await t.tap(find.byKey(const ValueKey('npdf_to_text')));
    await pumpN(t, 10);
    expect(pref.value, 'text');
    expect(find.byKey(const ValueKey('note_pdf_btn')), findsOneWidget);
    await open(t, st, 'history-1-1');
    await pumpN(t, 10);
    expect(page0, findsNothing);
    expect(find.byKey(const ValueKey('nv_choice')), findsNothing);
    await teardown(t);
  });

  testWidgets('PDF में आख़िरी पन्ना + सच का समय = नोट पूरा; जल्दी पलटने से नहीं', (t) async {
    phone(t);
    final st = await seeded(t);
    st.store.write(NoteViewPref.key, {'v': 'pdf'});
    final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
    st.progress.readByDay.clear();
    await open(t, st, 'history-1-1');
    await until(t, () => has(page0));
    await t.tap(find.byKey(const ValueKey('mpdf_next')));
    await pumpN(t, 5);
    expect(st.progress.readOn(st.today), isNot(contains('sipahi|${tp.id}')));
    for (var i = 0; i < 130 && !st.progress.readOn(st.today).contains('sipahi|${tp.id}'); i++) {
      st.clock.advance(const Duration(seconds: 1));
      if (i % 20 == 0) await t.tapAt(const Offset(180, 400));
      await t.pump(const Duration(seconds: 1));
    }
    expect(st.progress.readOn(st.today), contains('sipahi|${tp.id}'));
    expect(st.progress.studiedTopics('sipahi', st.progress.week), contains(tp.id), reason: 'साप्ताहिक टेस्ट में भी गिना');
    await pumpN(t, 8);
    expect(find.byKey(const ValueKey('rw_topic_read')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('PDF चुनी, पर इंटरनेट नहीं / PDF नहीं: वही नोट टेक्स्ट में, सूचना के साथ; पसंद PDF ही', (t) async {
    phone(t);
    final st = await seeded(t);
    st.store.write(NoteViewPref.key, {'v': 'pdf'});
    net.on = false;
    await open(t, st, 'history-1-1');
    await until(t, () => has(find.text(st.s.t('nv_fail'))));
    await pumpN(t, 8);
    expect(find.byType(NotesPdfScreen), findsNothing);
    expect(find.byKey(const ValueKey('notes_body_alfa')), findsOneWidget);
    await shot(t, 'note_fallback');
    await open(t, st, 'history-1-2');
    await until(t, () => has(find.text(st.s.t('nv_no_pdf'))));
    expect(NoteViewPref(st.store).value, 'pdf');
    await teardown(t);
  });

  testWidgets('हाथ और चमक: टेक्स्ट वालों को, 3 बार हिलकर रुके; PDF एक बार खुली तो कभी नहीं', (t) async {
    phone(t, still: false);
    final st = await seeded(t);
    st.store.write(NoteViewPref.key, {'v': 'text'});
    await open(t, st, 'history-1-1');
    await until(t, () => has(find.byKey(const ValueKey('note_pdf_btn'))));
    expect(find.byKey(const ValueKey('pdf_hand')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'note_hand');
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(find.byKey(const ValueKey('pdf_hand')), findsNothing);
    NoteViewPref(st.store).opened();
    await open(t, st, 'history-1-1');
    await until(t, () => has(find.byKey(const ValueKey('note_pdf_btn'))));
    expect(find.byKey(const ValueKey('pdf_hand')), findsNothing);
    await teardown(t);
  });

  for (final (w, font, lang) in [(320.0, 1.3, 'hi'), (320.0, 1.3, 'en')]) {
    testWidgets('छोटा फ़ोन, बड़े अक्षर $lang', (t) async {
      phone(t, w: w, h: 568, font: font);
      final st = await seeded(t, lang: lang);
      st.store.write(NoteViewPref.key, {});
      await open(t, st, 'history-1-1');
      await until(t, () => has(find.byKey(const ValueKey('nv_choice'))));
      await settle(t);
      await shot(t, 'note_choice_320_$lang');
      await t.tap(find.byKey(const ValueKey('nv_pdf')));
      await until(t, () => has(page0));
      await pumpN(t, 6);
      await shot(t, 'note_pdf_320_$lang');
      await teardown(t);
    });
  }

  test('रखी PDF की सीमा: सबसे पुरानी पढ़ी पहले हटे', () async {
    final was = NotesPdfRepo.maxBytes;
    addTearDown(() => NotesPdfRepo.maxBytes = was);
    NotesPdfRepo.maxBytes = 25;
    for (final (n, d) in [('a.hi.1', 3), ('b.hi.1', 1)]) {
      final f = File('${tmp.path}/$n.pdf')..writeAsStringSync('x' * 10);
      f.setLastModifiedSync(DateTime.now().subtract(Duration(days: d)));
    }
    final r = NotesPdfRepo.instance;
    await r.load('sipahi/history-1-1', 'hi', (await r.find('sipahi/history-1-1', 'hi'))!.file);
    expect(File('${tmp.path}/a.hi.1.pdf').existsSync(), isFalse);
    expect(File('${tmp.path}/b.hi.1.pdf').existsSync(), isTrue);
  });
}
