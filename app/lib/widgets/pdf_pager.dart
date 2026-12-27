import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../pdf/pdf_source.dart';
import '../core/read_spots.dart';
import 'common.dart';
import 'gfx/game.dart';

/// PDF के पन्ने: आड़ा खिसकाना, ज़ूम, दो बार छूना, पीछे/आगे — मॉक और स्टडी नोट्स दोनों की PDF यही खोलती है।
class PdfPager extends StatefulWidget {
  const PdfPager({super.key, required this.source, this.hint, this.spot, this.onPage});

  /// अभी का पन्ना (0 से) और कुल: खुलते ही एक बार, फिर हर बदलाव पर
  final void Function(int page, int count)? onPage;

  /// जहाँ छोड़ा था वहीं से: इस PDF की पहचान ([ReadSpots]); null = हमेशा पहले पन्ने से
  final String? spot;
  final PdfSource source;
  final String? hint;
  @override
  State<PdfPager> createState() => _PdfPagerState();
}

class _PdfPagerState extends State<PdfPager> {
  late final ReadSpots _spots = AppScope.read(context).spots;

  /// आख़िरी पन्ने तक पढ़ी PDF अगली बार शुरू से
  late int page = switch (widget.spot == null ? null : _spots.read('pdf|${widget.spot}')) {
    final p? when p.i < widget.source.count - 1 => p.i,
    _ => 0,
  };
  late final PageController _pc = PageController(initialPage: page);
  bool zoomed = false;

  @override
  void initState() {
    super.initState();
    widget.onPage?.call(page, widget.source.count);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void go(int i) {
    if (i < 0 || i >= widget.source.count) return;
    _pc.jumpToPage(i);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = widget.source;
    return Column(children: [
      if (widget.hint != null) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 4), child: Text(widget.hint!, textAlign: TextAlign.center, style: small)),
      Expanded(
        child: PageView.builder(
          controller: _pc,
          physics: zoomed ? const NeverScrollableScrollPhysics() : null,
          itemCount: p.count,
          onPageChanged: (i) {
            if (widget.spot != null) _spots.put('pdf|${widget.spot}', '$i', i, p.count);
            setState(() {
              page = i;
              zoomed = false;
            });
            widget.onPage?.call(i, p.count);
          },
          itemBuilder: (_, i) => _PageView(key: ValueKey('mpdf_page_$i'), source: p, index: i, onZoom: (z) {
            if (z != zoomed) setState(() => zoomed = z);
          }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: Row(children: [
          Expanded(child: GameBtn(key: const ValueKey('mpdf_prev'), label: s.t('mpdf_prev'), icon: Icons.chevron_left_rounded, kind: GameBtnKind.dark, onTap: page == 0 ? null : () => go(page - 1))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${page + 1} / ${p.count}', style: numStyle(15, color: C.gold))),
          Expanded(child: GameBtn(key: const ValueKey('mpdf_next'), label: s.t('mpdf_next'), trailing: const Icon(Icons.chevron_right_rounded, size: 20), onTap: page == p.count - 1 ? null : () => go(page + 1))),
        ]),
      ),
    ]);
  }
}

class _PageView extends StatefulWidget {
  const _PageView({super.key, required this.source, required this.index, required this.onZoom});
  final PdfSource source;
  final int index;
  final ValueChanged<bool> onZoom;
  @override
  State<_PageView> createState() => _PageViewState();
}

class _PageViewState extends State<_PageView> {
  ui.Image? image;
  bool failed = false, _asked = false;
  final TransformationController tc = TransformationController();
  Offset _tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    tc.addListener(() => widget.onZoom(tc.value.getMaxScaleOnAxis() > 1.05));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    unawaited(_read());
  }

  Future<void> _read() async {
    if (failed) setState(() => failed = false);
    try {
      // एक बार में फ़ोन की चौड़ाई का दोगुना: बड़ा करने पर भी अक्षर साफ़ (हद 1600: कम RAM वाले फ़ोन)
      final v = View.of(context).physicalSize.width;
      final i = await widget.source.page(widget.index, (v * 2).clamp(720, 1600).round());
      if (!mounted) return i.dispose();
      setState(() => image = i);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    tc.dispose();
    image?.dispose();
    super.dispose();
  }

  /// दो बार छूना: छुए हुए स्तंभ को पूरी चौड़ाई पर; दोबारा छूने पर पूरा पन्ना
  void _double(Size box) {
    if (tc.value.getMaxScaleOnAxis() > 1.05) {
      tc.value = Matrix4.identity();
      return;
    }
    const z = 1.95;
    final right = _tap.dx > box.width / 2;
    final dx = right ? -(box.width * z - box.width) : 0.0;
    final dy = (-(_tap.dy * z) + box.height / 2).clamp(-(box.height * z - box.height), 0.0);
    tc.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(z, z, z, 1);
  }

  @override
  Widget build(BuildContext context) {
    final i = image;
    if (i == null && failed) {
      return Center(child: GameBtn(label: AppScope.of(context).s.t('mpdf_retry'), icon: Icons.refresh_rounded, onTap: _read));
    }
    if (i == null) return const Center(child: CircularProgressIndicator(color: C.gold));
    return LayoutBuilder(builder: (context, box) {
      return GestureDetector(
        onDoubleTapDown: (d) => _tap = d.localPosition,
        onDoubleTap: () => _double(box.biggest),
        child: InteractiveViewer(
          transformationController: tc,
          maxScale: 5,
          child: Center(child: AspectRatio(aspectRatio: i.width / i.height, child: RawImage(image: i, filterQuality: FilterQuality.medium))),
        ),
      );
    });
  }
}
