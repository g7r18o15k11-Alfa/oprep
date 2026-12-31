// पावर-अप पैनल — v0.3.6 से "सिक्के कहाँ लगाएँ" में (पहले मेरी प्रगति की तुरंत-पंक्ति में; ux_simplify/PLAN.md §5)
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show ShopCatalog;

import '../common.dart';

/// पावर-अप की शीट (नीचे से)
void showPowerUps(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 20), child: PowerUpPanel())),
  );
}

/// पावर-अप (दुकान से ख़रीदे): 50-50 और संकेत अभ्यास-क्विज़ में; 2x सिक्के यहाँ से 30 मिनट के लिए चालू
class PowerUpPanel extends StatelessWidget {
  const PowerUpPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.coins;
    final n2x = c.powerUps['pu_coins_2x_30m'] ?? 0;
    final active = c.boostActive(st.now);
    final left = active ? Duration(milliseconds: c.boostUntilMs! - st.now.millisecondsSinceEpoch).inMinutes + 1 : 0;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.t('powerups'), style: h2),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final p in ShopCatalog.powerUps)
          Tag('${p.name(st.lang)} ×${c.powerUps[p.id] ?? 0}', color: C.text, bg: C.card2),
      ]),
      const SizedBox(height: 8),
      Text(s.t('pu_rule'), style: tiny),
      if (active || n2x > 0) ...[
        const SizedBox(height: 12),
        active
            ? Tag(s.f('pu_2x_active', {'m': left}), color: C.gold, bg: const Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA), icon: Icons.bolt_rounded)
            : PrimaryButton(compact: true, outline: true, icon: Icons.bolt_rounded, label: s.t('pu_2x_activate'), onPressed: () => c.usePowerUp('pu_coins_2x_30m')),
      ],
    ]);
  }
}
