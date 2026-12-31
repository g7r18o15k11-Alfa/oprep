// तुरंत जवाब: कंपन + छोटी आवाज़ (REPORT §6.4, निदेशक: "सही पर bump/bass + आवाज़, ग़लत पर नरम")।
//  • कंपन = Flutter का HapticFeedback — VIBRATE अनुमति नहीं चाहिए; लंबा pattern छोटे क्रमों से।
//    फ़ोन में "छूने पर कंपन" बंद हो तो Android ख़ुद बंद रखता है।
//  • आवाज़ = oprep_arcade की वही synthesized आवाज़ें (SfxSynth) जो खेलों में बजती हैं, कोई फ़ाइल नहीं (APK में 0 KB)।
//    पहली बार बजने से पहले पीछे (isolate में) बनती है, फिर याद रहती है।
//  • सेटिंग: "आवाज़" और "कंपन" switch (AppState.soundOn / hapticOn) — ऐप और OP आर्केड दोनों पर (arcadeConfig)।
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeSound, MusicPort, Sfx, SfxSynth, renderSfxWav, sfxAudioContext;

/// ऐप के मौक़े
enum Cue { correct, wrong, combo, coin, win, levelUp }

abstract class CuePlayer {
  Future<void> play(Cue c);
}

class SilentCuePlayer implements CuePlayer {
  const SilentCuePlayer();
  @override
  Future<void> play(Cue c) async {}
}

/// कंपन — टेस्ट में बदला जा सकता है
typedef HapticFn = Future<void> Function();

class Haptics {
  static HapticFn light = HapticFeedback.lightImpact;
  static HapticFn medium = HapticFeedback.mediumImpact;
  static HapticFn heavy = HapticFeedback.heavyImpact;
  static HapticFn click = HapticFeedback.selectionClick;
}

/// असली player: WAV एक बार बनाकर याद, 2 players का छोटा pool; कोई भी गड़बड़ी चुपचाप (आवाज़ सजावट है)।
/// isolate में WAV — top-level, ताकि closure सिर्फ़ [c] पकड़े (देखें [SynthCuePlayer._bytes])
Future<Uint8List> renderCueWav(Cue c) => Isolate.run(() => CueSynth.wav(c));

class SynthCuePlayer implements CuePlayer {
  SynthCuePlayer({this.volume = .9});
  final double volume;
  final Map<Cue, Uint8List> _cache = {};
  final Map<Cue, Future<Uint8List>> _pending = {};
  final List<AudioPlayer> _pool = [];
  int _next = 0;

  final Map<Sfx, Uint8List> _sfxCache = {};
  final Map<Sfx, Future<Uint8List>> _sfxPending = {};

  /// v0.3.9 ROOT-CAUSE FIX: the isolate closure used to sit in this instance method, so it captured `this` — and with it the
  /// AudioPlayer pool (unsendable `Completer`). After the first sound had created a player, every other cue failed to
  /// synthesise and the failed Future stayed cached: "ग़लत पर आवाज़ आती है, सही पर नहीं"। [renderCueWav] captures only [c].
  Future<Uint8List> _bytes(Cue c) {
    final hit = _cache[c];
    if (hit != null) return Future.value(hit);
    return _pending[c] ??= renderCueWav(c).then((b) => _cache[c] = b, onError: (Object e) {
      _pending.remove(c);
      throw e;
    });
  }

  Future<Uint8List> _sfxBytes(Sfx s) {
    final hit = _sfxCache[s];
    if (hit != null) return Future.value(hit);
    return _sfxPending[s] ??= renderSfxWav(s).then((b) => _sfxCache[s] = b, onError: (Object e) {
      _sfxPending.remove(s);
      throw e;
    });
  }

  /// पूल का अगला player; नया हो तो audio focus नहीं माँगता (एक धुन दूसरी को बीच में न काटे, छात्र का गाना न रुके)
  Future<AudioPlayer> _player() async {
    if (_pool.length < 3) {
      final p = AudioPlayer(playerId: 'oprep_cue_${_pool.length}');
      _pool.add(p);
      try {
        await p.setAudioContext(sfxAudioContext);
      } catch (_) {}
      return p;
    }
    return _pool[_next++ % _pool.length];
  }

