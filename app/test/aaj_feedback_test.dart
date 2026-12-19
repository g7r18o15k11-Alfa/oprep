// निदेशक-फ़ीडबैक (19 दिसं 2026, सीधा APK v0.5.0+19) — "आज" क्षेत्र के बग, हर एक का regression test:
//  1. मिशन 1 (नोट्स) छूने पर कुछ नहीं खुलता  2. "आज के 50 वन-लाइनर" ख़ाली/लोडिंग पर अटका
//  3. मिशन 4 (MCQ गेम) और "आज का पूरा पेपर" पर "अभी यहाँ प्रश्न नहीं मिले।"
// असली कारण: सीधा APK `--flavor direct` से बनता है, पर pubspec में दरोगा/NTPC/SSC GD/अग्निवीर की सामग्री
// `flavors: [oprep]` तक सीमित थी — सीधे APK में दरोगा का manifest/प्रश्न/वन-लाइनर थे ही नहीं, जबकि index.json उसे
// "उपलब्ध" कहता था। (निदेशक की परीक्षा = बिहार दरोगा।)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/theme.dart';
import 'package:oprep/widgets/common.dart' show AppScope;
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/today/job_alerts.dart';
import 'package:oprep/widgets/today/today_tasks.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show settle, teardown;
import 'support/test_fonts.dart';

/// सीधे APK जैसा bundle: [missing] परीक्षाओं की content-फ़ाइलें नहीं (बाकी असली rootBundle से)
class _FlavorBundle extends CachingAssetBundle {
  _FlavorBundle(this.missing);
  final Set<String> missing;
  @override
  Future<ByteData> load(String key) {
    for (final e in missing) {
      if (key.startsWith('assets/content/$e/')) throw FlutterError('Unable to load asset: "$key".');
    }
    return rootBundle.load(key);
  }
}

final _now = DateTime(2026, 12, 19, 18); // शनिवार शाम (निदेशक ने जब चलाया)

Future<AppState> _state(WidgetTester t, {required String exam, String lang = 'hi', Set<String> missing = const {}}) async {
  late AppState st;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    st = await AppState.create(
      repo: ContentRepo(AssetContentSource(bundle: _FlavorBundle(missing)), decoder: syncDecoder, memoryEntries: 400),
      clock: Clock(_now),
    );
    st.lang = lang;
    st.onboarded = true;
    st.profile.exams = [exam];
    st.profile.createdAt = '2026-12-01';
    st.currentExam = exam;
    st.streakCelebrated = 1000;
    final jobIds = [for (final j in st.feeds.jobs?.items ?? const []) j.id];
    st.store.write(JobAlerts.storeKey, {'new': jobIds, 'soon': jobIds});
    st.store.write(MovedHint.storeKey, {'n': MovedHint.maxShows, 'closed': true});
  });
  return st;
}

class _Obs extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed.add(route);
}

Widget _app(AppState st, Widget home, _Obs obs) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, navigatorObservers: [obs], home: Scaffold(body: SafeArea(child: home)));
      }),
    );

