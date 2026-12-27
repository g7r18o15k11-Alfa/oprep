// फ़िज़िकल की प्रगति रिपोर्ट: package चित्र बनाता है, यहाँ PNG/PDF फ़ाइल बनकर फ़ोन की share sheet में जाती है।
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
        final img = await renderReportPoster(d);
        try {
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          await file.writeAsBytes(png!.buffer.asUint8List(), flush: true);
        } finally {
          img.dispose();
        }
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

  static Future<void> share(BuildContext context, ReportInput d, ReportFormat f) async {
    if (_busy) return;
    _busy = true;
    try {
      toast(context, d.s.t('rp_making'));
      final file = await build(d, f);
      if (context.mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      await shareFiles([XFile(file.path, mimeType: f == ReportFormat.png ? 'image/png' : 'application/pdf')], d.s.t('rp_text'));
    } catch (_) {
      if (context.mounted) toast(context, d.s.t('rp_failed'));
    } finally {
      _busy = false;
    }
  }
}
