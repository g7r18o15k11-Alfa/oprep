// v0.3.6 "सरल ऐप" (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md): "आज" पर सिर्फ़ काम, हर हिस्सा अपने डिब्बे में,
// पढ़ाई/स्टडी रूम/प्रगति सरल, onboarding के खाने साफ़। (पुराना today_redesign_test.dart इसकी जगह हटा।)
import 'dart:math' show pow;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/engine/mission.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/onboarding.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/today/today_tasks.dart';
import 'package:oprep/widgets/today/job_alerts.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/screens/jobs.dart' show openJobsFor;

import 'screens_test.dart' show seeded, app, settle, teardown, testNow;
import 'ui_v031_test.dart' show phone;

Future<void> tapKey(WidgetTester t, String k) async {
  await t.ensureVisible(find.byKey(ValueKey(k)));
  await settle(t);
  await t.tap(find.byKey(ValueKey(k)));
  await settle(t);
}

Future<void> pumpTab(WidgetTester t, AppState st, Widget tab) async {
  await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: tab))));
  await settle(t);
}

List<String> missionOrder(WidgetTester t) {
  final ids = <String>[];
  for (final e in find.byWidgetPredicate((w) {
    final k = w.key is ValueKey ? '${(w.key as ValueKey).value}' : '';
    return k.startsWith('mission_') && k != 'mission_list' && !k.startsWith('mission_bar_');
  }).evaluate()) {
    final id = '${(e.widget.key as ValueKey).value}'.substring(8);
    if (!ids.contains(id)) ids.add(id);
  }
  return ids;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('engine: करंट अफ़ेयर्स मिशन का काम', () {
    testWidgets('caToday → ज़रूरी काम "ca" (PET आख़िर में ही)', (t) async {
      final st = await seeded(t);
      final now = DateTime(2026, 12, 7, 9);
      final items = buildMission(now, st.progress, petExam: true, physicalReady: true, caToday: true);
      final ca = items.firstWhere((i) => i.id == 'ca');
      expect(ca.optional, false);
      expect(items.last.id, 'pet');
      expect(buildMission(now, st.progress, petExam: true, physicalReady: true).any((i) => i.id == 'ca'), false);
      await teardown(t);
    });
  });

  group('आज: सिर्फ़ काम, हर हिस्सा अपने डिब्बे में', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang: हेडर · पढ़ाई-डिब्बा · मिशन-डिब्बा; पुराने खाने नहीं', (t) async {
        phone(t);
        final st = await seeded(t, lang: lang);
        await pumpTab(t, st, const TodayTab());
        for (final k in ['study_today', 'home_mission', 'mission_list']) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
        }
        // निदेशक (दूसरा फ़ीडबैक भाग 2): नाम/अवतार/सिक्के वाली पट्टी अब HomeShell की साझा PlayerBar में — पन्ने में दोहराई नहीं
        for (final k in ['home_header', 'home_avatar', 'home_name']) {
          expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
        }
        // दूसरे घरों में गए
        for (final k in ['tile_ca', 'tile_jobs', 'tile_pet', 'home_exam_badge', 'home_weekly_mock']) {
          expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
        }
        expect(find.byType(CampusCard), findsNothing);
        // क्रम (निदेशक, 25 दिसं): ग़लतियाँ सबसे ऊपर → नोट्स → वन-लाइनर → करंट अफ़ेयर्स → क्विज़…; करंट अफ़ेयर्स का काम मौजूद (अंक है)
        expect(st.feeds.ca, isNotNull);
        final order = missionOrder(t);
        expect(order.take(3), ['fix', 'weak', 'notes']);
        expect(order.indexOf('ol'), lessThan(order.indexOf('ca')));
        expect(order, contains('ca'));
        // v0.3.8: सारे काम हमेशा दिखते हैं (पूरा हुआ क्विज़ भी), कोई तह नहीं
        expect(find.byKey(const ValueKey('mission_quiz')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_done_fold')), findsNothing);
        expect(find.byKey(const ValueKey('home_next_task')), findsNothing);
        await teardown(t);
      });
    }

    testWidgets('नाम · @username हेडर में', (t) async {
      phone(t);
      final st = await seeded(t);
      // नाम-पट्टी अब HomeShell की साझा PlayerBar में
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      // v0.3.7: पहली पंक्ति नाम, दूसरी @username (अलग Text)
      final txt = [for (final w in t.widgetList<Text>(find.descendant(of: find.byKey(const ValueKey('home_name')), matching: find.byType(Text)))) w.data ?? ''].join(' ');
      expect(txt, contains('आरव कुमार'));
      await teardown(t);
    });

    testWidgets('करंट अफ़ेयर्स का काम → स्क्रीन; CA-कार्ड पढ़ने पर काम पूरा', (t) async {
      phone(t);
      final st = await seeded(t);
      await pumpTab(t, st, const TodayTab());
      await tapKey(t, 'mission_ca');
      expect(find.byType(CurrentAffairsScreen), findsOneWidget);
      // 10 कार्ड तक scroll
      for (var i = 0; i < 30 && !st.progress.tasksToday.contains('ca'); i++) {
        await t.drag(find.byType(Scrollable).last, const Offset(0, -700));
        await settle(t);
      }
      expect(st.progress.tasksToday, contains('ca'));
      expect(st.mission().firstWhere((m) => m.id == 'ca').done, true);
      await teardown(t);
    });

    testWidgets('रविवार: आज का साप्ताहिक मॉक "आज के ख़ास काम" में', (t) async {
      phone(t);
      final st = await seeded(t);
      st.clock.set(DateTime(2026, 12, 6, 10)); // रविवार
      await pumpTab(t, st, const TodayTab());
      expect(find.byKey(const ValueKey('mission_mock')), findsOneWidget);
      // गेम-रूप: अलग "आज के ख़ास काम" शीर्षक नहीं — ख़ास काम पतली पट्टियाँ
      await teardown(t);
    });

    testWidgets('सोमवार (सिपाही): PET का काम; NTPC में नहीं', (t) async {
      phone(t);
      final st = await seeded(t);
      st.clock.set(DateTime(2026, 12, 7, 10)); // सोमवार
      expect(st.mission().any((m) => m.id == 'pet'), true);
      st.currentExam = 'ntpc';
      expect(st.mission('ntpc').any((m) => m.id == 'pet'), false);
      await teardown(t);
    });

    testWidgets('बहुत काम हों तो "और दिखाएँ"; शुरुआती स्तर पर Essential काम', (t) async {
      phone(t);
      final st = await seeded(t);
      st.clock.set(DateTime(2026, 12, 7, 10));
      st.progress.doneByDay.clear();
      await pumpTab(t, st, const TodayTab());
      // v0.3.8: कोई "और दिखाएँ" नहीं — हर काम का अपना क्रमांक
      for (final m in st.mission()) {
        expect(find.byKey(ValueKey('mission_${m.id}')), findsOneWidget, reason: m.id);
      }
      expect(find.byKey(const ValueKey('home_more')), findsNothing);
      await teardown(t);
    });

    testWidgets('320 dp + 130% अक्षर: कोई overflow नहीं (hi/en)', (t) async {
      for (final lang in ['hi', 'en']) {
        phone(t, w: 320, h: 720);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(320, 720), textScaler: TextScaler.linear(1.3)),
          child: app(st, const Scaffold(body: TodayTab())),
        ));
        await settle(t);
        await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
        await settle(t);
        expect(t.takeException(), isNull);
        await teardown(t);
      }
    });

    testWidgets('पुराने छात्र को एक बार: "बाकी सब मेनू में" — ✕ से हमेशा के लिए बंद', (t) async {
      phone(t);
      final st = await seeded(t);
      st.store.write(MovedHint.storeKey, {'n': 0, 'closed': false});
      await pumpTab(t, st, const TodayTab());
      expect(find.byKey(const ValueKey('home_moved_hint')), findsOneWidget);
      await t.tap(find.descendant(of: find.byKey(const ValueKey('home_moved_hint')), matching: find.byIcon(Icons.close_rounded)));
      await settle(t);
      expect(find.byKey(const ValueKey('home_moved_hint')), findsNothing);
      expect(st.store.read(MovedHint.storeKey)?['closed'], true);
      await teardown(t);
    });
  });

  group('नई भर्ती का ध्यान-popup', () {
    testWidgets('पहली बार: सिर्फ़ जल्द बंद होने वाली; फिर हर नई एक बार; ≤3 दिन पर एक बार और', (t) async {
      final st = await seeded(t);
      st.store.write(JobAlerts.storeKey, ''); // read() = null (पहली बार)
      final open = [for (final (j, _) in openJobsFor(st)) j];
      expect(open, isNotEmpty);
      final q = AttentionQueue();
      JobAlerts.check(st, queue: q);
      final soon = open.where((j) => (j.daysLeft(st.now) ?? 99) <= JobAlerts.soonDays).toList();
      expect(q.items.length, soon.length);
      // दोबारा: कोई दोहराव नहीं
      q.clear();
      JobAlerts.check(st, queue: q);
      expect(q.items, isEmpty);
      // एक भर्ती "नई" (अभी तक न देखी)
      final far = open.lastWhere((j) => (j.daysLeft(st.now) ?? 0) > JobAlerts.soonDays, orElse: () => open.last);
      final m = st.store.read(JobAlerts.storeKey)!;
      st.store.write(JobAlerts.storeKey, {'new': [for (final x in m['new'] as List) if (x != far.id) x], 'soon': m['soon']});
      JobAlerts.check(st, queue: q);
      expect(q.items.map((i) => i.id), ['job:${far.id}']);
      expect(q.items.single.title, anyOf(st.s.t('ja_new'), contains(st.s.t('ja_soon_today').substring(0, 8))));
      await teardown(t);
    });
  });

  group('पढ़ाई / स्टडी रूम / प्रगति', () {
    testWidgets('पढ़ाई (v0.3.7): क़दम-1 डिब्बे के अंदर ही तीन बटन; अलग टॉपिक-कार्ड/स्तर-चुनाव नहीं; Essential/CA/परीक्षा-दें मेनू में', (t) async {
      phone(t);
      final st = await seeded(t);
      await pumpTab(t, st, const StudyTab());
      expect(find.byKey(const ValueKey('finder_picker')), findsOneWidget);
      final box = find.byKey(const ValueKey('study_step1'));
      for (final k in ['study_go_notes', 'study_go_ol', 'study_go_mcq']) {
        expect(find.descendant(of: box, matching: find.byKey(ValueKey(k))), findsOneWidget, reason: k);
      }
      for (final k in ['topic_card', 'pk_path_caption', 'lvl_1', 'lvl_all']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      for (final k in ['essentials_tile', 'ca_shortcut', 'te_papers']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      await t.scrollUntilVisible(find.byKey(const ValueKey('study_more_in_menu')), 300);
      expect(find.byKey(const ValueKey('study_more_in_menu')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('स्टडी रूम (दौर 2): क़दम 1 विषय-टॉपिक · क़दम 2 क्या पढ़ेंगे · घड़ी नीचे · आँकड़े/किताब-पंक्ति नहीं', (t) async {
      phone(t);
      final st = await seeded(t);
      await pumpTab(t, st, const RoomTab());
      expect(find.byKey(const ValueKey('room_step1')), findsOneWidget);
      expect(find.byKey(const ValueKey('room_step2')), findsOneWidget);
      expect(find.byKey(const ValueKey('topic_card')), findsNothing);
      expect(find.text(st.s.t('study_stats')), findsNothing);
      expect(find.byKey(const ValueKey('room_self_row')), findsNothing);
      final y1 = t.getTopLeft(find.byKey(const ValueKey('room_step1'))).dy;
      final y2 = t.getTopLeft(find.byKey(const ValueKey('room_step2'))).dy;
      final y3 = t.getTopLeft(find.byKey(const ValueKey('room_clock'))).dy;
      expect(y1 < y2 && y2 < y3, isTrue, reason: 'क्रम: विषय → क्या पढ़ेंगे → स्टॉप-वॉच');
      await teardown(t);
    });

    testWidgets('प्रगति: दुकान/पावर-अप पंक्ति नहीं; बिल्ले सिमटे; महीना · अब तक', (t) async {
      phone(t);
      final st = await seeded(t);
      ProgressTab.tipsEnabled = false;
      ProgressTab.debugOpenAll = true; // दौर 2: "महीना · अब तक" अब ढहने वाले स्टडी-टाइम खंड में
      addTearDown(() {
        ProgressTab.tipsEnabled = true;
        ProgressTab.debugOpenAll = false;
      });
      await pumpTab(t, st, const ProgressTab());
      expect(find.text(st.s.t('avatar_shop')), findsNothing);
      await t.scrollUntilVisible(find.byKey(const ValueKey('pg_month_all')), 300);
      expect(find.byKey(const ValueKey('pg_month_all')), findsOneWidget);
      // v0.3.8: बिल्ले इस पन्ने पर नहीं
      expect(find.byKey(const ValueKey('pg_badges_all')), findsNothing);
      await teardown(t);
    });
  });

  group('onboarding: साफ़ खाने, सही चरण-गिनती', () {
    Profile adult() => Profile()
      ..dob = '2005-06-15'
      ..exams = ['sipahi'];

    // (4 दिसंबर 2026: सबसे पहले "भाषा" चरण जुड़ा — इसलिए हर गिनती एक आगे)
    testWidgets('वयस्क: चरण 3/5; नाम ख़ाली → उसी खाने पर ग़लती; शारीरिक माप बंद', (t) async {
      phone(t);
      final st = await seeded(t, onboarded: false, profile: adult());
      await t.pumpWidget(app(st, const OnboardingFlow(startStep: 1)));
      await settle(t);
      expect(find.text('${st.s.f('ob_step', {'n': 3, 't': 5})} · ${st.s.t('ob_sn_1')}'), findsOneWidget);
      expect(find.byKey(const ValueKey('pf_sec_about')), findsOneWidget);
      expect(find.byKey(const ValueKey('pf_height')), findsNothing);
      await t.tap(find.text(st.s.t('next')));
      await settle(t);
      expect(find.descendant(of: find.byKey(const ValueKey('pf_sec_about')), matching: find.text(st.s.t('ob_need_name'))), findsOneWidget);
      await t.pump(const Duration(seconds: 5)); // toast हटे
      await t.scrollUntilVisible(find.byKey(const ValueKey('pf_body_toggle')), 300, scrollable: find.byType(Scrollable).first);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('pf_body_toggle')));
      await settle(t);
      expect(find.byKey(const ValueKey('pf_height')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('18 से कम: अनुमति चरण 4/6; ✓ के बिना कारण दिखे', (t) async {
      phone(t);
      final minor = Profile()
        ..name = 'रिया'
        ..dob = '2010-02-01'
        ..gender = 'F'
        ..exams = ['sipahi'];
      final st = await seeded(t, onboarded: false, profile: minor);
      await t.pumpWidget(app(st, const OnboardingFlow(startStep: 2)));
      await settle(t);
      expect(find.text('${st.s.f('ob_step', {'n': 4, 't': 6})} · ${st.s.t('ob_sn_2')}'), findsOneWidget);
      expect(find.byKey(const ValueKey('ob_need_tick')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('consent_box')));
      await settle(t);
      expect(find.byKey(const ValueKey('ob_need_tick')), findsNothing);
      await teardown(t);
    });

    test('खाने का किनारा पन्ने पर ≥3:1, भराव पन्ने से अलग', () {
      double lum(Color c) {
        double ch(double v) => v <= .04045 ? v / 12.92 : pow((v + .055) / 1.055, 2.4).toDouble();
        return .2126 * ch(c.r) + .7152 * ch(c.g) + .0722 * ch(c.b);
      }

      double cr(Color a, Color b) {
        final x = lum(a), y = lum(b);
        return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
      }

      expect(cr(C.fieldLine, C.bg), greaterThan(3));
      expect(cr(C.line, C.bg), greaterThan(3));
      expect(C.fieldFill, isNot(C.bg));
      expect(testNow.weekday, DateTime.wednesday);
    });
  });
}
