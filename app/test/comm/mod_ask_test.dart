// रिपोर्ट का पन्ना (केवल संचालक) और "ग्रुप में पूछो": काम + 360×800 चित्र, तीनों थीम
// चलाएँ: SHOT_DPR=2 flutter test --update-goldens test/comm/mod_ask_test.dart → test/comm/goldens/mod/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/chat_room.dart';
import 'package:oprep/cloud/inbox_service.dart';
import 'package:oprep/cloud/mod_service.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/promo.dart' show emailHash;
import 'package:oprep/core/theme_mode.dart' show applyLook;
import 'package:oprep/screens/ask_group.dart';
import 'package:oprep/screens/cloud_ui.dart' show GroupChatScreen;
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/mod_reports.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/chat_view.dart' show McqCard;
import 'package:oprep/widgets/mcq_result_box.dart' show McqFilter;
import 'package:oprep/widgets/community_ui.dart';
import 'package:oprep/widgets/gfx/game.dart' show G;
import 'package:oprep_style/plain.dart';

import 'comm_pages_shots_test.dart' show fakeShot;
import '../support/test_fonts.dart' show loadAppFonts;
import 'comm_support.dart';

Finder k(String s) => find.byKey(ValueKey(s));

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/mod/$name.png'));
}

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

Question _q(int i) => Question(
      id: 'aq$i',
      subject: 'polity',
      topic: 'pol-1',
      qHi: 'शिक्षा का अधिकार संविधान के किस अनुच्छेद में है?',
      qEn: 'Which Article has the Right to Education?',
      oHi: ['अनुच्छेद 21A', 'अनुच्छेद 14', 'अनुच्छेद 32', 'अनुच्छेद 51A'],
      oEn: ['Article 21A', 'Article 14', 'Article 32', 'Article 51A'],
      answer: 0,
      xHi: '86वें संविधान संशोधन (2002) से अनुच्छेद 21A जोड़ा गया।',
    );

TestSpec _spec({bool exam = false}) =>
    TestSpec(kind: exam ? 'full_paper' : 'master_practice', exam: 'sipahi', title: 'राजव्यवस्था', questions: [for (var i = 0; i < 4; i++) _q(i)], examMode: exam, durationSec: exam ? 600 : null, track: false);