  /// v0.3.9: कोई भी package-ध्वनि सीधे (लगातार सही की ऊँची होती "डिंग")
  Future<void> playSfx(Sfx s) async {
    try {
      final b = await _sfxBytes(s);
      final p = await _player();
      await p.stop();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setVolume(volume);
      await p.play(BytesSource(b, mimeType: 'audio/wav'));
    } catch (_) {}
  }

  @override
  Future<void> play(Cue c) async {
    try {
      final b = await _bytes(c);
      final p = await _player();
      await p.stop();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setVolume(volume);
      await p.play(BytesSource(b, mimeType: 'audio/wav'));
    } catch (_) {}
  }
}

/// ऐप और OP आर्केड की एक ही आवाज़ें: हर मौक़ा oprep_arcade के `SfxSynth` की उसी आवाज़ से बजता है
/// (सही = गहरी थप, ग़लत = नरम buzz, combo = चढ़ती arpeggio, लेवल-अप = धमाका-sting…) — पूरे ऐप में एक जैसा अहसास।
/// कोई फ़ाइल नहीं; 22.05 kHz mono, code से बनी।
class CueSynth {
  static const rate = SfxSynth.sampleRate;

  /// ऐप का मौक़ा → package की आवाज़
  /// v0.3.4 (निदेशक): सही = छोटी achievement-धुन, ग़लत = नरम "अफ़सोस", combo = बड़ी धुन, जीत/लेवल-अप = fanfare
  static Sfx sfxFor(Cue c) => switch (c) {
        Cue.correct => Sfx.jingle0,
        Cue.wrong => Sfx.afsos,
        Cue.combo => Sfx.jingleBig,
        Cue.coin => Sfx.correct,
        Cue.win => Sfx.fanfare,
        Cue.levelUp => Sfx.fanfare,
      };

  static Uint8List wav(Cue c) => SfxSynth.wav(sfxFor(c));

  static Float32List render(Cue c) => SfxSynth.render(sfxFor(c));
}

/// ऐप-भर का तुरंत जवाब। आवाज़/कंपन की सेटिंग [soundOn]/[hapticOn] से (AppState देता है)।
class CueFeedback {
  CueFeedback({required this.soundOn, required this.hapticOn, CuePlayer? player}) : player = player ?? defaultPlayer();
  final bool Function() soundOn, hapticOn;
  final CuePlayer player;

  /// टेस्ट में चुप (flutter test FLUTTER_TEST सेट करता है)
  static CuePlayer defaultPlayer() => Platform.environment.containsKey('FLUTTER_TEST') ? const SilentCuePlayer() : SynthCuePlayer();

  void _snd(Cue c) {
    if (soundOn() && !PhoneSound.silent) unawaited(player.play(c));
  }

  Future<void> _seq(List<(HapticFn, int)> steps) async {
    if (!hapticOn()) return;
    for (final (f, wait) in steps) {
      if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
      await f();
    }
  }

  /// सही: चमकीली "डिंग" — [streak] (लगातार कितना सही) के साथ हर बार एक सुर ऊँची (+7 तक) + medium थप
  void correct({int streak = 1}) {
    final p = player;
    if (p is SynthCuePlayer) {
      if (soundOn() && !PhoneSound.silent) unawaited(p.playSfx(Sfx.values[Sfx.ding0.index + (streak - 1).clamp(0, 7)]));
    } else {
      _snd(Cue.correct);
    }
    unawaited(_seq([(Haptics.medium, 0)]));
  }

  /// ग़लत: सबसे नरम कंपन (दो हल्के click = छोटी buzz) + धीमी गूँज
  void wrong() {
    _snd(Cue.wrong);
    unawaited(_seq([(Haptics.click, 0), (Haptics.click, 70)]));
  }

  /// combo ×2/×3: medium + ऊपर चढ़ती धुन
  void combo() {
    _snd(Cue.combo);
    unawaited(_seq([(Haptics.medium, 0), (Haptics.light, 90)]));
  }

