// हर मुख्य पन्ने के सबसे ऊपर की चौड़ी क्षैतिज प्लेयर-पट्टी (निदेशक, दूसरा फ़ीडबैक भाग 2): ☰ मेनू · षट्कोण-अवतार + "लेवल N" ·
// नाम · ID · रैंक · सिक्के (चमकती पट्टी)। HomeShell इसे हर टैब के ऊपर अपने-आप लगाता है — पन्ने इसे अलग से न लगाएँ।
import 'package:material_ui/material_ui.dart';

import '../../screens/onboarding.dart' show ProfileEditScreen;
import '../common.dart';
import '../gfx/game.dart';
import 'player_badge.dart';

class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, this.onMenu, this.onProfile, this.coinTarget = true});

  /// true = सिक्कों पर [coinChipKey] ("+N सिक्के" यहीं से उठे)। GlobalKey एक ही जगह हो सकती है — इसलिए HomeShell के ऊपर
  /// खुले अंदर के पन्ने (कम्युनिटी आदि) false देते हैं।
  final bool coinTarget;

  /// पट्टी की ऊँचाई (320×640 पर ऊपरी हिस्से का बजट: PlayerBar + PageTitle + PageToolsRow ≈ 148 dp)
  static const double height = 56;

  /// ☰ — null = मेनू बटन नहीं (जैसे ऊपर कोई और route)
  final VoidCallback? onMenu;

  /// बैज छूने पर — null = "मेरी प्रोफ़ाइल" पन्ना
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final data = PlayerBadgeData.me(st);
    final narrow = MediaQuery.sizeOf(context).width < 350;
    final tier = data.tier;
    void profile() => onProfile != null ? onProfile!() : Navigator.push(context, page(const ProfileEditScreen()));
    return Container(
      key: const ValueKey('home_header'),
      height: height,
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
      decoration: ShapeDecoration(
        shape: const ChamferShape(cut: 12, side: BorderSide(color: G.gold2, width: 1.3)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF1C2244), const Color(0xFF0E1226), Color.lerp(const Color(0xFF0E1226), tier.colorDark, .55)!],
        ),
        shadows: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(children: [
        if (onMenu != null) ...[
          MenuGlowButton(key: const ValueKey('menu_button'), onTap: onMenu!),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: PlayerBadge(
              key: const ValueKey('player_bar_badge'),
              data: data,
              size: PlayerBadgeSize.medium,
              showCoins: false,
              onTap: profile,
              semanticsLabel: s.t('my_profile'),
              nameKey: const ValueKey('home_name'),
              idKey: const ValueKey('home_username'),
              avatarKey: const ValueKey('home_avatar'),
            ),
          ),
        ),
        const SizedBox(width: 4),
        // सिक्के: लगातार चमक (गति-बजट की पहली चीज़) → "सिक्के कहाँ लगाएँ"
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: narrow ? 84 : 104),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Semantics(
              label: s.t('coin_hub_title'),
              child: CoinShine(key: coinTarget ? coinChipKey : null, text: compactCoins(st.coins.balance, st.lang), onTap: CoinChip.openHub == null ? null : () => CoinChip.openHub!(context)),
            ),
          ),
        ),
      ]),
    );
  }
}
