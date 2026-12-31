import 'dart:math';
import 'dart:typed_data';

/// v0.3.4 खेल का पृष्ठभूमि-संगीत (निदेशक: "har game ke sath ek challenging environment ka background music").
/// पूरी तरह मौलिक और code से बना — कोई फ़ाइल, कोई बाहरी/AI सेवा नहीं (licence)। हर शैली 4 bar का loop है, तीन परतों में:
///  • base: kick + pulsing bass + हल्का pad (हमेशा)
///  • drive: घंटी-धुन (सवाल/जवाब) + offbeat hi-hats (लड़ी बढ़ने पर)
///  • peak: 16th hats + clap + ऊँची lead (लड़ी बहुत लंबी या timer कम)
/// हर note जो loop के अंत से आगे बजता है, शुरू में जुड़ जाता है (wrap-around) — इसलिए loop का जोड़ बिल्कुल लगातार है
/// (कोई click नहीं)। पूरी तरह deterministic (वही इनपुट = वही samples)।
enum MusicStyle {
  /// दौड़: 120 BPM, A minor, i–VI–III–VII
  race,

  /// पीछा: 128 BPM, E minor, i–i–VI–VII (ज़्यादा तेज़/तनाव)
  chase,

  /// पहेली: 112 BPM, D minor, i–iv–VII–III (सोचने वाला, धीमा पर बेचैन)
  puzzle,

  /// v0.5.1 एकाग्रता (फ़्लैश कार्ड, निदेशक: "दिमाग़ तेज़ रखे, लगातार सोचने का मौका दे"): 76 BPM, C major, I–vi–IV–V।
  /// कोई kick/टिक/clap नहीं — गर्म pad, धीमी bass, नरम घंटी का arpeggio; पढ़ाई-क्षेत्र शांत रहे।
  focus,
}

class MusicSpec {
  const MusicSpec({required this.bpm, required this.rootHz, required this.chords, required this.arp, required this.seed});
  final int bpm;
  final double rootHz;

  /// chord roots in semitones from [rootHz] (one per bar) + minor/major
  final List<(int, bool)> chords;

  /// arpeggio pattern (chord-tone index per 16th step)
  final List<int> arp;
  final int seed;
}

class MusicSynth {
  MusicSynth._();

  static const int sampleRate = 22050;
  static const int bars = 4;
  static const int layers = 3;
  static const _tau = 2 * pi;

  /// मिश्रण के बाद अधिकतम peak (−1.9 dBFS) — दोनों परतें पूरी हों तब भी फटे नहीं
  static const double mixPeak = 0.8;

  static MusicSpec spec(MusicStyle s) => switch (s) {
        MusicStyle.race => const MusicSpec(bpm: 120, rootHz: 110.0, chords: [(0, false), (-4, true), (3, true), (-2, true)], arp: [0, 1, 2, 3, 2, 1, 0, 2], seed: 11),
        MusicStyle.chase => const MusicSpec(bpm: 128, rootHz: 82.41, chords: [(0, false), (0, false), (-4, true), (-2, true)], arp: [0, 2, 1, 3, 0, 2, 3, 1], seed: 23),
        MusicStyle.puzzle => const MusicSpec(bpm: 112, rootHz: 73.42, chords: [(0, false), (5, false), (-2, true), (3, true)], arp: [0, 1, 2, 1, 3, 2, 1, 2], seed: 37),
        MusicStyle.focus => const MusicSpec(bpm: 76, rootHz: 130.81, chords: [(0, true), (-3, false), (5, true), (7, true)], arp: [0, 1, 2, 3, 2, 1, 2, 3], seed: 41),
      };

  /// loop की लंबाई (samples)
  static int loopLength(MusicStyle s) {
    final beat = 60 / spec(s).bpm;
    return (bars * 4 * beat * sampleRate).round();
  }

  static double _hz(double root, num st) => root * pow(2, st / 12);

  /// chord के 4 सुर (root, 3rd, 5th, octave)
  static List<double> _tones(double root, (int, bool) c) {
    final r = _hz(root, c.$1);
    return [r, _hz(r, c.$2 ? 4 : 3), _hz(r, 7), r * 2];
  }

