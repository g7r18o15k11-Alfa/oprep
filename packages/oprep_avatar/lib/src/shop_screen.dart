import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import 'catalog.dart';
import 'colors.dart';
import 'icons.dart';
import 'levels.dart';
import 'strings.dart';
import 'warrior_avatar.dart';
import 'warrior_painter.dart' show AvatarFraming;

/// Host is asked to buy [itemId] (gear or power-up) for [price] spendable coins.
typedef ShopBuyCallback = void Function(String itemId, int price);

/// Host is asked to wear ([wear] = true) or take off an owned item.
/// [newEquipped] is the full equipped set after the change (slot rules applied).
typedef ShopEquipCallback = void Function(String itemId, bool wear, Set<String> newEquipped);

/// Indian digit grouping: 36000 → 36,000; 125000 → 1,25,000.
String formatCoins(int n) {
  final neg = n < 0;
  var s = n.abs().toString();
  if (s.length > 3) {
    final last = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last';
  }
  return neg ? '-$s' : s;
}

/// The avatar shop: warrior preview, level progress, gear by level and power-ups.
/// The host owns all numbers and storage — this screen only calls [onBuy] / [onEquip]
/// and expects to be rebuilt with the new values.
class AvatarShopScreen extends StatefulWidget {
  const AvatarShopScreen({
    super.key,
    this.lang = 'hi',
    required this.coinsSpendable,
    required this.totalEarned,
    required this.owned,
    required this.equipped,
    required this.onBuy,
    required this.onEquip,
    this.powerUpCounts = const {},
    this.legendStars,
    this.initialTab = 0,
    this.confirmPurchases = true,
    this.animateAvatar = true,
    this.showAppBar = true,
  });

  final String lang;

  /// Coins available to spend now (earned − spent).
  final int coinsSpendable;

  /// Lifetime earned coins — decides the level (never goes down when spending).
  final int totalEarned;

  /// Gear item ids the student owns.
  final Set<String> owned;

  /// Gear item ids currently worn.
  final Set<String> equipped;
  final ShopBuyCallback onBuy;
  final ShopEquipCallback onEquip;

  /// How many of each power-up the student holds (`id → count`).
  final Map<String, int> powerUpCounts;

  /// Defaults to [LevelSystem.legendStars] of [totalEarned].
  final int? legendStars;

  /// 0 = gear, 1 = power-ups.
  final int initialTab;

  /// Ask "Buy this?" before calling [onBuy].
  final bool confirmPurchases;
  final bool animateAvatar;
  final bool showAppBar;

  @override
  State<AvatarShopScreen> createState() => _AvatarShopScreenState();
}

class _AvatarShopScreenState extends State<AvatarShopScreen> {
  late int _tab = widget.initialTab;
  String? _preview;

  AvatarStrings get s => AvatarStrings(widget.lang);
  String get lang => widget.lang;

