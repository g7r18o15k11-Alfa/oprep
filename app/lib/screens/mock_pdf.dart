import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/secure_screen.dart';
import '../pdf/mock_pdf.dart';
import '../pdf/pdf_file.dart';
import '../pdf/pdf_source.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/pdf_pager.dart';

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
  PdfSource? pdf;
  int done = 0, total = 0;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    SecureScreen.acquire();
    unawaited(_open());
  }

  @override
  void dispose() {
    SecureScreen.release();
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
      if (mounted) setState(() => pdf = MockPdfSource(p));
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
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
                      ClipRRect(borderRadius: opRadius(3), child: LinearProgressIndicator(minHeight: 8, value: total == 0 ? null : done / total, color: C.gold, backgroundColor: C.card2)),
                      const SizedBox(height: 8),
                      Text(total == 0 ? '' : s.f('mpdf_page', {'n': done, 't': total}), style: small),
                    ],
                  ]),
                ),
              )
            : PdfPager(source: p, hint: s.t('mpdf_hint')),
      ),
    );
  }
}
