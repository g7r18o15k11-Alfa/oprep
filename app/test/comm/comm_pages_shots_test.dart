// नियॉन स्क्वॉड (20 दिसं): कम्युनिटी के अंदर के पन्ने — 360×800, हिंदी, असली Flutter render।
// चलाएँ: SHOT_DPR=2 flutter test --update-goldens test/comm/comm_pages_shots_test.dart → test/comm/goldens/pages/
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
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

  testWidgets('04 groups + 05 group chat + 06 members', (t) async {
    commPhone(t);
    final st = await make(t);
    commDb.docs['groups/g1'] = {'name': _group.name, 'host': 'u_me', 'exam': 'sipahi', 'members': _group.members, 'topic': _group.topic, 'code': 'K7Q2ZP'};
    commDb.docs['groups/g2'] = {'name': 'NTPC गणित अभ्यास', 'host': 'f2', 'exam': 'sipahi', 'members': ['u_me', 'f2', 'f6'], 'topic': 'गणित', 'code': 'M4XR8T'};
    await t.pumpWidget(app(st, const GroupsScreen(phase: .35)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await pshot(t, '04_groups');

    final now = st.now;
    final msgs = <ChatMsg>[
      ChatMsg(id: 'm1', uid: 'f1', name: 'priya_sipahi', text: 'आज अनुच्छेद 12 से 35 पूरे करने हैं, कौन-कौन साथ है? 💪', at: now.subtract(const Duration(minutes: 40))),
      ChatMsg(id: 'm2', uid: 'u_me', name: 'aarav_kne', text: 'मैं हूँ! 7 बजे से शुरू करते हैं।', at: now.subtract(const Duration(minutes: 38))),
      ChatMsg(id: 'm3', uid: 'f2', name: 'rohit_bpsc', text: 'अनुच्छेद 21A कब जोड़ा गया था?', at: now.subtract(const Duration(minutes: 20))),
      ChatMsg(id: 'm4', uid: 'f3', name: 'neha_2026', text: '86वाँ संशोधन, 2002 में।', at: now.subtract(const Duration(minutes: 18))),
      ChatMsg(id: 'm5', uid: 'u_me', name: 'aarav_kne', text: 'सही! शिक्षा का अधिकार, 6 से 14 वर्ष।', at: now.subtract(const Duration(minutes: 15))),
    ];
    msgs.sort((a, b) => b.at!.compareTo(a.at!)); // सर्वर जैसा: नया पहले (सूची उलटी दिखती है, नया नीचे)
    const mem = [
      MemberRow(uid: 'u_me', username: 'aarav_kne', level: 2, online: true, todayMin: 55),
      MemberRow(uid: 'f1', username: 'priya_sipahi', level: 5, online: true, todayMin: 70),
      MemberRow(uid: 'f2', username: 'rohit_bpsc', level: 4, online: true, todayMin: 40),
      MemberRow(uid: 'f3', username: 'neha_2026', level: 3, todayMin: 0),
      MemberRow(uid: 'f4', username: 'aman_gd', level: 1, todayMin: 0),
    ];
    await t.pumpWidget(app(st, GroupChatScreen(group: _group, initial: msgs, initialMembers: mem, phase: .35)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await pshot(t, '05_group_chat');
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
