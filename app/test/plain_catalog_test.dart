// लाइट का सादा रूप: वे popup, शीट, सूचना, ख़ाली और लोड वाली हालत जो किसी और चित्र-टेस्ट में नहीं आतीं।
// निदेशक, 27 दिसं: "बार-बार बताना न पड़े कि यहाँ पर रह गया।" सूची: python3 tools/plain_inventory.py <चित्र-फ़ोल्डर>
// हर एक पर वही कसौटी: मंज़ूर रंग, कटे कोने/चमक/ढाल नहीं, पाठ साफ़।
import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/room.dart';
import 'package:oprep/core/theme_mode.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/placeholder.dart';
import 'package:oprep/pdf/mock_pdf.dart' show MockPdfDoc;
import 'package:oprep/screens/alfa_soon.dart';
import 'package:oprep/engine/builder.dart' show OneLinerItem;
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/mock_pdf.dart';
import 'package:oprep/screens/notes.dart' show ReaderTopBar;
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/placement.dart';
import 'package:oprep/screens/qfilter_sheet.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep/screens/study_suggest.dart';
import 'package:oprep/screens/subject.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/screens/topic_trend.dart';
import 'package:oprep/widgets/charts.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/gfx/ds.dart' show GlowRing;
import 'package:oprep/widgets/note_view.dart';
import 'package:oprep/widgets/old_code_row.dart';
import 'package:oprep/widgets/social_ui.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/widgets/progress/achievements.dart';
import 'package:oprep/widgets/progress/badges.dart';
import 'package:oprep/widgets/progress/sections.dart' show EmptyHint;
import 'package:oprep/widgets/rewards.dart';
import 'package:oprep/widgets/share_card.dart';
import 'package:oprep/widgets/top_banner.dart';
import 'package:oprep/widgets/topic_picker.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeNeed, ArcadeNeedReason, ArcadeStrings, showArcadeNeedFallback, showMcqResumeDialog;
import 'package:oprep_avatar/oprep_avatar.dart';
import 'package:oprep_physical/src/widgets/celebration.dart' show CelebrationBurst;
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'aaj_feedback_test.dart' show fonts;
import 'flutter_test_config.dart' show lowContrast;
import 'plain_check.dart';
import 'screens_test.dart' as x;

