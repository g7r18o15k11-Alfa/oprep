// हर मुख्य पन्ने के सबसे ऊपर की चौड़ी क्षैतिज प्लेयर-पट्टी (निदेशक, दूसरा फ़ीडबैक भाग 2): ☰ मेनू · षट्कोण-अवतार + "लेवल N" ·
// नाम · ID · रैंक · सिक्के (चमकती पट्टी)। HomeShell इसे हर टैब के ऊपर अपने-आप लगाता है — पन्ने इसे अलग से न लगाएँ।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../../screens/cloud_ui.dart' show googleLogin;
import '../../screens/onboarding.dart' show ProfileEditScreen;
import '../common.dart';
import '../gfx/coin_counter.dart';
import '../gfx/game.dart';
import 'player_badge.dart';

class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, this.onMenu, this.onProfile, this.coinTarget = true});

  /// true = सिक्कों पर [coinChipKey] ("+N सिक्के" यहीं से उठे)। GlobalKey एक ही जगह हो सकती है — इसलिए HomeShell के ऊपर
  /// खुले अंदर के पन्ने (कम्युनिटी आदि) false देते हैं।
  final bool coinTarget;

  /// पट्टी की ऊँचाई (320×640 पर ऊपरी हिस्से का बजट: PlayerBar + PageTitle + PageToolsRow ≈ 138 dp)
  static const double height = 50;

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
    Future<void> profile() async {
      if (onProfile != null) return onProfile!();
      // खाता नहीं जुड़ा / username नहीं बना: सीधे Google login (फिर username के कदम), तब प्रोफ़ाइल पन्ना
      final c = st.cloud;
      if (c.available && !c.signedIn) {
        await googleLogin(context);
        if (!context.mounted) return;
      }
      await Navigator.push(context, page(const ProfileEditScreen()));
    }
    return Container(
      key: const ValueKey('home_header'),
      height: height,
      margin: Plain.on ? EdgeInsets.zero : const EdgeInsets.fromLTRB(8, 3, 8, 0),
      padding: Plain.on ? const EdgeInsets.fromLTRB(6, 0, 10, 0) : const EdgeInsets.fromLTRB(4, 0, 8, 0),
      decoration: Plain.on ? const BoxDecoration(color: Plain.white) : ShapeDecoration(
        shape: const ChamferShape(cut: 12, side: BorderSide(color: G.gold2, width: 1.3)),
        gradient: OpLinear(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Duo(0xFF1C2244, 0xFFF4EBD3, 0xFFF3F6FA), const Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF), Color.lerp(const Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF), tier.colorDark, Duo.light ? .16 : .55)!],
        ),
        shadows: const [OpGlow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))],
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
              // समीक्षा 13 🟠8: ID हर आकार पर — असली कारण: ID केवल signed-in (username) पर बनता था, और 320/360 पर रैंक-पट्टी
              // के साथ एक पंक्ति में FittedBox से ≈7dp तक सिकुड़ता था। अब पट्टी में दूसरी पंक्ति = केवल ID (रैंक फ़्रेम/चमक के
              // रंग और षट्कोण के "लेवल N" से दिखता है; रैंक-पट्टी साइड पैनल/प्रोग्रेस-कार्ड में); ID न हो तो "यूज़र नेम बनाएँ"।
              showRank: false,
              idFallback: _MakeIdTag(label: s.t('aaj2_make_username')),
              onTap: profile,
              semanticsLabel: s.t('my_profile'),
              nameKey: const ValueKey('home_name'),
              idKey: const ValueKey('home_username'),
              avatarKey: const ValueKey('home_avatar'),
            ),
          ),
        ),
        const SizedBox(width: 4),
        // सिक्के → "सिक्के कहाँ लगाएँ"। F1 (निदेशक, फ़ोन-जाँच 3): अलग तिरछी पट्टी हटी (बड़ी पट्टी में पहले से हैं) —
        // घूमता बड़ा सिक्का + बड़ी चमकती गिनती, लगातार हल्का प्रभाव (एनिमेशन बंद पर स्थिर); "+N" यहीं से उठे (coinChipKey)
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: narrow ? 92 : 116),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Semantics(
              label: s.t('coin_hub_title'),
              child: CoinCounter(
                key: coinTarget ? coinChipKey : const ValueKey('player_bar_coins'),
                text: compactCoins(st.coins.balance, st.lang),
                onTap: CoinChip.openHub == null ? null : () => CoinChip.openHub!(context),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// PlayerBar में ID की जगह (यूज़र नेम अभी नहीं बना): छोटी नीली तिरछी पट्टी "@ यूज़र नेम बनाएँ" — छूने पर बैज वाला ही रास्ता (प्रोफ़ाइल)
class _MakeIdTag extends StatelessWidget {
  const _MakeIdTag({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => FittedBox(
        key: const ValueKey('home_make_username'),
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
          decoration: const ShapeDecoration(shape: SlantBorder(slant: 5), color: Duo(0xFF1D4ED8, 0xFF1D4ED8, 0xFF1457B8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.alternate_email_rounded, size: 13, color: Colors.white),
            const SizedBox(width: 3),
            Text(label, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: Colors.white, height: 1.2)),
          ]),
        ),
      );
}
