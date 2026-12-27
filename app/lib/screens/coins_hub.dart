import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import 'package:oprep_avatar/oprep_avatar.dart' show ShopCatalog;

import '../core/flavor.dart';
import '../widgets/photo_avatar.dart' show MyPhotoOr;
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
import '../widgets/gfx/game.dart';
import '../widgets/player/player.dart' show PageTitle, PlayerHexClip;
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
        subKey: Flavor.isDirect ? 'use_essentials_s' : 'use_essentials_s_p',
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

/// "सिक्के कहाँ लगाएँ" — 19 दिसं 2026 (निदेशक, APK v0.5.0: "सारे बॉक्स/बटन की हाइट कम करनी है"): नया गेम-रूप —
/// कटे-कोने वाले पतले OpCard, आड़ी पट्टियाँ (ऊँचाई ~50), तिरछे OpBtn। रंग = अर्थ: सुनहरा = सिक्के/लेवल,
/// बैंगनी-गुलाबी = पावर-अप (स्पेशल), लाल = कमज़ोरी/ग़लती, हरा = मुफ़्त।
class CoinsHubScreen extends StatelessWidget {
  const CoinsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.coins;
    final toNext = Levels.toNext(c.rankEarned);
    final boost = c.boostActive(st.now);
    // फ़ोन-जाँच 3, F2.2 (निदेशक, 20 दिसं): ऊपर सुनहरी पट्टी में "स्टोर रूम / परचेज़िंग रूम"; पन्ना नए गेम-रूप में —
    // पीछे धीमी सुनहरी-बैंगनी रोशनी, सुनहरी पट्टी के अंदर हेडिंग, "सिक्के कैसे कमाएँ" कम-ऊँचाई की तिरछी पट्टियों में।
    return Scaffold(
      backgroundColor: G.page,
      body: Aurora(
        colors: const [G.gold2, G.special1, G.cyan],
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(10, 4, 12, 24), children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            const _GoldBack(),
            Expanded(child: PageTitle(s.t('f2_hub_title'), key: const ValueKey('hub_title'))),
          ]),
        ),
        // बटुआ: अवतार · सिक्के (बड़े सुनहरे अंक) · कुल कमाए · लेवल + पतली पट्टी
        OpCard(
          key: const ValueKey('hub_wallet'),
          edge: G.gold2.withValues(alpha: .8),
          glow: true,
          pad: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          fill: const OpLinear(colors: [Duo(0xFF3A2A00, 0xFFFBE9B8, 0xFFF3F6FA), Duo(0xFF1A1405, 0xFFFFF8E4, 0xFFFFFFFF), Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)], stops: [0, .4, 1]),
          child: Row(children: [
            ClipPath(clipper: const PlayerHexClip(), child: MyPhotoOr(size: 46, fallback: Integrations.avatar(level: c.levelIndex, size: 46, equipped: c.equippedSet))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  const GoldCoin(size: 20),
                  const SizedBox(width: 6),
                  Text('${c.balance}', style: numStyle(24, color: G.gold1)),
                  const SizedBox(width: 6),
                  Flexible(child: Text(s.t('hub_balance'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w700, c: C.muted))),
                ]),
                const SizedBox(height: 2),
                Row(children: [
                  GoldTag(c.levelNameIn(st.lang), size: 11),
                  const SizedBox(width: 6),
                  Expanded(child: Text(s.f('earned_total', {'n': c.rankEarned}), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w600, c: C.muted))),
                ]),
                if (toNext != null) ...[
                  const SizedBox(height: 5),
                  Bar(value: Levels.progress(c.rankEarned), color: G.gold2, height: 4),
                ],
              ]),
            ),
          ]),
        ),
        // v0.3.6: पावर-अप (पहले मेरी प्रगति में) — स्पेशल = बैंगनी-गुलाबी
        const SizedBox(height: 8),
        _HubRow(
          key: const ValueKey('hub_powerups'),
          color: G.special1,
          icon: boost ? Icons.bolt_rounded : Icons.rocket_launch_rounded,
          title: s.f('hub_powerups', {'n': c.powerUps.values.fold<int>(0, (a, b) => a + b)}),
          onTap: () => showPowerUps(context),
        ),
        ..._forYou(context, st),
        _HubHead(s.t('hub_spend')),
        for (final (i, u) in coinUses(st).indexed) ...[_UseTile(n: i + 1, use: u), const SizedBox(height: 6)],
        _HubHead(s.t('hub_earn')),
        // हर नियम = एक पतली तिरछी 3D पट्टी (रंग बदलते क्रम में) · दाएँ सुनहरा सिक्का-टैग
        Column(
          key: const ValueKey('hub_earn_table'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (k, v)) in CoinRules.table.indexed)
              Padding(
                key: ValueKey('hub_earn_$i'),
                padding: const EdgeInsets.only(bottom: 5, right: 4),
                child: GameStrip(color: G.strip(i + 1), title: s.t(k), titleLines: 2, height: Plain.h(36), trailing: _CoinTag(v)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(s.t('hub_footer'), style: ts(12, w: FontWeight.w700, c: G.gold1.pg.withValues(alpha: .8), h: 1.4), textAlign: TextAlign.center),
        ),
          ]),
        ),
      ),
    );
  }
}