const _out = String.fromEnvironment('LOOK_OUT');
const _shot = ValueKey('cat_shot');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);
  tearDown(() => Duo.light = Duo.simple = false);

  late AppState st;
  late Manifest m;
  Future<void> start(WidgetTester t) async {
    addTearDown(t.view.reset);
    t.view.physicalSize = const Size(720, 1600);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    st = await x.seeded(t, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_me')));
    m = (await t.runAsync(() => st.repo.manifest('sipahi')))!;
  }

  Future<List<String>> look(WidgetTester t, String name) async {
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump(const Duration(milliseconds: 60));
    }
    final bad = <String>[];
    final (px, w, h) = (await t.runAsync(() async {
      final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(_shot)).toImage();
      final r = ((await img.toByteData())!, img.width, img.height);
      img.dispose();
      return r;
    }))!;
    for (final r in lowContrast(px, w, h, min: 2.6, inkRule: false)) {
      if (r.startsWith('BAD') && !r.contains('\t₹\t')) bad.add('$name धुंधला: ${r.replaceAll('\t', ' ')}');
    }
    final off = offPalette(px, w, h);
    if (off != null) bad.add('$name मंज़ूर रंगों से बाहर: #${off.$3} ${off.$1} पिक्सेल, ${off.$2}');
    bad.addAll(plainShapeFaults(WidgetsBinding.instance.rootElement!).map((e) => '$name $e'));
    if (_out.isNotEmpty) await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/catalog_$name.png'));
    Object? e;
    while ((e = t.takeException()) != null) {
      bad.add('$name: ${'$e'.split('\n').first}');
    }
    return bad;
  }

  testWidgets('सूचना, शीट, popup, ख़ाली, लोड', (t) async {
    await start(t);
    final su = m.subjects.first, ch = su.chapters.first, tp = ch.topics.first;
    final pick = StudyPick(subject: su, chapter: ch, topic: tp, scope: PickScope.topic, tab: 0);
    final def = kBadges.first;
    final ol = (await t.runAsync(() => st.repo.oneliners('sipahi', su.id)))!;
    final pops = <String, void Function(BuildContext)>{
      'पंक्ति_पर_जाएँ': (c) => showLineJump(c, total: 40, now: 12),
      'रूम_सार': (c) => showRoomSummary(
          c, RoomSummary(startMs: 0, endMs: 1, studiedSec: 3600, goalSec: 7200, topics: ['sipahi|${tp.id}'], reached: true, surprise: 20)),
      'तथ्य_शीट': (c) => showFactsSheet(c, text: 'हड़प्पा सभ्यता कांस्य युग की थी', facts: const ['लोथल: गोदीबाड़ा', 'कालीबंगा: जुते खेत'], onNotes: () {}),
      'मिस्टेक्स_ख़ाली': showMistakesEmpty,
      'माइलस्टोन': (c) => showMilestone(c, '10 सही लगातार'),
      'बिल्ला_मिला': (c) => showBadgePopup(c, BadgeStatus(def, def.target, def.target, true), st.s),
      'बिल्ला_बाकी': (c) => showBadgePopup(c, BadgeStatus(def, 0, def.target, false), st.s),
      'लगातार_दिन': (c) => showStreakCelebration(c, 7),
      'पढ़ाई_सुझाव': (c) => showStudySuggestions(c),
      'पढ़ाई_सुझाव_समय': (c) => showStudySuggestions(c, timeCap: true),
      'टॉपिक_शीट': (c) => showTopicSheet(c, exam: 'sipahi', m: m, sel: const FinderSel(), pick: pick, onPick: (_) {}),
      'ग़लती_सूचना': (c) => errorToast(c, 'इंटरनेट नहीं है। दोबारा कोशिश करें।'),
      'टेस्ट_नहीं_खुला': (c) => launchFailNote(c, missing: false, retry: () {}),
      'टेस्ट_फ़ाइल_नहीं': (c) => launchFailNote(c, missing: true),
      'पक्का': (c) => confirm(c, 'बाहर निकलें?', 'अब तक के उत्तर सहेज लिए गए हैं।', 'हाँ, निकलें'),
      'गेम_सिक्के_कम': (c) => showArcadeNeedFallback(c, const ArcadeNeed(reason: ArcadeNeedReason.coins, gameId: 'math_dash', coinsShort: 20),
          lang: 'hi', showProOffer: true, onEarnCoins: () {}, onOpenPro: () {}),
      'गेम_समय_पूरा': (c) => showArcadeNeedFallback(c, const ArcadeNeed(reason: ArcadeNeedReason.timeCap, gameId: 'math_dash'),
          lang: 'hi', showProOffer: true, onEarnCoins: () {}, onOpenPro: () {}),
      'पीडीएफ़_चुनें': (c) => pickNotePdf(c, const [(key: 'a', title: 'पाषाण काल'), (key: 'b', title: 'सिंधु घाटी सभ्यता')]),
      'विषय_चुनें': (c) => pickStudySubject(c, m: m, sel: const FinderSel(), current: su.id, onChanged: (_) {}),
      'सूची_से_चुनें': (c) => pickFromList<int>(c, title: 'ज़िला चुनें', items: const [(1, 'किशनगंज'), (2, 'पटना'), (3, 'गया')], current: 2, icon: Icons.place_rounded),
      'समय_चुनें': (c) => showTimePicker(context: c, initialTime: const TimeOfDay(hour: 19, minute: 30)),
      'तारीख़_चुनें': (c) => showDatePicker(context: c, initialDate: DateTime(2026, 12, 27), firstDate: DateTime(2026), lastDate: DateTime(2028)),
      'अधूरा_टेस्ट': (c) => showMcqResumeDialog(c, const ArcadeStrings('hi'), done: 4),
      'स्तर_बढ़ाएँ': (c) => showModalBottomSheet<void>(
          context: c, showDragHandle: true, builder: (_) => const SafeArea(child: Padding(padding: EdgeInsets.all(16), child: LevelUpCard()))),
      'बटन_वाली_सूचना': (c) => ScaffoldMessenger.of(c).showSnackBar(
          SnackBar(content: const Text('किसी दोस्त को चैलेंज दें'), action: SnackBarAction(label: 'चैलेंज', onPressed: () {}))),
      'मेन्यू': (c) => showMenu<int>(
          context: c, position: const RelativeRect.fromLTRB(120, 80, 10, 0), items: const [PopupMenuItem(value: 1, child: Text('नाम बदलें')), PopupMenuItem(value: 2, child: Text('मिटाएँ'))]),
      'सिक्के_मिले': (c) => CoinBurst.show(c, amount: 20),
      'लेवल_बढ़ा': (c) => showLevelUp(c, level: WarriorLevel.values[3], from: WarriorLevel.values[2]),
      'लेवल_बढ़ा_ऊपर': (c) => showLevelUp(c, level: WarriorLevel.values.last, from: WarriorLevel.values[5]),
    };
    final pages = <String, Widget Function()>{
      'लोड_और_ख़ाली': () => Scaffold(
            body: ListView(padding: const EdgeInsets.all(12), children: [
              const SizedBox(height: 90, child: Loading()),
              const SizedBox(height: 150, child: EmptyNote('अभी कुछ नहीं')),
              EmptyHint(icon: Icons.insights_rounded, text: 'पहला टेस्ट दें, फिर चार्ट यहाँ दिखेगा', action: 'टेस्ट दें', onAction: () {}),
              const SizedBox(height: 260, child: EmptyState(text: 'यहाँ अभी कुछ नहीं')),
              const OldCodeRow(),
            ]),
          ),
      'जल्द_आ_रहा': () => const ComingSoonScreen(titleKey: 'tt_title', bodyKey: 's7_lt_room_gone', icon: Icons.schedule_rounded),
      'टॉपिक_ट्रेंड': () => TopicTrendScreen(exam: 'sipahi', pick: pick),
      'विषय': () => SubjectScreen(exam: 'sipahi', subject: su),
      'जल्द_नोट्स': () => AlfaSoonScreen(exam: 'sipahi', kind: 0, pick: pick),
      'करंट_अफ़ेयर्स': () => const CurrentAffairsScreen(),
      'वन_लाइनर_रोज़': () => const DailyOneLinersScreen(exam: 'sipahi'),
      'वन_लाइनर_पन्ना': () => OneLinerPager(exam: 'sipahi', title: tp.name('hi'), items: [for (final o in ol.take(6)) OneLinerItem.ol(o)]),
      'स्तर_जाँच': () => const PlacementScreen(exam: 'sipahi'),
      'पीडीएफ़_बन_रही': () => MockPdfScreen(title: 'मॉक PDF', load: () => Completer<MockPdfDoc?>().future),
      'पीडीएफ़_नहीं_बनी': () => MockPdfScreen(title: 'मॉक PDF', load: () async => null),
      'पट्टी_चार्ट': () => Scaffold(
            body: ListView(padding: const EdgeInsets.all(12), children: const [
              HBars(items: [('इतिहास', 82), ('भूगोल', 48), ('विज्ञान', 15)]),
              Center(child: GlowRing(from: .2, to: .7, child: Text('70%'))),
            ]),
          ),
      'दौड़_रिकॉर्ड': () => Scaffold(body: CelebrationBurst(title: 'नया रिकॉर्ड!', sub: '1600 मीटर · 5:48', still: true, onDone: () {})),
      'शेयर_बिल्ला': () => ShareCardScreen(ach: ShareAch.badge(name: 'पहला क़दम')),
      'शेयर_लगातार': () => ShareCardScreen(ach: ShareAch.streak(days: 7)),
      'शेयर_रैंक': () => ShareCardScreen(ach: ShareAch.rank(rank: 2, exam: 'बिहार पुलिस सिपाही')),
    };
    final bad = <String>[];
    Future<void> open(Widget w) async {
      st.setLook('white');
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(LookScope(st: st, child: RepaintBoundary(key: _shot, child: x.app(st, w))));
      await t.pump();
    }

    for (final e in pages.entries) {
      await open(e.value());
      bad.addAll(await look(t, e.key));
    }
    for (final e in pops.entries) {
      await open(const Scaffold(body: SizedBox.expand(key: ValueKey('host'))));
      // यह पट्टी "कम एनिमेशन" में पलक झपकते चली जाती है
      t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: e.key != 'माइलस्टोन');
      e.value(t.element(find.byKey(const ValueKey('host'))));
      bad.addAll(await look(t, e.key));
      await t.pump(const Duration(seconds: 12));
    }
    // अपने ही बटन से खुलने वाली शीट
    await open(const Scaffold(body: RoomTab()));
    bad.addAll(await look(t, 'स्टडी_रूम'));
    t.widget<RoomStopwatch>(find.byType(RoomStopwatch)).onPickGoal!();
    bad.addAll(await look(t, 'रूम_लक्ष्य'));
    await open(const Scaffold(body: Align(alignment: Alignment.topCenter, child: ReaderTopBar())));
    await t.tap(find.byKey(const ValueKey('reader_bright')));
    bad.addAll(await look(t, 'पढ़ने_की_रोशनी'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
    expect(bad, isEmpty, reason: bad.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 6)));
}
