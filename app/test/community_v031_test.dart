// v0.3.1 समुदाय — Coin Loot (पॉट, नेगेटिव मार्किंग, बँटवारा, स्थिति, 60 सेकंड का नियम, ताला) और सवाल-जवाब
// (योग्यता, सत्यापन, दैनिक सीमा, फ़ोटो छोटी करना) — शुद्ध नियम + सेवाएँ (MemoryDocStore पर)।
// सुरक्षा-नियम अलग से emulator पर: firebase/tests/coinloot_qa.test.mjs
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/coinloot_logic.dart';
import 'package:oprep/cloud/coinloot_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/qa_logic.dart';
import 'package:oprep/cloud/qa_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

final t0 = DateTime.utc(2026, 12, 2, 4, 30);
DateTime at(int s) => t0.add(Duration(seconds: s));

LootQ rq(int i, String team, int k, {String by = 'x', int atS = 0, int? closeS}) =>
    LootQ(i: i, by: by, team: team, h: '', at: at(atS), k: k, salt: 's', closedAt: closeS == null ? null : at(closeS));
LootA ra(String uid, int i, int c, int s) => LootA(uid: uid, i: i, c: c, at: at(s));

Future<void> flush() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);

  group('Coin Loot — पॉट और हिस्सा', () {
    test('हिस्सा = पॉट ÷ प्रश्न (कम-से-कम 1); ग़लत पर आधा (ऊपर की ओर)', () {
      expect(lootShare(40, 10), 4);
      expect(lootShare(80, 20), 4);
      expect(lootShare(40, 50), 1);
      expect(lootShare(320, 50), 6);
      expect(lootPenalty(4), 2);
      expect(lootPenalty(1), 1);
      expect(lootPenalty(5), 3);
    });

    test('सवाल-जवाब 1-on-1: सही → हिस्सा टीम को; ग़लत → आधा हिस्सा बटुए से वापस पॉट (बटुआ शून्य से नीचे नहीं)', () {
      const seats = [LootSeat('a', 'A'), LootSeat('b', 'B')];
      final qs = [rq(0, 'A', 2, by: 'a'), rq(1, 'B', 1, by: 'b'), rq(2, 'A', 0, by: 'a'), rq(3, 'B', 3, by: 'b')];
      final as = [
        ra('b', 0, 2, 5), // B सही +4
        ra('a', 1, 0, 9), // A ग़लत, बटुआ 0 → कुछ नहीं कटता
        ra('b', 2, 1, 12), // B ग़लत → −2 (4 → 2), पॉट +2
        ra('a', 2, 0, 13), // पूछने वाली टीम का उत्तर गिना नहीं जाता
        // प्रश्न 3: कोई उत्तर नहीं
      ];
      final t = tallyLoot(mode: LootMode.qa, seats: seats, entry: 20, nq: 10, qs: qs, as: as);
      expect(t.pot0, 40);
      expect(t.wallet, {'A': 0, 'B': 2});
      expect(t.pot, 38);
      expect(t.steps.map((s) => s.event), [LootEvent.correct, LootEvent.wrong, LootEvent.wrong, LootEvent.none]);
      expect(t.steps[1].moved, 0);
      expect(t.steps[2].moved, 2);
      final pay = lootPayout(seats, t);
      // पॉट 38 → 19-19; B के बटुए के 2
      expect(pay, {'a': 19, 'b': 21});
      expect(payoutConserves(pay, 40), isTrue);
    });

    test('Fastest Finger: सबसे पहली छुअन (सर्वर-समय); ग़लत पहली छुअन → हिस्सा सामने वाली टीम को; बराबर समय → uid क्रम', () {
      const seats = [LootSeat('a', 'A'), LootSeat('b', 'B')];
      final qs = [rq(0, 'H', 1), rq(1, 'H', 2), rq(2, 'H', 0)];
      final as = [
        ra('a', 0, 3, 6), ra('b', 0, 1, 7), // a पहले पर ग़लत → B +2
        ra('b', 1, 2, 4), ra('a', 1, 2, 5), // b पहले सही → B +2
        ra('b', 2, 0, 9), ra('a', 2, 0, 9), // बराबर: 'a' < 'b' → A +2
      ];
      final t = tallyLoot(mode: LootMode.fff, seats: seats, entry: 20, nq: 20, qs: qs, as: as);
      expect(t.share, 2);
      expect(t.wallet, {'A': 2, 'B': 4});
      expect(t.steps[0].toSide, 'B');
      expect(t.steps[0].uid, 'a');
      expect(t.steps[2].uid, 'a');
      final pay = lootPayout(seats, t);
      expect(pay.values.reduce((x, y) => x + y), 40);
      expect(pay, {'a': 2 + 17, 'b': 4 + 17});
    });

    test('उत्तर खुलने (closedAt) के बाद आया उत्तर नहीं गिना जाता; जो खुला नहीं वह भी नहीं', () {
      const seats = [LootSeat('a', 'A'), LootSeat('b', 'B')];
      final qs = [rq(0, 'H', 1, closeS: 8), LootQ(i: 1, by: 'a', team: 'H', h: 'x', at: at(20))];
      final as = [ra('b', 0, 1, 9), ra('a', 0, 2, 7), ra('b', 1, 0, 22)];
      final t = tallyLoot(mode: LootMode.fff, seats: seats, entry: 20, nq: 20, qs: qs, as: as);
      expect(t.played, 1);
      expect(t.steps.single.uid, 'a'); // b का सही उत्तर खुलने के बाद
      expect(t.steps.single.event, LootEvent.wrong);
    });

    test('जोड़ी 2-vs-2: टीम का बटुआ दोनों में बराबर, बचा 1 सिक्का पॉट में; पॉट का बचा seat-क्रम से', () {
      const seats = [LootSeat('h', 'A'), LootSeat('p', 'B'), LootSeat('q', 'A'), LootSeat('r', 'B')];
      final t = LootTally(pot0: 80, pot: 66, wallet: {'A': 9, 'B': 5}, steps: [], share: 4, penalty: 2);
      final pay = lootPayout(seats, t);
      // A: 4+4 (1 पॉट में), B: 2+2 (1 पॉट में) → पॉट 68 → 17 हर एक
      expect(pay, {'h': 21, 'p': 19, 'q': 21, 'r': 19});
      expect(payoutConserves(pay, 80), isTrue);
      final t2 = LootTally(pot0: 80, pot: 67, wallet: {'A': 8, 'B': 5}, steps: [], share: 4, penalty: 2);
      final pay2 = lootPayout(seats, t2);
      // पॉट 67+1 = 68 → 17; कोई बचा नहीं
      expect(payoutConserves(pay2, 80), isTrue);
      final t3 = LootTally(pot0: 80, pot: 70, wallet: {'A': 5, 'B': 5}, steps: [], share: 4, penalty: 2);
      final pay3 = lootPayout(seats, t3);
      // A 2+2 (1), B 2+2 (1) → पॉट 72 → 18 हर एक
      expect(pay3, {'h': 20, 'p': 20, 'q': 20, 'r': 20});
    });

    test('हज़ारों बेतरतीब खेल: जोड़ = कुल entry, कोई ऋणात्मक नहीं, कोई entry से ज़्यादा नहीं हारता', () {
      final r = Random(7);
      for (var g = 0; g < 3000; g++) {
        final mode = r.nextBool() ? LootMode.qa : LootMode.fff;
        final size = r.nextBool() ? 2 : 4;
        final entry = LootRules.entries[r.nextInt(3)];
        final nq = mode == LootMode.qa ? LootRules.qaCounts[r.nextInt(2)] : LootRules.fffCounts[r.nextInt(4)];
        final seats = [for (var i = 0; i < size; i++) LootSeat('u$i', i.isEven ? 'A' : 'B')];
        final played = r.nextInt(nq + 1);
        final qs = <LootQ>[];
        final as = <LootA>[];
        for (var i = 0; i < played; i++) {
          final team = mode == LootMode.fff ? 'H' : qaAskTeam(i);
          final k = r.nextInt(4);
          qs.add(rq(i, team, k, atS: i * 30, closeS: i * 30 + 25));
          for (final s in seats) {
            if (r.nextDouble() < .6) as.add(ra(s.uid, i, r.nextDouble() < .5 ? k : r.nextInt(4), i * 30 + 3 + r.nextInt(25)));
          }
        }
        final t = tallyLoot(mode: mode, seats: seats, entry: entry, nq: nq, qs: qs, as: as);
        expect(t.pot + t.wallet.values.reduce((a, b) => a + b), entry * size, reason: 'खेल $g के बीच');
        expect(t.pot, greaterThanOrEqualTo(0));
        final pay = lootPayout(seats, t);
        expect(payoutConserves(pay, entry * size), isTrue, reason: 'खेल $g');
        expect(pay.length, size);
      }
    });

    test('लॉबी में रद्द: सबको पूरा entry', () {
      expect(lootRefund(['a', 'b', 'c'], 40), {'a': 40, 'b': 40, 'c': 40});
      expect(payoutConserves(lootRefund(['a', 'b'], 80), 160), isTrue);
    });
  });

  group('Coin Loot — उत्तर का ताला (commit–reveal)', () {
    test('sha256("rid:i:k:salt") — नियमों जैसा (node से मिलाया)', () {
      expect(lootHash('r1', 0, 2, 'abc'), 'adb64596d76cd701db65f54f1a28496c21c50c08d740e4e0b7a1b93e0167d83b');
      final salt = lootSalt(Random(1));
      expect(salt.length, 32);
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(salt), isTrue);
      final q = LootQ(i: 3, by: 'a', team: 'A', h: lootHash('room', 3, 1, salt), k: 1, salt: salt);
      expect(lootRevealValid('room', q), isTrue);
      expect(lootRevealValid('room', LootQ(i: 3, by: 'a', team: 'A', h: q.h, k: 2, salt: salt)), isFalse);
      expect(lootRevealValid('other', q), isFalse);
    });
    test('सवाल के पाठ में उत्तर/व्याख्या/तथ्य कभी नहीं', () {
      expect(lootPayloadKeys, isNot(contains('a')));
      expect(lootPayloadKeys, isNot(contains('x')));
      expect(lootPayloadKeys, isNot(contains('xe')));
      expect(lootPayloadKeys, isNot(contains('f')));
    });
    test('कमरे का कोड: 6 अक्षर, उलझन वाले नहीं', () {
      final r = Random(3);
      for (var i = 0; i < 200; i++) {
        final c = makeLootCode(r);
        expect(RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(c), isTrue, reason: c);
      }
    });
  });

  group('Coin Loot — स्थिति (किसकी बारी)', () {
    LootView v(LootMode m, String me, String team, List<LootQ> qs, List<LootA> as, {int nq = 10, String state = 'live'}) =>
        lootView(state: state, mode: m, nq: nq, me: me, myTeam: team, qs: qs, as: as, teams: const {'a': 'A', 'b': 'B', 'c': 'A', 'd': 'B'});
    test('सवाल-जवाब: बारी-बारी, पूछने वाली टीम इंतज़ार, जवाब देने वाली उत्तर दे; साथी ने दे दिया तो इंतज़ार', () {
      expect(v(LootMode.qa, 'a', 'A', [], []).phase, LootPhase.myTurnAsk);
      expect(v(LootMode.qa, 'b', 'B', [], []).phase, LootPhase.waitAsk);
      final open = LootQ(i: 0, by: 'a', team: 'A', h: 'h', at: at(0));
      expect(v(LootMode.qa, 'a', 'A', [open], []).phase, LootPhase.waitAnswer);
      expect(v(LootMode.qa, 'b', 'B', [open], []).phase, LootPhase.answer);
      expect(v(LootMode.qa, 'd', 'B', [open], [ra('b', 0, 1, 4)]).phase, LootPhase.waitAnswer);
      final done0 = rq(0, 'A', 1, by: 'a');
      final w = v(LootMode.qa, 'b', 'B', [done0], []);
      expect(w.phase, LootPhase.revealed);
      expect(w.askTeam, 'B');
      expect(w.nextIndex, 1);
      final all = [for (var i = 0; i < 10; i++) rq(i, qaAskTeam(i), 0)];
      expect(v(LootMode.qa, 'a', 'A', all, []).phase, LootPhase.settling);
      expect(v(LootMode.qa, 'a', 'A', all, [], state: 'done').phase, LootPhase.done);
      expect(v(LootMode.qa, 'a', 'A', [], [], state: 'lobby').phase, LootPhase.lobby);
    });
    test('Fastest Finger: सब उत्तर दें; उत्तर दिया तो इंतज़ार', () {
      final open = LootQ(i: 4, by: 'a', team: 'H', h: 'h', at: at(0));
      final prev = [for (var i = 0; i < 4; i++) rq(i, 'H', 0)];
      expect(v(LootMode.fff, 'a', 'A', [...prev, open], [], nq: 20).phase, LootPhase.answer);
      expect(v(LootMode.fff, 'b', 'B', [...prev, open], [ra('b', 4, 1, 5)], nq: 20).phase, LootPhase.waitAnswer);
      expect(v(LootMode.fff, 'b', 'B', [], [], nq: 20).phase, LootPhase.waitAsk);
    });
  });

  group('Coin Loot — 60 सेकंड का नियम', () {
    const pair = [LootSeat('h', 'A'), LootSeat('p', 'B'), LootSeat('q', 'A'), LootSeat('r', 'B')];
    const duo = [LootSeat('h', 'A'), LootSeat('p', 'B')];
    test('आख़िरी ख़बर = heartbeat/उत्तर/सवाल/खोलना में सबसे नया; 60 सेकंड से पुराना = बाहर', () {
      final qs = [rq(0, 'A', 1, by: 'h', atS: 10, closeS: 40)];
      final as = [ra('p', 0, 1, 30)];
      expect(lastSign('h', seen: at(5), qs: qs, as: as), at(40));
      expect(lastSign('p', seen: at(50), qs: qs, as: as), at(50));
      expect(lastSign('z', qs: qs, as: as), isNull);
      final g = gonePlayers({'h': at(40), 'p': at(50), 'z': null}, at(105));
      expect(g, {'h', 'z'});
    });
    test('1-on-1: सामने वाला बाहर → खेल रुके; कोई बाहर नहीं → चलता रहे', () {
      expect(goneDecision(mode: LootMode.qa, seats: duo, gone: {}, host: 'h'), LootGoneAction.carryOn);
      expect(goneDecision(mode: LootMode.qa, seats: duo, gone: {'p'}, host: 'h'), LootGoneAction.endGame);
    });
    test('जोड़ी: साथी मौजूद → चलता रहे; पूरी टीम बाहर → रुके; खुले सवाल का ताला जिसके पास वह बाहर → रुके', () {
      expect(goneDecision(mode: LootMode.qa, seats: pair, gone: {'q'}, host: 'h'), LootGoneAction.carryOn);
      expect(goneDecision(mode: LootMode.qa, seats: pair, gone: {'p', 'r'}, host: 'h'), LootGoneAction.endGame);
      expect(goneDecision(mode: LootMode.qa, seats: pair, gone: {'q'}, host: 'h', pendingRevealBy: 'q'), LootGoneAction.endGame);
    });
    test('Fastest Finger: खेल चलाने वाला (host) बाहर → रुके; दूसरा कोई (साथी के साथ) → चलता रहे', () {
      expect(goneDecision(mode: LootMode.fff, seats: pair, gone: {'h'}, host: 'h'), LootGoneAction.endGame);
      expect(goneDecision(mode: LootMode.fff, seats: pair, gone: {'r'}, host: 'h'), LootGoneAction.carryOn);
    });
  });

  group('सिक्के: Coin Loot की जीत रैंक/लेवल में नहीं', () {
    test('entry कटता है, नतीजा जुड़ता है; रैंक-सिक्के नहीं बदलते', () async {
      SharedPreferences.setMockInitialValues({});
      final store = Store(await SharedPreferences.getInstance());
      final c = CoinLedger(store, Clock(DateTime(2026, 12, 2, 10)));
      c.earn('quiz', 500, popup: false);
      final rank0 = c.rankEarned, day0 = c.rankOn('2026-12-02');
      expect(c.spendFor(CoinLedger.lootReason, 40, ref: 'r1'), isTrue);
      expect(c.balance, 460);
      c.lootPayout(70, 40, ref: 'r1'); // 30 जीते
      expect(c.balance, 530);
      expect(c.rankEarned, rank0);
      expect(c.rankOn('2026-12-02'), day0);
      expect(c.lootEarned, 30);
      expect(c.spendFor(CoinLedger.lootReason, 40, ref: 'r2'), isTrue);
      c.lootPayout(12, 40, ref: 'r2'); // 28 हारे
      expect(c.balance, 502);
      expect(c.rankEarned, rank0);
      expect(c.spendFor(CoinLedger.lootReason, 20, ref: 'r3'), isTrue);
      c.lootPayout(20, 20, ref: 'r3'); // वापस
      expect(c.balance, 502);
      // सहेजना/लौटाना
      store.flush();
      final c2 = CoinLedger(store, Clock(DateTime(2026, 12, 2, 10)))..load();
      expect(c2.lootEarned, 30);
      expect(c2.rankEarned, rank0);
      expect(c2.balance, 502);
    });
  });

  // ---------------------------------------------------------------- सेवा (MemoryDocStore — दूसरा फ़ोन = सीधे लिखे दस्तावेज़)
  group('CoinLootService (MemoryDocStore)', () {
    late Clock clock;
    late MemoryDocStore db;

    Future<AppState> make({String uid = 'u_host', int coins = 600}) async {
      SharedPreferences.setMockInitialValues({});
      clock = Clock(DateTime.utc(2026, 12, 2, 4, 30));
      db = MemoryDocStore(now: clock.now);
      final st = await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid)));
      st.profile = Profile()
        ..dob = '2005-06-15'
        ..exams = ['sipahi'];
      st.currentExam = 'sipahi';
      st.coins.earn('quiz', coins, popup: false);
      expect(await st.cloud.signIn(), isNull);
      expect(await st.cloud.createAccount(uid == 'u_host' ? 'host_1' : 'join_1'), isNull);
      return st;
    }

    Future<void> otherJoins(String rid, {String uid = 'u_b', String team = 'B'}) async {
      final r = db.docs['loot/$rid']!;
      await db.commit([
        WriteOp.set('loot/$rid/lootP/$uid', {'name': 'bob_99', 'team': team, 'paid': r['entry'], 'ready': true, 'seen': const ServerTime(), 'exp': r['exp']}),
        WriteOp.update('loot/$rid', {'players': ArrayUnion([uid]), 'pot': Increment(r['entry'] as int)}),
      ]);
    }

    test('बनाना → entry कटता है, कमरा/कोड/खिलाड़ी बनते हैं; बिना सिक्के नहीं', () async {
      final st = await make();
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      final before = st.coins.balance;
      expect(await svc.create(mode: LootMode.qa, size: 2, entry: 40, nq: 10, subj: 'polity', sname: 'राजव्यवस्था'), isNull);
      final rid = svc.rid!;
      expect(st.coins.balance, before - 40);
      final room = db.docs['loot/$rid']!;
      expect(room['pot'], 40);
      expect(room['players'], ['u_host']);
      expect(db.docs['lootCodes/${room['code']}']!['rid'], rid);
      expect(db.docs['loot/$rid/lootP/u_host']!['paid'], 40);
      expect(svc.precheck(80 * 100), 'lt_need_coins');
      await svc.close();
    });

    test('पूरा सवाल-जवाब खेल (1-on-1): कार्ड → ताला → उत्तर → खुलना → हिसाब; जोड़ = पॉट, एक बार, सिक्के जुड़ें', () async {
      final st = await make();
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      svc.rnd = Random(5);
      expect(await svc.create(mode: LootMode.qa, size: 2, entry: 20, nq: 10, subj: 'polity', sname: 'Polity'), isNull);
      final rid = svc.rid!;
      final bal0 = st.coins.balance;
      final rank0 = st.coins.rankEarned;
      await otherJoins(rid);
      await flush();
      expect(svc.room!.players, ['u_host', 'u_b']);
      expect(svc.room!.pot, 40);
      // v0.3.7: host आते ही तैयार (अलग "मैं तैयार हूँ" नहीं) — दूसरा तैयार हो तो सीधे शुरू
      expect(svc.mine!.ready, isTrue);
      expect(svc.canStart, isTrue);
      expect(await svc.start(), isNull);
      await flush();
      expect(svc.room!.state, 'live');
      for (var i = 0; i < 10; i++) {
        final team = qaAskTeam(i);
        if (team == 'A') {
          // मेरी बारी: कार्ड बाँटें, एक छूकर भेजें
          clock.advance(const Duration(seconds: 3));
          await svc.driveOnce();
          await flush();
          expect(svc.view.phase, LootPhase.myTurnAsk, reason: 'प्रश्न $i');
          expect(svc.cards.length, LootRules.cards);
          final card = svc.cards[i % 3];
          expect(await svc.sendCard(card), isNull);
          await flush();
          final qd = db.docs['loot/$rid/lootQ/$i']!;
          expect((qd['t'] as Map).containsKey('a'), isFalse); // उत्तर सर्वर पर नहीं
          expect(qd['h'], isNot(contains('${card.q.answer}:')));
          // सामने वाला: हर दूसरा सही
          clock.advance(const Duration(seconds: 4));
          await db.commit([WriteOp.set('loot/$rid/lootA/${i}_u_b', {'uid': 'u_b', 'i': i, 'c': i % 4 == 0 ? card.q.answer : (card.q.answer + 1) % card.q.options('hi').length, 'at': const ServerTime(), 'exp': db.docs['loot/$rid']!['exp']})]);
          await flush();
          clock.advance(const Duration(seconds: 2));
          await svc.driveOnce(); // खोलें
          await flush();
          final rv = LootQ.from('$i', db.docs['loot/$rid/lootQ/$i']!);
          expect(rv.revealed, isTrue);
          expect(lootRevealValid(rid, rv), isTrue);
          expect(rv.k, card.q.answer);
        } else {
          // सामने वाला पूछता है (उसके फ़ोन का ताला): मैं उत्तर दूँ
          clock.advance(const Duration(seconds: 3));
          final salt = lootSalt(Random(i));
          await db.commit([
            WriteOp.set('loot/$rid/lootQ/$i', {'by': 'u_b', 'team': 'B', 'h': lootHash(rid, i, 1, salt), 't': {'id': 'x$i', 's': 'polity', 'q': 'प्रश्न $i', 'o': ['क', 'ख', 'ग', 'घ']}, 'ref': {}, 'at': const ServerTime(), 'exp': db.docs['loot/$rid']!['exp']}),
          ]);
          await flush();
          // v0.3.6: सवाल सब फ़ोन पर एक साथ — सर्वर-समय q.at + 1 s पर दिखता है
          expect(svc.view.phase, LootPhase.waitAsk);
          clock.advance(CoinLootService.showLead);
          expect(svc.view.phase, LootPhase.answer);
          clock.advance(const Duration(seconds: 4));
          expect(await svc.answer(i, i == 1 ? 1 : 2), isNull);
          await flush();
          expect(svc.view.phase, LootPhase.waitAnswer);
          clock.advance(const Duration(seconds: 2));
          await db.commit([WriteOp.update('loot/$rid/lootQ/$i', {'k': 1, 'salt': salt, 'closedAt': const ServerTime()})]);
          await flush();
        }
      }
      expect(svc.view.phase, LootPhase.settling);
      clock.advance(const Duration(seconds: 3));
      await svc.driveOnce(); // host हिसाब लिखे
      await flush();
      final room = db.docs['loot/$rid']!;
      expect(room['state'], 'done');
      final pay = (room['pay'] as Map).map((k, v) => MapEntry('$k', v as int));
      expect(payoutConserves(pay, 40), isTrue);
      await flush();
      expect(svc.result, isNotNull);
      expect(svc.result!.mismatch, isFalse);
      expect(svc.result!.mine, pay['u_host']);
      expect(st.coins.balance, bal0 + pay['u_host']!);
      expect(st.coins.rankEarned, rank0); // रैंक नहीं बदली
      // दोबारा हिसाब नहीं
      expect(await svc.settle('end'), isNull);
      expect(db.docs['loot/$rid']!['pay'], room['pay']);
      expect(svc.history().first['rid'], rid);
      await svc.close();
    });

    test('Fastest Finger: host सवाल भेजे, पहली छुअन पर (थोड़ा रुककर) खोले, उत्तर न आए तो समय पर; 60 सेकंड बाहर → जल्दी हिसाब', () async {
      final st = await make();
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      svc.rnd = Random(9);
      expect(await svc.create(mode: LootMode.fff, size: 2, entry: 40, nq: 20, subj: 'history', sname: 'History'), isNull);
      final rid = svc.rid!;
      await otherJoins(rid);
      await svc.setReady(true);
      await flush();
      expect(await svc.start(), isNull);
      await flush();
      await svc.driveOnce(); // प्रश्न 0
      await flush();
      expect(db.docs['loot/$rid/lootQ/0']!['team'], 'H');
      // v0.3.6: सवाल सब फ़ोन पर सर्वर-समय q.at + 1 s पर; विकल्प q.at + 3 s पर (घड़ी सवाल के सर्वर-समय से, फ़ोन पर पहुँचने से नहीं)
      expect(svc.view.phase, LootPhase.waitAsk);
      clock.advance(CoinLootService.showLead);
      expect(svc.view.phase, LootPhase.answer);
      expect(svc.fffWait(0), LootRules.fffCountdown - CoinLootService.showLead);
      clock.advance(const Duration(seconds: 3));
      expect(svc.fffWait(0), Duration.zero);
      // b पहले छूता है
      await db.commit([WriteOp.set('loot/$rid/lootA/0_u_b', {'uid': 'u_b', 'i': 0, 'c': 0, 'at': const ServerTime(), 'exp': db.docs['loot/$rid']!['exp']})]);
      await flush();
      await svc.driveOnce(); // grace नहीं हुआ — अभी नहीं खुलेगा
      expect(db.docs['loot/$rid/lootQ/0']!['k'], isNull);
      clock.advance(const Duration(seconds: 2));
      await svc.driveOnce();
      await flush();
      expect(db.docs['loot/$rid/lootQ/0']!['k'], isNotNull);
      // अगला सवाल — दिखाने का समय बीतने पर
      clock.advance(const Duration(seconds: 3));
      await svc.driveOnce();
      await flush();
      expect(db.docs['loot/$rid/lootQ/1'], isNotNull);
      // कोई उत्तर नहीं → 24 सेकंड बाद खुले
      clock.advance(const Duration(seconds: 25));
      await svc.driveOnce();
      await flush();
      expect(db.docs['loot/$rid/lootQ/1']!['k'], isNotNull);
      // अब b 60 सेकंड से ज़्यादा ग़ायब (heartbeat नहीं) → host जल्दी हिसाब लिखे
      clock.advance(const Duration(seconds: 70));
      await svc.driveOnce();
      await flush();
      final room = db.docs['loot/$rid']!;
      expect(room['state'], 'done');
      expect(room['why'], 'left');
      expect(room['gone'], 'u_b');
      expect(payoutConserves((room['pay'] as Map).map((k, v) => MapEntry('$k', v as int)), 80), isTrue);
      await svc.close();
    });

    test('लॉबी: छोड़ने पर entry वापस; host रद्द करे तो सबको वापस', () async {
      final st = await make();
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      final bal = st.coins.balance;
      expect(await svc.create(mode: LootMode.qa, size: 2, entry: 40, nq: 10, subj: 'mix', sname: 'mix'), isNull);
      await otherJoins(svc.rid!);
      await flush();
      expect(st.coins.balance, bal - 40);
      expect(await svc.cancel(), isNull);
      await flush();
      expect(db.docs['loot/${svc.rid}']!['pay'], {'u_host': 40, 'u_b': 40});
      expect(svc.result?.why, 'cancel');
      expect(st.coins.balance, bal);
      await svc.close();
    });

    test('कोड से जुड़ना (दूसरे का कमरा) + छोड़ना', () async {
      final st = await make(uid: 'u_j');
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      final exp = clock.now().add(const Duration(hours: 6));
      db.docs['loot/R1'] = {'host': 'u_h', 'code': 'K7Q2ZP', 'mode': 'qa', 'size': 2, 'entry': 20, 'nq': 10, 'exam': 'sipahi', 'subj': 'mix', 'sname': 'mix', 'players': ['u_h'], 'pot': 20, 'state': 'lobby', 'createdAt': clock.now(), 'exp': exp};
      db.docs['lootCodes/K7Q2ZP'] = {'rid': 'R1', 'host': 'u_h', 'exp': exp};
      db.docs['loot/R1/lootP/u_h'] = {'name': 'host', 'team': 'A', 'paid': 20, 'ready': false, 'seen': clock.now(), 'exp': exp};
      final bal = st.coins.balance;
      expect(await svc.joinByCode('zzzzzz'), 'lt_code_bad');
      expect(await svc.joinByCode('k7q2zp'), isNull);
      await flush();
      expect(db.docs['loot/R1']!['pot'], 40);
      expect(db.docs['loot/R1/lootP/u_j']!['team'], 'B');
      expect(st.coins.balance, bal - 20);
      expect(await svc.leave(), isNull);
      expect(db.docs['loot/R1']!['pot'], 20);
      expect(db.docs['loot/R1/lootP/u_j'], isNull);
      expect(st.coins.balance, bal);
    });
  });

  // ---------------------------------------------------------------- सवाल-जवाब
  group('सवाल-जवाब — नियम', () {
    test('योग्यता: 50+ प्रश्न, 60%+ सही, 100+ सिक्के', () {
      expect(qaGate(const QaStats(40, 40), earned: 900), QaGate.fewAttempts);
      expect(qaGate(const QaStats(100, 59), earned: 900), QaGate.lowAccuracy);
      expect(qaGate(const QaStats(100, 60), earned: 90), QaGate.fewCoins);
      expect(qaGate(const QaStats(100, 60), earned: 100), QaGate.ok);
      expect(const QaStats(3, 2).pct, 66);
      expect(const QaStats(0, 0).pct, 0);
    });
    test('सत्यापन: 3 योग्य वोट या पूछने वाला', () {
      expect(qaVerified(votes: 2, byAsker: false), isFalse);
      expect(qaVerified(votes: 3, byAsker: false), isTrue);
      expect(qaVerified(votes: 0, byAsker: true), isTrue);
      var s = (votes: 0, ok: false);
      for (var i = 0; i < 3; i++) {
        s = qaAfterVote(votes: s.votes, ok: s.ok);
      }
      expect(s, (votes: 3, ok: true));
      expect(qaAfterVote(votes: 1, ok: true).ok, isTrue); // पूछने वाले ने पहले ही
      expect(qaAfterReport(1), (reports: 2, hidden: false));
      expect(qaAfterReport(2), (reports: 3, hidden: true));
    });
    test('दैनिक सीमा और दूरी', () {
      final now = DateTime.utc(2026, 12, 2, 10);
      final c = QaCounter(dayStart: now.subtract(const Duration(hours: 3)), qN: 9, aN: 30, iN: 5, lastQ: now.subtract(const Duration(seconds: 30)), lastA: now.subtract(const Duration(minutes: 5)));
      expect(c.canAsk(now)!.$1, 'qa_wait');
      expect(c.canAsk(now.add(const Duration(minutes: 1)), photo: false), isNull);
      expect(c.canAsk(now.add(const Duration(minutes: 1)), photo: true)!.$1, 'qa_cap_img');
      expect(c.canAnswer(now)!.$1, 'qa_cap_a');
      final c2 = QaCounter(dayStart: now.subtract(const Duration(hours: 25)), qN: 10, aN: 30, iN: 5);
      expect(c2.newDay(now), isTrue);
      expect(c2.canAsk(now, photo: true), isNull);
      expect(c2.canAnswer(now), isNull);
    });
    test('id: नया पहले (id-क्रम = समय उल्टा)', () {
      final r = Random(1);
      final a = qaId(DateTime.utc(2026, 12, 2, 10), r), b = qaId(DateTime.utc(2026, 12, 2, 11), r);
      expect(a.length, 17);
      expect(b.compareTo(a) < 0, isTrue);
    });
    test('फ़ोटो: लंबी भुजा ≤1024, JPEG ≤150 KB; ख़राब फ़ाइल → null', () {
      // बड़ी, शोर वाली फ़ोटो (JPEG में भारी)
      final src = img.Image(width: 3000, height: 2000);
      final r = Random(4);
      for (final p in src) {
        p
          ..r = r.nextInt(256)
          ..g = r.nextInt(256)
          ..b = r.nextInt(256);
      }
      final png = Uint8List.fromList(img.encodePng(src, level: 1));
      final out = compressPhoto(png)!;
      expect(out.length, lessThanOrEqualTo(QaRules.photoMaxBytes));
      final (w, h) = photoSize(out)!;
      expect(max(w, h), lessThanOrEqualTo(QaRules.photoMaxPx));
      expect(out[0], 0xFF); // JPEG
      expect(out[1], 0xD8);
      // छोटी फ़ोटो बड़ी नहीं की जाती
      final small = compressPhoto(Uint8List.fromList(img.encodeJpg(img.Image(width: 300, height: 200))))!;
      expect(photoSize(small), (300, 200));
      expect(compressPhoto(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });

  group('QaService (MemoryDocStore)', () {
    late Clock clock;
    late MemoryDocStore db;

    Future<AppState> make({int answered = 120, int right = 84}) async {
      SharedPreferences.setMockInitialValues({});
      clock = Clock(DateTime.utc(2026, 12, 2, 4, 30));
      db = MemoryDocStore(now: clock.now);
      final st = await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me')));
      st.profile = Profile()
        ..dob = '2005-06-15'
        ..exams = ['sipahi'];
      st.currentExam = 'sipahi';
      for (var i = 0; i < answered; i++) {
        st.progress.qa['q$i'] = QStat(1, i < right ? 1 : 0, i < right);
      }
      st.coins.earn('quiz', 500, popup: false);
      expect(await st.cloud.signIn(), isNull);
      expect(await st.cloud.createAccount('aarav_kne'), isNull);
      return st;
    }

    test('पूछना: नंबर/गाली छिपे, गिनती उसी batch में, 60 सेकंड की दूरी, फ़ोटो अलग दस्तावेज़ में', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      expect(await qa.ask(exam: 'sipahi', subj: 'polity', text: 'हाँ'), ('qa_short', 0));
      expect(await qa.ask(exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 क्या है? मेरा नंबर 98765 43210 पर बताओ'), isNull);
      final q = db.docs.entries.firstWhere((e) => e.key.startsWith('qa/') && e.key.split('/').length == 2);
      expect(q.value['text'], isNot(contains('98765')));
      expect(q.value['name'], 'aarav_kne');
      expect(db.docs['qaUser/u_me']!['qN'], 1);
      expect(db.docs['qaUser/u_me']!['acc'], 70);
      final wait = await qa.ask(exam: 'sipahi', subj: 'polity', text: 'दूसरा प्रश्न तुरंत');
      expect(wait!.$1, 'qa_wait');
      clock.advance(const Duration(seconds: 70));
      final photo = Uint8List.fromList(List.filled(1000, 7));
      expect(await qa.ask(exam: 'sipahi', subj: 'history', text: 'इस चित्र में कौन-सा किला है?', photo: photo), isNull);
      final withImg = db.docs.entries.where((e) => e.key.endsWith('/img/0')).single;
      expect((withImg.value['b'] as Uint8List).length, 1000);
      expect(db.docs['qaUser/u_me']!['iN'], 1);
      expect(await qa.ask(exam: 'sipahi', subj: 'history', text: 'बहुत बड़ी फ़ोटो', photo: Uint8List(QaRules.photoMaxBytes + 1)), ('qa_photo_big', 0));
      final l = await qa.list(exam: 'sipahi');
      expect(l!.length, 2);
      expect(l.first.img, isTrue); // नया पहले
      expect((await qa.list(exam: 'sipahi', subj: 'polity'))!.length, 1);
      expect(await qa.photo(l.first.id), photo);
    });

    test('जवाब: सिर्फ़ योग्य; गिनती +1; वोट 3 पर सत्यापित; पूछने वाला सीधे; सत्यापित पर सिक्के (दिन में सीमा)', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      db.docs['qa/Q1'] = {'uid': 'u_other', 'name': 'other', 'exam': 'sipahi', 'subj': 'polity', 'text': 'प्रश्न?', 'img': false, 'at': clock.now(), 'ans': 0, 'ok': false, 'reports': 0, 'hidden': false};
      final q = QaQuestion.from('Q1', db.docs['qa/Q1']!);
      expect(qa.eligible, isTrue);
      expect(await qa.answer(q, 'जीवन का अधिकार'), isNull);
      expect(db.docs['qa/Q1']!['ans'], 1);
      expect(db.docs['qa/Q1/ans/u_me']!['votes'], 0);
      expect(db.docs['qaUser/u_me']!['aq'], ['Q1']);
      // अपना वोट नहीं
      final mine = QaAnswer.from('u_me', db.docs['qa/Q1/ans/u_me']!);
      expect(await qa.vote(q, mine), 'qa_own');
      // दूसरे का जवाब: 2 वोट पहले से, मेरा तीसरा → सत्यापित
      db.docs['qa/Q1/ans/u_x'] = {'uid': 'u_x', 'name': 'x', 'text': 'अनुच्छेद 21', 'at': clock.now(), 'votes': 2, 'ok': false, 'byAsker': false, 'reports': 0, 'hidden': false};
      expect(await qa.vote(q, QaAnswer.from('u_x', db.docs['qa/Q1/ans/u_x']!)), isNull);
      expect(db.docs['qa/Q1/ans/u_x']!['ok'], isTrue);
      expect(db.docs['qa/Q1']!['okBy'], 'u_x');
      expect(await qa.vote(q, QaAnswer.from('u_x', db.docs['qa/Q1/ans/u_x']!)), 'qa_voted');
      // पूछने वाले ने मेरा जवाब सही माना → मुझे सिक्के (एक बार)
      db.docs['qa/Q1/ans/u_me'] = {...db.docs['qa/Q1/ans/u_me']!, 'ok': true, 'byAsker': true};
      final b0 = st.coins.balance;
      expect(await qa.checkMyAnswers(force: true), QaRules.answerCoins);
      expect(st.coins.balance, b0 + QaRules.answerCoins);
      expect(await qa.checkMyAnswers(force: true), 0);
    });

    test('योग्य नहीं: 60% से कम → जवाब नहीं; रिपोर्ट 3 पर छिपे; रोके गए छात्र न दिखें', () async {
      final st = await make(answered: 100, right: 50);
      final qa = QaService.of(st.cloud);
      expect(qa.gate, QaGate.lowAccuracy);
      db.docs['qa/Q2'] = {'uid': 'u_bad', 'name': 'bad', 'exam': 'sipahi', 'subj': 'polity', 'text': 'गाली वाला प्रश्न', 'img': false, 'at': clock.now(), 'ans': 0, 'ok': false, 'reports': 2, 'hidden': false};
      final q = QaQuestion.from('Q2', db.docs['qa/Q2']!);
      expect(await qa.answer(q, 'उत्तर'), ('qa_not_eligible', 0));
      expect(await qa.report(q: q, why: 'abuse'), isNull);
      expect(db.docs['qa/Q2']!['hidden'], isTrue);
      expect(db.docs['qa/Q2/rep/u_me'], isNotNull);
      expect(db.docs.entries.where((e) => e.key.startsWith('reports/')).single.value['kind'], 'qa_q');
      expect(await qa.report(q: q, why: 'abuse'), 'qa_reported_already');
      expect((await qa.list(exam: 'sipahi', refresh: true))!, isEmpty);
      db.docs['qa/Q3'] = {'uid': 'u_spam', 'name': 'spam', 'exam': 'sipahi', 'subj': 'polity', 'text': 'प्रश्न तीन', 'img': false, 'at': clock.now(), 'ans': 0, 'ok': false, 'reports': 0, 'hidden': false};
      expect((await qa.list(exam: 'sipahi', refresh: true))!.length, 1);
      await qa.block('u_spam');
      expect((await qa.list(exam: 'sipahi', refresh: true))!, isEmpty);
      expect(db.docs['qaUser/u_me']!['bl'], ['u_spam']);
    });

    test('खाता मिटाना: सवाल/जवाब गुमनाम, फ़ोटो मिटे, qaUser मिटे', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      expect(await qa.ask(exam: 'sipahi', subj: 'polity', text: 'मेरा प्रश्न फ़ोटो के साथ', photo: Uint8List(10)), isNull);
      db.docs['qa/Q9'] = {'uid': 'u_other', 'name': 'other', 'exam': 'sipahi', 'subj': 'polity', 'text': 'प्रश्न?', 'img': false, 'at': clock.now(), 'ans': 0, 'ok': false, 'reports': 0, 'hidden': false};
      clock.advance(const Duration(minutes: 1));
      expect(await qa.answer(QaQuestion.from('Q9', db.docs['qa/Q9']!), 'मेरा उत्तर'), isNull);
      expect(await st.cloud.deleteAccount(), isNull);
      final mineQ = db.docs.entries.where((e) => e.key.startsWith('qa/') && e.key.split('/').length == 2 && e.key != 'qa/Q9').single.value;
      expect(mineQ['uid'], 'deleted');
      expect(mineQ['img'], isFalse);
      expect(db.docs.keys.where((k) => k.endsWith('/img/0')), isEmpty);
      expect(db.docs['qa/Q9/ans/u_me']!['uid'], 'deleted');
      expect(db.docs['qa/Q9/ans/u_me']!['text'], 'मेरा उत्तर');
      expect(db.docs['qaUser/u_me'], isNull);
    });
  });
}
