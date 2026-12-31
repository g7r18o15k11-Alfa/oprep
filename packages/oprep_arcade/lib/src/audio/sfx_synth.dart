import 'dart:math';
import 'dart:typed_data';

/// Arcade sound effects. Every one is synthesized in code — no audio files anywhere.
enum Sfx {
  tap,
  correct,
  wrong,
  jump,
  stumble,
  beam,
  monsterHit,
  poof,
  clap,
  win,
  tick,

  /// Deep "thump" for a right answer; thump1…thump4 rise in pitch with the streak.
  thump0,
  thump1,
  thump2,
  thump3,
  thump4,

  /// Soft low buzz for a wrong answer.
  buzz,

  /// Rising arpeggio for a streak milestone.
  arp,

  /// Short celebratory music sting ("धमाका").
  sting,

  /// Match pair snapping into place.
  snap,

  /// Power orb whoosh.
  orb,

  /// Rocket boost.
  boost,

  /// v0.3.4 "सही" achievement jingle (≈0.7 s): kick + bright rising notes; jingle1…4 rise with the streak tier.
  jingle0,
  jingle1,
  jingle2,
  jingle3,
  jingle4,

  /// v0.3.4 bigger fanfare for a combo milestone (≈1 s).
  jingleBig,

  /// v0.3.4 "अफ़सोस" for a wrong answer (≈0.7 s): soft, sympathetic, descending — never mocking.
  afsos,

  /// v0.3.4 win / level-up celebration (≈1.6 s).
  fanfare,

  /// v0.3.9 (निदेशक: "सही पर आवाज़ ही नहीं आती") bright, clearly audible "डिंग" for a right answer (≈0.45 s, all energy
  /// in the 1–4 kHz band phone speakers play loudly). ding0…ding7 = +0…+7 semitones: one step up per answer in a row.
  ding0,
  ding1,
  ding2,
  ding3,
  ding4,
  ding5,
  ding6,
  ding7,
}

/// v0.3.9 right-answer ding for the [streak]-th answer in a row: 1 → base pitch, +1 semitone each, capped at +7.
Sfx dingFor(int streak) => Sfx.values[Sfx.ding0.index + (streak - 1).clamp(0, 7)];

/// v0.3.4 correct-answer jingle for an effect tier 0..4.
Sfx jingleFor(int tier) => Sfx.values[Sfx.jingle0.index + tier.clamp(0, 4)];

/// Correct-answer thump for an effect tier 0..4.
Sfx thumpFor(int tier) => Sfx.values[Sfx.thump0.index + tier.clamp(0, 4)];

/// Pure-Dart synthesizer: returns mono samples in −1..1, or a ready WAV.
class SfxSynth {
  SfxSynth._();

  static const int sampleRate = 22050;
  static const _tau = 2 * pi;

  static Uint8List wav(Sfx s, {int seed = 3}) => encodeWav(render(s, seed: seed), sampleRate);

