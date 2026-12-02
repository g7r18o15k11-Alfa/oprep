import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'levels.dart';
import 'warrior_painter.dart';

/// The universal OPrep cartoon warrior.
///
/// ```dart
/// WarriorAvatar(level: WarriorLevel.gold, equipped: {'headband', 'light_armour'}, size: 240)
/// WarriorAvatar(level: lvl, equipped: eq, size: 48) // top bar: auto bust + round backdrop
/// ```
class WarriorAvatar extends StatefulWidget {
  const WarriorAvatar({
    super.key,
    required this.level,
    this.equipped = const {},
    this.size = 240,
    this.animate = true,
    this.framing = AvatarFraming.auto,
    this.backdrop,
    this.legendStars = 0,
    this.lang = 'hi',
    this.view,
  });

  final WarriorLevel level;

  /// Item ids from [ShopCatalog] that are worn. Unknown ids are ignored.
  final Set<String> equipped;

  /// Width and height in logical pixels.
  final double size;

  /// Gentle idle loop (breathing, glow, blink). Turned off automatically when the
  /// system asks to reduce animations.
  final bool animate;
  final AvatarFraming framing;

  /// Round tier-coloured disc behind the warrior. Default: on for bust framing.
  final bool? backdrop;

  /// Stars after OP Legend; decides how many chest medals are drawn.
  final int legendStars;

  /// For the accessibility label.
  final String lang;

  /// Custom view rectangle in design units (advanced; overrides [framing]).
  final Rect? view;

  bool get isBust => framing == AvatarFraming.bust || (framing == AvatarFraming.auto && size < 96);

  @override
  State<WarriorAvatar> createState() => _WarriorAvatarState();
}

class _WarriorAvatarState extends State<WarriorAvatar> with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  static const period = Duration(milliseconds: 3200);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WarriorAvatar old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final want = widget.animate && !reduce;
    if (want && _ctrl == null) {
      _ctrl = AnimationController(vsync: this, duration: period)..repeat();
    } else if (!want && _ctrl != null) {
      _ctrl!.dispose();
      _ctrl = null;
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final bust = w.isBust;
    final info = LevelSystem.info(w.level);
    final label = w.lang == 'en' ? '${info.nameEn} warrior avatar' : '${info.nameHi} योद्धा अवतार';
    return Semantics(
      label: label,
      image: true,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: w.size,
          child: CustomPaint(
            painter: WarriorPainter(
              level: w.level,
              equipped: w.equipped,
              medals: LevelSystem.medalCount(w.legendStars),
              view: w.view ?? (bust ? (w.equipped.contains(ShopCatalog.crown) ? WarriorViews.bustCrown : WarriorViews.bust) : WarriorViews.full),
              animation: _ctrl,
              backdrop: w.backdrop ?? bust,
            ),
          ),
        ),
      ),
    );
  }
}

/// Close-up of the warrior wearing only [itemId] (used for shop thumbnails).
class ItemPreview extends StatelessWidget {
  const ItemPreview({super.key, required this.itemId, this.width = 160, this.height = 110});
  final String itemId;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final item = ShopCatalog.item(itemId);
    final level = item?.unlockLevel ?? WarriorLevel.bronze;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: WarriorPainter(
          level: level,
          equipped: {itemId},
          medals: 3,
          view: WarriorViews.forItem(itemId),
        ),
      ),
    );
  }
}