  /// सिक्के कम हों और ख़रीदने की कोशिश हो: साफ़ पॉपअप — "सिक्के नहीं हैं, और कमाकर दोबारा कोशिश करें"
  Future<void> _noCoins(int price) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          key: const ValueKey('shop_no_coins_dialog'),
          backgroundColor: AvatarColors.card,
          shape: const ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2)),
          title: Row(children: [
            const Icon(Icons.savings_outlined, color: AvatarColors.yellowText, size: 26),
            const SizedBox(width: 8),
            Expanded(child: Text(s.t('nc_title'), style: AvatarText.t(20, weight: FontWeight.w800))),
          ]),
          content: Text(
            s.f('nc_body', {'n': formatCoins(ShopCatalog.coinsShort(price, widget.coinsSpendable))}),
            style: AvatarText.t(16, color: AvatarColors.muted, height: 1.45),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              style: FilledButton.styleFrom(backgroundColor: G.goldB, foregroundColor: G.onGold, minimumSize: const Size(96, 48), shape: const SlantBorder(slant: 8)),
              child: Text(s.t('nc_ok'), style: AvatarText.t(16, weight: FontWeight.w800, color: G.onGold)),
            ),
          ],
        ),
      );

  Future<void> _buy(String id, String name, int price) async {
    if (widget.confirmPurchases) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: AvatarColors.card,
          shape: const ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2)),
          title: Text(s.t('confirm_title'), style: AvatarText.t(20, weight: FontWeight.w800)),
          content: Text(
            s.f('confirm_body', {'item': name, 'price': formatCoins(price), 'left': formatCoins(widget.coinsSpendable - price)}),
            style: AvatarText.t(16, color: AvatarColors.muted, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
              child: Text(s.t('cancel'), style: AvatarText.t(16, color: AvatarColors.muted)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              style: FilledButton.styleFrom(
                backgroundColor: G.goldB,
                foregroundColor: G.onGold,
                minimumSize: const Size(64, 48),
                shape: const SlantBorder(slant: 8),
              ),
              child: Text(s.t('yes_buy'), style: AvatarText.t(16, weight: FontWeight.w800, color: G.onGold)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    widget.onBuy(id, price);
  }

  void _wear(String id, bool wear) {
    final next = wear ? ShopCatalog.equip(widget.equipped, id) : ShopCatalog.unequip(widget.equipped, id);
    widget.onEquip(id, wear, next);
    if (_preview == id) setState(() => _preview = null);
  }

  @override
  Widget build(BuildContext context) {
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _hero(),
        const SizedBox(height: 14),
        _tabs(),
        const SizedBox(height: 14),
        if (_tab == 0) ..._gear() else ..._powerUps(),
        const SizedBox(height: 18),
        Text(s.t('coins_note'), textAlign: TextAlign.center, style: AvatarText.t(13, color: AvatarColors.faint).pg),
      ],
    );
    return Scaffold(
      backgroundColor: AvatarColors.page,
      appBar: widget.showAppBar
          ? AppBar(
              backgroundColor: AvatarColors.bg,
              foregroundColor: AvatarColors.text,
              iconTheme: const IconThemeData(color: AvatarColors.text), // थीम का iconTheme रंगीन पट्टी के लिए है
              surfaceTintColor: Colors.transparent,
              title: Text(s.t('shop_title'), style: AvatarText.t(20, weight: FontWeight.w800)),
              actions: [Padding(padding: const EdgeInsets.only(right: 12), child: _CoinChip(amount: widget.coinsSpendable))],
            )
          : null,
      body: SafeArea(top: !widget.showAppBar, child: body),
    );
  }

  // ------------------------------------------------------------------ hero
  Widget _hero() {
    final prog = LevelSystem.progress(widget.totalEarned);
    final info = prog.info;
    final stars = widget.legendStars ?? prog.legendStars;
    final previewItem = _preview == null ? null : ShopCatalog.item(_preview!);
    final shown = previewItem == null ? widget.equipped : ShopCatalog.equip(widget.equipped, previewItem.id);
    final nextName = prog.nextInfo?.name(lang);
    return Container(
      decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AvatarColors.line)), gradient: OpRadial(
          center: const Alignment(0, -0.25),
          radius: 0.9,
          colors: [Color.lerp(info.colorDark, AvatarColors.card, 0.45)!, AvatarColors.card],
        )),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LevelBadge(level: prog.level, size: 40, showName: true, lang: lang, legendStars: stars),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(s.t('total_earned'), style: AvatarText.t(12, color: AvatarColors.muted)),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const CoinIcon(size: 16),
                    const SizedBox(width: 4),
                    Text(formatCoins(widget.totalEarned), style: AvatarText.num(17)),
                  ]),
                ],
              ),
            ],
          ),
          Center(
            child: WarriorAvatar(
              level: prog.level,
              equipped: shown,
              size: 220,
              framing: AvatarFraming.full,
              legendStars: stars,
              lang: lang,
              animate: widget.animateAvatar,
            ),
          ),
          if (previewItem != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(s.f('preview', {'item': previewItem.name(lang)}),
                      overflow: TextOverflow.ellipsis, style: AvatarText.t(14, weight: FontWeight.w700, color: AvatarColors.lime)),
                ),
                TextButton(
                  onPressed: () => setState(() => _preview = null),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                  child: Text(s.t('clear_preview'), style: AvatarText.t(14, color: AvatarColors.muted)),
                ),
              ],
            )
          else
            SizedBox(
              height: Plain.h(44),
              child: Center(child: Text(s.t('preview_hint'), style: AvatarText.t(13, color: AvatarColors.faint))),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  prog.isMax ? '${s.t('max_level')}  ·  ${s.t('next_star')}' : s.f('to_level', {'level': nextName!}),
                  style: AvatarText.t(14, weight: FontWeight.w700),
                ),
              ),
              Text(s.f('coins_to_next', {'n': formatCoins(prog.coinsToNext)}), style: AvatarText.t(14, weight: FontWeight.w800, color: AvatarColors.yellowText)),
            ],
          ),
          const SizedBox(height: 8),
          _ProgressBar(fraction: prog.fraction, from: info.bright, to: prog.nextInfo?.bright ?? AvatarColors.gold),
        ],
      ),
    );
  }

  Widget _tabs() {
    Widget tab(int i, String label) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 6, right: i == 0 ? 6 : 0),
            child: OpChip(label: label, selected: _tab == i, fontSize: 15, expand: true, onTap: () => setState(() => _tab = i)),
          ),
        );
    return Row(children: [tab(0, s.t('tab_gear')), tab(1, s.t('tab_powerups'))]);
  }

  // ------------------------------------------------------------------ gear
  List<Widget> _gear() {
    final level = LevelSystem.levelFor(widget.totalEarned);
    final out = <Widget>[];
    for (final l in WarriorLevel.values) {
      final items = ShopCatalog.itemsForLevel(l);
      if (items.isEmpty) continue;
      final info = LevelSystem.info(l);
      final locked = l.index > level.index;
      out.add(Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Row(
          children: [
            LevelBadge(level: l, size: 30, lang: lang),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.f('level_items', {'level': info.name(lang)}),
                      style: AvatarText.t(17, weight: FontWeight.w800, color: locked ? AvatarColors.muted : AvatarColors.text).pg),
                  if (locked)
                    Text(
                      s.f('earn_more', {'level': info.name(lang), 'n': formatCoins(LevelSystem.coinsUntil(l, widget.totalEarned))}),
                      style: AvatarText.t(13, color: AvatarColors.faint).pg,
                    ),
                ],
              ),
            ),
          ],
        ),
      ));
      out.add(LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final it in items) SizedBox(width: w, child: _itemCard(it, w))],
        );
      }));
      out.add(const SizedBox(height: 14));
    }
    return out;
  }

  Widget _itemCard(ShopItem it, double w) {
    final state = ShopCatalog.checkBuy(it, totalEarned: widget.totalEarned, spendable: widget.coinsSpendable, owned: widget.owned);
    final worn = widget.equipped.contains(it.id);
    final previewing = _preview == it.id;
    final locked = state == BuyState.locked;
    final unlockName = LevelSystem.info(it.unlockLevel).name(lang);

    Widget action;
    switch (state) {
      case BuyState.owned:
        action = worn
            ? _ActionButton(label: s.t('unequip'), outline: true, onTap: () => _wear(it.id, false))
            : _ActionButton(label: s.t('equip'), onTap: () => _wear(it.id, true));
      case BuyState.canBuy:
        action = _ActionButton(label: s.t('buy'), onTap: () => _buy(it.id, it.name(lang), it.price));
      case BuyState.notEnoughCoins:
        action = _InfoPill(
          text: s.f('just_more', {'n': formatCoins(ShopCatalog.coinsShort(it.price, widget.coinsSpendable))}),
          color: AvatarColors.yellowText,
          onTap: () => _noCoins(it.price),
        );
      case BuyState.locked:
      case BuyState.maxOwned:
        action = _InfoPill(text: s.f('locked_at', {'level': unlockName}), color: AvatarColors.faint, icon: Icons.lock_rounded);
    }

    return Material(
      color: AvatarColors.card,
      shape: const ChamferShape(cut: 10),
      child: InkWell(
        customBorder: const ChamferShape(cut: 10),
        onTap: () => setState(() => _preview = previewing ? null : it.id),
        child: Container(
          decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(
              color: worn ? AvatarColors.lime : (previewing ? AvatarColors.lime.withValues(alpha: 0.5) : AvatarColors.line),
              width: worn ? 1.6 : 1,
            )), ),
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: opRadius(12),
                child: Container(
                  height: 104,
                  color: AvatarColors.card2,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(opacity: locked ? 0.35 : 1, child: ItemPreview(itemId: it.id, width: w - 16, height: 104)),
                      if (locked) const Center(child: Icon(Icons.lock_rounded, color: AvatarColors.muted, size: 30)),
                      if (worn || state == BuyState.owned)
                        Positioned(
                          left: 6,
                          top: 6,
                          child: _Tag(text: worn ? s.t('equipped') : s.t('owned'), filled: worn),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(it.name(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: AvatarText.t(15, weight: FontWeight.w800)),
              Text(it.desc(lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: AvatarText.t(12, color: AvatarColors.muted, height: 1.25)),
              const SizedBox(height: 6),
              if (state != BuyState.owned)
                Row(children: [
                  const CoinIcon(size: 16),
                  const SizedBox(width: 5),
                  Text(formatCoins(it.price), style: AvatarText.num(16, color: locked ? AvatarColors.muted : AvatarColors.text)),
                ])
              else
                const SizedBox(height: 18),
              const SizedBox(height: 8),
              action,
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ power-ups
  List<Widget> _powerUps() {
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: const Duo(0xFF4A3B12, 0xFFF8F2E2, 0xFFF3F6FA))), color: const Duo(0xFF211B0A, 0xFFF7F2E4, 0xFFFFFFFF)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded, color: AvatarColors.yellowText, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('pu_rule'), style: AvatarText.t(14, weight: FontWeight.w700, color: AvatarColors.yellowText))),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final pu in ShopCatalog.powerUps) ...[_powerUpCard(pu), const SizedBox(height: 10)],
    ];
  }

  Widget _powerUpCard(PowerUp pu) {
    final count = widget.powerUpCounts[pu.id] ?? 0;
    final state = ShopCatalog.checkBuyPowerUp(pu, totalEarned: widget.totalEarned, spendable: widget.coinsSpendable, count: count);
    Widget action;
    switch (state) {
      case BuyState.canBuy:
        action = _ActionButton(label: s.t('buy'), onTap: () => _buy(pu.id, pu.name(lang), pu.price));
      case BuyState.notEnoughCoins:
        action = _InfoPill(text: s.f('just_more', {'n': formatCoins(ShopCatalog.coinsShort(pu.price, widget.coinsSpendable))}), color: AvatarColors.yellowText, onTap: () => _noCoins(pu.price));
      case BuyState.maxOwned:
        action = _InfoPill(text: s.t('pu_max'), color: AvatarColors.muted);
      case BuyState.locked:
      case BuyState.owned:
        action = _InfoPill(
            text: s.f('locked_at', {'level': LevelSystem.info(pu.unlockLevel).name(lang)}), color: AvatarColors.faint, icon: Icons.lock_rounded);
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: AvatarColors.line)), color: AvatarColors.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PowerUpIcon(id: pu.id, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pu.name(lang), style: AvatarText.t(16, weight: FontWeight.w800)),
                    Text(pu.desc(lang), style: AvatarText.t(13, color: AvatarColors.muted, height: 1.3)),
                    const SizedBox(height: 4),
                    Text(s.f('pu_have', {'n': count}), style: AvatarText.t(13, weight: FontWeight.w700, color: AvatarColors.lime)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const CoinIcon(size: 16),
                const SizedBox(width: 4),
                Text(formatCoins(pu.price), style: AvatarText.num(16)),
              ]),
            ],
          ),
          const SizedBox(height: 10),
          action,
        ],
      ),
    );
  }
}

