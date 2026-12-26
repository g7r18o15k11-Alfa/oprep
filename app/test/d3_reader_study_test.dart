// निदेशक की फ़ोन-जाँच (Play v0.5.3, 20 दिसं) — खंड D1 + बिंदु 14, 16:
//  • पढ़ाई टैब: STEP 1 और STEP 2 अलग-अलग स्थायी सुनहरी बॉर्डर वाले कटे-कोने डिब्बों में, बीच में जगह
//  • पढ़ाई टैब में सबसे नीचे मास्टर बैंक उभरा: सुनहरी चमकती फ़्रेम + आगे-पीछे होता तीर ("एनिमेशन बंद" में स्थिर)
//  • नोट्स: नीचे दाएँ फुल-स्क्रीन बटन की जगह हिं/EN; English चुनें और अंग्रेज़ी प्रति न हो तो साफ़ संदेश + पाठ (ख़ाली नहीं)
//  • फुल स्क्रीन: बीच में टैप → फ़ॉन्ट · A−/A+ · थीम · रोशनी कम/ज़्यादा · हिं/EN की पट्टी; 5 सेकंड में अपने-आप छिपे
//  • मास्टर बैंक के ALFA/NCERT नोट्स भी वही साझा e-book रीडर (PagedReader, ऊपर की पट्टी, ALFA/NCERT/फुल स्क्रीन)
// चलाएँ: flutter test --update-goldens test/d3_reader_study_test.dart   PNG: test/goldens/D3_reader/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/guru_record.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/master/master_models.dart';
import 'package:oprep/master/master_repo.dart';
import 'package:oprep/master/master_screens.dart';
import 'package:oprep/screens/master_note_reader.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/widgets/gfx/game.dart' show G, ChamferShape, DropArrow;
import 'package:oprep/widgets/paged_reader.dart';
import 'package:oprep/widgets/topic_picker.dart' show GoldStepBox;
import 'package:shared_preferences/shared_preferences.dart';

import 'master_pack_test.dart' show FakeFetcher;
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
  await loadAppFonts(); // नोट्स का पहला खुलना Tiro फ़ॉन्ट में
}

void _phone(WidgetTester t, double w, {double h = 640, bool still = true}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
}

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

const _out = 'goldens/D3_reader';
const _variants = [('hi', 360.0), ('hi', 320.0), ('en', 360.0)];

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('$_out/$name.png'));
}

/// मास्टर-बैंक का नकली नोट-स्रोत: APK के पेड़ में एक टॉपिक पर ALFA + NCERT नोट जोड़ता है (असली पैक में नोट इंटरनेट से आते हैं)
class _NotesRepo extends MasterRepo {
  _NotesRepo(this.alfaMd) : super(decoder: syncDecoder, fetcher: FakeFetcher(const {}), useDisk: false);
  final String alfaMd;
  static const topicCode = 'HIS-ANC-01';
  static final alfa = NoteRef('alfa', 'alfa-test-1', 'इतिहास के स्रोत', 'hi');
  static final ncert = NoteRef('ncert', 'ncert-test-1', 'NCERT — इतिहास के स्रोत', 'hi');
  bool _added = false;
  final List<String> loaded = [];

  @override
  Future<MasterTree> tree() async {
    final t = await super.tree();
    if (!_added) {
      _added = true;
      t.topicByCode[topicCode]!.notes.addAll([alfa, ncert]);
    }
    return t;
  }

  @override
  Future<MasterNote> note(NoteRef n) async {
    loaded.add(n.id);
    if (n.kind == 'ncert') {
      return MasterNote(n.id, 'ncert', n.title, '# NCERT\n\n## स्रोत\n\nअभिलेख, सिक्के और स्मारक इतिहास जानने के पुरातात्विक स्रोत हैं।\n\n- अशोक के अभिलेख ब्राह्मी लिपि में।',
          null, '# NCERT\n\n## Sources\n\nInscriptions, coins and monuments are archaeological sources of history.\n\n- Ashoka\'s edicts are in Brahmi script.');
    }
    return MasterNote(n.id, 'alfa', n.title, alfaMd, null);
  }
}

