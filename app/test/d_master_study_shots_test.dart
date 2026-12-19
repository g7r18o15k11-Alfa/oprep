// निदेशक-फ़ीडबैक 19 दिसं 2026 (घ): मास्टर बैंक के सब पन्ने, पढ़ाई टैब + मार्गदर्शन-popup, टॉपिक/विषय पन्ने,
// नोट्स का ऊपरी 3-टैब पट्टा और निचले पिछला/अगला बटन — बग-टेस्ट + golden PNG (hi 360×640, hi 320×640, en 360×640)।
// चलाएँ: flutter test --update-goldens test/d_master_study_shots_test.dart
// PNG: test/goldens/D_master_study/ (gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/master/master_models.dart';
import 'package:oprep/master/master_repo.dart';
import 'package:oprep/master/master_screens.dart';
import 'package:oprep/master/master_ui.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/screens/study_suggest.dart';
import 'package:oprep/screens/subject.dart';
import 'package:oprep/screens/topic.dart';
import 'package:oprep/widgets/coach_marks.dart';
import 'package:oprep/widgets/paged_reader.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'master_pack_test.dart' show seededMaster;
import 'screens_test.dart' show seeded, app, settle, teardown, testNow;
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
}

void _phone(WidgetTester t, double w, {double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _until(WidgetTester t, Finder f, {int n = 60}) async {
  for (var i = 0; i < n && f.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  await settle(t);
}

/// APK में starter नहीं (सब इंटरनेट से) — ख़राब नेट वाले फ़ोन जैसा
class _NoStarterBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key.endsWith('starter.json')) throw FlutterError('no starter');
    return rootBundle.load(key);
  }
}

/// नेट बंद/चालू करने लायक़ नकली इंटरनेट: चालू हो तो APK की फ़ाइलें ही परोसे (sha वही)
class _ToggleNet implements MasterFetcher {
  bool online = false;
  int calls = 0;
  @override
  Future<Uint8List> get(Uri url) async {
    calls++;
    if (!online) throw const SocketException('no net');
    final p = url.path.replaceFirst('/master/', '');
    if (p == 'catalog.json') throw const HttpException('404');
    final rel = p.substring(p.indexOf('/') + 1);
    final d = await rootBundle.load('assets/master/$rel');
    return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
  }
}

Future<AppState> _offlineState(WidgetTester t, _ToggleNet net) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 50),
      clock: Clock(testNow),
      master: MasterRepo(assetBundle: _NoStarterBundle(), decoder: syncDecoder, fetcher: net, useDisk: false),
    );
    st.onboarded = true;
    st.profile = Profile()
      ..name = 'आरव'
      ..exams = ['daroga']
      ..createdAt = '2026-11-28';
    st.currentExam = 'daroga';
  });
  return st;
}