  void coin() {
    _snd(Cue.coin);
    unawaited(_seq([(Haptics.click, 0)]));
  }

  /// टॉपिक/set पूरा: medium, 90 ms बाद light
  void complete() {
    _snd(Cue.win);
    unawaited(_seq([(Haptics.medium, 0), (Haptics.light, 90)]));
  }

  void levelUp() {
    _snd(Cue.levelUp);
    unawaited(_seq([(Haptics.heavy, 0), (Haptics.light, 120), (Haptics.light, 120)]));
  }
}

/// लगातार सही (combo) — सिर्फ़ अभ्यास में। तय क़दम 3 / 5 / 10 / हर 5 (CoinRules.comboBonus)।
class ComboCounter {
  int streak = 0;
  int best = 0;

  /// इस attempt में जुड़े बोनस सिक्के (जमा पर बोनस खाते में)
  int bonus = 0;

  /// उत्तर दर्ज करें। लौटाता है: इस उत्तर पर पड़ाव का बोनस (0 = पड़ाव नहीं)। ग़लत = लड़ी 0, कुछ कटता नहीं।
  int hit(bool correct, {int Function(int streak)? bonusFor}) {
    if (!correct) {
      streak = 0;
      return 0;
    }
    streak++;
    if (streak > best) best = streak;
    final b = (bonusFor ?? (_) => 0)(streak);
    bonus += b;
    return b;
  }

  /// पड़ाव का स्तर (असर बढ़ता जाए): 0 कोई नहीं · 1 (3) · 2 (5) · 3 (10+)
  int get tier => streak >= 10 ? 3 : (streak >= 5 ? 2 : (streak >= 3 ? 1 : 0));
}


/// v0.3.4: फ़ोन silent/vibrate पर हो तो ऐप की धुनें भी चुप (native "oprep/music".silent; ऐप खुलने/लौटने और हर खेल से
/// पहले ताज़ा)। टेस्ट में false।
class PhoneSound {
  static bool silent = false;
  static const _ch = MethodChannel('oprep/music');

  /// फ़ोन की घंटी/कॉल शुरू या ख़त्म (MainActivity.kt)
  static void watchCalls(void Function(bool on) f) => _ch.setMethodCallHandler((c) async {
        if (c.method == 'call') f(c.arguments == true);
      });

  static Future<void> refresh() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      silent = await _ch.invokeMethod<bool>('silent') ?? false;
    } catch (_) {}
  }
}

/// खेल की आवाज़ें: फ़ोन silent हो तो चुप
class GatedArcadeSound implements ArcadeSound {
  GatedArcadeSound(this.inner);
  final ArcadeSound inner;
  @override
  Future<void> play(Sfx s) async {
    if (!PhoneSound.silent) await inner.play(s);
  }

  @override
  Future<void> dispose() => inner.dispose();
}

/// v0.3.4 खेल-संगीत का native player (MusicTrack.kt)। गड़बड़ी खेल नहीं रोकती, पर छिपती भी नहीं: 'error' → बटन बंद दिखे ([MusicState])।
class ChannelMusicPort implements MusicPort {
  static const _ch = MethodChannel('oprep/music');
  Future<T?> _call<T>(String m, [Object? a]) async {
    try {
      return await _ch.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> has(String id) async => await _call<bool>('has', {'id': id}) ?? false;
  @override
  Future<void> load(String id, List<Uint8List> layers) => _call<bool>('load', {'id': id, 'layers': layers});
  @override
  Future<String> play(String id, List<double> gains, double volume, {bool force = false}) async => await _call<String>('play', {'id': id, 'gains': gains, 'volume': volume, 'force': force}) ?? 'error';
  @override
  Future<void> gains(List<double> g) => _call<bool>('gains', {'gains': g});
  @override
  Future<void> duck(int ms) => _call<bool>('duck', {'ms': ms});
  @override
  Future<void> pause() => _call<bool>('pause');
  @override
  Future<void> resume() => _call<bool>('resume');
  @override
  Future<void> stop() => _call<bool>('stop');
}
