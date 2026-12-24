import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'sprite_data.dart';

/// One animation inside a sheet: frames laid out left-to-right, top-to-bottom.
class SpriteAnim {
  const SpriteAnim(this.first, this.count, {this.loop = false});
  final int first;
  final int count;
  final bool loop;

  /// Frame for progress [t] (looping anims wrap, one-shots clamp to 0..1).
  int frame(double t) {
    if (loop) return first + ((t % 1.0) * count).floor().clamp(0, count - 1);
    return first + (t.clamp(0.0, 1.0) * (count - 1)).round();
  }
}

/// A pre-rendered 3D character (Blender → transparent frames → one WebP atlas).
class SpriteSheet {
  const SpriteSheet({
    required this.asset,
    required this.frameW,
    required this.frameH,
    required this.columns,
    required this.footX,
    required this.footY,
    required this.pxPerMetre,
    required this.anims,
    this.stride = 0,
  });
  final String asset;
  final int frameW, frameH, columns;

  /// Ground point under the character, in frame pixels.
  final double footX, footY;
  final double pxPerMetre;

  /// Ground covered by one cycle of the 'run' animation, in metres as seen on screen.
  final double stride;
  final Map<String, SpriteAnim> anims;

  Rect src(int frame) => Rect.fromLTWH((frame % columns) * frameW.toDouble(), (frame ~/ columns) * frameH.toDouble(), frameW.toDouble(), frameH.toDouble());
}

/// Decoded atlases, kept only while a game that uses them is open.
class SpriteStore extends ChangeNotifier {
  final Map<String, ui.Image> _img = {};
  bool _dead = false;

  ui.Image? operator [](SpriteSheet s) => _img[s.asset];

  Future<void> load(Iterable<SpriteSheet> sheets) async {
    for (final s in sheets) {
      if (_img.containsKey(s.asset)) continue;
      try {
        final buf = await rootBundle.loadBuffer(s.asset);
        final codec = await ui.instantiateImageCodecFromBuffer(buf);
        final f = await codec.getNextFrame();
        codec.dispose();
        if (_dead) {
          f.image.dispose();
          return;
        }
        _img[s.asset] = f.image;
        notifyListeners();
      } catch (_) {
        // The game stays playable: callers draw the old 2D figure while the image is null.
      }
    }
  }

  @override
  void dispose() {
    _dead = true;
    for (final i in _img.values) {
      i.dispose();
    }
    _img.clear();
    super.dispose();
  }
}

/// Paints one frame with the character's ground point at [foot].
void paintSprite(
  Canvas canvas,
  ui.Image image,
  SpriteSheet sheet,
  String anim,
  double t, {
  required Offset foot,
  required double metre,
  bool flip = false,
  double opacity = 1,
  double shadow = 1,
  double shadowWidth = 0.9,
  double? groundY,
}) {
  final k = metre / sheet.pxPerMetre;
  if (shadow > 0) {
    final g = Offset(foot.dx, groundY ?? foot.dy);
    canvas.drawOval(
      Rect.fromCenter(center: g, width: metre * shadowWidth * (0.6 + 0.4 * shadow), height: metre * shadowWidth * 0.16),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, 0.42 * shadow * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }
  canvas.save();
  canvas.translate(foot.dx, foot.dy);
  if (flip) canvas.scale(-1, 1);
  canvas.drawImageRect(
    image,
    sheet.src(sheet.anims[anim]!.frame(t)),
    Rect.fromLTWH(-sheet.footX * k, -sheet.footY * k, sheet.frameW * k, sheet.frameH * k),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity),
  );
  canvas.restore();
}

/// The three characters rendered so far.
abstract final class Sprites {
  static const runner = kRunnerSheet;
  static const warrior = kWarriorSheet;
  static const fearMonster = kMonsterSheet;
}
