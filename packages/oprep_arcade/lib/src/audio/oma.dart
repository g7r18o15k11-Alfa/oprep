import 'dart:typed_data';

/// tools/music/pack.py की धुन-फ़ाइल (4-bit ADPCM, 22,050 Hz mono) → 16-bit little-endian PCM
class Oma {
  Oma._();
  static const _step = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767];
  static const _idx = [-1, -1, -1, -1, 2, 4, 6, 8];
  static const block = 1024;

  static Uint8List decode(Uint8List f) {
    final d = ByteData.sublistView(f);
    if (f.length < 8 || String.fromCharCodes(f.sublist(0, 4)) != 'OMA1') throw const FormatException('oma');
    final n = d.getUint32(4, Endian.little);
    final out = ByteData(n * 2);
    var o = 8, k = 0;
    while (k < n) {
      var p = d.getInt16(o, Endian.little);
      var idx = f[o + 2];
      o += 4;
      for (var i = 0; i < block && k < n; i++, k++) {
        final c = i.isEven ? f[o + (i >> 1)] & 15 : f[o + (i >> 1)] >> 4;
        final st = _step[idx];
        var q = st >> 3;
        if (c & 4 != 0) q += st;
        if (c & 2 != 0) q += st >> 1;
        if (c & 1 != 0) q += st >> 2;
        p = (c & 8 != 0 ? p - q : p + q).clamp(-32768, 32767);
        idx = (idx + _idx[c & 7]).clamp(0, 88);
        out.setInt16(k * 2, p, Endian.little);
      }
      o += block ~/ 2;
    }
    return out.buffer.asUint8List();
  }
}
