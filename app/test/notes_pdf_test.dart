// स्टडी नोट्स की PDF: सूची, उतारना + जाँच, बिना इंटरनेट, नोट के पन्ने का बटन, ऐप के अंदर वाला पाठक (निदेशक, 25 दिसं)।
//   flutter test test/notes_pdf_test.dart            (SHOTS=/tmp/x हो तो तस्वीरें; NPDF_PNG=<पन्ने की PNG> असली पन्ने के लिए)
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/secure_screen.dart';
import 'package:oprep/master/master_repo.dart';
import 'package:oprep/pdf/notes_pdf_repo.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/notes_pdf.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'papergen/mock_list_test.dart' show pumpN, shot, until;
import 'screens_test.dart' show app, seeded, teardown;
import 'ui_v031_test.dart' show phone;

class _Bundle extends CachingAssetBundle {
  _Bundle(this.index);
  final Object index;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(utf8.encode(jsonEncode(index)));
}

class _Net implements MasterFetcher {
  _Net(this.files);

  /// पते का हिस्सा → सामग्री
  final Map<String, Object> files;
  final got = <String>[];
  @override
  Future<Uint8List> get(Uri url) async {
    got.add('$url');
    for (final e in files.entries) {
      if ('$url'.contains(e.key)) return e.value is Uint8List ? e.value as Uint8List : utf8.encode(jsonEncode(e.value));
    }
    throw const SocketException('बंद');
  }
}