  /// तीनों परतें (−1…1), बराबर लंबाई, साझा पैमाने पर (सब पूरी = [mixPeak])
  ///
  /// v0.3.8 (निदेशक: "संगीत और रोचक हो, जिज्ञासा जगाए"): "पहेली/क्विज़-शो" वाला रंग —
  ///  • base: धड़कन जैसा kick (1 और 2½ पर), घड़ी की टिक-टिक (हर 8th, beat पर ज़ोर), चलती bass-line
  ///    (root–5th–octave), add9 वाला धीरे खुलता pad (अधूरा-सा, सवाल जैसा)
  ///  • drive: घंटी जैसी FM-धुन — bar 1 और 3 में ऊपर चढ़ता "सवाल", 2 और 4 में उतरता "जवाब" + गूँज (3/16 बाद)
  ///    + offbeat hats
  ///  • peak: 16th hats, clap 2 और 4 पर, ऊँची lead, और आख़िरी bar में ऊपर उठती "सनसनी" (riser)
  static List<Float32List> render(MusicStyle style) {
    if (style == MusicStyle.focus) return _renderFocus();
    final sp = spec(style);
    final n = loopLength(style);
    final base = Float32List(n), drive = Float32List(n), peak = Float32List(n);
    final beat = 60 / sp.bpm;
    final step = beat / 4; // 16th
    final rnd = Random(sp.seed);
    void add(Float32List out, int at, int i, double v) => out[(at + i) % n] += v;
    int at(double sec) => (sec * sampleRate).round();

    // सवाल (ऊपर चढ़ता, अधूरा) / जवाब (नीचे उतरता) — chord-tone index, 8th पर; -1 = चुप
    const question = [0, 2, 3, 4, -1, 3, 4, 5];
    const answer = [5, 4, 3, -1, 2, 1, 0, -1];

    for (var bar = 0; bar < bars; bar++) {
      final c = sp.chords[bar % sp.chords.length];
      final tones = _tones(sp.rootHz, c);
      final ninth = _hz(tones[0], 14);
      final scale = [tones[0], tones[1], tones[2], tones[3], ninth, tones[1] * 2, tones[2] * 2];
      final barStart = bar * 4 * beat;
      // ---- base
      for (final b in bar == bars - 1 ? const [0.0, 1.5, 2.0, 3.0, 3.5] : const [0.0, 1.5, 2.5]) {
        _kick(base, at(barStart + b * beat), b == 0 ? 0.55 : 0.38, add);
      }
      for (var e = 0; e < 8; e++) {
        _tick(base, at(barStart + e * beat / 2), e.isEven ? 0.05 : 0.028, e.isEven ? 2200 : 1700, add);
      }
      const bassLine = [0, 0, 2, 0, 3, 0, 2, 1];
      for (var e = 0; e < 8; e++) {
        _bass(base, at(barStart + e * beat / 2), tones[bassLine[e]] / (bassLine[e] == 3 ? 2 : 1), beat / 2 * 0.85, e.isEven ? 0.28 : 0.2, add);
      }
      _pad(base, at(barStart), [tones[0], tones[2], ninth / 2], 4 * beat, 0.055, add);
      // ---- drive: घंटी की धुन + गूँज
      final motif = bar.isEven ? question : answer;
      for (var k = 0; k < 8; k++) {
        final idx = motif[k];
        if (idx < 0) continue;
        final f = scale[idx] * 2;
        final t0 = barStart + k * beat / 2;
        _bell(drive, at(t0), f, beat * 0.9, k == 0 ? 0.13 : 0.1, add);
        _bell(drive, at(t0 + 3 * step), f, beat * 0.7, 0.035, add); // गूँज
      }
      for (var e = 0; e < 4; e++) {
        _hat(drive, at(barStart + e * beat + beat / 2), 0.045, 0.06, rnd, add);
      }
      // ---- peak
      for (var k = 0; k < 16; k++) {
        _hat(peak, at(barStart + k * step), 0.025, k.isOdd ? 0.045 : 0.03, rnd, add);
      }
      for (final b in const [1, 3]) {
        _clap(peak, at(barStart + b * beat), 0.15, rnd, add);
      }
      final lead = bar.isEven ? const [(0.0, 2), (0.5, 3), (1.0, 4), (2.0, 5), (3.0, 4)] : const [(0.0, 5), (1.0, 3), (1.5, 2), (2.5, 1), (3.0, 0)];
      for (final (t, idx) in lead) {
        _lead(peak, at(barStart + t * beat), scale[idx] * 4, beat * 0.42, 0.06, add);
      }
      if (bar == bars - 1) _riser(peak, at(barStart), 4 * beat, 0.09, rnd, add);
    }
    // साझा पैमाना: तीनों का जोड़ = mixPeak
    var m = 0.0;
    for (var i = 0; i < n; i++) {
      m = max(m, (base[i] + drive[i] + peak[i]).abs());
    }
    final k = m == 0 ? 1.0 : mixPeak / m;
    for (final l in [base, drive, peak]) {
      for (var i = 0; i < n; i++) {
        l[i] *= k;
      }
    }
    return [base, drive, peak];
  }

