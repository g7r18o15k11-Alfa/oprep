// v0.4.0 मास्टर बैंक (tools/master_pack): loader (APK starter → फ़ोन → इंटरनेट, sha256 जाँच), परीक्षा-रजिस्टर (अग्निवीर समेत),
// सिपाही सिर्फ़ हिंदी, अपनी परीक्षा के PYQ पहले + "दूसरी परीक्षा से", और विषय › अध्याय › टॉपिक › उप-टॉपिक स्क्रीनें।
import 'dart:convert';
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/master/master_repo.dart';
import 'package:oprep/master/master_screens.dart';
import 'package:oprep/core/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show app, settle, teardown, testNow;

/// नकली इंटरनेट: out_packs/ से फ़ाइलें (या कुछ नहीं)
class FakeFetcher implements MasterFetcher {
  FakeFetcher(this.files, {this.catalog});
  final Map<String, Uint8List> files; // "<v>/<path>" → bytes
  final Uint8List? catalog;
  final List<String> calls = [];
  @override
  Future<Uint8List> get(Uri url) async {
    final p = url.path.replaceFirst('/master/', '');
    calls.add(p);
    if (p == 'catalog.json' && catalog != null) return catalog!;
    final b = files[p];
    if (b == null) throw const HttpException('404');
    return b;
  }
}

MasterRepo repo({MasterFetcher? fetcher, Directory? dir}) => MasterRepo(
      decoder: syncDecoder,
      fetcher: fetcher ?? FakeFetcher(const {}),
      cacheDir: dir,
      useDisk: dir != null,
    );

Future<AppState> seededMaster(WidgetTester t, {String lang = 'hi'}) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400),
      clock: Clock(testNow),
      master: repo(),
    );
    st.lang = lang;
    st.onboarded = true;
    st.profile = Profile()
      ..name = 'आरव'
      ..exams = ['sipahi']
      ..createdAt = '2026-11-28';
    st.currentExam = 'sipahi';
    await st.master.init();
    await st.master.registry();
    await st.master.tree();
  });
  return st;
}

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

