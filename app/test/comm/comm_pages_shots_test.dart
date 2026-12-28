// नियॉन स्क्वॉड (20 दिसं): कम्युनिटी के अंदर के पन्ने — 360×800, हिंदी, असली Flutter render।
// चलाएँ: SHOT_DPR=2 flutter test --update-goldens test/comm/comm_pages_shots_test.dart → test/comm/goldens/pages/
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/chat_room.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/core/storage.dart' show dayKey;
import 'package:oprep/core/theme_mode.dart' show applyLook;
import 'package:oprep/widgets/chat_view.dart';
import 'package:oprep/widgets/gfx/game.dart' show G;
import 'package:oprep_style/plain.dart';
import 'package:oprep/cloud/live_logic.dart';
import 'package:oprep/cloud/live_service.dart';
import 'package:oprep/screens/challenges.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/screens/community.dart';
import 'package:oprep/screens/report_block.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/community_ui.dart';

import 'comm_support.dart';

Future<void> pshot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pages/$name.png'));
}

/// नकली "ऐप का स्क्रीनशॉट" (सबूत) — गहरा चैट-जैसा चित्र, JPEG
Uint8List fakeShot() {
  final im = img.Image(width: 360, height: 640);
  img.fill(im, color: img.ColorRgb8(14, 18, 38));
  img.fillRect(im, x1: 0, y1: 0, x2: 360, y2: 56, color: img.ColorRgb8(30, 40, 90));
  for (var i = 0; i < 6; i++) {
    final left = i.isEven;
    img.fillRect(im, x1: left ? 16 : 120, y1: 80 + i * 86, x2: left ? 240 : 344, y2: 140 + i * 86, color: left ? img.ColorRgb8(40, 52, 110) : img.ColorRgb8(20, 120, 140));
  }
  img.fillRect(im, x1: 16, y1: 252, x2: 240, y2: 312, color: img.ColorRgb8(170, 40, 60));
  return Uint8List.fromList(img.encodeJpg(im, quality: 70));
}