// ====================================================================== small widgets

class _CoinChip extends StatelessWidget {
  const _CoinChip({required this.amount});
  final int amount;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: ShapeDecoration(
          color: AvatarColors.card,
          shape: SlantBorder(slant: 7, side: BorderSide(color: AvatarColors.gold.withValues(alpha: .6))),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const CoinIcon(size: 20),
          const SizedBox(width: 6),
          Text(formatCoins(amount), style: AvatarText.num(17, color: AvatarColors.gold)),
        ]),
      );
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.fraction, required this.from, required this.to});
  final double fraction;
  final Color from, to;

  @override
  Widget build(BuildContext context) => Container(
        height: 12,
        decoration: BoxDecoration(color: AvatarColors.card2, borderRadius: opRadius(999) /* oval-ok: प्रगति-पट्टी */, border: Border.all(color: AvatarColors.line)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: fraction.clamp(0.03, 1.0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: opRadius(999), // oval-ok: प्रगति-पट्टी का भराव
                gradient: OpLinear(colors: Plain.on ? const [Plain.blue, Plain.blue] : [from, to]),
                boxShadow: [OpGlow(color: to.withValues(alpha: 0.45), blurRadius: 8)],
              ),
            ),
          ),
        ),
      );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onTap, this.outline = false});
  final String label;
  final VoidCallback onTap;
  final bool outline;

  @override
  Widget build(BuildContext context) => OpBtn(label: label, onTap: onTap, kind: outline ? OpBtnKind.dark : OpBtnKind.gold, color: outline ? G.gold2 : null, height: 40, fontSize: 14.5);
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.text, required this.color, this.icon, this.onTap});
  final String text;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _body(context),
      );

  Widget _body(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: Plain.h(44)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AvatarColors.line)), color: AvatarColors.card2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 4)],
            Flexible(
              child: Text(text,
                  // "OP लीजेंड पर खुलेगा" पूरा दिखे (पहले "खु…" पर कट जाता था) — ज़रूरत हो तो 2 पंक्ति
                  maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AvatarText.t(12.5, weight: FontWeight.w800, color: color, height: 1.12)),
            ),
          ],
        ),
      );
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.filled});
  final String text;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: ShapeDecoration(
          color: filled ? AvatarColors.lime : AvatarColors.limeDark,
          shape: SlantBorder(slant: 5, side: filled ? BorderSide.none : const BorderSide(color: AvatarColors.lime)),
        ),
        child: Text(text, style: AvatarText.t(12, weight: FontWeight.w800, color: filled ? AvatarColors.bg : AvatarColors.lime)),
      );
}
