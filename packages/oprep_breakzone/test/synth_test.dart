import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_breakzone/oprep_breakzone.dart';

double _rms(Float32List x) => sqrt(x.fold<double>(0, (a, v) => a + v * v) / x.length);

/// चमक (brightness): अंतर-संकेत की RMS ÷ संकेत की RMS — ऊँची आवृत्तियाँ ज़्यादा तो बड़ा।
double _brightness(Float32List x) {
  final d = Float32List(x.length - 1);
  for (var i = 1; i < x.length; i++) {
    d[i - 1] = x[i] - x[i - 1];
  }
  return _rms(d) / _rms(x);
}

void main() {
  final rendered = {for (final s in NatureSound.values) s: NatureSynth.render(s)};

  for (final s in NatureSound.values) {
    test('$s: right length, finite, soft, not silent', () {
      final x = rendered[s]!;
      expect(x.length, (NatureSynth.loopSeconds * NatureSynth.sampleRate).round());
      expect(x.every((v) => v.isFinite), isTrue);
      final peak = x.fold<double>(0, (a, v) => max(a, v.abs()));
      expect(peak, lessThan(0.96));
      expect(_rms(x), inInclusiveRange(0.08, 0.2));
      final mean = x.fold<double>(0, (a, v) => a + v) / x.length;
      expect(mean.abs(), lessThan(0.01));
    });

    test('$s: loop seam has no click', () {
      final x = rendered[s]!;
      final diffs = [for (var i = 1; i < x.length; i++) (x[i] - x[i - 1]).abs()]..sort();
      final p999 = diffs[(diffs.length * 0.999).floor()];
      final seam = (x.first - x.last).abs();
      expect(seam, lessThanOrEqualTo(p999), reason: 'seam $seam vs p99.9 $p999');
    });
  }

  test('sounds have distinct character (rain brighter than waterfall)', () {
    final w = _brightness(rendered[NatureSound.waterfall]!);
    final r = _brightness(rendered[NatureSound.rain]!);
    expect(r, greaterThan(w * 1.5), reason: 'brightness rain $r waterfall $w');
  });

  test('deterministic for the same seed', () {
    final a = NatureSynth.render(NatureSound.stream, seed: 3);
    final b = NatureSynth.render(NatureSound.stream, seed: 3);
    expect(a, b);
  });

  test('WAV header is valid 16-bit mono PCM', () {
    final bytes = NatureSynth.wav(NatureSound.rain);
    final b = ByteData.sublistView(bytes);
    String tag(int o) => String.fromCharCodes(bytes.sublist(o, o + 4));
    expect(tag(0), 'RIFF');
    expect(tag(8), 'WAVE');
    expect(tag(12), 'fmt ');
    expect(tag(36), 'data');
    expect(b.getUint16(20, Endian.little), 1);
    expect(b.getUint16(22, Endian.little), 1);
    expect(b.getUint32(24, Endian.little), NatureSynth.sampleRate);
    expect(b.getUint16(34, Endian.little), 16);
    final dataLen = b.getUint32(40, Endian.little);
    expect(dataLen, bytes.length - 44);
    expect(b.getUint32(4, Endian.little), bytes.length - 8);
    expect(bytes.length, lessThan(400 * 1024)); // ~350 KB, फ़ोन की memory पर हल्का
  });
}