  static Float32List render(Sfx s, {int seed = 3}) {
    final out = switch (s) {
      Sfx.tap => _tones([(880, 0.05)], vol: 0.25),
      Sfx.correct => _tones([(660, 0.09), (990, 0.16)], vol: 0.35),
      Sfx.wrong => _tones([(330, 0.12), (247, 0.2)], vol: 0.3, square: 0.15),
      Sfx.jump => _sweep(320, 920, 0.22, vol: 0.32),
      Sfx.stumble => _thud(seed),
      Sfx.beam => _beam(seed),
      Sfx.monsterHit => _whoosh(seed),
      Sfx.poof => _poof(seed),
      Sfx.clap => applause(seed: seed),
      Sfx.win => _tones([(523, 0.1), (659, 0.1), (784, 0.1), (1047, 0.28)], vol: 0.35),
      Sfx.tick => _tones([(1200, 0.02)], vol: 0.18),
      Sfx.thump0 => _thumpRich(0),
      Sfx.thump1 => _thumpRich(1),
      Sfx.thump2 => _thumpRich(2),
      Sfx.thump3 => _thumpRich(3),
      Sfx.thump4 => _thumpRich(4),
      Sfx.buzz => _buzz(),
      Sfx.arp => _arp([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.07, vol: 0.28),
      Sfx.sting => _sting(),
      Sfx.snap => _snap(seed),
      Sfx.orb => _sweep(380, 1500, 0.2, vol: 0.22),
      Sfx.boost => _boost(seed),
      Sfx.jingle0 => _jingle(0),
      Sfx.jingle1 => _jingle(1),
      Sfx.jingle2 => _jingle(2),
      Sfx.jingle3 => _jingle(3),
      Sfx.jingle4 => _jingle(4),
      Sfx.jingleBig => _jingleBig(),
      Sfx.afsos => _afsos(),
      Sfx.fanfare => _fanfare(),
      Sfx.ding0 || Sfx.ding1 || Sfx.ding2 || Sfx.ding3 || Sfx.ding4 || Sfx.ding5 || Sfx.ding6 || Sfx.ding7 => _ding(s.index - Sfx.ding0.index),
    };
    _fadeEdges(out);
    return out;
  }

  /// Synthesized applause: ~10 "clappers", each a train of short band-limited noise bursts
  /// at their own rate with random jitter, under a swell-and-fade envelope.
  static Float32List applause({int seed = 3, double seconds = 1.8}) {
    final n = (seconds * sampleRate).round();
    final out = Float32List(n);
    final rnd = Random(seed);
    const clappers = 10;
    for (var c = 0; c < clappers; c++) {
      final rate = 3.6 + rnd.nextDouble() * 2.6; // claps per second
      var t = rnd.nextDouble() * 0.25;
      final tone = 0.25 + rnd.nextDouble() * 0.5; // each clapper sounds a bit different
      while (t < seconds - 0.05) {
        final start = (t * sampleRate).round();
        final len = (0.012 + rnd.nextDouble() * 0.014) * sampleRate;
        final amp = (0.35 + rnd.nextDouble() * 0.65) * _swell(t / seconds);
        var lp = 0.0, prev = 0.0;
        for (var j = 0; j < len && start + j < n; j++) {
          final w = rnd.nextDouble() * 2 - 1;
          // crude band-pass: one-pole low-pass, then difference (high-pass)
          lp += tone * (w - lp);
          final bp = lp - prev;
          prev = lp;
          final env = exp(-j / (len * 0.28));
          out[start + j] += amp * env * (bp * 2.2 + lp * 0.5);
        }
        t += 1 / rate + (rnd.nextDouble() - 0.5) * 0.09;
      }
    }
    _normalize(out, 0.75);
    return out;
  }

  static double _swell(double x) => x < 0.15 ? x / 0.15 : (x > 0.6 ? max(0, 1 - (x - 0.6) / 0.4) : 1.0);

  static Float32List _tones(List<(double, double)> notes, {double vol = 0.3, double square = 0}) {
    final total = notes.fold<double>(0, (a, b) => a + b.$2);
    final out = Float32List((total * sampleRate).round() + 1);
    var off = 0;
    for (final (f, d) in notes) {
      final len = (d * sampleRate).round();
      for (var i = 0; i < len && off + i < out.length; i++) {
        final t = i / sampleRate;
        final env = min(1.0, i / 120) * exp(-3.2 * i / len);
        final s = sin(_tau * f * t);
        final sq = s >= 0 ? 1.0 : -1.0;
        out[off + i] += vol * env * (s * (1 - square) + sq * square) + vol * 0.25 * env * sin(_tau * f * 2 * t);
      }
      off += len;
    }
    return out;
  }

  static Float32List _sweep(double f0, double f1, double d, {double vol = 0.3}) {
    final n = (d * sampleRate).round();
    final out = Float32List(n);
    var ph = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      final f = f0 + (f1 - f0) * x * x;
      ph += _tau * f / sampleRate;
      out[i] = vol * sin(ph) * (1 - x) * min(1.0, i / 80);
    }
    return out;
  }

