// प्रगति रिपोर्ट और एक दौड़ का नतीजा: package चित्र बनाता है, यहाँ PNG/PDF फ़ाइल बनकर फ़ोन की share sheet में जाती है।
// app/lib/physical/physical_share.dart की प्रति। फ़ाइल केवल अस्थायी folder में; इंटरनेट कहीं नहीं।
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'pdf_file.dart';
import 'store.dart' show dayKey;
import 'ui.dart' show toast;

/// share sheet खोलने वाला (टेस्ट में बदला जा सकता है)
Future<void> Function(List<XFile> files, String text) shareFiles = (files, text) async {
  await SharePlus.instance.share(ShareParams(files: files, text: text));
};

class PhysicalShare {
  /// टेस्ट में बदला जा सकता है
  static Future<Directory> Function() tempDir = getTemporaryDirectory;

  /// एक समय में एक ही रिपोर्ट (दो बार दबाने पर दो शीट न खुलें)
  static bool _busy = false;

  static const prefix = 'ALFA_';

  static String fileName(ReportInput d, ReportFormat f) => '${prefix}Physical_${d.exam.id}_${dayKey(d.date)}.${f.name}';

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

  static String runFileName(RunSession r) => '${prefix}Run_${r.exam.id}_${dayKey(r.startedAt)}.png';

  static Future<File> buildRun(RunSession r, {required List<RunSession> history, required String studentName, required String lang, bool showGender = true}) async {
    final file = File('${(await tempDir()).path}/${runFileName(r)}');
    await _writePng(file, await buildRunCard(run: r, history: history, studentName: studentName, lang: lang, showGender: showGender));
    return file;
  }

  // package के rp_text / rc_text में "OPrep ऐप" लिखा है, इसलिए साथ का पाठ यहाँ अपना
  static String reportText(String lang) =>
      lang == 'en' ? 'My physical progress report from the ALFA Physical app · alfaacademy.in' : 'मेरी फ़िज़िकल प्रगति रिपोर्ट, ALFA फ़िज़िकल ऐप से · alfaacademy.in';
  static String runText(String lang) =>
      lang == 'en' ? 'My run result from the ALFA Physical app · alfaacademy.in' : 'मेरी दौड़ का नतीजा, ALFA फ़िज़िकल ऐप से · alfaacademy.in';

  static Future<void> share(BuildContext context, ReportInput d, ReportFormat f) =>
      _send(context, d.s, () => build(d, f), f == ReportFormat.png ? 'image/png' : 'application/pdf', making: 'rp_making', text: reportText(d.lang), failed: 'rp_failed');

  static Future<void> shareRun(BuildContext context, RunSession r,
          {required List<RunSession> history, required String studentName, required String lang, bool showGender = true}) =>
      _send(context, PStrings(lang), () => buildRun(r, history: history, studentName: studentName, lang: lang, showGender: showGender), 'image/png',
          making: 'rc_making', text: runText(lang), failed: 'rc_failed');

  static Future<void> _send(BuildContext context, PStrings s, Future<File> Function() make, String mime,
      {required String making, required String text, required String failed}) async {
    if (_busy) return;
    _busy = true;
    try {
      toast(context, s.t(making));
      final file = await make();
      if (context.mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      await shareFiles([XFile(file.path, mimeType: mime)], text);
    } catch (_) {
      if (context.mounted) toast(context, s.t(failed));
    } finally {
      _busy = false;
    }
  }

  /// "सारा डेटा मिटाएँ": पहले बनी रिपोर्ट/बैकअप की अस्थायी प्रतियाँ भी (उनमें नाम रहता है)
  static Future<void> wipe() async {
    try {
      final root = await tempDir();
      for (final d in [root, Directory('${root.path}/share_plus')]) {
        if (!d.existsSync()) continue;
        for (final f in d.listSync().whereType<File>()) {
          if (f.uri.pathSegments.last.startsWith(prefix)) f.deleteSync();
        }
      }
    } catch (_) {/* folder न मिले */}
  }
}
