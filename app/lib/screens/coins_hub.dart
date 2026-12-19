import 'package:material_ui/material_ui.dart';

import 'package:oprep_avatar/oprep_avatar.dart' show ShopCatalog;

import '../content/essentials.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../engine/coin_advice.dart';
import '../integrations.dart';
import 'arcade.dart';
import 'coinloot.dart' show openCoinLoot;
import 'essentials.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeGames;
import '../widgets/common.dart';
import 'placeholder.dart';
import '../widgets/progress/powerups.dart' show showPowerUps;

/// सिक्के कहाँ लगें — एक प्रविष्टि। नया उपयोग जोड़ना = [coinUses] में एक पंक्ति।
class CoinUse {
  const CoinUse({required this.id, required this.icon, required this.titleKey, required this.subKey, this.status = CoinUseStatus.ready, this.open, this.items = const [], this.subArgs = const {}});
  final String id, titleKey, subKey;
  final IconData icon;
  final CoinUseStatus status;
  final void Function(BuildContext context)? open;

  /// "जल्द" वाले हिस्से की सूची (जैसे आर्केड के खेलों के नाम) — l10n keys
  final List<String> items;

  /// subKey के {placeholders}
  final Map<String, Object> subArgs;
}

enum CoinUseStatus { ready, soon, firebase }

/// आर्केड के खेल (package आने तक "जल्द" सूची) — l10n keys
const arcadeGameKeys = ['ag_math_school', 'ag_sentence', 'ag_words', 'ag_math_race', 'ag_warrior', 'ag_math_sudoku'];

/// सिक्कों के सारे उपयोग — data-driven; hub इसी सूची से बनता है
List<CoinUse> coinUses(AppState st) => [
      CoinUse(
        id: 'shop',
        icon: Icons.storefront_rounded,
        titleKey: 'use_shop',
        subKey: 'use_shop_s',
        open: (c) => Navigator.push(c, page(const ShopRoute())),
      ),
      CoinUse(
        id: 'arcade',
        icon: Icons.sports_esports_rounded,
        titleKey: 'use_arcade',
        subKey: 'use_arcade_s',
        status: Integrations.arcadeReady ? CoinUseStatus.ready : CoinUseStatus.soon,
        open: Integrations.arcadeReady
            ? (c) => Navigator.push(c, page(Integrations.arcadeScreen(c)))
            : (c) => Navigator.push(c, page(const ComingSoonScreen(titleKey: 'use_arcade', bodyKey: 'arcade_soon', icon: Icons.sports_esports_rounded))),
        items: Integrations.arcadeReady ? const [] : arcadeGameKeys,
      ),
      CoinUse(
        id: 'essentials',
        icon: Icons.style_rounded,
        titleKey: 'use_essentials',
        subKey: 'use_essentials_s',
        subArgs: {'a': KitPrices.price(KitLevel.intermediate), 'b': KitPrices.price(KitLevel.advanced)},
        status: st.repo.essentialsIfLoaded(st.exam).ready ? CoinUseStatus.ready : CoinUseStatus.soon,
        open: (c) => openEssentials(c),
        items: [for (final k in kitOrder) kitKey(k)],
      ),
      // Coin Loot अब बना हुआ है (साइड पैनल से भी खुलता है) — यहाँ "जल्द" नहीं, सीधे खोलें; login की बात वहीं दिखती है
      const CoinUse(id: 'coinloot', icon: Icons.casino_rounded, titleKey: 'coinloot_t', subKey: 'use_coinloot_s', open: openCoinLoot),
    ];

/// सुझाव के खेल-key → oprep_arcade का game id
String arcadeGameFor(String key) => switch (key) {
      'ag_math_school' => ArcadeGames.mathGym,
      'ag_sentence' => ArcadeGames.sentenceBuilder,
      _ => ArcadeGames.vocabBuilder,
    };

/// छात्र की कमज़ोरी से बने सुझाव (मौजूदा परीक्षा)
List<CoinAdvice> adviceFor(AppState st) {
  final exam = st.exam;
  final man = st.repo.manifestIfLoaded(exam);
  final subjects = man?.subjects.map((x) => x.id) ?? const <String>[];
  final nudge = ShopCatalog.nudge(totalEarned: st.coins.rankEarned, spendable: st.coins.balance, owned: st.coins.owned);
  return coinAdvice(
    subjectSignals(st.progress, exam, subjects, topicName: (id) => man?.topicById[id]?.name(st.lang) ?? id),
    shopItemId: nudge?.item.id,
    shopPrice: nudge?.item.price ?? 0,
    coinsShort: nudge?.coinsShort ?? 0,
  );
}

void openCoinHub(BuildContext context) => Navigator.push(context, page(const CoinsHubScreen()));