Future<void> _drain(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 4200);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  for (final (f, files) in [
    ('Hind', ['Hind-Regular.ttf', 'Hind-Bold.ttf']),
    ('Poppins', ['Poppins-Regular.ttf', 'Poppins-Bold.ttf']),
  ]) {
    final l = FontLoader(f);
    for (final x in files) {
      l.addFont(rootBundle.load('assets/fonts/$x'));
    }
    await l.load();
  }
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await fonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });

  group('असली कारण: सीधे APK (direct flavor) में सामग्री', () {
    test('pubspec: सिपाही के सिवा हर परीक्षा की सामग्री oprep और direct दोनों रूपों में (constable में नहीं)', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      final pf = RegExp(r'productFlavors \{.*?\n    \}', dotAll: true).firstMatch(gradle)!.group(0)!;
      final flavors = [for (final m in RegExp(r'create\("(\w+)"\)').allMatches(pf)) m.group(1)!];
      expect(flavors, containsAll(['oprep', 'direct', 'constable']));
      final full = flavors.where((f) => f != 'constable').toSet();
      final y = File('pubspec.yaml').readAsStringSync();
      final block = RegExp(r'# BEGIN content assets.*?# END content assets', dotAll: true).firstMatch(y)!.group(0)!;
      final entries = RegExp(r'- path: (\S+)\n\s+flavors: \[([^\]]*)\]').allMatches(block).toList();
      expect(entries, isNotEmpty);
      for (final m in entries) {
        final got = m.group(2)!.split(',').map((e) => e.trim()).toSet();
        expect(got, full, reason: '${m.group(1)} — सीधे APK में भी चाहिए');
      }
      // दरोगा की हर सामग्री-फ़ोल्डर पंक्ति flavor वाली (बिना-flavor नहीं) और direct सहित
      expect(block.contains('- path: assets/content/daroga/q/polity/\n      flavors: [oprep, direct]'), isTrue);
      // जनरेटर भी वही लिखे (अगली बार build.py चलने पर सुधार न मिटे)
      final py = File('../tools/content_pack/build.py').readAsStringSync();
      expect(py, contains("FULL_FLAVORS = [MAIN_FLAVOR, 'direct']"));
      expect(py, contains('", ".join(FULL_FLAVORS)'));
    });

    testWidgets('सामग्री न हो: repo याद रखता है, मिशन सामग्री वाली परीक्षा पर चलता है (मिशन 1 नोट्स खुलते हैं)', (t) async {
      _phone(t);
      final st = await _state(t, exam: 'daroga', missing: {'daroga'});
      expect(st.examAvailable('daroga'), isTrue, reason: 'index.json दरोगा को उपलब्ध कहता है — यही धोखा था');
      final obs = _Obs();
      await t.pumpWidget(_app(st, const TodayTab(), obs));
      await _drain(t);
      expect(st.repo.missingIfKnown('daroga'), isTrue);
      // मिशन अब सिपाही (बंडल) पर, साफ़ वाक्य के साथ
      expect(find.byKey(const ValueKey('home_exam_fallback')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mission_bar_notes')));
      await _drain(t);
      expect(find.byType(NotesScreen), findsOneWidget, reason: 'मिशन 1 छूने पर नोट्स खुलें');
      expect(t.widget<NotesScreen>(find.byType(NotesScreen)).exam, 'sipahi');
      await teardown(t);
    });

    testWidgets('openNextNotes: manifest न खुले तो चुप नहीं — संदेश + दोबारा कोशिश', (t) async {
      _phone(t);
      final st = await _state(t, exam: 'daroga', missing: {'daroga'});
      final obs = _Obs();
      late BuildContext ctx;
      await t.pumpWidget(_app(st, Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      }), obs));
      openNextNotes(ctx, 'daroga');
      await _drain(t);
      expect(find.byKey(const ValueKey('aaj_fail_missing')), findsOneWidget);
      expect(find.text(st.s.t('aaj_retry')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('startTest: सामग्री न खुले तो "फ़ोन में नहीं मिली" + दोबारा कोशिश; सच में ख़ाली तो "पढ़ाई टैब"', (t) async {
      _phone(t);
      final st = await _state(t, exam: 'daroga', missing: {'daroga'});
      final obs = _Obs();
      late BuildContext ctx;
      await t.pumpWidget(_app(st, Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      }), obs));
      startTest(ctx, () => Launch.dailyQuiz(st, 'daroga'));
      await _drain(t);
      expect(find.byKey(const ValueKey('aaj_fail_missing')), findsOneWidget);
      expect(find.text(st.s.t('no_questions')), findsNothing);
      await t.pump(const Duration(seconds: 8));
      startTest(ctx, () async => TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: const []));
      await _drain(t);
      expect(find.byKey(const ValueKey('aaj_fail_empty')), findsOneWidget);
      expect(find.text(st.s.t('aaj_study_tab')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('आज के 50 वन-लाइनर: सामग्री न खुले तो हमेशा-लोडिंग नहीं — संदेश + दोबारा कोशिश + वापस', (t) async {
      _phone(t);
      final st = await _state(t, exam: 'daroga', missing: {'daroga'});
      final obs = _Obs();
      await t.pumpWidget(_app(st, const DailyOneLinersScreen(exam: 'daroga'), obs));
      await _drain(t);
      expect(find.byKey(const ValueKey('ol_daily_error')), findsOneWidget);
      expect(find.byKey(const ValueKey('ol_daily_retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('ol_daily_back')), findsOneWidget);
      await teardown(t);
    });
  });

  // हर मिशन-क़िस्म सही जगह खुले — सिपाही और दरोगा, हिंदी और English (सामान्य, पूरी सामग्री)
  group('हर मिशन सही जगह खुलता है', () {
    for (final exam in ['sipahi', 'daroga']) {
      for (final lang in ['hi', 'en']) {
        testWidgets('$exam $lang: नोट्स · वन-लाइनर · करंट अफ़ेयर्स · MCQ गेम · पूरा पेपर', (t) async {
          _phone(t);
          final st = await _state(t, exam: exam, lang: lang);
          final obs = _Obs();
          await t.pumpWidget(_app(st, const TodayTab(), obs));
          await _drain(t);
          expect(find.byKey(const ValueKey('home_exam_fallback')), findsNothing);
          final ids = [for (final m in st.mission(exam)) m.id];
          expect(ids, containsAll(['notes', 'ol', 'quiz', 'paper', 'room', 'arcade', 'ca']));
          Future<void> tapMission(String id) async {
            obs.pushed.clear();
            await t.ensureVisible(find.byKey(ValueKey('mission_bar_$id')));
            await t.tap(find.byKey(ValueKey('mission_bar_$id')));
            await _drain(t, 10);
          }

          Future<void> back() async {
            navigatorPop(t);
            await _drain(t, 3);
          }

          await tapMission('notes');
          expect(find.byType(NotesScreen), findsOneWidget, reason: '$exam मिशन 1');
          await back();
          await tapMission('ol');
          expect(find.byType(OneLinerPager), findsOneWidget, reason: '$exam वन-लाइनर');
          await back();
          await tapMission('ca');
          expect(find.byType(CurrentAffairsScreen), findsOneWidget);
          await back();
          for (final id in ['quiz', 'paper']) {
            await tapMission(id);
            expect(find.byType(SnackBar), findsNothing, reason: '$exam $lang $id: "प्रश्न नहीं मिले" नहीं आना चाहिए');
            expect(obs.pushed, isNotEmpty, reason: '$exam $lang $id कुछ खुले');
            await back();
          }
          await teardown(t);
        });
      }
    }
  });
}

void navigatorPop(WidgetTester t) {
  final nav = t.state<NavigatorState>(find.byType(Navigator).first);
  nav.popUntil((r) => r.isFirst);
}
