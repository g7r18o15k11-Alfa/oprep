// सादी PDF लिखना और पढ़ना, बिना किसी बाहरी पैकेज के। हर पन्ना एक चित्र (RGB, Flate) है: देवनागरी के संयुक्ताक्षर Flutter ख़ुद
// सही बनाता है, Dart के PDF पैकेज नहीं बनाते। पढ़ना केवल अपनी ही लिखी फ़ाइलों का (ऐप के अंदर वाला दर्शक)।
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// RGBA (Flutter का rawRgba) → दबी हुई RGB
Uint8List deflateRgb(Uint8List rgba) {
  final n = rgba.length ~/ 4;
  final rgb = Uint8List(n * 3);
  for (var i = 0, a = 0, b = 0; i < n; i++, a += 4, b += 3) {
    rgb[b] = rgba[a];
    rgb[b + 1] = rgba[a + 1];
    rgb[b + 2] = rgba[a + 2];
  }
  return Uint8List.fromList(ZLibCodec(level: 6).encode(rgb));
}

Uint8List inflateRgba(Uint8List z) {
  final rgb = ZLibCodec().decode(z);
  final n = rgb.length ~/ 3;
  final out = Uint8List(n * 4);
  for (var i = 0, a = 0, b = 0; i < n; i++, a += 4, b += 3) {
    out[a] = rgb[b];
    out[a + 1] = rgb[b + 1];
    out[a + 2] = rgb[b + 2];
    out[a + 3] = 255;
  }
  return out;
}

/// पन्ने एक-एक करके फ़ाइल में: एक साथ सब याद में नहीं रखने पड़ते
class PdfWriter {
  PdfWriter(this.file, {required this.pages, required this.w, required this.h, this.ptW = 595.28, this.ptH = 841.89}) : _out = file.openSync(mode: FileMode.write) {
    _raw('%PDF-1.4\n%\u00e2\u00e3\u00cf\u00d3\n');
    _obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
    _obj(2, '<< /Type /Pages /Count $pages /Kids [${[for (var i = 0; i < pages; i++) '${3 + i * 3} 0 R'].join(' ')}] >>');
  }
  final File file;
  final int pages, w, h;
  final double ptW, ptH;
  final RandomAccessFile _out;
  final Map<int, int> _at = {};
  int _n = 0;

  void _raw(String s) => _out.writeFromSync(latin1.encode(s));
  void _obj(int id, String body) {
    _at[id] = _out.positionSync();
    _raw('$id 0 obj\n$body\nendobj\n');
  }

  void _stream(int id, String dict, List<int> bytes) {
    _at[id] = _out.positionSync();
    _raw('$id 0 obj\n<< $dict /Length ${bytes.length} >>\nstream\n');
    _out.writeFromSync(bytes);
    _raw('\nendstream\nendobj\n');
  }

  void addPage(Uint8List deflatedRgb) {
    final p = 3 + _n * 3;
    _n++;
    _obj(p, '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $ptW $ptH] /Resources << /XObject << /P ${p + 2} 0 R >> >> /Contents ${p + 1} 0 R >>');
    _stream(p + 1, '', latin1.encode('q $ptW 0 0 $ptH 0 0 cm /P Do Q'));
    _stream(p + 2, '/Type /XObject /Subtype /Image /Width $w /Height $h /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode', deflatedRgb);
  }

  void close() {
    assert(_n == pages);
    final x = _out.positionSync();
    final ids = _at.keys.toList()..sort();
    _raw('xref\n0 ${ids.length + 1}\n0000000000 65535 f \n${[for (final i in ids) '${'${_at[i]}'.padLeft(10, '0')} 00000 n \n'].join()}'
        'trailer\n<< /Size ${ids.length + 1} /Root 1 0 R >>\nstartxref\n$x\n%%EOF\n');
    _out.closeSync();
  }
}

/// [PdfWriter] की लिखी फ़ाइल: पन्नों की गिनती और हर पन्ने का चित्र
class PdfPages {
  PdfPages._(this.file, this._images);
  final File file;
  final List<int> _images; // चित्र-object की जगह
  int get count => _images.length;

  /// अधूरी/ख़राब फ़ाइल पर null
  static PdfPages? open(File file) {
    if (!file.existsSync()) return null;
    final f = file.openSync();
    try {
      final len = f.lengthSync();
      if (len < 200) return null;
      f.setPositionSync(len - 64);
      final m = RegExp(r'startxref\n(\d+)\n%%EOF').firstMatch(latin1.decode(f.readSync(64)));
      if (m == null) return null;
      final x = int.parse(m.group(1)!);
      f.setPositionSync(x);
      final rows = RegExp(r'(\d{10}) \d{5} n').allMatches(latin1.decode(f.readSync(len - x))).map((r) => int.parse(r.group(1)!)).toList();
      return PdfPages._(file, [for (var i = 4; i < rows.length; i += 3) rows[i]]);
    } catch (_) {
      return null;
    } finally {
      f.closeSync();
    }
  }

  ({int w, int h, Uint8List z}) image(int i) {
    final f = file.openSync();
    try {
      f.setPositionSync(_images[i]);
      final head = latin1.decode(f.readSync(400));
      int n(String k) => int.parse(RegExp('/$k (\\d+)').firstMatch(head)!.group(1)!);
      f.setPositionSync(_images[i] + head.indexOf('stream\n') + 7);
      return (w: n('Width'), h: n('Height'), z: f.readSync(n('Length')));
    } finally {
      f.closeSync();
    }
  }
}