Future<(AppState, _NotesRepo)> _masterState(WidgetTester t, String lang) async {
  late AppState st;
  late _NotesRepo mr;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    final repo = ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400);
    final md = (await repo.note('sipahi', 'history-1-1'))!.md;
    mr = _NotesRepo(md);
    st = await AppState.create(repo: repo, clock: Clock(testNow), master: mr);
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
  return (st, mr);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sysUi = <String>[];
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('SystemChrome.setEnabledSystemUI')) sysUi.add('${call.method}:${call.arguments}');
      return null;
    });
    await _fonts();
  });

  group('पढ़ाई टैब', () {
    testWidgets('STEP 1 और STEP 2 अलग सुनहरे कटे-कोने डिब्बों में, बीच में जगह; मास्टर बैंक उभरा + तीर', (t) async {
      _phone(t, 360);
      final st = await seeded(t);
      st.currentExam = 'sipahi';
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: StudyTab()))));
      await settle(t);
      final b1 = find.byKey(const ValueKey('study_step1_box'));
      final b2 = find.byKey(const ValueKey('study_step2_box'));
      expect(b1, findsOneWidget);
      expect(b2, findsOneWidget);
      // STEP 1 के तीनों चुनाव-बटन पहले डिब्बे में, STEP 2 के तीनों रास्ते दूसरे में
      for (final k in ['finder_picker']) {
        expect(find.descendant(of: b1, matching: find.byKey(ValueKey(k))), findsOneWidget);
      }
      for (final k in ['study_go_notes', 'study_go_ol', 'study_go_mcq']) {
        expect(find.descendant(of: b2, matching: find.byKey(ValueKey(k))), findsOneWidget);
        expect(find.descendant(of: b1, matching: find.byKey(ValueKey(k))), findsNothing);
      }
      final gap = t.getRect(b2).top - t.getRect(b1).bottom;
      expect(gap, greaterThanOrEqualTo(8), reason: 'दोनों डिब्बों के बीच थोड़ी जगह');
      expect(gap, lessThanOrEqualTo(20));
      for (final b in [b1, b2]) {
        final c = t.widget<Container>(find.descendant(of: b, matching: find.byType(Container)).first);
        final shape = (c.decoration as ShapeDecoration).shape as ChamferShape;
        expect(shape.side.color, G.gold2, reason: 'स्थायी सुनहरी बॉर्डर');
        expect(shape.side.width, GoldStepBox.border);
      }
      // मास्टर बैंक: सुनहरी फ़्रेम में, बाएँ तीर (DropArrow — "एनिमेशन बंद" पर स्थिर)
      await t.scrollUntilVisible(find.byKey(const ValueKey('master_entry')), 200);
      await settle(t);
      final spot = find.byKey(const ValueKey('master_spotlight'));
      expect(find.descendant(of: spot, matching: find.byKey(const ValueKey('master_entry'))), findsOneWidget);
      final arrow = find.descendant(of: find.byKey(const ValueKey('master_spotlight_arrow')), matching: find.byType(DropArrow));
      expect(arrow, findsOneWidget);
      expect(t.getRect(arrow).right, lessThanOrEqualTo(t.getRect(find.byKey(const ValueKey('master_entry'))).left + 1), reason: 'तीर कार्ड की ओर, उसके बाएँ');
      // स्थिर मोड: कोई फ़्रेम-दर-फ़्रेम एनिमेशन नहीं (pump पर कुछ नहीं बदलता)
      final r0 = t.getRect(find.descendant(of: arrow, matching: find.byType(Icon)));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.getRect(find.descendant(of: arrow, matching: find.byType(Icon))), r0);
      await teardown(t);
    });

    testWidgets('एनिमेशन चालू: तीर आगे-पीछे होता है (क्षैतिज)', (t) async {
      _phone(t, 360, still: false);
      final st = await seeded(t);
      st.currentExam = 'sipahi';
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: StudyTab()))));
      await t.pump(const Duration(milliseconds: 300));
      await t.scrollUntilVisible(find.byKey(const ValueKey('master_entry')), 200);
      final icon = find.descendant(of: find.byKey(const ValueKey('master_spotlight_arrow')), matching: find.byType(Icon));
      final xs = <double>{};
      final ys = <double>{};
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
        final r = t.getRect(icon);
        xs.add(r.left.roundToDouble());
        ys.add(r.top.roundToDouble());
      }
      expect(xs.length, greaterThan(1), reason: 'आगे-पीछे');
      expect(ys.length, 1, reason: 'ऊपर-नीचे नहीं');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  });

  group('नोट्स रीडर', () {
    testWidgets('नीचे दाएँ हिं/EN (फुल-स्क्रीन बटन नहीं); EN पर अंग्रेज़ी प्रति न हो तो बटन धुंधला + साफ़ संदेश', (t) async {
      _phone(t, 360);
      final st = await seeded(t);
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await _wait(t);
      expect(find.byKey(const ValueKey('reader_full_fab')), findsNothing, reason: 'फुल-स्क्रीन ALFA/NCERT पट्टी पर है');
      expect(find.byKey(const ValueKey('note_src_full')), findsOneWidget);
      final fab = find.byKey(const ValueKey('reader_lang_fab'));
      expect(fab, findsOneWidget);
      final size = t.view.physicalSize / t.view.devicePixelRatio;
      expect(t.getRect(fab).right, greaterThan(size.width - 12), reason: 'नीचे दाएँ');
      expect(t.getRect(fab).bottom, greaterThan(size.height - 8));
      expect(find.byKey(const ValueKey('notes_lang_soon')), findsNothing);
      await t.tap(find.byKey(const ValueKey('reader_lang')));
      await _wait(t);
      // निदेशक (24 दिसं): English प्रति हो तो बदले; न हो तो EN धुंधला — संदेश, भाषा वही, पाठ वही
      final hasEn = ((await t.runAsync(() => st.repo.note('sipahi', 'history-1-1')))!.mdEn ?? '').isNotEmpty;
      expect(st.lang, hasEn ? 'en' : 'hi');
      if (!hasEn) expect(find.text('English उपलब्ध नहीं'), findsOneWidget);
      expect(t.state<PagedReaderState>(find.byType(PagedReader)).pages, greaterThan(1), reason: 'पाठ ख़ाली नहीं');
      // ऐप पहले से English में: प्रति न हो तो ऊपर साफ़ पट्टी + हिंदी पाठ
      st.setLang('en');
      await _wait(t);
      expect(find.byKey(const ValueKey('notes_lang_soon')), hasEn ? findsNothing : findsOneWidget);
      expect(t.state<PagedReaderState>(find.byType(PagedReader)).pages, greaterThan(1), reason: 'पाठ ख़ाली नहीं');
      await t.tap(find.byKey(const ValueKey('reader_lang')));
      await _wait(t);
      expect(st.lang, 'hi');
      expect(find.byKey(const ValueKey('notes_lang_soon')), findsNothing);
      await teardown(t);
    });

    testWidgets('फुल स्क्रीन: बीच में टैप → नियंत्रण-पट्टी (A+/A−, रोशनी, फ़ॉन्ट, थीम, हिं/EN); 5 सेकंड में छिपे; बाहर बटन', (t) async {
      _phone(t, 360);
      final st = await seeded(t);
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await _wait(t);
      final ns = t.state<NotesScreenState>(find.byType(NotesScreen));
      expect(find.byKey(const ValueKey('reader_ctl_top')), findsNothing, reason: 'सामान्य पन्ने पर ऊपर की पट्टी ही काफ़ी');
      await t.tap(find.byKey(const ValueKey('note_src_full')));
      await _wait(t);
      expect(ns.fullscreen, isTrue);
      expect(ns.controls, isTrue, reason: 'अंदर जाते ही एक बार दिखे');
      await t.pump(BookReaderChrome.controlsFor + const Duration(milliseconds: 200));
      expect(ns.controls, isFalse, reason: 'अपने-आप छिपी');
      // छिपी पट्टी छूना नहीं रोकती: बीच में टैप → पट्टी
      final pages = find.byKey(const ValueKey('reader_pages'));
      await t.tapAt(t.getCenter(pages));
      await t.pump();
      expect(ns.controls, isTrue);
      for (final k in ['reader_ctl_exit', 'reader_font', 'read_smaller', 'read_bigger', 'reader_theme', 'reader_ctl_dim_more', 'reader_ctl_dim_less', 'reader_ctl_dim_slider', 'reader_ctl_lang']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      // किनारे पर टैप = पन्ना पलटना, पट्टी नहीं बदलती
      final p0 = t.state<PagedReaderState>(find.byType(PagedReader)).page;
      await t.tapAt(Offset(t.getRect(pages).right - 20, t.getCenter(pages).dy));
      await settle(t);
      expect(t.state<PagedReaderState>(find.byType(PagedReader)).page, p0 + 1);
      // रोशनी कम/ज़्यादा, फिर A+ (A+ का छोटा toast नीचे की पट्टी पर आता है, इसलिए आख़िर में)
      final d0 = st.readDim;
      await t.tap(find.byKey(const ValueKey('reader_ctl_dim_more')));
      await t.pump();
      expect(st.readDim, closeTo(d0 + .1, 1e-9));
      await t.tap(find.byKey(const ValueKey('reader_ctl_dim_less')));
      await t.pump();
      expect(st.readDim, closeTo(d0, 1e-9));
      final size0 = st.readSize;
      await t.tap(find.byKey(const ValueKey('read_bigger')));
      await t.pump();
      expect(st.readSize, size0 + 1);
      await settle(t);
      expect(ns.controls, isTrue, reason: 'छूते रहने तक पट्टी रहती है');
      await t.tapAt(t.getCenter(pages));
      await t.pump();
      expect(ns.controls, isFalse, reason: 'बीच में फिर टैप = छिपी');
      await t.tapAt(t.getCenter(pages));
      await t.pump();
      sysUi.clear();
      await t.tap(find.byKey(const ValueKey('reader_ctl_exit')));
      await _wait(t);
      expect(ns.fullscreen, isFalse);
      expect(sysUi.join(), contains('setEnabledSystemUIOverlays'));
      expect(find.byKey(const ValueKey('notes_gold_bar')), findsOneWidget);
      await teardown(t);
    });
  });

  group('मास्टर बैंक नोट्स = वही साझा रीडर', () {
    testWidgets('उप-टॉपिक के ALFA नोट → PagedReader, ऊपर की पट्टी, ALFA/NCERT/फुल स्क्रीन; NCERT पर स्विच + English प्रति', (t) async {
      _phone(t, 360);
      final (st, mr) = await _masterState(t, 'hi');
      await t.pumpWidget(app(st, MasterNoteScreen(ref: _NotesRepo.alfa)));
      await _wait(t);
      expect(find.byType(MasterBookReader), findsOneWidget);
      expect(find.byType(PagedReader), findsOneWidget);
      expect(find.byKey(const ValueKey('notes_gold_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('note_src_toggle')), findsOneWidget);
      expect(find.byKey(const ValueKey('note_src_full')), findsOneWidget);
      expect(find.byKey(const ValueKey('reader_lang_fab')), findsOneWidget);
      expect(t.state<PagedReaderState>(find.byType(PagedReader)).pages, greaterThan(1));
      await t.tap(find.byKey(const ValueKey('note_src_ncert')));
      await _wait(t);
      expect(mr.loaded.where((id) => id.startsWith('ncert')), isNotEmpty);
      expect(find.textContaining('पुरातात्विक'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('reader_lang')));
      await _wait(t);
      expect(find.textContaining('archaeological'), findsOneWidget, reason: 'NCERT की English प्रति');
      expect(find.byKey(const ValueKey('notes_lang_soon')), findsNothing);
      await t.tap(find.byKey(const ValueKey('note_src_alfa')));
      await _wait(t);
      expect(find.byKey(const ValueKey('notes_lang_soon')), findsOneWidget, reason: 'ALFA की English प्रति नहीं');
      // फुल स्क्रीन + नियंत्रण वही
      await t.tap(find.byKey(const ValueKey('note_src_full')));
      await _wait(t);
      expect(find.byKey(const ValueKey('reader_ctl_top')), findsOneWidget);
      await teardown(t);
    });
  });

  group('गुरुजी: मास्टर नोट का समय और "पूरा पढ़ा"', () {
    testWidgets('समय master|<नोट> पर जुड़ता है; आख़िरी पन्ना + शब्दों जितना असली पढ़ाई-समय = पूरा; परीक्षा-वार गिनती अलग', (t) async {
      _phone(t, 360);
      final (st, _) = await _masterState(t, 'hi');
      await t.pumpWidget(app(st, MasterNoteScreen(ref: _NotesRepo.alfa)));
      await _wait(t);
      const key = 'master|alfa-test-1';
      expect(st.guru.noteDone.containsKey(key), isFalse);
      // पहले पन्ने पर 6 मिनट (नमूना-नोट ≈1,700 शब्द → न्यूनतम ≈340 सेकंड): समय पूरा, पर पन्ने नहीं पलटे = पूरा नहीं
      for (var i = 0; i < 360; i++) {
        st.tracker.touch();
        st.clock.advance(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
      }
      expect(st.guru.noteDone.containsKey(key), isFalse);
      final rs = t.state<PagedReaderState>(find.byType(PagedReader));
      rs.goTo(rs.pages - 1, animate: false);
      await t.pump();
      for (var i = 0; i < 3; i++) {
        st.tracker.touch();
        st.clock.advance(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
      }
      expect(t.state<MasterBookReaderState>(find.byType(MasterBookReader)).scrolled, 1.0);
      expect(st.guru.noteDone.containsKey(key), isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(st.guru.topicSec[key]?['all'] ?? 0, greaterThanOrEqualTo(340));
      final study = GuruRecord.build(st).json['study'] as Map;
      expect(study['masterNotesDone'], 1);
      expect(study['masterMin'], greaterThanOrEqualTo(6));
      expect(study['notesDone'], 0, reason: 'मास्टर नोट परीक्षा-वार "नोट्स पूरे" में नहीं मिलता');
      await teardown(t);
    });
  });

  group('गुरुजी: ALFA ↔ NCERT बदलने पर समय सही नोट में', () {
    testWidgets('ALFA पर 120 से., NCERT पर 90 से. → दोनों के खाते अलग; NCERT का "पूरा" उसी के अपने समय से', (t) async {
      _phone(t, 360);
      final (st, _) = await _masterState(t, 'hi');
      await t.pumpWidget(app(st, MasterNoteScreen(ref: _NotesRepo.alfa)));
      await _wait(t);
      Future<void> read(int sec) async {
        for (var i = 0; i < sec; i++) {
          st.tracker.touch();
          st.clock.advance(const Duration(seconds: 1));
          await t.pump(const Duration(seconds: 1));
        }
      }

      await read(120);
      await t.tap(find.byKey(const ValueKey('note_src_ncert')));
      await _wait(t);
      final nk = t.state<MasterBookReaderState>(find.byType(MasterBookReader)).guruTopic;
      expect(nk, startsWith('master|ncert'));
      // ALFA के 120 से. NCERT के "पूरा" में नहीं गिनते: बदलते ही गिनती शून्य से
      await read(3);
      expect(st.guru.noteDone.containsKey(nk), isFalse);
      await read(87);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final a = st.guru.topicSec['master|alfa-test-1']?['all'] ?? 0;
      final n = st.guru.topicSec[nk]?['all'] ?? 0;
      expect(a, inInclusiveRange(118, 124), reason: 'ALFA = $a');
      expect(n, inInclusiveRange(86, 92), reason: 'NCERT = $n');
      expect(st.guru.noteDone.containsKey('master|alfa-test-1'), isFalse, reason: 'ALFA के पन्ने नहीं पलटे');
      await teardown(t);
    });
  });

  group('golden', () {
    for (final (lang, w) in _variants) {
      final v = '$lang${w.toInt()}';
      testWidgets('$v: पढ़ाई टैब (ऊपर, नीचे)', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang);
        st.currentExam = 'sipahi';
        await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: StudyTab()))));
        await settle(t);
        await _shot(t, '01_पढ़ाई_टैब_$v');
        await t.scrollUntilVisible(find.byKey(const ValueKey('master_entry')), 200);
        await t.drag(find.byType(ListView).first, const Offset(0, -300));
        await settle(t);
        await _shot(t, '02_पढ़ाई_टैब_नीचे_मास्टर_$v');
        await teardown(t);
      });

      testWidgets('$v: नोट्स — हिं/EN बटन, फुल स्क्रीन नियंत्रण', (t) async {
        _phone(t, w);
        final st = await seeded(t, lang: lang);
        final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
        await _wait(t);
        await _shot(t, '03_नोट्स_भाषा_बटन_$v');
        await t.tap(find.byKey(const ValueKey('note_src_full')));
        await _wait(t);
        await _shot(t, '04_फुल_स्क्रीन_नियंत्रण_$v');
        await t.pump(BookReaderChrome.controlsFor + const Duration(milliseconds: 200));
        await settle(t);
        await _shot(t, '05_फुल_स्क्रीन_साफ़_$v');
        await teardown(t);
      });

      testWidgets('$v: मास्टर बैंक नोट (साझा रीडर)', (t) async {
        _phone(t, w);
        final (st, _) = await _masterState(t, lang);
        await t.pumpWidget(app(st, MasterNoteScreen(ref: _NotesRepo.alfa)));
        await _wait(t);
        await _shot(t, '06_मास्टर_ALFA_नोट_$v');
        await t.tap(find.byKey(const ValueKey('note_src_ncert')));
        await _wait(t);
        await _shot(t, '07_मास्टर_NCERT_नोट_$v');
        await teardown(t);
      });
    }
  });
}
