import 'dart:math';
import 'dart:typed_data';

/// सुकून की आवाज़ों के प्रकार।
enum NatureSound { waterfall, stream, rain }

/// प्राकृतिक आवाज़ें पूरी तरह code से बनती हैं — कोई audio फ़ाइल नहीं।
///
/// तरीक़ा: सफ़ेद शोर (white noise) → pink / brown शोर → filters → धीमा
/// उतार-चढ़ाव (modulation) + छोटी घटनाएँ (बूँदें, बुलबुले)। अंत में loop का सिरा
/// और शुरुआत crossfade कर दिए जाते हैं ताकि दोहराव में "क्लिक" न हो।
class NatureSynth {
  NatureSynth._();

  static const int sampleRate = 22050;

  /// Loop की लंबाई (सेकंड)। Modulation की आवृत्तियाँ k/8 Hz हैं ताकि loop में पूरे चक्र आएँ।
  static const double loopSeconds = 8;

  /// -1..1 के बीच mono samples, बिना जोड़ के दोहराने लायक़।
  static Float32List render(NatureSound sound, {int seed = 7, double seconds = loopSeconds}) {
    final n = (seconds * sampleRate).round();
    final fade = (0.6 * sampleRate).round();
    final raw = switch (sound) {
      NatureSound.waterfall => _waterfall(n + fade, seed),
      NatureSound.stream => _stream(n + fade, seed),
      NatureSound.rain => _rain(n + fade, seed),
    };
    _removeDc(raw);
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      out[i] = raw[i];
    }
    // Equal-power crossfade: loop का अंत (raw[n..]) शुरुआत में घुल जाए।
    for (var i = 0; i < fade; i++) {
      final a = i / fade;
      out[i] = raw[i] * sqrt(a) + raw[n + i] * sqrt(1 - a);
    }
    _normalize(out, targetRms: switch (sound) {
      NatureSound.waterfall => 0.16,
      NatureSound.stream => 0.13,
      NatureSound.rain => 0.12,
    });
    return out;
  }

  /// तैयार WAV (16-bit PCM, mono) bytes — सीधे audio player को दें।
  static Uint8List wav(NatureSound sound, {int seed = 7}) => encodeWav(render(sound, seed: seed), sampleRate);

  static Uint8List encodeWav(Float32List samples, int rate) {
    final dataLen = samples.length * 2;
    final b = ByteData(44 + dataLen);
    void str(int off, String s) {
      for (var i = 0; i < s.length; i++) {
        b.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    b.setUint32(4, 36 + dataLen, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    b.setUint32(16, 16, Endian.little); // PCM chunk size
    b.setUint16(20, 1, Endian.little); // PCM
    b.setUint16(22, 1, Endian.little); // mono
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * 2, Endian.little); // byte rate
    b.setUint16(32, 2, Endian.little); // block align
    b.setUint16(34, 16, Endian.little); // bits
    str(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      b.setInt16(44 + i * 2, v, Endian.little);
    }
    return b.buffer.asUint8List();
  }

  // ---------------- ध्वनि-रचना ----------------

  static const _tau = 2 * pi;

  /// झरना: गहरा brown शोर + pink शोर, नरम low-pass, धीरे-धीरे साँस जैसा उतार-चढ़ाव।
  static Float32List _waterfall(int n, int seed) {
    final rnd = Random(seed);
    final pink = _Pink();
    final lp = _OnePole.lowpass(1400);
    final lp2 = _OnePole.lowpass(2600);
    final hp = _OnePole.highpass(40);
    var brown = 0.0;
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final w = rnd.nextDouble() * 2 - 1;
      brown = (brown + 0.02 * w) / 1.02;
      final p = pink.next(w);
      final roar = lp.process(p) * 0.9 + brown * 3.0;
      final mist = lp2.process(w) * 0.12; // ऊपर की फुहार
      final mod = 1 + 0.10 * sin(_tau * 0.125 * t) + 0.05 * sin(_tau * 0.375 * t + 1.3);
      out[i] = hp.process((roar + mist) * mod);
    }
    return out;
  }

  /// बहता पानी (झरना-धारा): हल्की सरसराहट + पानी के छोटे "बुलबुले" (ऊपर उठती सुरीली चहक)।
  static Float32List _stream(int n, int seed) {
    final rnd = Random(seed + 11);
    final pink = _Pink();
    final hp = _OnePole.highpass(250);
    final lp = _OnePole.lowpass(3200);
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final w = rnd.nextDouble() * 2 - 1;
      final mod = 1 + 0.18 * sin(_tau * 0.25 * t) + 0.10 * sin(_tau * 0.625 * t + 0.7);
      out[i] = lp.process(hp.process(pink.next(w))) * 0.55 * mod;
    }
    // बुलबुले: हर बुलबुला एक छोटी sine-चहक, जिसकी आवृत्ति ऊपर उठती है और आवाज़ जल्दी घटती है।
    final bubbles = (n / sampleRate * 32).round();
    for (var k = 0; k < bubbles; k++) {
      final start = rnd.nextInt(n);
      final f0 = 350 + rnd.nextDouble() * 1100;
      final dur = 0.018 + rnd.nextDouble() * 0.05;
      final amp = 0.08 + rnd.nextDouble() * 0.22;
      final len = (dur * sampleRate).round();
      var phase = 0.0;
      for (var j = 0; j < len; j++) {
        final i = start + j;
        if (i >= n) break;
        final x = j / len;
        final f = f0 * (1 + 0.9 * x);
        phase += _tau * f / sampleRate;
        final env = (j < 40 ? j / 40 : 1.0) * exp(-4.5 * x);
        out[i] += amp * env * sin(phase);
      }
    }
    return out;
  }

  /// बारिश: ऊँची सरसराहट (hiss) + अनगिनत छोटी बूँदों की टप-टप + दूर की हल्की गड़गड़।
  static Float32List _rain(int n, int seed) {
    final rnd = Random(seed + 23);
    final pink = _Pink();
    final hp = _OnePole.highpass(600);
    final lp = _OnePole.lowpass(7000);
    final rumbleLp = _OnePole.lowpass(180);
    var brown = 0.0;
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final w = rnd.nextDouble() * 2 - 1;
      brown = (brown + 0.02 * w) / 1.02;
      final hiss = lp.process(hp.process(pink.next(w))) * 0.7;
      final rumble = rumbleLp.process(brown) * 0.8;
      final mod = 1 + 0.08 * sin(_tau * 0.125 * t);
      out[i] = (hiss + rumble) * mod;
    }
    // बूँदें: छोटे, तेज़ी से घटते, high-pass शोर-झटके।
    final drops = (n / sampleRate * 70).round();
    for (var k = 0; k < drops; k++) {
      final start = rnd.nextInt(n);
      final heavy = rnd.nextDouble() < 0.12;
      final len = ((heavy ? 0.012 : 0.004) + rnd.nextDouble() * 0.006) * sampleRate;
      final amp = (heavy ? 0.35 : 0.12) * (0.4 + rnd.nextDouble() * 0.6);
      final dhp = _OnePole.highpass(heavy ? 900 : 2200);
      for (var j = 0; j < len; j++) {
        final i = start + j;
        if (i >= n) break;
        final env = exp(-6.0 * j / len);
        out[i] += amp * env * dhp.process(rnd.nextDouble() * 2 - 1);
      }
    }
    return out;
  }

  static void _removeDc(Float32List x) {
    var mean = 0.0;
    for (final v in x) {
      mean += v;
    }
    mean /= x.length;
    for (var i = 0; i < x.length; i++) {
      x[i] -= mean;
    }
  }

  static void _normalize(Float32List x, {required double targetRms}) {
    var sum = 0.0;
    for (final v in x) {
      sum += v * v;
    }
    final rms = sqrt(sum / x.length);
    if (rms == 0) return;
    final g = targetRms / rms;
    for (var i = 0; i < x.length; i++) {
      // नरम clipping — कभी कड़क आवाज़ नहीं।
      final v = x[i] * g;
      x[i] = v.abs() < 0.7 ? v : (v.sign * (0.7 + 0.25 * _tanh((v.abs() - 0.7) / 0.25)));
    }
  }

  static double _tanh(double x) {
    final e = exp(2 * x);
    return (e - 1) / (e + 1);
  }
}

/// Paul Kellet का pink-noise filter (−3 dB/octave)।
class _Pink {
  double b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
  double next(double w) {
    b0 = 0.99886 * b0 + w * 0.0555179;
    b1 = 0.99332 * b1 + w * 0.0750759;
    b2 = 0.96900 * b2 + w * 0.1538520;
    b3 = 0.86650 * b3 + w * 0.3104856;
    b4 = 0.55000 * b4 + w * 0.5329522;
    b5 = -0.7616 * b5 - w * 0.0168980;
    final out = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362;
    b6 = w * 0.115926;
    return out * 0.11;
  }
}

/// एक-pole low/high-pass filter।
class _OnePole {
  _OnePole._(this._a, this._high);
  factory _OnePole.lowpass(double hz) => _OnePole._(exp(-2 * pi * hz / NatureSynth.sampleRate), false);
  factory _OnePole.highpass(double hz) => _OnePole._(exp(-2 * pi * hz / NatureSynth.sampleRate), true);

  final double _a;
  final bool _high;
  double _y = 0;

  double process(double x) {
    _y = (1 - _a) * x + _a * _y;
    return _high ? x - _y : _y;
  }
}
