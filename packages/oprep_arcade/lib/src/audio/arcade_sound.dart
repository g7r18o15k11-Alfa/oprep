import 'dart:isolate';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'sfx_synth.dart';

/// Plays arcade sounds. Inject [SilentArcadeSound] (or your own fake) in tests.
abstract class ArcadeSound {
  Future<void> play(Sfx s);
  Future<void> dispose();
}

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
  SynthArcadeSound({this.poolSize = 3, this.volume = 0.8});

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
    return _pending[s] ??= Isolate.run(() => SfxSynth.wav(s)).then((b) {
      _cache[s] = b;
      return b;
    });
  }

  /// Generates all sounds ahead of time (optional; call when a game opens).
  Future<void> warmUp() async {
    for (final s in Sfx.values) {
      await _bytes(s);
    }
  }

  AudioPlayer _player() {
    if (_pool.length < poolSize) {
      final p = AudioPlayer(playerId: 'oprep_arcade_${_pool.length}');
      _pool.add(p);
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
      final p = _player();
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