const _out = 'goldens/D_master_study';
const _variants = [('hi', 360.0), ('hi', 320.0), ('en', 360.0)];
String _v(String lang, double w) => '$lang${w.toInt()}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  group('बग (पहले fail, अब pass)', () {
    testWidgets('मास्टर बैंक: ख़राब नेट पर "दोबारा कोशिश" — नेट लौटे तो उसी पन्ने में खुल जाए', (t) async {
      _phone(t, 360);
      final net = _ToggleNet();
      final st = await _offlineState(t, net);
      await t.pumpWidget(app(st, const MasterHomeScreen()));
      await _until(t, find.byKey(const ValueKey('master_offline')));
      expect(find.byKey(const ValueKey('master_offline')), findsOneWidget);
      expect(find.byKey(const ValueKey('master_retry')), findsOneWidget);
      net.online = true;
      await t.tap(find.byKey(const ValueKey('master_retry')));
      await _until(t, find.byKey(const ValueKey('master_exam_card')));
      expect(find.byKey(const ValueKey('master_exam_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('master_offline')), findsNothing);
      await teardown(t);
    });

    for (final w in [360.0, 320.0]) {
      testWidgets('${w.toInt()}: नोट्स का ऊपरी पट्टा — तीनों बराबर, चुना "नोट्स" पूरा भरा; निचला "अगला" सुनहरा भरा', (t) async {
        _phone(t, w);
        final st = await seeded(t);
        final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
          await settle(t);
        }
        final slots = [for (var i = 0; i < 3; i++) t.getRect(find.byKey(ValueKey('reader_tab_$i')))];
        for (final r in slots) {
          expect((r.width - slots[0].width).abs(), lessThan(1), reason: 'बराबर हिस्से');
        }
        expect(slots[1].left - slots[0].right, inInclusiveRange(5.5, 8.5), reason: 'गैप 6–8dp');
        for (var i = 0; i < 3; i++) {
          final fill = t.getRect(find.descendant(of: find.byKey(ValueKey('reader_tab_$i')), matching: find.byType(Container)).first);
          expect(fill.width, greaterThan(slots[i].width - 1), reason: 'टैब $i का भराव पूरी चौड़ाई');
        }
        final next = t.widget<Container>(find.descendant(of: find.byKey(const ValueKey('reader_next')), matching: find.byType(Container)).first);
        final deco = next.decoration as ShapeDecoration;
        expect(deco.gradient, isNotNull, reason: 'चालू "अगला" = सुनहरा भराव');
        final prev = t.widget<Container>(find.descendant(of: find.byKey(const ValueKey('reader_prev')), matching: find.byType(Container)).first);
        expect((prev.decoration as ShapeDecoration).gradient, isNull, reason: 'बंद "पिछला" = धुँधला');
        expect(t.getSize(find.byKey(const ValueKey('reader_next'))).height, greaterThanOrEqualTo(44));
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }
  });

  group('golden', () {
    for (final (lang, w) in _variants) {
      final v = _v(lang, w);
      testWidgets('$v: मास्टर बैंक — होम (दरोगा), नीचे, विषय, टॉपिक, उप-टॉपिक, परीक्षा-सूची, पेपर', (t) async {
        _phone(t, w);
        final st = await seededMaster(t, lang: lang);
        st.masterExamId = 'daroga';
        await t.pumpWidget(app(st, const MasterHomeScreen()));
        await _until(t, find.byKey(const ValueKey('master_exam_card')));
        await _until(t, find.byType(MbStrip));
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/10_मास्टर_बैंक_होम_$v.png'));
        await t.drag(find.byType(ListView).first, const Offset(0, -500));
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/11_मास्टर_बैंक_होम_नीचे_$v.png'));
        await t.drag(find.byType(ListView).first, const Offset(0, 2000));
        await settle(t);

        // विषय → अध्याय/टॉपिक
        final tree = (await t.runAsync(() => st.master.tree()))!;
        final prof = (await t.runAsync(() => st.master.profile('daroga')))!;
        final exam = st.master.registryIfLoaded!.exam('daroga')!;
        final subj = tree.subject(prof.subjects.first)!;
        final firstSub = find.byKey(ValueKey('master_subject_${subj.code}'));
        await t.tap(firstSub);
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/12_मास्टर_विषय_$v.png'));
        Navigator.of(t.element(find.byType(MasterSubjectScreen))).pop();
        await settle(t);

        // APK वाला टॉपिक (इंटरनेट नहीं)
        final starter = await t.runAsync(() => rootBundle.loadString('assets/master/starter.json'));
        MTopic? tp;
        for (final x in tree.topicByCode.values) {
          if (x.file != null && starter!.contains('"${x.file}"') && x.subs.any((s) => prof.has(s.code) && prof.nodes[s.code]!.q > 0)) {
            tp = x;
            break;
          }
        }
        expect(tp, isNotNull);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, MasterTopicScreen(exam: exam, profile: prof, topic: tp!)));
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/13_मास्टर_टॉपिक_$v.png'));
        final sub = tp.subs.firstWhere((s) => prof.has(s.code) && prof.nodes[s.code]!.q > 0);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, MasterSubtopicScreen(exam: exam, profile: prof, sub: sub)));
        await _until(t, find.byKey(const ValueKey('master_practice')));
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/14_मास्टर_उप-टॉपिक_$v.png'));
        await t.drag(find.byType(ListView).first, const Offset(0, -450));
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/15_मास्टर_उप-टॉपिक_नीचे_$v.png'));

        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, const MasterExamPicker()));
        await _until(t, find.byKey(const ValueKey('master_pick_daroga')));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/16_मास्टर_परीक्षा_चुनें_$v.png'));

        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, MasterPapersScreen(exam: exam)));
        await _until(t, find.byType(ListView));
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/17_मास्टर_पूरे_पेपर_बिना_नेट_$v.png'));
        await teardown(t);
      });

      testWidgets('$v: मास्टर बैंक — पूरे पेपर की सूची (नमूना-सूची)', (t) async {
        _phone(t, w);
        late AppState st;
        await t.runAsync(() async {
          SharedPreferences.setMockInitialValues({});
          st = await AppState.create(
            repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 50),
            clock: Clock(testNow),
            master: _PapersRepo(),
          );
          st.lang = lang;
          st.onboarded = true;
          await st.master.registry();
        });
        final exam = st.master.registryIfLoaded!.exam('daroga')!;
        await t.pumpWidget(app(st, MasterPapersScreen(exam: exam)));
        await _until(t, find.byType(MbStrip));
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/17_मास्टर_पूरे_पेपर_$v.png'));
        await teardown(t);
      });

      testWidgets('$v: मास्टर बैंक — ख़राब नेट (त्रुटि + दोबारा कोशिश)', (t) async {
        _phone(t, w);
        final net = _ToggleNet();
        final st = await _offlineState(t, net);
        st.lang = lang;
        await t.pumpWidget(app(st, const MasterHomeScreen()));
        await _until(t, find.byKey(const ValueKey('master_offline')));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/18_मास्टर_ख़राब_नेट_$v.png'));
        await teardown(t);
      });

      testWidgets('$v: पढ़ाई टैब, मार्गदर्शन popup (2 क़दम), नीचे मास्टर बैंक बटन', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang);
        st.currentExam = 'daroga';
        st.store.write(TourStore.key, {'new': true, 'seen': <String>[]});
        await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: Builder(builder: (c) {
          maybeShowTour(c, 'study');
          return const StudyTab();
        })))));
        await settle(t);
        await t.pump(const Duration(milliseconds: 600));
        await settle(t);
        expect(find.byKey(const ValueKey('tour_bubble')), findsOneWidget);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/01_पढ़ाई_मार्गदर्शन_1_$v.png'));
        await t.tap(find.byKey(const ValueKey('tour_next')));
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/02_पढ़ाई_मार्गदर्शन_2_$v.png'));
        await t.tap(find.byKey(const ValueKey('tour_next')));
        await settle(t);
        expect(find.byKey(const ValueKey('tour_bubble')), findsNothing);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/03_पढ़ाई_टैब_$v.png'));
        await t.scrollUntilVisible(find.byKey(const ValueKey('master_entry')), 200);
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/04_पढ़ाई_टैब_नीचे_$v.png'));
        await teardown(t);
      });

      testWidgets('$v: नोट्स — ऊपरी 3-टैब पट्टा, निचले बटन (पहला व आख़िरी पन्ना)', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang);
        final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
          await settle(t);
        }
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/05_नोट्स_पहला_पन्ना_$v.png'));
        final rd = t.state<PagedReaderState>(find.byType(PagedReader));
        rd.goTo(1, animate: false);
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/06_नोट्स_बीच_पन्ना_$v.png'));
        rd.goTo(rd.pages - 1, animate: false);
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/07_नोट्स_आख़िरी_पन्ना_$v.png'));
        await teardown(t);
      });

      testWidgets('$v: विषय-पन्ना, टॉपिक-पन्ना, "और खेलना है?" सुझाव', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang);
        final m = st.repo.manifestIfLoaded('sipahi')!;
        await t.pumpWidget(app(st, SubjectScreen(exam: 'sipahi', subject: m.subject('history')!)));
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/20_विषय_पन्ना_$v.png'));
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, TopicScreen(exam: 'sipahi', topic: m.topicById['history-1-1']!)));
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/21_टॉपिक_पन्ना_$v.png'));
        await t.pumpWidget(const SizedBox());
        await t.pump();
        await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showStudySuggestions(c), child: const Text('go')))))));
        await t.tap(find.text('go'));
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/22_सुझाव_$v.png'));
        await teardown(t);
      });
    }
  });
}


/// पेपर-सूची की नमूना-सामग्री (असली सूची इंटरनेट से आती है)
class _PapersRepo extends MasterRepo {
  _PapersRepo() : super(decoder: syncDecoder, fetcher: _ToggleNet(), useDisk: false);
  @override
  Future<List<MasterPaperMeta>> papers(String exam) async => [
        for (final (i, y) in [2023, 2023, 2022, 2020, 2019].indexed)
          MasterPaperMeta({'id': 'p$i', 'hi': 'बिहार दरोगा प्रारंभिक $y · पाली ${i % 2 + 1}', 'n': 100 - i, 'total_q': 100, 'duration_min': i == 3 ? null : 120, 'ordered': i != 4}),
      ];
}
