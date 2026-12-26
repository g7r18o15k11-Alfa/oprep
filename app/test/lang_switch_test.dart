// भाषा बदलना (निदेशक, 25 दिसं: "हिंदी चुनी, फिर भी पॉपअप और पूरा ऐप English में"): हर मुख्य पन्ना और popup खुला रखकर
// हिंदी → English → हिंदी। कसौटी: बदलने के बाद वही पाठ हों जो उसी भाषा में नया खोलने पर होते हैं (कोई अटकी पंक्ति नहीं)।
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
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
import 'package:oprep/widgets/rewards.dart';

import 'screens_test.dart' show seeded, app;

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

  /// [open] हर बार नया खोलता है। लौटता है: अटके/बदले पाठ
  Future<List<String>> check(WidgetTester t, String name, Future<void> Function() open) async {
    final bad = <String>[];
    final fresh = <String, List<String>>{};
    for (final l in ['en', 'hi']) {
      st.setLang(l);
      await t.pumpWidget(const SizedBox());
      await open();
      await go(t);
      fresh[l] = _texts();
    }
    if (fresh['hi']!.length < 2) bad.add('$name: पन्ना खुला ही नहीं ${fresh['hi']}');
    // पन्ना हिंदी में खुला है
    for (final l in ['en', 'hi', 'en']) {
      st.setLang(l);
      await go(t);
      final now = _texts(), want = fresh[l]!;
      final stuck = now.where((x) => !want.contains(x)).toSet(), miss = want.where((x) => !now.contains(x)).toSet();
      if (stuck.isNotEmpty || miss.isNotEmpty) bad.add('$name → $l अटका: ${stuck.take(6).toList()} नहीं आया: ${miss.take(6).toList()}');
    }
    Object? e;
    while ((e = t.takeException()) != null) {
      // यहाँ असली फ़ॉन्ट नहीं, इसलिए चौड़ाई की शिकायत मायने नहीं रखती (वह layout के टेस्ट देखते हैं)
      if (!'$e'.contains('overflowed') && !'$e'.contains('Multiple exceptions')) bad.add('$name: $e'.split('\n').first);
    }
    return bad;
  }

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
  }, timeout: const Timeout(Duration(minutes: 4)));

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
  }, timeout: const Timeout(Duration(minutes: 4)));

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
  }, timeout: const Timeout(Duration(minutes: 4)));
}
