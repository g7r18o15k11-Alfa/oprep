// F2.5 (निदेशक, फ़ोन-जाँच 3, 20 दिसं): प्रगति-रिपोर्ट और रैंक पन्ने पर "स्क्रीनशॉट लेकर शेयर करें"।
// [ShotFrame] पन्ने को RepaintBoundary में लपेटता है; बटन छूने पर एक फ़्रेम के लिए "शूट-रूप": ऊपर पन्ने का नाम-पट्टी,
// नीचे ALFA वॉटरमार्क "OPrep · ALFA Academy", पीछे गहरा भराव, और [ShotMask] चालू — हर [Sensitive] हिस्सा
// (अपना असली नाम, @ID, ईमेल) धुंधला। फिर PNG → फ़ोन के अस्थायी folder → share sheet (share_plus)। ऐप कहीं upload नहीं करता।
import 'package:oprep_style/plain.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'common.dart';
import 'share_card.dart' show shareFiles;
import 'package:oprep_style/oprep_style.dart' show G, SlantBorder;

/// स्क्रीनशॉट बनते समय निजी हिस्से छिपाने का झंडा — [Sensitive] इसे भी सुनता है
class ShotMask {
  static final ValueNotifier<bool> active = ValueNotifier(false);
}

/// वॉटरमार्क की पंक्ति (निदेशक का तय पाठ)
const shotWatermark = 'OPrep · ALFA Academy';

class ShotFrame extends StatefulWidget {
  const ShotFrame({super.key, required this.child, required this.title, required this.fileTag});
  final Widget child;

  /// स्क्रीनशॉट के ऊपर की पट्टी में (जैसे "प्रोग्रेस रिपोर्ट")
  final String title;

  /// फ़ाइल-नाम का हिस्सा (progress / rank)
  final String fileTag;

  /// फ़ाइल कहाँ बने (टेस्ट में बदला जा सकता है)
  static Future<Directory> Function() tempDir = getTemporaryDirectory;

  static ShotFrameState? of(BuildContext context) => context.findAncestorStateOfType<ShotFrameState>();

  @override
  State<ShotFrame> createState() => ShotFrameState();
}

class ShotFrameState extends State<ShotFrame> {
  final _key = GlobalKey();

  /// अभी "शूट-रूप" (नाम-पट्टी + वॉटरमार्क दिख रहे, निजी हिस्से धुंधले)
  bool shooting = false;
  bool busy = false;

  /// test: आख़िरी बनी फ़ाइल
  @visibleForTesting
  String? lastPath;

  /// PNG bytes — शूट-रूप में एक फ़्रेम बनने के बाद
  Future<List<int>?> capture() async {
    final b = _key.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return null;
    final ratio = math.min(MediaQuery.devicePixelRatioOf(context), 2.5);
    final img = await b.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> share() async {
    if (busy) return;
    final st = AppScope.read(context);
    final s = st.s;
    setState(() {
      busy = true;
      shooting = true;
    });
    ShotMask.active.value = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final png = await capture();
      if (png == null) throw StateError('no image');
      // चित्र बन गया — तुरंत सामान्य रूप में लौटें (share sheet खुलने तक धुंधला न रहे)
      ShotMask.active.value = false;
      if (mounted) setState(() => shooting = false);
      final dir = await ShotFrame.tempDir();
      final f = File('${dir.path}/oprep_${widget.fileTag}_shot.png');
      await f.writeAsBytes(png, flush: true);
      lastPath = f.path;
      await shareFiles([XFile(f.path, mimeType: 'image/png')], s.t('f2_shot_text'));
    } catch (_) {
      if (mounted) toast(context, s.t('sc_fail'));
    } finally {
      ShotMask.active.value = false;
      if (mounted) {
        setState(() {
          busy = false;
          shooting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: _key,
      child: Stack(children: [
        if (shooting)
          const Positioned.fill(
            child: DecoratedBox(decoration: BoxDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF141A36, 0xFFF4EBD3, 0xFFF3F6FA), G.bg]))),
          ),
        Column(children: [
          Expanded(child: widget.child),
          if (shooting) const _WatermarkRow(),
        ]),
        // ऊपर की नाम-पट्टी — पन्ने की पहली पंक्ति (जहाँ "शेयर" बटन है) को ढकती है
        if (shooting) Positioned(left: 0, right: 0, top: 0, child: _ShotHeader(title: widget.title)),
      ]),
    );
  }
}

class _ShotHeader extends StatelessWidget {
  const _ShotHeader({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('shot_header'),
        height: Plain.h(46),
        color: G.page,
        padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
        child: Container(
          decoration: const ShapeDecoration(
            shape: SlantBorder(slant: 12, side: BorderSide(color: G.goldLip, width: 1.2)),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 20, color: G.onGold, height: 1.1)),
          ),
        ),
      );
}

class _WatermarkRow extends StatelessWidget {
  const _WatermarkRow();
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('shot_watermark'),
        height: 30,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: OpLinear(colors: [Duo(0xFF1A1405, 0xFF1A1405, 0xFFFFFFFF), Duo(0xFF3A2A00, 0xFF3A2A00, 0xFFFFFFFF), Duo(0xFF1A1405, 0xFF1A1405, 0xFFFFFFFF)]),
          border: Border(top: BorderSide(color: G.gold2, width: 1.2)),
        ),
        alignment: Alignment.center,
        child: const Text(shotWatermark, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: Duo(0xFFFFE27A, 0xFFFFE27A, 0xFF1457B8), height: 1.1, letterSpacing: .6)),
      );
}

/// "स्क्रीनशॉट लेकर शेयर करें" — छोटा तिरछा आसमानी बटन (पन्ने के ऊपर)। पास के [ShotFrame] को चलाता है।
class ShotShareButton extends StatelessWidget {
  const ShotShareButton({super.key, this.shrinkNarrow = false, this.iconOnly = false});

  /// हमेशा केवल चिह्न (बग़ल में दूसरी पट्टी हो)
  final bool iconOnly;

  /// 360 से कम चौड़ाई पर केवल चिह्न (बग़ल की पंक्ति — जैसे लीडरबोर्ड की उलटी-गिनती — न कटे)
  final bool shrinkNarrow;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final frame = ShotFrame.of(context);
    final iconOnly = this.iconOnly || shrinkNarrow && MediaQuery.sizeOf(context).width < 360;
    const k = Duo(0xFF38BDF8, 0xFF05658F, 0xFF1457B8);
    return Semantics(
      button: true,
      label: s.t('f2_shot_btn'),
      excludeSemantics: true,
      child: OpGesture(
        key: const ValueKey('shot_share'),
        behavior: HitTestBehavior.opaque,
        onTap: frame?.share,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: Plain.h(44)),
          child: Center(
            widthFactor: 1,
            child: Container(
              height: Plain.b(34),
              padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: k.withValues(alpha: .9), width: 1.2)),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(k, .7), G.deep(k, .35)]),
                shadows: [OpGlow(color: G.deep(k, .2), offset: const Offset(0, 2))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.screenshot_monitor_rounded, size: 17, color: C.hi),
                if (!iconOnly) ...[
                  const SizedBox(width: 5),
                  Flexible(child: Text(s.t('f2_shot_btn'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w800, c: C.hi, h: 1.1))),
                ],
                const SizedBox(width: 5),
                const Icon(Icons.share_rounded, size: 15, color: C.hi),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
