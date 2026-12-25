import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';

import '../core/secure_screen.dart';
import '../pdf/mock_pdf.dart';
import '../pdf/pdf_file.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';

/// मॉक की PDF ऐप के अंदर ही (निदेशक, 25 दिसं): बनना → पढ़ना। Share, Save, Print या दूसरी ऐप में खोलने का कोई बटन नहीं;
/// फ़ाइल ऐप की निजी जगह में रहती है और इस पन्ने पर स्क्रीनशॉट/स्क्रीन-रिकॉर्ड बंद (FLAG_SECURE)।
class MockPdfScreen extends StatefulWidget {
  const MockPdfScreen({super.key, required this.title, required this.load});
  final String title;

  /// प्रश्न पढ़कर PDF का सामान (null = सामग्री नहीं मिली)
  final Future<MockPdfDoc?> Function() load;

  @override
  State<MockPdfScreen> createState() => MockPdfScreenState();
}

class MockPdfScreenState extends State<MockPdfScreen> {
  PdfPages? pdf;
  int done = 0, total = 0, page = 0;
  bool failed = false, zoomed = false;
  final PageController _pc = PageController();

  @override
  void initState() {
    super.initState();
    SecureScreen.acquire();
    unawaited(_open());
  }

  @override
  void dispose() {
    SecureScreen.release();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() => failed = false);
    try {
      final d = await widget.load();
      if (d == null || d.questions.isEmpty) throw StateError('no questions');
      final f = await MockPdf.build(d, onPage: (a, b) {
        if (mounted) {
          setState(() {
            done = a;
            total = b;
          });
        }
      });
      final p = PdfPages.open(f);
      if (p == null) throw StateError('bad file');
      if (mounted) setState(() => pdf = p);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void go(int i) {
    final p = pdf;
    if (p == null || i < 0 || i >= p.count) return;
    _pc.jumpToPage(i);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = pdf;
    return Scaffold(
      appBar: GoldTitleBar(title: widget.title),
      body: SafeArea(
        top: false,
        child: p == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(failed ? Icons.error_outline_rounded : Icons.picture_as_pdf_rounded, size: 46, color: failed ? C.redText : C.gold),
                    const SizedBox(height: 14),
                    Text(failed ? s.t('mpdf_fail') : s.t('mpdf_making'), textAlign: TextAlign.center, style: h2),
                    const SizedBox(height: 14),
                    if (failed)
                      GameBtn(label: s.t('mpdf_retry'), icon: Icons.refresh_rounded, onTap: _open)
                    else ...[
                      ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(minHeight: 8, value: total == 0 ? null : done / total, color: C.gold, backgroundColor: C.card2)),
                      const SizedBox(height: 8),
                      Text(total == 0 ? '' : s.f('mpdf_page', {'n': done, 't': total}), style: small),
                    ],
                  ]),
                ),
              )
            : Column(children: [
                Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 4), child: Text(s.t('mpdf_hint'), textAlign: TextAlign.center, style: small)),
                Expanded(
                  child: PageView.builder(
                    controller: _pc,
                    physics: zoomed ? const NeverScrollableScrollPhysics() : null,
                    itemCount: p.count,
                    onPageChanged: (i) => setState(() {
                      page = i;
                      zoomed = false;
                    }),
                    itemBuilder: (_, i) => _PageView(key: ValueKey('mpdf_page_$i'), pdf: p, index: i, onZoom: (z) {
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
              ]),
      ),
    );
  }
}

class _PageView extends StatefulWidget {
  const _PageView({super.key, required this.pdf, required this.index, required this.onZoom});
  final PdfPages pdf;
  final int index;
  final ValueChanged<bool> onZoom;
  @override
  State<_PageView> createState() => _PageViewState();
}

class _PageViewState extends State<_PageView> {
  ui.Image? image;
  final TransformationController tc = TransformationController();
  Offset _tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    tc.addListener(() => widget.onZoom(tc.value.getMaxScaleOnAxis() > 1.05));
  }

  Future<void> _read() async {
    final r = widget.pdf.image(widget.index);
    final rgba = await compute(inflateRgba, r.z);
    if (!mounted) return;
    ui.decodeImageFromPixels(rgba, r.w, r.h, ui.PixelFormat.rgba8888, (i) {
      if (!mounted) return i.dispose();
      setState(() => image = i);
    });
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