  static Float32List _thud(int seed) {
    final rnd = Random(seed);
    final n = (0.25 * sampleRate).round();
    final out = Float32List(n);
    var ph = 0.0, lp = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      ph += _tau * (120 - 60 * x) / sampleRate;
      lp += 0.08 * ((rnd.nextDouble() * 2 - 1) - lp);
      out[i] = (0.5 * sin(ph) + 0.5 * lp) * exp(-6 * x);
    }
    return out;
  }

  static Float32List _beam(int seed) {
    final n = (0.45 * sampleRate).round();
    final out = Float32List(n);
    var ph = 0.0, ph2 = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      final f = 500 + 1300 * x;
      ph += _tau * f / sampleRate;
      ph2 += _tau * (f * 1.5) / sampleRate;
      final wobble = 1 + 0.3 * sin(_tau * 18 * i / sampleRate);
      out[i] = 0.22 * (sin(ph) + 0.5 * sin(ph2)) * wobble * min(1.0, i / 200) * (1 - x * 0.7);
    }
    return out;
  }

  static Float32List _whoosh(int seed) {
    final rnd = Random(seed + 5);
    final n = (0.35 * sampleRate).round();
    final out = Float32List(n);
    var lp = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      final cut = 0.02 + 0.25 * sin(pi * x);
      lp += cut * ((rnd.nextDouble() * 2 - 1) - lp);
      out[i] = 0.9 * lp * sin(pi * x);
    }
    return out;
  }

  static Float32List _poof(int seed) {
    final rnd = Random(seed + 9);
    final n = (0.6 * sampleRate).round();
    final out = Float32List(n);
    var lp = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      lp += 0.12 * ((rnd.nextDouble() * 2 - 1) - lp);
      out[i] = 0.6 * lp * exp(-7 * x);
    }
    // sparkle: a few high twinkles
    for (var k = 0; k < 6; k++) {
      final start = (0.08 + k * 0.07) * sampleRate;
      final f = 1600 + rnd.nextDouble() * 1400;
      final len = 0.07 * sampleRate;
      for (var j = 0; j < len; j++) {
        final i = (start + j).round();
        if (i >= n) break;
        out[i] += 0.12 * sin(_tau * f * j / sampleRate) * exp(-5 * j / len);
      }
    }
    return out;
  }

  /// Deep, satisfying thump: a pitch-dropping sine "kick" + a soft click, then a bright
  /// bell partial whose pitch rises with [tier] (so streaks sound more and more exciting).
  static Float32List _thumpRich(int tier) {
    final n = (0.32 * sampleRate).round();
    final out = Float32List(n);
    var ph = 0.0, ph2 = 0.0;
    final bell = 660.0 * pow(2, tier * 2 / 12);
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final f = 55 + 120 * exp(-t * 28);
      ph += _tau * f / sampleRate;
      final kick = sin(ph) * exp(-t * 11);
      final click = i < 90 ? (1 - i / 90) * 0.35 * sin(_tau * 2400 * t) : 0.0;
      ph2 += _tau * bell / sampleRate;
      final ring = t > 0.02 ? 0.22 * sin(ph2) * exp(-(t - 0.02) * 9) + 0.08 * sin(2 * ph2) * exp(-(t - 0.02) * 14) : 0.0;
      out[i] = 0.62 * kick + click + ring;
    }
    _normalize(out, 0.8);
    return out;
  }

  /// Soft low buzz: two detuned low square-ish tones under a gentle envelope.
  static Float32List _buzz() {
    final n = (0.3 * sampleRate).round();
    final out = Float32List(n);
    var a = 0.0, b = 0.0, lp = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      a += _tau * 110 / sampleRate;
      b += _tau * 116.5 / sampleRate;
      final raw = (sin(a) > 0 ? 1.0 : -1.0) * 0.5 + (sin(b) > 0 ? 1.0 : -1.0) * 0.5;
      lp += 0.08 * (raw - lp);
      final env = min(1.0, i / 300) * (1 - x) * (1 - x);
      out[i] = 0.35 * lp * env;
    }
    return out;
  }

  static Float32List _arp(List<double> notes, double step, {double vol = 0.3}) {
    final n = ((notes.length * step + 0.25) * sampleRate).round();
    final out = Float32List(n);
    for (var k = 0; k < notes.length; k++) {
      final start = (k * step * sampleRate).round();
      final len = ((0.25 + (k == notes.length - 1 ? 0.15 : 0)) * sampleRate).round();
      for (var j = 0; j < len && start + j < n; j++) {
        final t = j / sampleRate;
        final env = min(1.0, j / 60) * exp(-t * 7);
        out[start + j] += vol * env * (sin(_tau * notes[k] * t) + 0.3 * sin(_tau * notes[k] * 2 * t));
      }
    }
    _normalize(out, 0.7);
    return out;
  }

  /// "धमाका" sting: a quick major chord stab with a rising top note, over a soft kick.
  static Float32List _sting() {
    final n = (0.55 * sampleRate).round();
    final out = Float32List(n);
    const chord = [392.0, 493.88, 587.33];
    var ph = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      ph += _tau * (60 + 100 * exp(-t * 30)) / sampleRate;
      var v = 0.5 * sin(ph) * exp(-t * 14);
      final env = min(1.0, i / 80) * exp(-t * 4.5);
      for (final f in chord) {
        v += 0.16 * env * sin(_tau * f * t);
      }
      final top = t < 0.12 ? 783.99 : 1046.5;
      v += 0.14 * env * sin(_tau * top * t);
      out[i] = v;
    }
    _normalize(out, 0.75);
    return out;
  }

  static Float32List _snap(int seed) {
    final rnd = Random(seed + 21);
    final n = (0.09 * sampleRate).round();
    final out = Float32List(n);
    var prev = 0.0;
    for (var i = 0; i < n; i++) {
      final w = rnd.nextDouble() * 2 - 1;
      final hp = w - prev;
      prev = w;
      out[i] = (0.5 * hp + 0.4 * sin(_tau * 1800 * i / sampleRate)) * exp(-i / (n * 0.15));
    }
    _normalize(out, 0.6);
    return out;
  }

  static Float32List _boost(int seed) {
    final rnd = Random(seed + 33);
    final n = (0.4 * sampleRate).round();
    final out = Float32List(n);
    var lp = 0.0, ph = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      lp += (0.05 + 0.3 * x) * ((rnd.nextDouble() * 2 - 1) - lp);
      ph += _tau * (200 + 600 * x) / sampleRate;
      out[i] = (0.6 * lp + 0.2 * sin(ph)) * sin(pi * x);
    }
    _normalize(out, 0.6);
    return out;
  }

  // ------------------------------------------------------------------ v0.3.4 जिंगल (सब मौलिक, code से)

  /// Bell-ish voice: sine + soft 2nd/3rd partials, quick attack, exponential decay.
  static void _bell(Float32List out, int start, double f, double len, double vol, {double decay = 6}) {
    final n = (len * sampleRate).round();
    for (var j = 0; j < n && start + j < out.length; j++) {
      final t = j / sampleRate;
      final env = min(1.0, j / 40) * exp(-t * decay);
      out[start + j] += vol * env * (sin(_tau * f * t) + 0.35 * sin(_tau * 2 * f * t) * exp(-t * 4) + 0.12 * sin(_tau * 3 * f * t) * exp(-t * 9));
    }
  }

  static void _kick(Float32List out, int start, double vol) {
    final n = (0.22 * sampleRate).round();
    var ph = 0.0;
    for (var j = 0; j < n && start + j < out.length; j++) {
      final t = j / sampleRate;
      ph += _tau * (50 + 110 * exp(-t * 30)) / sampleRate;
      out[start + j] += vol * sin(ph) * exp(-t * 14);
    }
  }

  static double _semi(double f, num st) => f * pow(2, st / 12);

  /// "सही": soft kick, then root–3rd–5th–octave rising in 55 ms steps; the whole thing is transposed
  /// up 2 semitones per streak tier (dopamine: the more in a row, the brighter it rings).
  static Float32List _jingle(int tier) {
    final out = Float32List((0.72 * sampleRate).round());
    final root = _semi(523.25, tier * 2); // C5 +2 st per tier
    _kick(out, 0, 0.45);
    const steps = [0, 4, 7, 12];
    for (var k = 0; k < steps.length; k++) {
      _bell(out, (0.02 * sampleRate + k * 0.055 * sampleRate).round(), _semi(root, steps[k]), k == 3 ? 0.62 : 0.3, k == 3 ? 0.30 : 0.22, decay: k == 3 ? 5 : 9);
    }
    // sparkle on top of the last note
    _bell(out, (0.2 * sampleRate).round(), _semi(root, 24), 0.4, 0.06, decay: 8);
    _normalize(out, 0.72);
    return out;
  }

  /// combo/पड़ाव: a quick 6-note run up to a held major chord.
  static Float32List _jingleBig() {
    final out = Float32List((1.05 * sampleRate).round());
    const root = 587.33; // D5
    _kick(out, 0, 0.5);
    const run = [0, 2, 4, 7, 9, 12];
    for (var k = 0; k < run.length; k++) {
      _bell(out, (k * 0.045 * sampleRate).round(), _semi(root, run[k]), 0.25, 0.2, decay: 10);
    }
    final at = (0.29 * sampleRate).round();
    _kick(out, at, 0.4);
    for (final st in const [0, 4, 7, 12]) {
      _bell(out, at, _semi(root, st), 0.75, 0.16, decay: 3.6);
    }
    _bell(out, at, _semi(root, 19), 0.6, 0.05, decay: 5);
    _normalize(out, 0.78);
    return out;
  }

  /// "अफ़सोस": three soft notes falling a minor third, then a semitone (G4 → E4 → D#4-ish),
  /// rounded sine with slow vibrato and a gentle low-pass — sympathetic, not a mocking buzzer.
  static Float32List _afsos() {
    final out = Float32List((0.74 * sampleRate).round());
    const notes = [(392.0, 0.0, 0.2), (329.63, 0.18, 0.22), (311.13, 0.36, 0.38)];
    for (final (f, at, len) in notes) {
      final start = (at * sampleRate).round();
      final n = (len * sampleRate).round();
      var ph = 0.0, lp = 0.0;
      for (var j = 0; j < n && start + j < out.length; j++) {
        final t = j / sampleRate;
        final vib = 1 + 0.006 * sin(_tau * 5.5 * t);
        ph += _tau * f * vib / sampleRate;
        final raw = sin(ph) + 0.25 * sin(2 * ph);
        lp += 0.25 * (raw - lp);
        final env = min(1.0, j / 220) * (t < len * 0.6 ? 1.0 : exp(-(t - len * 0.6) * 9));
        out[start + j] += 0.3 * lp * env;
      }
    }
    _normalize(out, 0.42);
    return out;
  }

  /// जीत/लेवल-अप: brassy (filtered saw) I–IV–V–I hits over timpani-like kicks, then a sparkle.
  static Float32List _fanfare() {
    final out = Float32List((1.65 * sampleRate).round());
    const root = 392.0; // G4
    const chords = [
      (0.0, [0, 4, 7]),
      (0.22, [5, 9, 12]),
      (0.44, [7, 11, 14]),
      (0.7, [12, 16, 19, 24]),
    ];
    for (final (at, notes) in chords) {
      final start = (at * sampleRate).round();
      final last = at == 0.7;
      final len = last ? 0.95 : 0.24;
      _kick(out, start, last ? 0.55 : 0.4);
      for (final st in notes) {
        final f = _semi(root, st);
        final n = (len * sampleRate).round();
        var ph = 0.0, lp = 0.0;
        for (var j = 0; j < n && start + j < out.length; j++) {
          final t = j / sampleRate;
          ph += f / sampleRate;
          final saw = 2 * (ph - ph.floorToDouble()) - 1;
          final cut = 0.08 + 0.25 * exp(-t * 6);
          lp += cut * (saw - lp);
          final env = min(1.0, j / 120) * (last ? exp(-t * 2.2) : exp(-t * 7));
          out[start + j] += 0.12 * lp * env;
        }
      }
    }
    for (var k = 0; k < 5; k++) {
      _bell(out, ((0.8 + k * 0.06) * sampleRate).round(), _semi(root, 24 + const [0, 4, 7, 12, 16][k]), 0.35, 0.05, decay: 8);
    }
    _normalize(out, 0.8);
    return out;
  }

  /// "डिंग": two bright bell strikes a fifth apart (C6 → G6, +[semi] semitones), inharmonic shimmer partial, fast attack.
  /// No sub-bass (phone speakers drop it — the old jingle's kick wasted headroom), normalised loud (0.88 ≈ −1.1 dBFS).
  static Float32List _ding(int semi) {
    final out = Float32List((0.48 * sampleRate).round());
    final f = _semi(1046.5, semi);
    void strike(int start, double fr, double vol, double decay) {
      for (var j = 0; start + j < out.length; j++) {
        final t = j / sampleRate;
        final env = min(1.0, j / 18) * exp(-t * decay);
        if (env < 0.0005 && j > 200) break;
        out[start + j] += vol * env * (sin(_tau * fr * t) + 0.45 * sin(_tau * 2 * fr * t) * exp(-t * 7) + 0.22 * sin(_tau * 2.76 * fr * t) * exp(-t * 12));
      }
    }

    strike(0, f, 0.55, 9);
    strike((0.075 * sampleRate).round(), _semi(f, 7), 0.6, 6.5);
    _normalize(out, 0.88);
    return out;
  }

  static void _fadeEdges(Float32List s) {
    const f = 64;
    for (var i = 0; i < f && i < s.length; i++) {
      s[i] *= i / f;
      s[s.length - 1 - i] *= i / f;
    }
  }

  static void _normalize(Float32List s, double peak) {
    var m = 0.0;
    for (final v in s) {
      m = max(m, v.abs());
    }
    if (m == 0) return;
    final k = peak / m;
    for (var i = 0; i < s.length; i++) {
      s[i] *= k;
    }
  }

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
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, 1, Endian.little);
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    str(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      b.setInt16(44 + i * 2, (samples[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    }
    return b.buffer.asUint8List();
  }
}
