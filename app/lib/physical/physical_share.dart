// फ़िज़िकल की प्रगति रिपोर्ट और एक दौड़ का नतीजा: package चित्र बनाता है, यहाँ PNG/PDF फ़ाइल बनकर फ़ोन की share sheet में जाती है।
// फ़ाइल केवल फ़ोन के अस्थायी folder में बनती है; ऐप उसे कहीं upload नहीं करता। इंटरनेट की ज़रूरत नहीं।
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show XFile;

import '../core/storage.dart' show dayKey;
import '../pdf/pdf_file.dart';
import '../widgets/common.dart' show toast;
import '../widgets/share_card.dart' show shareFiles;

class PhysicalShare {
  /// टेस्ट में बदला जा सकता है
  static Future<Directory> Function() tempDir = getTemporaryDirectory;

  /// एक समय में एक ही रिपोर्ट (दो बार दबाने पर दो शीट न खुलें)
  static bool _busy = false;

  static String fileName(ReportInput d, ReportFormat f) => 'ALFA_Physical_${d.exam.id}_${dayKey(d.date)}.${f.name}';

  /// फ़ाइल बनाएँ (पुरानी हो तो उसी पर)
  static Future<File> build(ReportInput d, ReportFormat f) async {
    final file = File('${(await tempDir()).path}/${fileName(d, f)}');
    switch (f) {
      case ReportFormat.png:
        await _writePng(file, await renderReportPoster(d));
      case ReportFormat.pdf:
        final pages = await renderReportPages(d);
        try {
          final w = PdfWriter(file, pages: pages.length, w: reportPageWidth, h: reportPageHeight);
          for (final p in pages) {
            final data = await p.toByteData();
            w.addPage(await compute(deflateRgb, data!.buffer.asUint8List()));
          }
          w.close();
        } finally {
          for (final p in pages) {
            p.dispose();
          }
        }
    }
    return file;
  }

  static Future<void> _writePng(File file, ui.Image img) async {
    try {
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      await file.writeAsBytes(png!.buffer.asUint8List(), flush: true);
    } finally {
      img.dispose();
    }
  }

  static String runFileName(RunSession r) => 'ALFA_Run_${r.exam.id}_${dayKey(r.startedAt)}.png';

  /// एक दौड़ के नतीजे का चित्र (buildRunCard)
  static Future<File> buildRun(RunSession r, {required List<RunSession> history, required String studentName, required String lang, bool showGender = true}) async {
    final file = File('${(await tempDir()).path}/${runFileName(r)}');
    await _writePng(file, await buildRunCard(run: r, history: history, studentName: studentName, lang: lang, showGender: showGender));
    return file;
  }

  static Future<void> share(BuildContext context, ReportInput d, ReportFormat f) =>
      _send(context, d.s, () => build(d, f), f == ReportFormat.png ? 'image/png' : 'application/pdf', making: 'rp_making', text: 'rp_text', failed: 'rp_failed');

  static Future<void> shareRun(BuildContext context, RunSession r,
          {required List<RunSession> history, required String studentName, required String lang, bool showGender = true}) =>
      _send(context, PStrings(lang), () => buildRun(r, history: history, studentName: studentName, lang: lang, showGender: showGender), 'image/png',
          making: 'rc_making', text: 'rc_text', failed: 'rc_failed');

  static Future<void> _send(BuildContext context, PStrings s, Future<File> Function() make, String mime,
      {required String making, required String text, required String failed}) async {
    if (_busy) return;
    _busy = true;
    try {
      toast(context, s.t(making));
      final file = await make();
      if (context.mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      await shareFiles([XFile(file.path, mimeType: mime)], s.t(text));
    } catch (_) {
      if (context.mounted) toast(context, s.t(failed));
    } finally {
      _busy = false;
    }
  }
}