/// ← वापस: सुनहरी किनार वाला छोटा तिरछा बटन (Material का सादा तीर नहीं)
class _GoldBack extends StatelessWidget {
  const _GoldBack();
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: AppScope.of(context).s.t('back'),
        child: OpGesture(
          key: const ValueKey('hub_back'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.maybePop(context),
          child: SizedBox(
            width: 42,
            height: Plain.h(48),
            child: Center(
              child: Container(
                width: 36,
                height: 32,
                decoration: ShapeDecoration(
                  shape: const SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.3)),
                  gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(G.gold2, .45), const Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF)]),
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 19, color: G.gold1),
              ),
            ),
          ),
        ),
      );
}

/// सेक्शन-हेडिंग = सुनहरी तिरछी पट्टी के अंदर गहरे अक्षर (निदेशक F2.2: "सुनहरी पट्टी के अंदर हेडिंग")
class _HubHead extends StatelessWidget {
  const _HubHead(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Plain.on
      ? Padding(padding: const EdgeInsets.fromLTRB(0, 10, 0, 6), child: PlainHead(text))
      : Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 30, 7),
        child: Container(
          height: 30,
          padding: const EdgeInsets.fromLTRB(10, 0, 18, 0),
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 10, both: false, side: BorderSide(color: G.goldLip, width: 1)),
            gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
            shadows: GfxScope.lite(context) ? null : [OpGlow(color: G.gold2.withValues(alpha: .35), blurRadius: 8), const OpGlow(color: G.goldLip, offset: Offset(0, 2))],
          ),
          child: Row(children: [
            const Icon(Icons.toll_rounded, size: 17, color: G.onGold),
            const SizedBox(width: 6),
            Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: G.onGold, height: 1.1))),
          ]),
        ),
      );
}

/// पतली आड़ी पट्टी: रंगीन चौकोर आइकन · शीर्षक (+ उप-पंक्ति) · दाएँ तिरछा "›"/टैग
class _HubRow extends StatelessWidget {
  const _HubRow({super.key, required this.color, required this.icon, required this.title, this.sub, this.trailing, this.onTap, this.dim = false, this.below});
  final Color color;
  final IconData icon;
  final String title;
  final String? sub;
  final Widget? trailing, below;
  final VoidCallback? onTap;
  final bool dim;
  @override
  Widget build(BuildContext context) {
    final k = dim ? C.muted : color;
    return OpCard(
      edge: k.withValues(alpha: .55),
      cut: 8,
      pad: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      fill: OpLinear(colors: [G.deep(k, .28), const Duo(0xFF10142A, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .6]),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: Plain.h(36)),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: k.withValues(alpha: .7))), color: G.deep(k, .45)),
              child: Icon(icon, size: 19, color: G.lift(k, .25)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: C.text, h: 1.2)),
                if (sub != null) Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w600, c: C.muted, h: 1.3)),
              ]),
            ),
            const SizedBox(width: 6),
            trailing ?? (onTap == null ? const SizedBox.shrink() : StripGo(color: dim ? C.muted : k)),
          ]),
        ),
        ?below,
      ]),
    );
  }
}

