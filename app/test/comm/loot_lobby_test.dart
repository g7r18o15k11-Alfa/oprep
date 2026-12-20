// सिक्का लूट का कमरा — v0.6 "कम पाठ, कम बटन, कम से कम इनपुट" (निदेशक, 20 दिसं)।
// चित्र: SHOT_DPR=2 flutter test --update-goldens test/comm/loot_lobby_test.dart → test/comm/goldens/pages/
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/coinloot_logic.dart';
import 'package:oprep/cloud/coinloot_service.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/coinloot.dart';

import 'comm_support.dart';

Future<void> pshot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/pages/$name.png'));
}

void main() {
  setUpAll(commFonts);

  Future<void> done(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  /// कमरा: host = मैं; [joined] = @priya_sipahi अंदर आ चुकी (कमरा भरा)
  Future<(AppState, CoinLootService, String)> room(WidgetTester t, {bool joined = false, bool invite = true}) async {
    final st = await make(t);
    final db = commDb;
    final svc = CoinLootService.of(st.cloud)..autoDrive = false;
    svc.rnd = Random(11);
    late String rid;
    await t.runAsync(() async {
      for (final (i, n) in ['priya_sipahi', 'rohit_bpsc', 'neha_2026', 'aman_gd', 'kajal_ntpc'].indexed) {
        db.docs['friends/u_me/list/f$i'] = {'username': n, 'status': 'ok'};
      }
      await svc.create(mode: LootMode.qa, size: 2, entry: 40, nq: 10, subj: 'polity', sname: 'राजव्यवस्था');
      rid = svc.rid!;
      final r = db.docs['loot/$rid']!;
      db.docs['loot/$rid'] = {...r, 'code': 'K7Q2ZP'};
      if (invite) await svc.invite('f0', name: 'priya_sipahi');
      if (joined) {
        db.docs['loot/$rid'] = {...db.docs['loot/$rid']!, 'players': ['u_me', 'f0'], 'pot': 80};
        db.docs['loot/$rid/lootP/f0'] = {'name': 'priya_sipahi', 'team': 'B', 'paid': 40, 'ready': true, 'seen': st.now, 'exp': r['exp']};
      }
      await svc.close();
    });
    return (st, svc, rid);
  }

  testWidgets('lobby waiting: one line + arena + one-tap friends + one button', (t) async {
    commPhone(t);
    final (st, svc, rid) = await room(t);
    await t.pumpWidget(app(st, LootRoomScreen(rid: rid, phase: .35)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
    expect(find.text('K7Q2ZP'), findsOneWidget);
    expect(find.byKey(const ValueKey('lt_remind_f0')), findsOneWidget); // बुलाया दोस्त अपनी सीट पर
    expect(find.byKey(const ValueKey('lt_share')), findsOneWidget);
    expect(find.byKey(const ValueKey('lt_inv_f1')), findsOneWidget);
    expect(find.byKey(const ValueKey('lt_exit')), findsOneWidget);
    // पुराने अलग बटन/निर्देश नहीं
    for (final k in ['lt_invite_friend', 'lt_send_group', 'lt_start_state']) {
      expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
    }
    expect(find.text('दोस्त का इंतज़ार…'), findsOneWidget);
    // सब एक पर्दे में (बिना scroll)
    expect(t.getRect(find.byKey(const ValueKey('lt_friend_row'))).bottom, lessThan(t.getRect(find.byKey(const ValueKey('lt_start'))).top));
    await pshot(t, '12a_loot_lobby_wait');
    // एक टैप = न्योता
    await t.runAsync(() async {
      await t.tap(find.byKey(const ValueKey('lt_inv_f1')));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await t.pump();
    expect(svc.invitedIn(rid).containsKey('f1'), isTrue);
    await done(t);
  });

  testWidgets('lobby full: countdown starts the game by itself', (t) async {
    commPhone(t);
    final (st, svc, rid) = await room(t, joined: true);
    await t.pumpWidget(app(st, LootRoomScreen(rid: rid, phase: .35)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
    expect(svc.canStart, isTrue);
    expect(find.byKey(const ValueKey('lt_friend_row')), findsNothing); // भरा कमरा = बुलाने की पंक्ति नहीं
    await t.pump(const Duration(seconds: 2));
    expect(find.text('3 सेकंड में शुरू'), findsOneWidget);
    await pshot(t, '12b_loot_lobby_full');
    await t.runAsync(() async {
      await t.pump(const Duration(seconds: 3));
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await t.pump();
    expect(svc.room?.state, 'live');
    await done(t);
  });

  testWidgets('create screen remembers the last setup', (t) async {
    commPhone(t);
    final st = await make(t);
    CoinLootService.of(st.cloud).saveSetup({'m': 'fff', 'size': 4, 'entry': 80, 'nq': 30, 'subj': 'polity'});
    await t.pumpWidget(app(st, const CreateLootScreen(phase: .35)));
    await settle(t);
    final s = t.state<CreateLootScreenState>(find.byType(CreateLootScreen));
    expect((s.mode, s.size, s.entry, s.nq, s.subj), (LootMode.fff, 4, 80, 30, 'polity'));
    await done(t);
  });

  test('invite link + code parsing', () {
    expect(lootJoinLink('K7Q2ZP'), 'https://oprep-packs.web.app/j/?c=K7Q2ZP');
    expect(lootCodeIn('k7q2zp'), 'K7Q2ZP');
    expect(lootCodeIn('https://oprep-packs.web.app/j/?c=K7Q2ZP&d=1'), 'K7Q2ZP');
    expect(lootCodeIn('OPrep पर मुझसे सिक्का लूट खेलो! कोड: K7Q2ZP · सवाल-जवाब · प्रवेश 40 सिक्के'), 'K7Q2ZP');
    expect(lootCodeIn('Join! Code: ab12cd · entry'), 'AB12CD');
    expect(lootCodeIn('नमस्ते भाई'), isNull);
    expect(lootCodeIn(null), isNull);
  });

  testWidgets('join sheet is pre-filled from a copied invite', (t) async {
    commPhone(t);
    final st = await make(t);
    const clip = 'कोड: K7Q2ZP · प्रवेश 40';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.getData') return {'text': clip};
      return null;
    });
    await t.pumpWidget(app(st, const CoinLootScreen(phase: .35)));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('lt_join_btn')));
    await settle(t);
    expect(find.widgetWithText(TextField, 'K7Q2ZP'), findsOneWidget);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    await done(t);
  });
}
