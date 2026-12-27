// थीम बदलना (निदेशक, 25 दिसं: "पूरे ऐप में लाइट थीम का विकल्प भी"): हर मुख्य पन्ना और popup खुला रखकर डार्क → लाइट → डार्क।
// कसौटी: (1) बदलने के बाद चित्र वही जो उसी थीम में नया खोलने पर बनता है (कोई अटका रंग नहीं); (2) लाइट में हिंदी और
// English दोनों में कोई पाठ पृष्ठभूमि में घुला नहीं।
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/theme_mode.dart';
import 'package:oprep/screens/about.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/screens/coinloot.dart';
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/eligibility.dart';
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/exam_analysis.dart';
import 'package:oprep/screens/exam_info.dart';
import 'package:oprep/screens/inbox.dart';
import 'package:oprep/screens/jobs.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/onboarding.dart' show ProfileEditScreen;
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/privacy.dart';
import 'package:oprep/screens/qa.dart';
import 'package:oprep/screens/qfilter_sheet.dart';
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/subject.dart';
import 'package:oprep/screens/syllabus.dart';
import 'package:oprep/screens/topic.dart';
import 'package:oprep/core/plain_web.dart';
import 'package:oprep/screens/ai_lesson_light.dart';
import 'package:oprep/screens/mind_map.dart' show mindMapShimJs;
import 'package:oprep/widgets/rewards.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, TouchReach;

import 'aaj_feedback_test.dart' show fonts;
import 'flutter_test_config.dart' show lowContrast;
import 'plain_check.dart';
import 'screens_test.dart' as x;
import 'screens_test.dart' show seeded;

const _shot = ValueKey('look_shot');
Widget app(AppState st, Widget home) => LookScope(st: st, child: RepaintBoundary(key: _shot, child: TouchReach(child: x.app(st, home))));

