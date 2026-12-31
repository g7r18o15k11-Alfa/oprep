// Start and finish sounds of a run: a beep with 3, 2, 1, the starter's gun, bells at the line (tool/sounds/make.py).

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show rootBundle;

enum RunSound { beep, gun, finish }

abstract class RunSounds {
  const RunSounds();

  /// Loads them, so that the gun is on time.
  Future<void> prepare();
  Future<void> play(RunSound x);
  Future<void> dispose();
}

class SilentRunSounds extends RunSounds {
  const SilentRunSounds();
  @override
  Future<void> prepare() async {}
  @override
  Future<void> play(RunSound x) async {}
  @override
  Future<void> dispose() async {}
}

/// Never throws: a phone that cannot play them still runs the watch.
class AssetRunSounds extends RunSounds {
  AssetRunSounds();
  final _players = <RunSound, AudioPlayer>{};
  Future<void>? _loading;

  @override
  Future<void> prepare() => _loading ??= _load();

  Future<void> _load() async {
    for (final x in RunSound.values) {
      try {
        final data = await rootBundle.load('packages/oprep_physical/assets/sounds/${x.name}.wav');
        final p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.stop);
        // no audio focus of their own: the coach's voice, which starts at the same moment, must not be cut
        await p.setAudioContext(AudioContext(
          android: const AudioContextAndroid(contentType: AndroidContentType.sonification, usageType: AndroidUsageType.media, audioFocus: AndroidAudioFocus.none),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.playback, options: const {AVAudioSessionOptions.mixWithOthers}),
        ));
        await p.setSource(BytesSource(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), mimeType: 'audio/wav'));
        _players[x] = p;
      } catch (_) {}
    }
  }

  @override
  Future<void> play(RunSound x) async {
    try {
      final p = _players[x];
      if (p == null) return;
      await p.stop();
      await p.resume();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    try {
      await _loading;
      for (final p in _players.values) {
        await p.dispose();
      }
    } catch (_) {}
    _players.clear();
  }
}