/// "सिक्के कहाँ लगाएँ"
class CoinsHubScreen extends StatelessWidget {
  const CoinsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.coins;
    final toNext = Levels.toNext(c.rankEarned);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('coin_hub_title'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Box(
          child: Row(children: [
            Integrations.avatar(level: c.levelIndex, size: 56, equipped: c.equippedSet),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.toll_rounded, color: C.gold, size: 22),
                  const SizedBox(width: 6),
                  Text('${c.balance}', style: numStyle(26, color: C.gold)),
                  const SizedBox(width: 6),
                  Flexible(child: Text(s.t('hub_balance'), style: small)),
                ]),
                const SizedBox(height: 2),
                Text(s.f('earned_total', {'n': c.rankEarned}), style: small),
                Text(c.levelNameIn(st.lang), style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800)),
                if (toNext != null) ...[
                  const SizedBox(height: 4),
                  Bar(value: Levels.progress(c.rankEarned), color: C.gold, height: 5),
                ],
              ]),
            ),
          ]),
        ),
        // v0.3.6: पावर-अप (पहले मेरी प्रगति में)
        const SizedBox(height: 10),
        Box(
          key: const ValueKey('hub_powerups'),
          onTap: () => showPowerUps(context),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Icon(c.boostActive(st.now) ? Icons.bolt_rounded : Icons.rocket_launch_rounded, color: C.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(s.f('hub_powerups', {'n': c.powerUps.values.fold<int>(0, (a, b) => a + b)}), style: ts(14.5, w: FontWeight.w700, h: 1.3))),
            const Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
        ..._forYou(context, st),
        SectionTitle(s.t('hub_spend')),
        for (final (i, u) in coinUses(st).indexed) ...[_UseTile(n: i + 1, use: u), const SizedBox(height: 10)],
        SectionTitle(s.t('hub_earn')),
        Box(
          child: Column(children: [
            for (final (k, v) in CoinRules.table)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text(s.t(k), style: const TextStyle(fontSize: 14.5, height: 1.3))),
                  CoinChip(v),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        InfoBox(child: Text(s.t('hub_footer'), style: small, textAlign: TextAlign.center)),
      ]),
    );
  }
}

List<Widget> _forYou(BuildContext context, AppState st) {
  final adv = adviceFor(st);
  final decks = studyFirstDecks(st);
  if (adv.isEmpty && decks.isEmpty) return const [];
  return [
    SectionTitle(st.s.t('hub_for_you')),
    InfoBox(margin: const EdgeInsets.only(bottom: 10), child: Text(st.s.t('hub_for_you_s'), style: small)),
    // v0.3.2: फ़ास्ट-फ़ायर में किसी Essentials डेक के पिछले 2 राउंड 70% से कम — पहले वही डेक
    for (final d in decks) ...[StudyFirstTile(deck: d), const SizedBox(height: 10)],
    for (final a in adv) ...[AdviceCard(advice: a), const SizedBox(height: 10)],
  ];
}

/// पिछले 2 फ़ास्ट-फ़ायर राउंड में कमज़ोर रहे Essentials डेक (मौजूदा परीक्षा के किट में हों)
List<EssDeck> studyFirstDecks(AppState st) {
  final cat = st.repo.essentialsIfLoaded(st.exam);
  return [for (final id in st.arcade.weakDecks) ?cat.deck(id)];
}

/// "पहले ये याद कर लें → OP Essential Kit: वर्ग 1 से 25 तक (पढ़ें)"
class StudyFirstTile extends StatelessWidget {
  const StudyFirstTile({super.key, required this.deck});
  final EssDeck deck;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final acc = st.arcade.deckRounds[deck.id] ?? const <double>[];
    return Box(
      key: ValueKey('study_first_${deck.id}'),
      color: C.tint(C.kit, .12),
      border: C.kit.withValues(alpha: .6),
      onTap: () => Navigator.push(context, page(DeckScreen(exam: st.exam, deckId: deck.id))),
      child: Row(children: [
        const Icon(Icons.menu_book_rounded, color: C.kit, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('sf_title'), style: ts(13.5, c: C.muted, w: FontWeight.w800)),
            Text(s.f('sf_deck', {'d': deck.title(st.lang)}), style: ts(16, w: FontWeight.w800, h: 1.3)),
            if (acc.length >= 2) Text(s.f('sf_why', {'a': (acc[acc.length - 2] * 100).round(), 'b': (acc.last * 100).round()}), style: small),
          ]),
        ),
        Text(s.t('sf_open'), style: ts(14, c: C.kit, w: FontWeight.w800)),
        const Icon(Icons.chevron_right_rounded, color: C.kit),
      ]),
    );
  }
}

