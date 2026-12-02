/// OPrep avatar package: universal cartoon warrior, levels, avatar shop, power-ups,
/// coin and level-up animations. The host app owns coins and storage; this package
/// only draws and calls callbacks.
library;

export 'src/catalog.dart';
export 'src/coin_burst.dart' show CoinBurst, CoinBurstView;
export 'src/colors.dart' show AvatarColors;
export 'src/icons.dart';
export 'src/level_up.dart';
export 'src/levels.dart';
export 'src/shop_screen.dart';
export 'src/strings.dart';
export 'src/warrior_avatar.dart';
export 'src/warrior_painter.dart' show AvatarFraming, WarriorPainter, WarriorViews;