  /// v0.5.1 एकाग्रता-loop: base = pad + धीमी bass (हर bar के 1 और 3 पर); drive = नरम घंटी का arpeggio (8th, bar 1/3 ऊपर
  /// चढ़ता, 2/4 उतरता); peak = ऊँची हल्की चमक (offbeat घंटी)। ढोल/टिक नहीं।
  static List<Float32List> _renderFocus() {
    const style = MusicStyle.focus;
    final sp = spec(style);
    final n = loopLength(style);
    final base = Float32List(n), drive = Float32List(n), peak = Float32List(n);
    final beat = 60 / sp.bpm;
    void add(Float32List out, int at, int i, double v) => out[(at + i) % n] += v;
    int at(double sec) => (sec * sampleRate).round();
    for (var bar = 0; bar < bars; bar++) {
      final c = sp.chords[bar % sp.chords.length];
      final tones = _tones(sp.rootHz, c);
      final barStart = bar * 4 * beat;
      _pad(base, at(barStart), [tones[0], tones[1], tones[2]], 4 * beat, 0.16, add);
      for (final b in const [0.0, 2.0]) {
        _bass(base, at(barStart + b * beat), tones[0] / 2, beat * 1.8, 0.16, add);
      }
      final up = bar.isEven;
      for (var k = 0; k < 8; k++) {
        final idx = up ? sp.arp[k] : sp.arp[7 - k];
        final f = tones[idx] * 2;
        _bell(drive, at(barStart + k * beat / 2), f, beat * 1.2, k == 0 ? 0.075 : 0.055, add);
      }
      for (final b in const [1.5, 3.5]) {
        _bell(peak, at(barStart + b * beat), tones[2] * 4, beat * 1.4, 0.035, add);
      }
      _pad(peak, at(barStart), [tones[1] * 2, tones[2] * 2], 4 * beat, 0.03, add);
    }
    var m = 0.0;
    for (var i = 0; i < n; i++) {
      m = max(m, (base[i] + drive[i] + peak[i]).abs());
    }
    // शांत: पूरा mix भी mixPeak का ~70% ही
    final k = m == 0 ? 1.0 : mixPeak * 0.7 / m;
    for (final l in [base, drive, peak]) {
      for (var i = 0; i < n; i++) {
        l[i] *= k;
      }
    }
    return [base, drive, peak];
  }

  /// परत → 16-bit little-endian PCM (native MusicTrack के लिए)
  static Uint8List pcm16(Float32List s) {
    final b = ByteData(s.length * 2);
    for (var i = 0; i < s.length; i++) {
      b.setInt16(i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    }
    return b.buffer.asUint8List();
  }

  /// isolate में चलने लायक: तीनों परतें PCM में
  static List<Uint8List> renderPcm(MusicStyle style) => [for (final l in render(style)) pcm16(l)];

  // ------------------------------------------------------------------ आवाज़ें
  static void _kick(Float32List out, int at, double vol, void Function(Float32List, int, int, double) add) {
    final n = (0.2 * sampleRate).round();
    var ph = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      ph += _tau * (45 + 95 * exp(-t * 32)) / sampleRate;
      add(out, at, i, vol * sin(ph) * exp(-t * 16));
    }
  }