/// स्क्रीन के सारे पाठ (अंक और समय हटाकर)
List<String> _texts() {
  final l = [
    for (final e in find.byType(RichText).evaluate())
      (e.widget as RichText).text.toPlainText(includePlaceholders: false).replaceAll(RegExp(r'[0-9:]+'), '#').trim(),
  ]..removeWhere((x) => x.isEmpty);
  return l..sort();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);
  setUpAll(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : true));

  late AppState st;
  late Manifest m;
  Future<void> start(WidgetTester t) async {
    addTearDown(t.view.reset);
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    st = await seeded(t, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_me')));
    await t.runAsync(() async {
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_bihar');
    });
    m = (await t.runAsync(() => st.repo.manifest('sipahi')))!;
  }

  /// पाठ ठहरने तक (फ़ाइलें असली समय में खुलती हैं)
  Future<void> go(WidgetTester t) async {
    var last = <String>[], same = 0;
    for (var i = 0; i < 40 && (i < 8 || same < 6); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 120));
      final now = _texts();
      same = listEquals(now, last) ? same + 1 : 0;
      last = now;
    }
  }

  Future<(ByteData, int, int)> shot(WidgetTester t) async => (await t.runAsync(() async {
        final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(_shot)).toImage();
        final px = (await img.toByteData())!;
        final r = (px, img.width, img.height);
        img.dispose();
        return r;
      }))!;

  /// दो चित्रों में साफ़ अलग पिक्सेल, प्रति हज़ार
  double diff(ByteData a, ByteData b) {
    var n = 0;
    for (var i = 0; i < a.lengthInBytes; i += 4) {
      final d = (a.getUint8(i) - b.getUint8(i)).abs() + (a.getUint8(i + 1) - b.getUint8(i + 1)).abs() + (a.getUint8(i + 2) - b.getUint8(i + 2)).abs();
      if (d > 36) n++;
    }
    return n * 4000 / a.lengthInBytes;
  }

  /// [open] हर बार नया खोलता है। लौटता है: अटके रंग / डूबे पाठ
  Future<List<String>> check(WidgetTester t, String name, Future<void> Function() open) async {
    final bad = <String>[];
    final fresh = <String, ByteData>{};
    for (final (look, lang) in [('white', 'en'), ('white', 'hi'), ('light', 'hi'), ('dark', 'hi')]) {
      st
        ..setLang(lang)
        ..setLook(look);
      await t.pumpWidget(const SizedBox());
      await open();
      await go(t);
      expect((Duo.light, Duo.simple), (look != 'dark', look == 'white'));
      final (px, w, h) = await shot(t);
      if (lang == 'hi') fresh[look] = px;
      if (look == 'white') {
        for (final r in lowContrast(px, w, h, min: 2.6, inkRule: false)) {
          // "₹" सिक्के की नक्काशी है, पढ़ने का पाठ नहीं; दोनों थीम में एक जैसी
          if (r.startsWith('BAD') && !r.contains('\t₹\t')) bad.add('$name [$lang] धुंधला: ${r.replaceAll('\t', ' ')}');
        }
        // लाइट का सादा रूप (निदेशक, 27 दिसं): केवल सफ़ेद, नीला, लाल, हरा, काला; कटे कोने, चमक, ढाल नहीं
        final off = offPalette(px, w, h);
        // इस शीट के नमूने छात्र के चुनने वाले पढ़ने के रंग (सेपिया, रात…) हैं, ऐप का रंग नहीं
        if (off != null && name != 'पढ़ने का रूप') bad.add('$name [$lang] मंज़ूर रंगों से बाहर: #${off.$3} ${off.$1} पिक्सेल, ${off.$2}');
        bad.addAll(plainShapeFaults(WidgetsBinding.instance.rootElement!).map((x) => '$name [$lang] $x'));
        if (lang == 'hi') bad.addAll(thinTouchFaults(t).map((x) => '$name $x'));
      }
    }
    if (diff(fresh['white']!, fresh['dark']!) < 250) bad.add('$name: सफ़ेद और डार्क लगभग एक जैसे');
    if (diff(fresh['white']!, fresh['light']!) < 100) bad.add('$name: सफ़ेद और लाइट लगभग एक जैसे');
    // पन्ना डार्क में खुला है
    for (final look in ['light', 'white', 'dark', 'white', 'light', 'dark']) {
      st.setLook(look);
      await go(t);
      final d = diff((await shot(t)).$1, fresh[look]!);
      if (d > 4) bad.add('$name → $look अटका रंग: ${d.toStringAsFixed(1)}‰');
    }
    Object? e;
    while ((e = t.takeException()) != null) {
      if (!'$e'.contains('overflowed') && !'$e'.contains('Multiple exceptions')) bad.add('$name: $e'.split('\n').first);
    }
    return bad;
  }

  tearDown(() => Duo.light = Duo.simple = false);

  test('चुनाव सहेजा जाता है; माइंड मैप और AI पाठ का रूप', () {
    expect(kLooks, ['dark', 'light', 'white', 'system']);
    expect(mindMapShimJs(pro: true, light: true), contains("var want = 'light'"));
    expect(mindMapShimJs(pro: true), contains("var want = 'dark'"));
    final on = aiLessonLookJs(true);
    expect(on, contains('oprepLight'));
    expect(on.contains('\n'), isFalse, reason: 'CSS एक पंक्ति के JS-पाठ में');
    for (final css in [kPlainWebLesson, kPlainWebBot, kPlainWebMap]) {
      expect("'".allMatches(css), isEmpty, reason: 'CSS में \' हो तो JS टूटेगा');
    }
    Duo.light = true;
    expect(mindMapShimJs(pro: true, light: true), isNot(contains('oprepLight')), reason: 'पुराना लाइट: पैकेज का अपना दिन-रूप');
    expect(aiLessonLookJs(true), contains('#F3ECDA'), reason: 'पुराना लाइट');
    Duo.simple = true;
    expect(aiLessonLookJs(true), isNot(contains('#F3ECDA')));
    expect(mindMapShimJs(pro: true, light: true), contains('oprepLight'));
    expect(mindMapShimJs(pro: true), isNot(contains('oprepLight')), reason: 'डार्क जैसा था वैसा');
    expect(aiLessonLookJs(false), contains('remove'));
  });

  testWidgets('चुनी थीम ऐप दोबारा खुलने पर रहती है; पहले से डार्क', (t) async {
    await start(t);
    expect(st.look, 'dark');
    expect(st.lightLook, 'light');
    st.setLook('white');
    await t.pump(const Duration(seconds: 2));
    final w = (await t.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder), clock: Clock(DateTime(2026, 12, 25)))))!;
    expect((w.look, w.lightLook), ('white', 'white'));
    st.setLook('light');
    await t.pump(const Duration(seconds: 2));
    final again = (await t.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder), clock: Clock(DateTime(2026, 12, 25)))))!;
    expect(again.look, 'light');
    // नोट्स का रंग ऐप की थीम के साथ; छात्र ने ख़ुद चुना हो तो वही, थीम बदलने पर फिर नई थीम जैसा
    Duo.light = true;
    expect(again.readTheme, ReadTheme.light);
    again.setReadTheme(ReadTheme.sepia);
    expect(again.readTheme, ReadTheme.sepia);
    again.setLook('dark');
    Duo.light = false;
    expect(again.readTheme, ReadTheme.dark);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('छह टैब', (t) async {
    await start(t);
    final bad = <String>[];
    for (var i = 0; i < 6; i++) {
      bad.addAll(await check(t, 'टैब $i', () async {
        await t.pumpWidget(app(st, const HomeShell()));
        await t.pump();
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
      }));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
    expect(bad, isEmpty, reason: bad.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('पन्ने', (t) async {
    await start(t);
    final su = m.subjects.first, tp = su.chapters.first.topics.first;
    final pages = <String, Widget Function()>{
      'वन-लाइनर': () => OneLinersScreen(exam: 'sipahi', subject: su, topic: tp),
      'रोज़ के वन-लाइनर': () => const DailyOneLinersScreen(exam: 'sipahi'),
      'नोट्स': () => NotesScreen(exam: 'sipahi', topic: tp),
      'टॉपिक': () => TopicScreen(exam: 'sipahi', topic: tp),
      'विषय': () => SubjectScreen(exam: 'sipahi', subject: su),
      'पेपर': () => const PapersScreen(exam: 'sipahi'),
      'करेंट अफेयर्स': () => const CurrentAffairsScreen(),
      'ज़रूरी किट': () => const EssentialsScreen(exam: 'sipahi'),
      'मित्र': () => const FriendsScreen(),
      'ग्रुप': () => const GroupsScreen(),
      'सिक्का लूट': () => const CoinLootScreen(),
      'सिक्का केंद्र': () => const CoinsHubScreen(),
      'सवाल-जवाब': () => const QaScreen(exam: 'sipahi'),
      'नौकरी': () => const JobsScreen(),
      'योग्यता': () => const EligibilityScreen(),
      'परीक्षा जानकारी': () => const ExamInfoScreen(exam: 'sipahi'),
      'विश्लेषण': () => const ExamAnalysisScreen(exam: 'sipahi'),
      'सिलेबस': () => const SyllabusScreen(examId: 'sipahi'),
      'AI टीचर': () => const AiTeacherScreen(),
      'सेटिंग': () => const SettingsScreen(),
      'MY PROFILE': () => const ProfileEditScreen(),
      'निजता': () => const PrivacyScreen(),
      'ऐप के बारे में': () => const AboutScreen(),
    };
    final bad = <String>[];
    for (final e in pages.entries) {
      bad.addAll(await check(t, e.key, () => t.pumpWidget(app(st, e.value()))));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
    expect(bad, isEmpty, reason: bad.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('popup', (t) async {
    await start(t);
    final pops = <String, void Function(BuildContext)>{
      'रिकॉर्ड': (c) => showRecordPopup(c),
      'स्तर चुनें': (c) => showLevelPicker(c),
      'मिस्टेक्स ख़ाली': (c) => showMistakesEmpty(c),
      'सूचनाएँ': (c) => showInbox(c),
      'लगातार दिन': (c) => showStreakCelebration(c, 7),
      'पढ़ने का रूप': (c) => showReadThemeSheet(c),
    };
    final bad = <String>[];
    for (final e in pops.entries) {
      bad.addAll(await check(t, e.key, () async {
        await t.pumpWidget(app(st, const Scaffold(body: SizedBox(key: ValueKey('host')))));
        await t.pump();
        e.value(t.element(find.byKey(const ValueKey('host'))));
      }));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
    expect(bad, isEmpty, reason: bad.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 8)));
}
