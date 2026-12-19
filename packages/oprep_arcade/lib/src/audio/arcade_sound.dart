import 'dart:isolate';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'sfx_synth.dart';

/// Plays arcade sounds. Inject [SilentArcadeSound] (or your own fake) in tests.
abstract class ArcadeSound {
  Future<void> play(Sfx s);
  Future<void> dispose();
}

/// v0.3.9 ROOT-CAUSE FIX (निदेशक: "सही उत्तर पर आवाज़ नहीं"): the WAV is synthesised in a background isolate. Before, the
/// isolate closure was written inside an instance method, so the Dart VM captured `this` (the player pool) into the message.
/// Once the pool held an [AudioPlayer] (it has a `Completer` — unsendable), every not-yet-cached sound failed with
/// "Illegal argument in isolate message" and the failed Future stayed cached → that sound was silent for the whole app run.
/// Whichever sound was synthesised first (often अफ़सोस) worked; the right-answer jingles (one per streak tier) never did.
/// A top-level function captures only [s].
Future<Uint8List> renderSfxWav(Sfx s) => Isolate.run(() => SfxSynth.wav(s));

/// v0.3.9: short effects must never take Android audio focus. With the default (AUDIOFOCUS_GAIN) every new effect made the
/// previous one lose focus, and audioplayers then *pauses* it — a ding followed by a clap/coin was cut off mid-way — and the
/// student's own music app was stopped. Effects simply mix.
final AudioContext sfxAudioContext = AudioContext(android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none));

/// No sound at all (tests, or when the host wants silence).
class SilentArcadeSound implements ArcadeSound {
  const SilentArcadeSound();
  @override
  Future<void> play(Sfx s) async {}
  @override
  Future<void> dispose() async {}
}

/// Real player: synthesizes WAV bytes once (in a background isolate) and plays them from
/// memory with a small pool of `audioplayers` players. No files, no permissions.
class SynthArcadeSound implements ArcadeSound {
  SynthArcadeSound({this.poolSize = 4, this.volume = 0.9});

  final int poolSize;
  final double volume;
  final Map<Sfx, Uint8List> _cache = {};
  final Map<Sfx, Future<Uint8List>> _pending = {};
  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool _disposed = false;

  Future<Uint8List> _bytes(Sfx s) {
    final hit = _cache[s];
    if (hit != null) return Future.value(hit);
    return _pending[s] ??= renderSfxWav(s).then((b) {
      _cache[s] = b;
      return b;
    }, onError: (Object e) {
      _pending.remove(s); // a failure is never cached: the next play tries again
      throw e;
    });
  }

  /// Generates all sounds ahead of time (optional; call when a game opens).
  Future<void> warmUp() async {
    for (final s in Sfx.values) {
      await _bytes(s);
    }
  }

  Future<AudioPlayer> _player() async {
    if (_pool.length < poolSize) {
      final p = AudioPlayer(playerId: 'oprep_arcade_${_pool.length}');
      _pool.add(p);
      try {
        await p.setAudioContext(sfxAudioContext);
      } catch (_) {}
      return p;
    }
    return _pool[_next++ % _pool.length];
  }

  @override
  Future<void> play(Sfx s) async {
    if (_disposed) return;
    try {
      final b = await _bytes(s);
      if (_disposed) return;
      final p = await _player();
      await p.stop();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setVolume(volume);
      await p.play(BytesSource(b, mimeType: 'audio/wav'));
    } catch (_) {
      // Sound is decoration: never let it break a game (e.g. very old devices).
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final p in _pool) {
      await p.stop();
      await p.dispose();
    }
    _pool.clear();
  }
}
