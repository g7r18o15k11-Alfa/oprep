import 'dart:isolate';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'nature_synth.dart';

/// ब्रेक ज़ोन की आवाज़ बजाने वाला। Tests में नक़ली (fake) player दिया जा सकता है।
abstract class NatureSoundPlayer {
  /// [sound] को loop में [volume] (0..1) पर बजाएँ। पहले से कुछ बज रहा हो तो बदल दें।
  Future<void> play(NatureSound sound, double volume);
  Future<void> setVolume(double volume);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> dispose();
}

/// असली player: [NatureSynth] से WAV bytes बनाकर `audioplayers` से loop करता है।
/// कोई फ़ाइल नहीं लिखी जाती, कोई asset नहीं।
class SynthNatureSoundPlayer implements NatureSoundPlayer {
  SynthNatureSoundPlayer();

  AudioPlayer? _player;
  final Map<NatureSound, Uint8List> _cache = {};
  int _token = 0;
  bool _disposed = false;

  AudioPlayer get _p => _player ??= AudioPlayer(playerId: 'oprep_breakzone');

  Future<Uint8List> _bytes(NatureSound s) async {
    final hit = _cache[s];
    if (hit != null) return hit;
    // ~8 सेकंड का शोर बनाना UI-thread पर झटका दे सकता है, इसलिए अलग isolate में।
    final bytes = await Isolate.run(() => NatureSynth.wav(s));
    return _cache[s] = bytes;
  }

  @override
  Future<void> play(NatureSound sound, double volume) async {
    if (_disposed) return;
    final my = ++_token;
    final bytes = await _bytes(sound);
    if (_disposed || my != _token) return; // बीच में कुछ और चुन लिया गया
    final p = _p;
    await p.stop();
    await p.setReleaseMode(ReleaseMode.loop);
    await p.setVolume(volume.clamp(0.0, 1.0));
    await p.play(BytesSource(bytes, mimeType: 'audio/wav'));
  }

  @override
  Future<void> setVolume(double volume) async {
    if (_disposed || _player == null) return;
    await _p.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Future<void> pause() async {
    if (_disposed || _player == null) return;
    await _p.pause();
  }

  @override
  Future<void> resume() async {
    if (_disposed || _player == null) return;
    await _p.resume();
  }

  @override
  Future<void> stop() async {
    _token++;
    if (_player == null) return;
    await _player!.stop();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _token++;
    final p = _player;
    _player = null;
    if (p != null) {
      await p.stop();
      await p.dispose();
    }
  }
}