List<Widget> _forYou(BuildContext context, AppState st) {
  final adv = adviceFor(st);
  final decks = studyFirstDecks(st);
  if (adv.isEmpty && decks.isEmpty) return const [];
  return [
    _HubHead(st.s.t('hub_for_you')),
    Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 6), child: Text(st.s.t('hub_for_you_s'), style: ts(12.5, w: FontWeight.w600, c: C.muted.pg, h: 1.35))),
    // v0.3.2: फ़ास्ट-फ़ायर में किसी Essentials डेक के पिछले 2 राउंड 70% से कम — पहले वही डेक
    for (final d in decks) ...[StudyFirstTile(deck: d), const SizedBox(height: 6)],
    for (final a in adv) ...[AdviceCard(advice: a), const SizedBox(height: 6)],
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
    return _HubRow(
      key: ValueKey('study_first_${deck.id}'),
      color: C.kit,
      icon: Icons.menu_book_rounded,
      title: s.f('sf_deck', {'d': deck.title(st.lang)}),
      sub: [s.t('sf_title'), if (acc.length >= 2) s.f('sf_why', {'a': (acc[acc.length - 2] * 100).round(), 'b': (acc.last * 100).round()})].join(' · '),
      trailing: StripGo(color: C.kit, label: s.t('sf_open')),
      onTap: () => Navigator.push(context, page(DeckScreen(exam: st.exam, deckId: deck.id))),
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
    final accent = shop ? G.gold2 : C.kit;
    return OpCard(
      edge: accent.withValues(alpha: .55),
      cut: 8,
      pad: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 32,
            height: 32,
            decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: accent.withValues(alpha: .7))), color: G.deep(accent, .4)),
            child: Icon(shop ? Icons.shield_rounded : Icons.style_rounded, size: 19, color: shop ? G.gold1 : G.lift(C.kit, .25)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              // कमज़ोरी/ग़लती = लाल (रंग-अर्थ नियम)
              Text(reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: shop ? C.muted : const Duo(0xFFFF8A8A, 0xFFBD0505, 0xFFC02020), fontWeight: FontWeight.w700, height: 1.3)),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: C.text, h: 1.25)),
              if (a.games.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final (i, g) in a.games.indexed)
                    OpChip(key: ValueKey('adv_game_$g'), label: games[i], icon: Icons.sports_esports_rounded, selected: false, fontSize: 12.5, onTap: () => openArcadeGame(context, arcadeGameFor(g))),
                ]),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 4),
        // किट अभी तैयार नहीं: सिर्फ़ एक साफ़ पंक्ति "यह किट जल्द आएगी" — "जल्द" + "मुफ़्त" + "देखें" एक साथ नहीं
        if (!shop && !kitsReady)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              const Icon(Icons.hourglass_top_rounded, size: 15, color: C.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(s.t('adv_kit_soon'), key: const ValueKey('adv_kit_soon'), style: small)),
            ]),
          )
        else
          Row(children: [
            if (price == 0)
              OpTag(s.t('free'), fg: C.greenText)
            else ...[
              _CoinTag(price),
              if (!shop && KitPrices.trialAllFree) ...[const SizedBox(width: 6), OpTag(s.t('adv_now_free'), fg: C.greenText)],
            ],
            const Spacer(),
            // कई सुझाव — इसलिए दूसरा बटन (गहरा, रंगीन किनार), सुनहरा मुख्य नहीं
            OpBtn(
              label: s.t(shop ? 'adv_open_shop' : 'adv_view'),
              kind: OpBtnKind.dark,
              color: accent,
              height: 34,
              fontSize: 13.5,
              expand: false,
              icon: Icons.arrow_forward_rounded,
              onTap: () => shop ? Navigator.push(context, page(const ShopRoute())) : openEssentials(context, kit: a.kit!.name),
            ),
          ]),
        // "बस 150 सिक्के और" अपनी पंक्ति में (समीक्षा 06: बटन के बगल में दो पंक्तियों में टूटता था)
        if (shop && price != 0 && a.coinsShort > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(s.f('adv_short', {'n': a.coinsShort}), key: const ValueKey('adv_short'), style: small.copyWith(color: G.gold1)),
          ),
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
    return _HubRow(
      key: ValueKey('hub_use_${use.id}'),
      color: G.gold2,
      dim: soon,
      icon: use.icon,
      title: '$n. ${s.t(use.titleKey)}',
      sub: use.subArgs.isEmpty ? s.t(use.subKey) : s.f(use.subKey, use.subArgs),
      onTap: use.open == null ? null : () => use.open!(context),
      trailing: switch (use.status) {
        CoinUseStatus.ready => null,
        CoinUseStatus.soon => OpTag(s.t('soon'), fg: C.muted),
        CoinUseStatus.firebase => const SizedBox.shrink(),
      },
      below: use.items.isEmpty && use.status != CoinUseStatus.firebase
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6, left: 42),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // लंबा "Firebase जुड़ने पर" tag शीर्षक को न दबाए — नीचे
                if (use.status == CoinUseStatus.firebase) const FirebaseTag(),
                // सूची एक-दो पंक्ति के पाठ में (पहले 11 टैग = 4 पंक्तियाँ ऊँचा डिब्बा)
                if (use.items.isNotEmpty)
                  Text([for (final k in use.items) s.t(k)].join(' · '), key: ValueKey('hub_items_${use.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w700, c: C.text, h: 1.35)),
              ]),
            ),
    );
  }
}

/// सिक्कों की तिरछी सुनहरी टैग (गोल CoinChip की जगह): चमकता सिक्का + अंक
class _CoinTag extends StatelessWidget {
  const _CoinTag(this.amount);
  final int amount;
  @override
  Widget build(BuildContext context) => Container(
        height: 26,
        padding: const EdgeInsets.fromLTRB(5, 0, 9, 0),
        decoration: const ShapeDecoration(
          shape: SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.2)),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF3A2A00, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF1D1500, 0xFFFBF0D2, 0xFFF3F6FA)]),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const GoldCoin(size: 16),
          const SizedBox(width: 5),
          Text(Plain.on ? '+$amount' : '$amount', style: numStyle(14, color: Plain.on ? Plain.green : G.gold1)),
        ]),
      );
}
