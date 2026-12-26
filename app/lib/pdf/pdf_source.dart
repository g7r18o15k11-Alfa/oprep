import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';

import 'pdf_file.dart';

/// PDF के पन्ने चित्र बनकर कहाँ से आएँ: मॉक = हमारी अपनी फ़ाइल ([MockPdfSource]), नोट = असली PDF ([NativePdfSource])।
abstract class PdfSource {
  int get count;

  /// पन्ना [i] (0 से), लगभग [width] पिक्सेल चौड़ा
  Future<ui.Image> page(int i, int width);
  Future<void> close();
}

class MockPdfSource implements PdfSource {
  MockPdfSource(this.pages);
  final PdfPages pages;
  @override
  int get count => pages.count;

  @override
  Future<ui.Image> page(int i, int width) async {
    final r = pages.image(i);
    final rgba = await compute(inflateRgba, r.z);
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, r.w, r.h, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  @override
  Future<void> close() async {}
}

/// Android का अपना PdfRenderer (NotesPdf.kt, channel `oprep/pdf`) — कोई बाहरी पैकेज नहीं
class NativePdfSource implements PdfSource {
  NativePdfSource._(this._id, this.count);
  static const channel = MethodChannel('oprep/pdf');
  final int _id;
  @override
  final int count;

  static Future<NativePdfSource> open(File f) async {
    final m = await channel.invokeMapMethod<String, int>('open', {'path': f.path});
    if (m == null || (m['count'] ?? 0) < 1) throw StateError('pdf open');
    return NativePdfSource._(m['id']!, m['count']!);
  }

  @override
  Future<ui.Image> page(int i, int width) async {
    final png = await channel.invokeMethod<Uint8List>('render', {'id': _id, 'page': i, 'width': width});
    if (png == null) throw StateError('pdf page $i');
    final codec = await ui.instantiateImageCodec(png);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  @override
  Future<void> close() async {
    try {
      await channel.invokeMethod<void>('close', {'id': _id});
    } catch (_) {/* पन्ना बंद हो चुका */}
  }
}