Future<void> _until(WidgetTester t, Finder f) async {
  for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  group('loader और डेटा', () {
    test('starter: catalog, रजिस्टर (27 परीक्षाएँ, अग्निवीर), पेड़, प्रोफ़ाइल', () async {
      final r = repo();
      await r.init();
      expect(r.catalog!.schema, 1);
      final reg = await r.registry();
      final ids = reg.exams.map((e) => e.id).toList();
      expect(ids.length, greaterThanOrEqualTo(25));
      for (final id in ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'ssc_cgl', 'ssc_chsl', 'ssc_mts', 'ssc_cpo', 'bssc', 'bpsc', 'uppsc',
        'up_si', 'up_constable', 'upsssc', 'nda', 'cds', 'upsc_cse', 'mppsc', 'rpsc', 'rrb_groupd']) {
        expect(ids, contains(id));
      }
      expect(reg.exam('sipahi')!.hindiOnly, isTrue);
      final agni = reg.exam('agniveer')!;
      expect(agni.subjects, containsAll(['PHY', 'CHE', 'BIO', 'MAT', 'REA']));
      expect(agni.subjects, isNot(contains('ENG')));
      expect('${agni.syllabus!['hi']}', contains('negative marking नहीं'));
      expect(agni.count('q'), greaterThan(1000));
      final tree = await r.tree();
      expect(tree.subByCode.length, greaterThan(1200));
      final p = await r.profile('sipahi');
      expect(p.langs, ['hi']);
      // कोई ख़ाली उप-टॉपिक "उपलब्ध" नहीं, हर कोड पेड़ में
      for (final e in p.nodes.entries) {
        expect(tree.subByCode.containsKey(e.key), isTrue);
        expect(e.value.q + e.value.facts, greaterThan(0));
      }
    });

    test('APK का टॉपिक: सिपाही में सिर्फ़ हिंदी, अपनी परीक्षा के PYQ पहले, उत्तर विकल्पों में', () async {
      final r = repo();
      final tree = await r.tree();
      final starter = (jsonDecode(await rootBundle.loadString('assets/master/starter.json')) as Map)['files'] as List;
      final topicPath = starter.firstWhere((p) => '$p'.startsWith('subjects/HIS/') || '$p'.startsWith('subjects/GEO/'));
      final t = tree.topicByCode.values.firstWhere((t) => t.file == topicPath);
      expect(await r.state(t.file!), FileState.bundled);
      final pack = await r.topic(t);
      expect(pack.questions, isNotEmpty);
      final sip = await r.profile('sipahi');
      final cgl = await r.profile('ssc_cgl');
      for (final s in t.subs) {
        final qs = pack.questionsFor(s.code, sip);
        expect(qs.every((q) => q.lang == 'hi'), isTrue);
        final ranks = [for (final q in qs) q.ownIn('sipahi') ? 0 : (q.isPyq ? 1 : 2)];
        expect([...ranks]..sort(), ranks, reason: s.code);
        if (sip.has(s.code)) expect(qs.length, sip.nodes[s.code]!.q);
        if (cgl.has(s.code)) expect(pack.questionsFor(s.code, cgl).length, cgl.nodes[s.code]!.q);
      }
      for (final q in pack.questions) {
        final x = q.toQuestion('sipahi', shiftWord: 'पाली', otherExam: 'दूसरी परीक्षा से');
        expect(x.answer, inInclusiveRange(0, x.options('hi').length - 1));
        if (q.isPyq && q.occ.isNotEmpty) {
          expect(x.pyqLabel, isNotNull);
          if (!q.ownIn('sipahi')) expect(x.pyqLabel, startsWith('दूसरी परीक्षा से'));
        }
      }
    });

    test('इंटरनेट से: sha256 जाँच, फ़ोन में सहेजना, दूसरी बार बिना इंटरनेट; ग़लत bytes कभी नहीं', () async {
      final tmp = await Directory.systemTemp.createTemp('master_test');
      addTearDown(() => tmp.delete(recursive: true));
      final probe = repo();
      await probe.init();
      final cat = probe.catalog!;
      final starter = ((jsonDecode(await rootBundle.loadString('assets/master/starter.json')) as Map)['files'] as List).map((e) => '$e').toSet();
      final path = cat.files.keys.firstWhere((p) => p.startsWith('subjects/') && !starter.contains(p));
      final good = File('/home/claude/oprep/out_packs/$path');
      if (!good.existsSync()) return markTestSkipped('out_packs नहीं');
      final bytes = Uint8List.fromList(good.readAsBytesSync());
      expect(crypto.sha256.convert(bytes).toString(), cat.files[path]!.sha256);

      final f = FakeFetcher({'${cat.version}/$path': bytes});
      final r = repo(fetcher: f, dir: tmp);
      expect(await r.state(path), FileState.remote);
      expect(await r.bytes(path), bytes);
      expect(await r.state(path), FileState.saved);
      final n = f.calls.length;
      final r2 = repo(fetcher: FakeFetcher(const {}), dir: tmp);
      expect(await r2.bytes(path), bytes); // बिना इंटरनेट, सहेजी प्रति
      expect(f.calls.length, n);

      // ग़लत bytes (sha बेमेल) — न लौटें, न सहेजें
      final tmp2 = await Directory.systemTemp.createTemp('master_test_bad');
      addTearDown(() => tmp2.delete(recursive: true));
      final bad = repo(fetcher: FakeFetcher({'${cat.version}/$path': Uint8List.fromList([1, 2, 3])}), dir: tmp2);
      await expectLater(bad.bytes(path), throwsA(isA<MasterUnavailable>()));
      expect(File('${tmp2.path}/files/$path').existsSync(), isFalse);
    });

    test('नया catalog: इंटरनेट से अपनाया और फ़ोन में सहेजा; टूटा catalog नहीं', () async {
      final tmp = await Directory.systemTemp.createTemp('master_cat');
      addTearDown(() => tmp.delete(recursive: true));
      final raw = jsonDecode(await rootBundle.loadString('assets/master/catalog.json')) as Map<String, dynamic>;
      final newer = Map<String, dynamic>.from(raw)..['v'] = 'mb12.2-test';
      final r = repo(fetcher: FakeFetcher(const {}, catalog: Uint8List.fromList(utf8.encode(jsonEncode(newer)))), dir: tmp);
      expect(await r.refreshCatalog(), isTrue);
      expect(r.catalog!.version, 'mb12.2-test');
      final r2 = repo(dir: tmp);
      await r2.init();
      expect(r2.catalog!.version, 'mb12.2-test');
      final broken = repo(fetcher: FakeFetcher(const {}, catalog: Uint8List.fromList(utf8.encode('{oops'))));
      expect(await broken.refreshCatalog(), isFalse);
      expect(broken.catalog!.version, raw['v']);
    });

  });

  group('स्क्रीनें', () {
    testWidgets('होम → परीक्षा चुनें (सारी, अग्निवीर) → विषय → टॉपिक → उप-टॉपिक', (t) async {
      t.view.physicalSize = const Size(360 * 3, 1600 * 3);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      final st = await seededMaster(t);
      await t.pumpWidget(app(st, const MasterHomeScreen()));
      for (var i = 0; i < 20 && find.byKey(const ValueKey('master_exam_card')).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.byKey(const ValueKey('master_exam_card')), findsOneWidget);
      expect(find.text(st.master.registryIfLoaded!.exam('sipahi')!.name('hi')), findsOneWidget);
      expect(find.text(const S('hi').t('mb_hindi_only')), findsWidgets);

      // परीक्षा चुनें: हर समूह की परीक्षाएँ, अग्निवीर भी
      await t.tap(find.byKey(const ValueKey('master_change_exam')));
      await settle(t);
      final reg = st.master.registryIfLoaded!;
      await t.scrollUntilVisible(find.byKey(const ValueKey('master_pick_agniveer')), 300);
      await t.tap(find.byKey(const ValueKey('master_pick_agniveer')));
      await settle(t);
      expect(st.masterExam, 'agniveer');
      expect(st.exam, 'agniveer'); // पुराने पैक वाली परीक्षा → पूरा ऐप उसी पर
      for (var i = 0; i < 20 && find.byKey(const ValueKey('master_subject_MAT')).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.text(reg.exam('agniveer')!.name('hi')), findsOneWidget);
      expect(find.byKey(const ValueKey('master_subject_ENG')), findsNothing);

      // गणित → (त्रिकोणमिति नहीं) → पहला टॉपिक → पहला उप-टॉपिक
      await t.scrollUntilVisible(find.byKey(const ValueKey('master_subject_MAT')), 300);
      await t.tap(find.byKey(const ValueKey('master_subject_MAT')));
      await settle(t);
      expect(find.byKey(const ValueKey('master_topic_MAT-GEO-04')), findsNothing);
      final topic = find.byKey(const ValueKey('master_topic_MAT-ARI-05'));
      await t.scrollUntilVisible(topic, 300);
      await t.tap(topic);
      await settle(t);
      final sub = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('master_sub_MAT-ARI-05-')).first;
      await t.tap(sub);
      for (var i = 0; i < 30 && find.byKey(const ValueKey('master_practice')).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.byKey(const ValueKey('master_practice')), findsOneWidget);
      expect(find.byKey(const ValueKey('master_note_alfa')), findsOneWidget);
      expect(find.byKey(const ValueKey('master_note_ncert')), findsOneWidget);
      expect(find.text(const S('hi').t('mb_notes_ncert')), findsOneWidget);
      // अग्निवीर के PYQ नहीं — हर PYQ "दूसरी परीक्षा से"
      final tags = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('PYQ · '));
      for (final e in tags.evaluate()) {
        expect((e.widget as Text).data, contains('दूसरी परीक्षा से'));
      }
      await teardown(t);
    });
  });

  group('goldens (डिज़ाइन-काम के लिए)', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang 360: होम, विषय, उप-टॉपिक, परीक्षा-सूची', (t) async {
        t.view.physicalSize = const Size(360 * 3, 1800 * 3);
        t.view.devicePixelRatio = 3.0;
        addTearDown(t.view.reset);
        final st = await seededMaster(t, lang: lang);
        st.masterExamId = 'ssc_cgl';
        await t.pumpWidget(app(st, const MasterHomeScreen()));
        await _until(t, find.byKey(const ValueKey('master_subject_HIS')));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/master/${lang}_home_cgl.png'));
        await t.tap(find.byKey(const ValueKey('master_subject_HIS')));
        await _until(t, find.byKey(const ValueKey('master_topic_HIS-ANC-03')));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/master/${lang}_subject_his.png'));
        // APK वाले टॉपिक का उप-टॉपिक (इंटरनेट नहीं)
        final tree = st.master.registryIfLoaded == null ? null : await t.runAsync(() => st.master.tree());
        final starter = ((jsonDecode(await t.runAsync(() => rootBundle.loadString('assets/master/starter.json')) as String) as Map)['files'] as List);
        final tp = tree!.topicByCode.values.firstWhere((x) => x.file == starter.firstWhere((p) => '$p'.startsWith('subjects/GEO/')));
        final p = (await t.runAsync(() => st.master.profile('ssc_cgl')))!;
        final s = tp.subs.firstWhere((s) => p.has(s.code) && p.nodes[s.code]!.q > 0);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, MasterSubtopicScreen(exam: st.master.registryIfLoaded!.exam('ssc_cgl')!, profile: p, sub: s)));
        await _until(t, find.byKey(const ValueKey('master_practice')));
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/master/${lang}_subtopic.png'));
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, const MasterExamPicker()));
        await _until(t, find.byKey(const ValueKey('master_pick_sipahi')));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/master/${lang}_picker.png'));
        await teardown(t);
      });
    }
  });
}