/// एक सुझाव: कारण (संख्या सहित) · सुझाई चीज़ · कीमत/मुफ़्त · बटन
class AdviceCard extends StatelessWidget {
  const AdviceCard({super.key, required this.advice});
  final CoinAdvice advice;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final a = advice;
    final shop = a.kind == AdviceKind.shop;
    final item = shop ? ShopCatalog.item(a.shopItemId!) : null;
    final subName = a.subject == null ? '' : (st.repo.manifestIfLoaded(st.exam)?.subject(a.subject!)?.name(st.lang) ?? a.subject!);
    final reason = shop
        ? s.t('adv_nothing_weak')
        : [
            if (a.mastery != null) '$subName ${(a.mastery! * 100).round()}%'
            else if (a.topicMastery != null) '${a.topic} ${(a.topicMastery! * 100).round()}%'
            else subName,
            if (a.mastery != null && a.topicMastery != null && a.topic != null) '${a.topic} ${(a.topicMastery! * 100).round()}%',
            if (a.slow) s.f('adv_sec', {'n': a.secPerQ!.round()}),
            if (a.mistakes >= AdviceRules.mistakesAtLeast) s.f('adv_mistakes', {'n': a.mistakes}),
          ].join(' · ');
    final title = shop ? item!.name(st.lang) : '${s.t(kitKey(a.kit!))} · ${s.t('lvl_${a.level.name}')}';
    final games = [for (final g in a.games) g == 'ag_math_school' && a.track != null ? '${s.t(g)} (${s.t('trk_${a.track}')})' : s.t(g)];
    final kitsReady = st.repo.essentialsIfLoaded(st.exam).ready;
    final price = shop ? a.shopPrice : a.kitPrice;
    return Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: shop ? const Color(0xFF2A2210) : C.goldBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(shop ? Icons.shield_rounded : Icons.style_rounded, color: shop ? C.gold : C.gold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(reason, style: const TextStyle(fontSize: 13, color: C.orange, fontWeight: FontWeight.w700, height: 1.35)),
              const SizedBox(height: 2),
              Text(title, style: h3),
              if (a.games.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (i, g) in a.games.indexed)
                    ActionChip(
                      key: ValueKey('adv_game_$g'),
                      avatar: const Icon(Icons.sports_esports_rounded, size: 16, color: C.gold),
                      label: Text(games[i], style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      backgroundColor: C.card2,
                      side: const BorderSide(color: C.line),
                      onPressed: () => openArcadeGame(context, arcadeGameFor(g)),
                    ),
                ]),
              ],
            ]),
          ),
          if (!shop && !kitsReady) const Padding(padding: EdgeInsets.only(left: 6), child: SoonTag()),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          if (price == 0)
            Tag(s.t('free'), color: C.greenText, bg: C.greenBg)
          else ...[
            CoinChip(price),
            if (!shop && KitPrices.trialAllFree) ...[const SizedBox(width: 6), Tag(s.t('adv_now_free'), color: C.greenText, bg: C.greenBg)],
            // "बस 150 सिक्के और" पूरी बची जगह में (पहले Spacer से आधी जगह मिलती थी — 3 पंक्तियों में टूटता था)
            if (shop && a.coinsShort > 0) ...[const SizedBox(width: 6), Expanded(child: Text(s.f('adv_short', {'n': a.coinsShort}), maxLines: 2, style: small))],
          ],
          if (price != 0 && shop && a.coinsShort > 0) const SizedBox(width: 6) else const Spacer(),
          // कई सुझाव — इसलिए दूसरा बटन (tonal), नींबू-हरा नहीं (हर स्क्रीन पर एक ही मुख्य बटन)
          TonalBtn(s.t(shop ? 'adv_open_shop' : 'adv_view'),
              color: shop ? C.gold : C.kit,
              expand: false,
              icon: Icons.arrow_forward_rounded,
              onPressed: () => shop ? Navigator.push(context, page(const ShopRoute())) : openEssentials(context, kit: a.kit!.name)),
        ]),
      ]),
    );
  }
}

class _UseTile extends StatelessWidget {
  const _UseTile({required this.n, required this.use});
  final int n;
  final CoinUse use;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final soon = use.status != CoinUseStatus.ready;
    return Box(
      onTap: use.open == null ? null : () => use.open!(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: soon ? C.card2 : C.goldBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(use.icon, color: soon ? C.muted : C.gold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n. ${s.t(use.titleKey)}', style: h3),
              Text(use.subArgs.isEmpty ? s.t(use.subKey) : s.f(use.subKey, use.subArgs), style: small),
              // लंबा "Firebase जुड़ने पर" tag शीर्षक को न दबाए — नीचे
              if (use.status == CoinUseStatus.firebase) ...[const SizedBox(height: 6), const FirebaseTag()],
            ]),
          ),
          switch (use.status) {
            CoinUseStatus.ready => const Icon(Icons.chevron_right_rounded, color: C.muted),
            CoinUseStatus.soon => const SoonTag(),
            CoinUseStatus.firebase => const SizedBox.shrink(),
          },
        ]),
        if (use.items.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final k in use.items) Tag(s.t(k), color: C.text, bg: C.card2)]),
        ],
      ]),
    );
  }
}