final pdfHi = Uint8List.fromList(utf8.encode('%PDF-hi')), pdfEn = Uint8List.fromList(utf8.encode('%PDF-en'));
String sha(Uint8List b) => crypto.sha256.convert(b).toString();
Map<String, Object> entry(String id, Uint8List b, {String? path}) => {'d': id, 'p': ?path, 's': sha(b), 'n': 812345};
Map<String, Object> index(int v, Map<String, Object> f) => {'v': v, 'files': f};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  final secure = <String>[], native = <String>[];
  late Uint8List png;
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(SecureScreen.channel, (call) async {
      secure.add(call.method);
      return true;
    });
    m.setMockMethodCallHandler(const MethodChannel('oprep/pdf'), (call) async {
      native.add(call.method);
      return switch (call.method) { 'open' => {'id': 7, 'count': 3}, 'render' => png, _ => null };
    });
    await fonts();
    final real = Platform.environment['NPDF_PNG'];
    if (real != null) {
      png = File(real).readAsBytesSync();
    } else {
      final r = ui.PictureRecorder();
      Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 120, 214), Paint()..color = const Color(0xFFFFFFFF));
      final im = await r.endRecording().toImage(120, 214);
      png = (await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    }
  });
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('npdf');
    secure.clear();
    native.clear();
  });
  tearDown(() => tmp.delete(recursive: true));

  NotesPdfRepo repo(Object bundled, _Net net) => NotesPdfRepo(bundle: _Bundle(bundled), fetcher: net, dir: tmp);

  test('सूची: APK वाली, फिर इंटरनेट की नई; पुराना संस्करण नहीं लिया जाता; भाषा न हो तो हिंदी', () async {
    final net = _Net({'notes_pdf/index.json': index(3, {'sipahi/a': {'hi': entry('X', pdfHi)}, 'sipahi/b': {'hi': entry('Y', pdfHi), 'en': entry('Z', pdfEn)}})});
    final r = repo(index(2, {'sipahi/a': {'hi': entry('X', pdfHi)}}), net);
    expect((await r.find('sipahi/a', 'en'))?.lang, 'hi');
    await r.refresh();
    expect((await r.find('sipahi/b', 'en'))?.file.drive, 'Z');
    expect(await r.find('sipahi/none', 'hi'), isNull);
    // अगली बार बिना इंटरनेट: रखी हुई नई सूची
    final off = repo(index(2, {}), _Net({}));
    expect((await off.find('sipahi/b', 'hi'))?.file.drive, 'Y');
    // Hosting पर पुरानी सूची: नहीं लेते
    final old = repo(index(9, {'sipahi/a': {'hi': entry('NEW', pdfHi)}}), _Net({'index.json': index(1, {})}));
    expect((await old.find('sipahi/a', 'hi'))?.file.drive, 'NEW');
    expect(await old.refresh(), isFalse);
    expect((await old.find('sipahi/a', 'hi'))?.file.drive, 'NEW');
  });

  test('उतारना: sha256 जाँच, Drive न दे तो दूसरा पता, दूसरी बार बिना इंटरनेट, पुरानी PDF हटती है', () async {
    final idx = index(1, {'sipahi/a': {'hi': entry('GOOD', pdfHi, path: 'x/a.pdf')}});
    final net = _Net({'id=GOOD': Uint8List.fromList(utf8.encode('<html>सीमा</html>')), 'x/a.pdf': pdfHi});
    final r = repo(idx, net);
    final hit = (await r.find('sipahi/a', 'hi'))!;
    File('${tmp.path}/sipahi_a.hi.000000000000.pdf').writeAsStringSync('पुरानी');
    final f = await r.load('sipahi/a', 'hi', hit.file);
    expect(f.readAsBytesSync(), pdfHi);
    expect(net.got.where((u) => u.contains('drive.usercontent.google.com')), hasLength(1));
    expect(tmp.listSync().where((e) => e.path.endsWith('.pdf')), hasLength(1));
    expect((await repo(idx, _Net({})).load('sipahi/a', 'hi', hit.file)).path, f.path);
    // ग़लत सामग्री कभी नहीं रखी जाती
    final bad = NotesPdfFile(drive: 'BAD', path: null, sha256: sha(pdfEn), bytes: 1);
    await expectLater(repo(idx, _Net({'id=BAD': pdfHi})).load('sipahi/b', 'hi', bad), throwsStateError);
    expect(tmp.listSync().where((e) => e.path.contains('sipahi_b')), isEmpty);
  });

  test('कुंजियाँ: NCERT और ALFA मास्टर नोट', () {
    expect(NotesPdfRepo.ncertKey('ncert-PHY-MEC-01'), 'ncert/PHY-MEC-01');
    expect(NotesPdfRepo.masterKey('ncert', 'ncert-BIO-CEL-01'), 'ncert/BIO-CEL-01');
    expect(NotesPdfRepo.masterKey('alfa', 'alfa-sipahi-history-1-1'), 'sipahi/history-1-1');
    expect(NotesPdfRepo.masterKey('alfa', 'alfa-xyz-1'), isNull);
  });

  test('APK की सूची का ढाँचा सही', () {
    final j = jsonDecode(File('assets/notes_pdf/index.json').readAsStringSync()) as Map;
    final f = j['files'] as Map;
    final shas = <String, String>{}; // साझा नोट वाले टॉपिक एक ही फ़ाइल पर जाते हैं, पर फ़ाइल और sha हमेशा एक जोड़ी
    for (final e in f.entries) {
      expect('${e.key}', matches(RegExp(r'^(sipahi|daroga|ntpc|sscgd|agniveer|bssc|ssc_chsl|ssc_cgl|capf|rpf|alp|rrb_groupd|ntpc_cbt2|ssc_mts|ssc_cpo|bpsc|bpsc_ldc|bpsc_aedo|bihar_civil_court|nda|cds|upsc_prelims|vidhan_parishad|patna_high_court|bihar_fireman_homeguard|bssc_office_attendant|bssc_field_assistant|bssc_ldc_welfare|ssc_matric|ssc_steno|ncert|analysis/(sipahi|daroga|ntpc|sscgd|agniveer|bssc|ssc_chsl|ssc_cgl|capf|rpf|alp|rrb_groupd|ntpc_cbt2|ssc_mts|ssc_cpo|bpsc|bpsc_ldc|bpsc_aedo|bihar_civil_court))/[A-Za-z0-9_-]+$')));
      final m = e.value as Map;
      expect(m.containsKey('hi') || m.containsKey('en'), isTrue);
      for (final x in m.values) {
        final p = NotesPdfFile.of(x);
        expect(p, isNotNull, reason: '${e.key}');
        expect(p!.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        if (p.drive != null) expect(shas.putIfAbsent(p.drive!, () => p.sha256), p.sha256, reason: 'एक फ़ाइल, दो sha: ${e.key}');
      }
    }
  });

  for (final (w, lang) in [(320.0, 'hi'), (360.0, 'hi'), (360.0, 'en')]) {
    testWidgets('नोट → PDF बटन → ऐप के अंदर पन्ने; भेजने का रास्ता नहीं; स्क्रीनशॉट बंद: ${w.round()} $lang', (t) async {
      phone(t, w: w, h: 700);
      final st = await seeded(t, lang: lang);
      final net = _Net({'id=HI': pdfHi, 'id=EN': pdfEn});
      NotesPdfRepo.instance = repo(index(1, {'sipahi/history-1-1': {'hi': entry('HI', pdfHi), 'en': entry('EN', pdfEn)}}), net);
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      final btn = find.byKey(const ValueKey('note_pdf_btn'));
      await until(t, () => btn.evaluate().isNotEmpty);
      await pumpN(t, 6);
      expect(t.takeException(), isNull);
      expect(btn.hitTestable(), findsOneWidget);
      expect(t.getSize(btn).height, greaterThanOrEqualTo(44));
      expect(t.getRect(btn).right, lessThanOrEqualTo(w));
      expect(find.byKey(const ValueKey('note_src_full')).hitTestable(), findsOneWidget);
      await shot(t, 'note_${w.round()}_$lang');
      await t.tap(btn);
      await until(t, () => find.byKey(const ValueKey('mpdf_page_0')).evaluate().isNotEmpty);
      await pumpN(t, 12);
      expect(t.takeException(), isNull);
      expect(net.got.where((u) => u.contains('id=')).single, contains(lang == 'en' ? 'id=EN' : 'id=HI'));
      expect(native, containsAllInOrder(['open', 'render']));
      expect(secure, contains('on'));
      for (final ic in [Icons.share, Icons.share_rounded, Icons.download_rounded, Icons.print_rounded, Icons.save_alt_rounded]) {
        expect(find.byIcon(ic), findsNothing);
      }
      await shot(t, 'pdf_${w.round()}_$lang');
      await t.tap(find.byKey(const ValueKey('mpdf_next')));
      await pumpN(t, 10);
      expect(find.byKey(const ValueKey('mpdf_page_1')), findsOneWidget);
      await teardown(t);
      await pumpN(t, 2);
      expect(native, contains('close'));
    });
  }

  testWidgets('PDF न हो तो बटन नहीं; इंटरनेट न हो तो साफ़ संदेश और दोबारा कोशिश', (t) async {
    phone(t);
    final st = await seeded(t);
    NotesPdfRepo.instance = repo(index(1, {}), _Net({}));
    final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
    await pumpN(t, 15);
    expect(find.byKey(const ValueKey('note_pdf_btn')), findsNothing);
    final net = _Net({});
    final r = repo(index(1, {'sipahi/a': {'hi': entry('HI', pdfHi)}}), net);
    await t.pumpWidget(app(st, NotesPdfScreen(pdf: (key: 'sipahi/a', title: 'नोट'), lang: 'hi', repo: r)));
    final retry = find.byKey(const ValueKey('npdf_retry'));
    await until(t, () => retry.evaluate().isNotEmpty);
    expect(find.text(st.s.t('npdf_fail')), findsOneWidget);
    await shot(t, 'offline');
    net.files['id=HI'] = pdfHi;
    await t.tap(retry);
    await until(t, () => find.byKey(const ValueKey('mpdf_page_0')).evaluate().isNotEmpty);
    expect(t.takeException(), isNull);
    await teardown(t);
  });

  testWidgets('कई NCERT नोट: पहले नाम चुनना', (t) async {
    phone(t);
    final st = await seeded(t);
    final r = repo(index(1, {'ncert/A': {'hi': entry('A', pdfHi)}, 'ncert/B': {'hi': entry('B', pdfEn)}}), _Net({'id=B': pdfEn}));
    await t.pumpWidget(app(st, Scaffold(body: Center(child: NotesPdfButton(repo: r, pdfs: const [(key: 'ncert/A', title: 'पहला'), (key: 'ncert/B', title: 'दूसरा'), (key: 'ncert/C', title: 'बिना PDF')])))));
    await until(t, () => find.byKey(const ValueKey('note_pdf_btn')).evaluate().isNotEmpty);
    await t.tap(find.byKey(const ValueKey('note_pdf_btn')));
    await pumpN(t, 8);
    expect(find.text('बिना PDF'), findsNothing);
    await t.tap(find.text('दूसरा'));
    await until(t, () => find.byKey(const ValueKey('mpdf_page_0')).evaluate().isNotEmpty);
    expect(t.takeException(), isNull);
    await teardown(t);
  });
}