const _group = GroupInfo(id: 'g1', name: 'दरोगा 2026 · सुबह की टोली', host: 'u_me', exam: 'sipahi', members: ['u_me', 'f1', 'f2', 'f3', 'f4'], topic: 'राजव्यवस्था', code: 'K7Q2ZP');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await commFonts();
    commLook = CommLook.neon;
  });

  Future<void> done(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('00 community tab inside the real shell (shared PlayerBar → शीर्षक → औज़ार)', (t) async {
    commPhone(t);
    final st = await make(t);
    await t.pumpWidget(app(st, const HomeShell()));
    await settle(t);
    t.state<HomeShellState>(find.byType(HomeShell)).setTab(3);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await pshot(t, '00_community_shell');
    await done(t);
  });

  testWidgets('01 community (नीचे तक) + 03 play friends', (t) async {
    commPhone(t);
    final st = await make(t);
    final sq = [for (final f in friends.where((f) => f.status == 'ok')) (f, statuses(st.now)[f.uid])];
    await t.pumpWidget(app(st, Scaffold(backgroundColor: const Color(0xFF07090F), body: SafeArea(child: CommunityTab(phase: .35, squad: sq)))));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await pshot(t, '01b_community_bottom');
    expect(find.byKey(const ValueKey('cm_invite')), findsOneWidget);

    await t.runAsync(() async {
      st.store.write(LiveService.keyFor('u_me'), {
        'h': [
          const LiveHistory(id: 'x1', other: 'f1', otherName: 'priya_sipahi', title: 'गुणा · पहाड़े 2–10', kind: LiveKind.math, n: 10, mine: 112, theirs: 96, outcome: LiveOutcome.win, forfeit: false, atMs: 1).toJson(),
          const LiveHistory(id: 'x2', other: 'f3', otherName: 'neha_2026', title: 'भारतीय राजव्यवस्था', kind: LiveKind.mcq, n: 20, mine: 140, theirs: 151, outcome: LiveOutcome.lose, forfeit: false, atMs: 1).toJson(),
          const LiveHistory(id: 'x3', other: 'f2', otherName: 'rohit_bpsc', title: 'हिंदी व्याकरण', kind: LiveKind.grammar, n: 10, mine: 90, theirs: 90, outcome: LiveOutcome.tie, forfeit: false, atMs: 1).toJson(),
        ],
      });
    });
    await t.pumpWidget(app(st, const PlayFriendsScreen()));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await pshot(t, '03_play_friends');
    await done(t);
  });

  // 28 दिसं 2026: "हर ग्रुप के अंदर चैट": कम्युनिटी की झलक, सूची, नया ग्रुप, चैट, संदेश-मेनू, जानकारी; तीनों थीम
  for (final look in ['dark', 'light', 'white']) {
    testWidgets('04–06 groups · chat · info ($look)', (t) async {
      commPhone(t);
      addTearDown(() => Duo.light = Duo.simple = false);
      final st = await make(t);
      final now = st.now;
      st.store.write(NotifyService.key, {
        'gseen': {'g1': now.subtract(const Duration(minutes: 39)).millisecondsSinceEpoch, 'g2': now.millisecondsSinceEpoch, 'g3': now.millisecondsSinceEpoch},
        'gmute': ['g3'],
      });
      void group(String id, String name, String host, List<String> m, String topic) =>
          commDb.docs['groups/$id'] = {'name': name, 'host': host, 'exam': 'sipahi', 'members': m, 'topic': topic, 'code': 'K7Q2ZP'};
      group('g1', _group.name, 'u_me', _group.members, _group.topic);
      group('g2', 'NTPC गणित अभ्यास', 'f2', ['u_me', 'f2', 'f6'], 'गणित');
      group('g3', 'करंट अफ़ेयर्स रोज़', 'f3', ['u_me', 'f3'], '');
      void msg(String g, String id, String uid, String name, String text, int min) =>
          commDb.docs['groups/$g/messages/$id'] = {'uid': uid, 'name': name, 'text': text, 'at': now.subtract(Duration(minutes: min))};
      msg('g1', 'm0', 'f4', 'aman_gd', 'कल का टेस्ट किसने दिया?', 60 * 14);
      msg('g1', 'm1', 'f1', 'priya_sipahi', 'आज अनुच्छेद 12 से 35 पूरे करने हैं, कौन-कौन साथ है?', 40);
      msg('g1', 'm2', 'u_me', 'aarav_kne', 'मैं हूँ! 7 बजे से शुरू करते हैं।', 38);
      msg('g1', 'm3', 'f2', 'rohit_bpsc', 'अनुच्छेद 21A कब जोड़ा गया था?', 20);
      msg('g1', 'm4', 'f2', 'rohit_bpsc', 'मेरा नंबर •••••••••• है', 19);
      msg('g1', 'm5', 'f3', 'neha_2026', '86वाँ संशोधन, 2002 में।', 15);
      msg('g2', 'm1', 'u_me', 'aarav_kne', 'प्रतिशत वाले 20 सवाल हो गए', 60 * 20);
      const lv = {'f1': ('priya_sipahi', 5), 'f2': ('rohit_bpsc', 4), 'f3': ('neha_2026', 3), 'f4': ('aman_gd', 1)};
      lv.forEach((u, x) {
        commDb.docs['users/$u'] = {'username': x.$1, 'level': x.$2};
        commDb.docs['groups/g1/members/$u'] = {'day': dayKey(now), 'min': x.$2 > 3 ? x.$2 * 12 : 0};
      });
      for (final u in ['f1', 'f2']) {
        commDb.docs['presence/$u'] = {'lastActive': now, 'studying': true, 'exam': 'sipahi'};
      }
      for (final f in friends.where((f) => f.status == 'ok')) {
        commDb.docs['friends/u_me/list/${f.uid}'] = {'status': 'ok', 'username': f.username, 'at': now};
      }
      Future<void> wait() async {
        for (var i = 0; i < 4; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await t.pump(const Duration(milliseconds: 60));
        }
      }

      final sq = [for (final f in friends.where((f) => f.status == 'ok')) (f, statuses(now)[f.uid])];
      st.setLook(look);
      applyLook(st);
      NotifyService.of(st).start();
      await t.pumpWidget(app(st, Scaffold(backgroundColor: G.page, body: SafeArea(child: CommunityTab(phase: .35, squad: sq)))));
      await wait();
      expect(NotifyService.of(st).unreadIn('g1'), 4);
      await pshot(t, 'new_${look}_1_community');

      await t.pumpWidget(app(st, const GroupsScreen(phase: .35)));
      await wait();
      await pshot(t, 'new_${look}_2_list');

      await t.tap(find.byKey(const ValueKey('gr_create_btn')));
      await wait();
      await t.enterText(find.byKey(const ValueKey('comm_field_0')), 'दरोगा की रात की टोली');
      await t.tap(find.byKey(const ValueKey('pick_f1')));
      await t.tap(find.byKey(const ValueKey('pick_f3')));
      await pshot(t, 'new_${look}_3_create');

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app(st, const GroupChatScreen(group: _group, phase: .35)));
      await wait();
      expect(NotifyService.of(st).unreadIn('g1'), 0);
      expect(find.byKey(const ValueKey('chat_sub')), findsOneWidget);
      await pshot(t, 'new_${look}_4_chat');
      await t.longPress(find.textContaining('मेरा नंबर'));
      await wait();
      expect(find.byKey(const ValueKey('msg_report')), findsOneWidget);
      expect(find.byKey(const ValueKey('msg_del')), findsOneWidget); // एडमिन
      await pshot(t, 'new_${look}_5_menu');
      await t.tap(find.byKey(const ValueKey('msg_report')));
      await wait();
      await t.tap(find.byKey(const ValueKey('rb_why_abuse')));
      await pshot(t, 'new_${look}_6_report');
      expect(find.byKey(const ValueKey('rb_missing')), findsNothing);
      await t.tap(find.byKey(const ValueKey('rb_send')));
      await wait();
      final rep = commDb.docs.entries.singleWhere((e) => e.key.startsWith('reports/')).value;
      expect((rep['gid'], rep['mid'], rep['why']), ('g1', 'm4', 'abuse'));
      expect('${rep['text']}', contains('मेरा नंबर'));

      // ब्लॉक: उसके संदेश तुरंत छिपें
      await t.longPress(find.textContaining('86वाँ'));
      await wait();
      await t.tap(find.byKey(const ValueKey('msg_block')));
      await wait();
      expect(find.textContaining('86वाँ'), findsNothing);
      expect(find.byKey(const ValueKey('chat_hidden')), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app(st, const GroupInfoScreen(group: _group, phase: .35)));
      await wait();
      await pshot(t, 'new_${look}_7_info');
      expect(find.byKey(const ValueKey('gc_unblock_f3')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('gc_rm_f2')));
      await wait();
      await t.tap(find.text('हटाएँ').last);
      await wait();
      expect(commDb.docs['groups/g1']!['members'], isNot(contains('f2')));
      expect(commDb.docs['groups/g1']!['code'], isNot('K7Q2ZP'));
      NotifyService.of(st).stop();
      await done(t);
    });
  }

  testWidgets('शिक्षक-ग्रुप की चैट: "शिक्षक" का निशान, केवल शिक्षक लिखे तो ताला', (t) async {
    commPhone(t);
    final st = await make(t);
    final msgs = [
      ChatMsg(id: 'm2', uid: 'u_me', name: 'आरव', text: 'जी सर', at: st.now),
      ChatMsg(id: 'm1', uid: 'u_t', name: 'राजेश सर', text: 'कल 6 बजे बीजगणित का टेस्ट है।', at: st.now),
    ];
    Widget chat(String say) => app(st, Scaffold(backgroundColor: G.page, body: ChatView(key: ValueKey(say), room: ChatRoom.batch(id: 'b1', title: 'गणित', owner: 'u_t', myName: 'आरव', say: say), initial: msgs)));
    await t.pumpWidget(chat('all'));
    await settle(t);
    expect(find.text('शिक्षक'), findsOneWidget);
    expect(find.text('राजेश सर'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_send')), findsOneWidget);
    await t.pumpWidget(chat('owner'));
    await settle(t);
    expect(find.byKey(const ValueKey('chat_send')), findsNothing);
    expect(find.byKey(const ValueKey('chat_locked')), findsOneWidget);
    await done(t);
  });

  testWidgets('07 block/report + 08 report sheet', (t) async {
    commPhone(t);
    final st = await make(t);
    late BuildContext ctx;
    await t.pumpWidget(app(st, Builder(builder: (c) {
      ctx = c;
      return const CommPage(title: 'मेरे दोस्त', phase: .35, children: []);
    })));
    await settle(t);
    unawaited(showBlockOrReport(ctx, uid: 'f7', username: 'vikas_123'));
    await settle(t);
    await pshot(t, '07_block_or_report');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(st, Builder(builder: (c) {
      ctx = c;
      return const CommPage(title: 'मेरे दोस्त', phase: .35, children: []);
    })));
    await settle(t);
    unawaited(showCommSheet<bool>(ctx, builder: (_) => const ReportSheet(targetName: 'vikas_123', kind: 'friend', target: 'f7')));
    await settle(t);
    await pshot(t, '08a_report_empty');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(st, Builder(builder: (c) {
      ctx = c;
      return const CommPage(title: 'मेरे दोस्त', phase: .35, children: []);
    })));
    await settle(t);
    final jpg = compressEvidence(fakeShot());
    expect(jpg, isNotNull);
    expect(jpg!.length, lessThanOrEqualTo(61440));
    unawaited(showCommSheet<bool>(ctx,
        builder: (_) => ReportSheet(targetName: 'vikas_123', kind: 'friend', target: 'f7', initialWhy: 'abuse', initialText: 'ग्रुप में कल रात 9 बजे गालियाँ लिखीं, स्क्रीनशॉट में लाल वाला संदेश।', initialImg: jpg)));
    await settle(t);
    await pshot(t, '08b_report_filled');
    expect(find.byKey(const ValueKey('rb_missing')), findsNothing);
    await done(t);
  });
}