  static void _bass(Float32List out, int at, double f, double len, double vol, void Function(Float32List, int, int, double) add) {
    final n = (len * sampleRate).round();
    var ph = 0.0, lp = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      ph += f / sampleRate;
      final saw = 2 * (ph - ph.floorToDouble()) - 1;
      lp += (0.06 + 0.12 * exp(-t * 18)) * (saw - lp);
      final env = min(1.0, i / 60) * min(1.0, (n - i) / 200) * exp(-t * 3);
      add(out, at, i, vol * (lp + 0.5 * sin(_tau * f * t)) * env);
    }
  }

  static void _pad(Float32List out, int at, List<double> tones, double len, double vol, void Function(Float32List, int, int, double) add) {
    final n = (len * sampleRate).round();
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final env = min(1.0, i / (0.25 * sampleRate)) * min(1.0, (n - i) / (0.25 * sampleRate));
      var v = 0.0;
      for (final f in tones.take(3)) {
        v += sin(_tau * f * 2 * t) + 0.6 * sin(_tau * f * 2.004 * t);
      }
      add(out, at, i, vol * env * v / 3);
    }
  }

  static void _hat(Float32List out, int at, double len, double vol, Random rnd, void Function(Float32List, int, int, double) add) {
    final n = (len * sampleRate).round();
    var prev = 0.0;
    for (var i = 0; i < n; i++) {
      final w = rnd.nextDouble() * 2 - 1;
      final hp = w - prev;
      prev = w;
      add(out, at, i, vol * hp * exp(-i / (n * 0.3)));
    }
  }

  static void _clap(Float32List out, int at, double vol, Random rnd, void Function(Float32List, int, int, double) add) {
    final n = (0.14 * sampleRate).round();
    var lp = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final w = rnd.nextDouble() * 2 - 1;
      lp += 0.35 * (w - lp);
      final bp = w - lp;
      // तीन छोटे झटके + पूँछ
      final burst = (t < 0.01 || (t > 0.012 && t < 0.02) || (t > 0.024 && t < 0.032)) ? 1.0 : exp(-(t - 0.03) * 25);
      add(out, at, i, vol * bp * burst.clamp(0.0, 1.0));
    }
  }

  static void _lead(Float32List out, int at, double f, double len, double vol, void Function(Float32List, int, int, double) add) {
    final n = (len * sampleRate).round();
    var ph = 0.0, lp = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      ph += f * (1 + 0.004 * sin(_tau * 6 * t)) / sampleRate;
      final saw = 2 * (ph - ph.floorToDouble()) - 1;
      lp += 0.2 * (saw - lp);
      final env = min(1.0, i / 80) * min(1.0, (n - i) / 300);
      add(out, at, i, vol * lp * env);
    }
  }

  /// घड़ी की टिक (छोटी, ऊँची, लकड़ी जैसी)
  static void _tick(Float32List out, int at, double vol, double f, void Function(Float32List, int, int, double) add) {
    final n = (0.035 * sampleRate).round();
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      add(out, at, i, vol * sin(_tau * f * t) * exp(-t * 140) * min(1.0, i / 8));
    }
  }

  /// घंटी (FM: 1 : 3.5 अनुपात, धीरे घटती चमक)
  static void _bell(Float32List out, int at, double f, double len, double vol, void Function(Float32List, int, int, double) add) {
    final n = (len * sampleRate).round();
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final idx = 2.2 * exp(-t * 6);
      final v = sin(_tau * f * t + idx * sin(_tau * f * 3.5 * t));
      final env = min(1.0, i / 40) * exp(-t * 5) * min(1.0, (n - i) / 300);
      add(out, at, i, vol * v * env);
    }
  }

  /// "सनसनी": bar भर ऊपर उठता छना हुआ शोर (आख़िर में धीरे बंद — loop का जोड़ साफ़)
  static void _riser(Float32List out, int at, double len, double vol, Random rnd, void Function(Float32List, int, int, double) add) {
    final n = (len * sampleRate).round();
    var lp = 0.0;
    for (var i = 0; i < n; i++) {
      final p = i / n;
      final w = rnd.nextDouble() * 2 - 1;
      lp += (0.02 + 0.3 * p) * (w - lp);
      final env = p * p * min(1.0, (n - i) / (0.06 * sampleRate));
      add(out, at, i, vol * lp * env);
    }
  }
}