void _seedReports(DateTime now) {
  DateTime ago(int m) => now.subtract(Duration(minutes: m));
  const lv = {'f1': 'priya_sipahi', 'f2': 'rohit_bpsc', 'f3': 'neha_2026', 'f4': 'aman_gd', 'f5': 'sunil_daroga'};
  lv.forEach((u, n) => commDb.docs['users/$u'] = {'username': n, 'level': 2});
  commDb.docs['groups/g9'] = {'name': 'X', 'host': 'f1', 'exam': 'sipahi', 'members': ['f1', 'f4'], 'topic': '', 'code': 'ABC234'};
  commDb.docs['groups/g9/messages/m1'] = {'uid': 'f4', 'name': 'aman_gd', 'text': 'तुम बेकार हो, ग्रुप से भागो यहाँ से', 'at': ago(20)};
  commDb.docs['groups/g9/messages/m2'] = {'uid': 'f2', 'name': 'rohit_bpsc', 'text': 'कल का टेस्ट 7 बजे है', 'at': ago(90)};
  Map<String, Object?> rep(String by, String kind, String target, int m, {String? gid, String? mid, String text = '', String? why, Uint8List? img}) =>
      {'reporter': by, 'kind': kind, 'target': target, 'gid': ?gid, 'mid': ?mid, 'text': text, 'why': ?why, 'img': ?img, 'at': ago(m)};
  commDb.docs['reports/r1'] = rep('f1', 'message', 'f4', 12, gid: 'g9', mid: 'm1', why: 'abuse', text: '“तुम बेकार हो, ग्रुप से भागो यहाँ से”\n@aman_gd\nरोज़ ऐसे ही लिखते हैं');
  commDb.docs['reports/r2'] = rep('f5', 'message', 'f2', 70, gid: 'g9', mid: 'm2', why: 'harass', text: '“तुम्हें देख लूँगा”\n@rohit_bpsc');
  commDb.docs['reports/r3'] = rep('f3', 'friend', 'f5', 200, why: 'fake', text: '@sunil_daroga\nकिसी और के नाम से खाता बनाया है', img: fakeShot());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await commFonts();
    await loadAppFonts();
    // फ़ोन का अपना कोड-फ़ॉन्ट टेस्ट में नहीं होता
    await (FontLoader('AtkinsonHyperlegible')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
    commLook = CommLook.neon;
  });
  tearDown(() {
    ModService.testHashes.clear();
    Duo.light = Duo.simple = false;
  });
  Future<void> done(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  void asMod() => ModService.testHashes.add(emailHash('aarav.k@gmail.com'));

  test('ऐप और सर्वर के नियम में संचालक की एक ही सूची', () {
    final rules = File('../firebase/firestore.rules').readAsStringSync();
    final fn = rules.substring(rules.indexOf('function isMod()'), rules.indexOf('function banned('));
    expect(RegExp('[0-9a-f]{64}').allMatches(fn).map((m) => m[0]).toSet(), modHashes);
  });

  testWidgets('साधारण छात्र: न पट्टी, न सूचना, न mods में नाम', (t) async {
    commPhone(t);
    final st = await make(t);
    _seedReports(st.now);
    NotifyService.of(st).start();
    await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: CommunityTab(phase: .35, squad: const [])))));
    await _wait(t);
    expect(k('cm_mod'), findsNothing);
    expect(InboxService.of(st).items.where((i) => i.kind == InboxKind.report), isEmpty);
    expect(commDb.docs.keys.where((x) => x.startsWith('mods/')), isEmpty);
    await done(t);
  });

  for (final look in ['dark', 'light', 'white']) {
    testWidgets('संचालक: पट्टी → रिपोर्ट → हटाओ / रोक दो / कुछ नहीं ($look)', (t) async {
      commPhone(t);
      asMod();
      final st = await make(t);
      _seedReports(st.now);
      st.setLook(look);
      applyLook(st);
      NotifyService.of(st).start();
      await _wait(t);
      expect(InboxService.of(st).items.where((i) => i.kind == InboxKind.report).length, 3);
      expect(commDb.docs, contains('mods/u_me'));
      await t.pumpWidget(app(st, Scaffold(backgroundColor: G.page, body: SafeArea(child: CommunityTab(phase: .35, squad: const [])))));
      await _wait(t);
      await t.ensureVisible(k('cm_mod'));
      await _shot(t, '${look}_0_strip');

      await t.pumpWidget(app(st, const ModReportsScreen(phase: .35)));
      await _wait(t);
      expect(k('md_same_r1'), findsOneWidget);
      expect(k('md_diff_r2'), findsOneWidget); // झूठी नकल पकड़ी गई
      await _shot(t, '${look}_1_reports');
      await t.scrollUntilVisible(k('md_none_r3'), 200, scrollable: find.byType(Scrollable).first);
      expect(k('md_del_r3'), findsNothing);
      await _shot(t, '${look}_2_reports_more');

      // कुछ नहीं
      await t.ensureVisible(k('md_none_r3'));
      await t.tap(k('md_none_r3'));
      await _wait(t);
      expect(commDb.docs['reports/r3']!['st'], 'none');
      await t.scrollUntilVisible(k('md_ban_r1'), -200, scrollable: find.byType(Scrollable).first);
      // रोक + हटाना साथ
      await t.tap(k('md_ban_r1'));
      await _wait(t);
      await _shot(t, '${look}_3_ban');
      await t.tap(k('ban_go'));
      await _wait(t);
      expect(commDb.docs['reports/r1']!['st'], 'both');
      expect(commDb.docs.containsKey('groups/g9/messages/m1'), isFalse);
      expect((commDb.docs['bans/f4']!['until'] as DateTime).difference(st.now).inDays, 7);
      // झूठी रिपोर्ट: पहले से रिपोर्ट करने वाला चुना, संदेश नहीं हटता
      await t.ensureVisible(k('md_ban_r2'));
      await t.tap(k('md_ban_r2'));
      await _wait(t);
      expect(k('ban_also'), findsNothing);
      await t.tap(k('ban_d_0'));
      await t.tap(k('ban_go'));
      await _wait(t);
      expect(commDb.docs['reports/r2']!['st'], 'ban');
      expect(commDb.docs, contains('groups/g9/messages/m2'));
      expect(commDb.docs, isNot(contains('bans/f2')));
      expect(ModService.isForever(commDb.docs['bans/f5']!['until'] as DateTime), isTrue);
      await t.pump(const Duration(seconds: 4));
      await t.tap(k('md_tab_2'));
      await _wait(t);
      expect(k('ban_f4'), findsOneWidget);
      await _shot(t, '${look}_4_bans');
      await t.tap(k('unban_f4'));
      await _wait(t);
      expect(commDb.docs.containsKey('bans/f4'), isFalse);
      await t.tap(k('md_tab_1'));
      await _wait(t);
      expect(k('md_r1'), findsOneWidget);
      await _shot(t, '${look}_5_done');
      await done(t);
    });

    testWidgets('MCQ → ग्रुप में पूछो → चैट ($look)', (t) async {
      commPhone(t);
      final st = await make(t);
      st.setLook(look);
      applyLook(st);
      for (final (id, n) in [('g1', 'दरोगा 2026 · सुबह की टोली'), ('g2', 'NTPC गणित अभ्यास')]) {
        commDb.docs['groups/$id'] = {'name': n, 'host': 'u_me', 'exam': 'sipahi', 'members': ['u_me', 'f1'], 'topic': '', 'code': 'K7Q2ZP'};
        commDb.docs['groups/$id/members/u_me'] = {'lastMessageAt': DateTime(2020)};
      }
      await t.pumpWidget(app(st, TestScreen(spec: _spec())));
      await _wait(t);
      expect(find.byType(AskGroupBtn), findsNothing); // उत्तर से पहले नहीं
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select(ts.qs[ts.index].answer);
      await _wait(t);
      await t.scrollUntilVisible(find.byType(AskGroupBtn), 200, scrollable: find.descendant(of: k('q_scroll'), matching: find.byType(Scrollable)));
      await _shot(t, '${look}_6_mcq');
      await t.tap(find.byType(AskGroupBtn));
      await _wait(t);
      await _shot(t, '${look}_7_pick');
      await t.tap(k('ag_g1'));
      await _wait(t);
      final m = commDb.docs.entries.singleWhere((e) => e.key.startsWith('groups/g1/messages/')).value;
      expect('${m['q']}', allOf(contains('शिक्षा का अधिकार'), contains('(D)'), isNot(contains('86वें'))));
      expect(m['text'], st.s.t('ag_def'));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app(st, GroupChatScreen(group: st.cloud.groups.firstWhere((g) => g.id == 'g1'), phase: .35)));
      await _wait(t);
      expect(find.byType(McqCard), findsOneWidget);
      await _shot(t, '${look}_8_chat');
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app(st, ReviewScreen(spec: _spec(), answers: const {0: 1, 1: 0}, filter: McqFilter.all)));
      await _wait(t);
      await _shot(t, '${look}_9_review');
      await done(t);
    });
  }

  testWidgets('परीक्षा-मोड में "ग्रुप में पूछो" नहीं; लंबी संख्या वाला प्रश्न नहीं जाता', (t) async {
    commPhone(t);
    final st = await make(t);
    await t.pumpWidget(app(st, TestScreen(spec: _spec(exam: true))));
    await _wait(t);
    final ts = t.state<TestScreenState>(find.byType(TestScreen));
    ts.select(0);
    await _wait(t);
    expect(find.byType(AskGroupBtn), findsNothing);
    const room = ChatRoom(col: 'groups', id: 'g1', title: 'x', owner: 'u_me');
    expect(await st.cloud.sendTo(room, 'मदद', q: 'फ़ोन 9876543210 का योग?'), 'ag_no');
    await done(t);
  });

  testWidgets('रोक लगे छात्र को साफ़ कारण दिखे, "फिर कोशिश करें" नहीं', (t) async {
    commPhone(t);
    final st = await make(t);
    commDb.docs['bans/u_me'] = {'until': st.now.add(const Duration(days: 3)), 'name': 'aarav_kne'};
    st.cloud.lastError = 'cl_denied';
    expect(await t.runAsync(st.cloud.banKey), 'md_you');
    expect(st.cloud.lastError, 'cl_denied');
    commDb.docs['bans/u_me'] = {'until': st.now.subtract(const Duration(days: 3)), 'name': 'aarav_kne'};
    expect(await t.runAsync(st.cloud.banKey), isNull);
    await done(t);
  });
}
