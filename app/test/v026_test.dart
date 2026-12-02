// v0.2.6: OP Essentials — विकल्प-निर्माण, Leitner, बैज, सिक्के, परीक्षा-वार छँटाई
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/essentials_store.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/leitner.dart';
import 'package:shared_preferences/shared_preferences.dart';

EssentialsCatalog bundled(String exam) =>
    EssentialsCatalog.fromJson(jsonDecode(utf8.decode(gzip.decode(File('assets/content/$exam/essentials.json.gz').readAsBytesSync()))));

EssCard card(String id, String f, String b, {List<String> tags = const []}) => EssCard(id: id, f: f, b: b, tags: tags);
EssDeck deck(String id, List<EssCard> cards, {KitLevel level = KitLevel.beginner, String kit = 'maths'}) =>
    EssDeck(id: id, kit: kit, hi: id, level: level, mode: 'flash', cards: cards);

void main() {
  final source = jsonDecode(File('../content/essentials/essentials.json').readAsStringSync()) as Map<String, dynamic>;
  final allDecks = (source['decks'] as List).cast<Map<String, dynamic>>();

  group('परीक्षा-वार छँटाई (bundle)', () {
    for (final exam in ['sipahi', 'daroga', 'ntpc', 'sscgd']) {
      test(exam, () {
        final cat = bundled(exam);
        final want2 = {for (final d in allDecks) if (d['exams'] == null || (d['exams'] as List).isEmpty || (d['exams'] as List).contains(exam)) d['id'] as String};
        expect(want2.isNotEmpty, isTrue);
        expect(cat.decks.keys.toSet(), want2);
        // कार्ड पूरे और वही
        final src = {for (final d in allDecks) d['id'] as String: d};
        for (final d in cat.decks.values) {
          expect(d.cards.length, (src[d.id]!['cards'] as List).length);
          final c0 = (src[d.id]!['cards'] as List).first as Map;
          expect(d.cards.first.f, c0['front_hi']);
          expect(d.cards.first.b, c0['back_hi']);
        }
        // किट-क्रम: Maths, Reasoning, English, हिंदी, Science, Polity, History, Bihar GK, Computer, GK, Geography
        final order = KitId.values.map((k) => k.name).toList();
        final ids = cat.kits.map((k) => k.id).toList();
        expect(ids, [for (final k in order) if (ids.contains(k)) k]);
        expect(cat.kits.every((k) => k.deckIds.isNotEmpty), isTrue);
      });
    }

    test('सिपाही में तर्कशक्ति के डेक नहीं (exams[] में सिपाही नहीं), NTPC में अंग्रेज़ी नहीं', () {
      expect(bundled('sipahi').decks.keys.any((k) => k.startsWith('reasoning-alphabet-forward')), isFalse);
      expect(bundled('ntpc').decks.keys.any((k) => k.startsWith('english-')), isFalse);
      expect(bundled('sscgd').deck('english-articles'), isNotNull);
    });

    test('शुरुआत-योजना: मौजूद डेक ही, दिन 1–3 पहले', () {
      final cat = bundled('sipahi');
      expect(cat.plan.first.days, '1-3');
      expect(cat.plan.first.deckIds, contains('maths-tables-1-10'));
      for (final p in cat.plan) {
        for (final id in p.deckIds) {
          expect(cat.deck(id), isNotNull, reason: id);
        }
      }
      expect(cat.plan.last.deckIds, contains('hindi-sandhi'));
    });
  });

  group('तेज़ परीक्षा के विकल्प', () {
    test('हर डेक, हर कार्ड: उत्तर कभी विकल्प में दोबारा नहीं, विकल्प अनोखे', () {
      for (final exam in ['sipahi', 'ntpc', 'sscgd']) {
        final cat = bundled(exam);
        for (final d in cat.decks.values) {
          for (final c in d.cards) {
            for (final lang in ['hi', 'en']) {
              final ds = distractors(c, d, lang, Random(c.id.hashCode));
              final ans = c.back(lang).trim();
              expect(ds.contains(ans), isFalse, reason: '${c.id} $ans $ds');
              expect(ds.toSet().length, ds.length, reason: '${c.id} $ds');
              expect(ds.length, lessThanOrEqualTo(3));
              if (d.cards.map((x) => x.back(lang).trim()).toSet().length >= 4 || parseNumeric(ans) != null) {
                expect(ds.length, 3, reason: '${c.id} $ds');
              }
            }
          }
        }
      }
    });

    test('संख्या वाले डेक: पास के मान, वही रूप (%/इकाई/दशमलव)', () {
      final d = bundled('sipahi').deck('maths-tables-1-10')!;
      final c = d.cards.firstWhere((x) => x.f == '7 × 8');
      final ds = distractors(c, d, 'hi', Random(1));
      for (final x in ds) {
        expect((int.parse(x) - 56).abs(), lessThanOrEqualTo(10), reason: '$ds');
      }
      final sq = bundled('sipahi').deck('maths-surds')!;
      final s2 = sq.cards.first; // √2 ≈ 1.414
      for (final x in distractors(s2, sq, 'hi', Random(2))) {
        expect(RegExp(r'^\d+\.\d{3}$').hasMatch(x), isTrue, reason: x);
      }
      final pct = bundled('sipahi').deck('maths-frac-pct-basic')!;
      final half = pct.cards.firstWhere((x) => x.b == '50%');
      expect(distractors(half, pct, 'hi', Random(3)).every((x) => x.endsWith('%') && x != '50%'), isTrue);
    });

    test('छोटा डेक: जितने अलग उत्तर हों उतने विकल्प', () {
      final d = deck('tiny', [card('a', 'A?', 'x'), card('b', 'B?', 'y'), card('c', 'C?', 'x')]);
      expect(distractors(d.cards[0], d, 'hi', Random(1)), ['y']);
    });

    test('buildQuiz: सही index सही उत्तर पर', () {
      final d = bundled('sipahi').deck('science-vitamins')!;
      final items = buildQuiz(d, 'hi', Random(5), (_) => null, 100, n: 10);
      expect(items.length, 10);
      for (final it in items) {
        expect(it.options[it.answer], it.card.back('hi').trim());
        expect(it.options.toSet().length, it.options.length);
      }
    });
  });

  group('Leitner', () {
    test('लगातार 2 सही = पक्का; ग़लत → कल फिर, पक्का हटे', () {
      var s = review(null, true, 100);
      expect(s.pakka, isFalse);
      expect(s.due, 100 + Leitner.intervals[1]);
      s = review(s, true, 102);
      expect(s.pakka, isTrue);
      expect(s.box, 2);
      s = review(s, false, 106);
      expect(s.pakka, isFalse);
      expect(s.due, 107); // कल
      expect(s.box, 0);
      s = review(s, true, 107);
      expect(s.pakka, isFalse); // streak 1
      s = review(s, true, 108);
      expect(s.pakka, isTrue);
    });

    test('ग़लत → सही → ग़लत → सही: कभी पक्का नहीं', () {
      CardState? s;
      for (final ok in [false, true, false, true]) {
        s = review(s, ok, 1);
      }
      expect(s!.pakka, isFalse);
    });

    test('क्रम: दोहराने वाले, फिर नए, फिर आगे के', () {
      final d = deck('d', [for (var i = 0; i < 4; i++) card('c$i', 'f$i', 'b$i')]);
      final st = {'c0': const CardState(due: 50, box: 2, streak: 2, pakka: true), 'c2': const CardState(due: 9, box: 0)};
      final order = studyOrder(d, (id) => st[id], 10).map((c) => c.id).toList();
      expect(order, ['c2', 'c1', 'c3', 'c0']);
    });

    test('JSON', () {
      const s = CardState(box: 3, streak: 4, due: 77, pakka: true, coined: true, seen: 9);
      final b = CardState.fromJson(jsonDecode(jsonEncode(s.toJson())) as List);
      expect([b.box, b.streak, b.due, b.pakka, b.coined, b.seen], [3, 4, 77, true, true, 9]);
    });
  });

  group('बैज', () {
    final beg = deck('b', [for (var i = 0; i < 10; i++) card('b$i', 'f', 'x$i')]);
    final mid = deck('m', [for (var i = 0; i < 10; i++) card('m$i', 'f', 'y$i')], level: KitLevel.intermediate);
    CardState? Function(String) pk(Set<String> ids) => (id) => ids.contains(id) ? const CardState(pakka: true) : null;
    test('शुरुआत → पक्का (80% शुरुआती) → एडवांस (बाकी भी 80%)', () {
      expect(kitBadge([beg, mid], pk({})), KitBadge.start);
      expect(kitBadge([beg, mid], pk({for (var i = 0; i < 7; i++) 'b$i'})), KitBadge.start); // 70%
      expect(kitBadge([beg, mid], pk({for (var i = 0; i < 8; i++) 'b$i'})), KitBadge.pakka); // 80%
      expect(kitBadge([beg, mid], pk({for (var i = 0; i < 8; i++) 'b$i', for (var i = 0; i < 7; i++) 'm$i'})), KitBadge.pakka);
      expect(kitBadge([beg, mid], pk({for (var i = 0; i < 8; i++) 'b$i', for (var i = 0; i < 8; i++) 'm$i'})), KitBadge.advanced);
      // इंटरमीडिएट पक्के पर शुरुआती नहीं → शुरुआत
      expect(kitBadge([beg, mid], pk({for (var i = 0; i < 10; i++) 'm$i'})), KitBadge.start);
      expect(kitPakka([beg, mid], pk({'b1', 'm1'})), .1);
    });
  });

  group('सिक्के (EssentialsStore)', () {
    test('+1 हर नया पक्का कार्ड (एक बार) · +20 पूरा डेक (एक बार) · कीमतें', () async {
      SharedPreferences.setMockInitialValues({});
      final store = Store(await SharedPreferences.getInstance());
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final coins = CoinLedger(store, clock);
      final ess = EssentialsStore(store, clock, coins);
      final d = deck('d', [card('a', '1', 'x'), card('b', '2', 'y')]);
      ess.record(d, d.cards[0], true);
      expect(coins.byReason['ess_card'], isNull);
      var r = ess.record(d, d.cards[0], true);
      expect(r.newPakka, isTrue);
      expect(coins.byReason['ess_card'], KitPrices.cardPakka);
      ess.record(d, d.cards[0], false); // पक्का हटा
      ess.record(d, d.cards[0], true);
      ess.record(d, d.cards[0], true); // फिर पक्का — सिक्का दोबारा नहीं
      expect(coins.byReason['ess_card'], 1);
      ess.record(d, d.cards[1], true);
      r = ess.record(d, d.cards[1], true);
      expect(r.deckDone, isTrue);
      expect(coins.byReason['ess_deck'], KitPrices.deckPakka);
      expect(coins.byReason['ess_card'], 2);
      ess.record(d, d.cards[1], true);
      expect(coins.byReason['ess_deck'], 20);
      expect(ess.reviewedToday, 8);
      // कीमतें: शुरुआत मुफ़्त, 200, 400; ट्रायल में सब खुला
      expect(KitPrices.table, {KitLevel.beginner: 0, KitLevel.intermediate: 200, KitLevel.advanced: 400});
      expect(KitPrices.cardPakka, 1);
      expect(KitPrices.deckPakka, 20);
      expect(ess.canOpen('maths', KitLevel.beginner), isTrue);
      expect(ess.canOpen('maths', KitLevel.advanced), KitPrices.trialAllFree);
      expect(ess.canOpen('maths', KitLevel.advanced, pro: true), isTrue);
      // CoinRules.table में भी वही
      expect(CoinRules.table.firstWhere((r) => r.$1 == 'cr_ess_card').$2, KitPrices.cardPakka);
      expect(CoinRules.table.firstWhere((r) => r.$1 == 'cr_ess_deck').$2, KitPrices.deckPakka);
    });
  });

  test('parseNumeric', () {
    expect(parseNumeric('50%')!.v, 50);
    expect(parseNumeric('1.414')!.dec, 3);
    expect(parseNumeric('5 मीटर/सेकंड')!.suf, ' मीटर/सेकंड');
    expect(parseNumeric('36  (नियम: n²)'), isNull);
    expect(parseNumeric('1/20'), isNull);
    expect(parseNumeric('NaCl'), isNull);
  });
}
