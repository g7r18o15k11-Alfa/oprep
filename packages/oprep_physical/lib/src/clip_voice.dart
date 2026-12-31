// The coach's recorded voice. Whatever it cannot play is read by the phone's own voice, as before.

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle;

import 'coach_clips.dart';
import 'services.dart';

/// Plays one WAV file from memory. [play] returns when it has started and throws if it cannot.
abstract class ClipPlayer {
  Future<void> play(Uint8List wav);

  /// Also frees the player; the next [play] makes a new one.
  Future<void> stop();
}

class AudioClipPlayer implements ClipPlayer {
  AudioPlayer? _p;

  @override
  Future<void> play(Uint8List wav) async {
    final p = _p ??= AudioPlayer();
    await p.stop();
    await p.setReleaseMode(ReleaseMode.stop);
    // music of another app gets quieter while the coach speaks, it does not stop
    await p.setAudioContext(AudioContext(
      android: const AudioContextAndroid(contentType: AndroidContentType.speech, usageType: AndroidUsageType.media, audioFocus: AndroidAudioFocus.gainTransientMayDuck),
      iOS: AudioContextIOS(category: AVAudioSessionCategory.playback, options: const {AVAudioSessionOptions.duckOthers}),
    ));
    await p.play(BytesSource(wav, mimeType: 'audio/wav'), volume: 1);
  }

  @override
  Future<void> stop() async {
    final p = _p;
    _p = null;
    await p?.dispose();
  }
}

/// Joins the recorded clips of a line into one sound. The runner's name is said before it by the phone's own voice
/// (the name is in no clip and leaves the phone nowhere). The phone's voice reads the whole line when a clip of it is
/// missing, in English, with [recorded] false, and after a failed playback.
class ClipRunVoice implements TimedRunVoice {
  ClipRunVoice({RunVoice? tts, ClipPlayer? player, this._bundle, this.recorded = true})
      : _tts = tts ?? TtsRunVoice(),
        _player = player ?? AudioClipPlayer();

  final bool recorded;
  final RunVoice _tts;
  final ClipPlayer _player;
  final AssetBundle? _bundle;

  CoachClips? _clips;

  /// The phone can say a Hindi name.
  bool _names = false;
  bool _ttsSpoke = false, _played = false;
  int _turn = 0;

  @override
  Future<String> init(String lang) async {
    _clips = null;
    CoachClips? clips;
    if (recorded && lang == 'hi') {
      try {
        clips = await CoachClips.load(lang, bundle: _bundle);
      } catch (_) {}
    }
    if (clips == null) return _tts.init(lang);
    String? phone;
    try {
      // a phone without a working speech engine may never answer; the clips do not need one
      phone = await _tts.init(lang).timeout(const Duration(seconds: 2));
    } catch (_) {}
    _names = phone == 'hi';
    // no Hindi voice for the lines that are not recorded yet: all in English, as before
    if (!_names && clips.missing > 0) return phone ?? lang;
    _clips = clips;
    return lang;
  }

  @override
  int? lineMs(String text) {
    final clips = _clips, line = clips?.lineOf(text);
    return line == null ? null : clips!.lineMs(line, named: _names);
  }

  @override
  Future<void> speak(String text) async {
    final turn = ++_turn, clips = _clips, line = clips?.lineOf(text);
    if (line != null) {
      try {
        if (_ttsSpoke) await _tts.stop(); // the finish line cuts in
        _ttsSpoke = false;
        if (_played) await _player.stop();
        final wav = clips!.wavOf(line);
        wav.ignore(); // its error is met below
        if (line.name case final name? when _names && turn == _turn) {
          _ttsSpoke = true;
          final tts = _tts;
          await (tts is TtsRunVoice ? tts.speakAndWait('$name,') : tts.speak('$name,'));
        }
        final sound = await wav;
        if (turn != _turn) return;
        _played = true;
        return await _player.play(sound).timeout(const Duration(seconds: 3));
      } catch (e) {
        debugPrint('coach clips: $e');
        _clips = null; // the rest of this run with the phone's voice, so that the coach's timing is right
        if (turn != _turn) return;
      }
    }
    if (_played) await _player.stop().catchError((_) {});
    _played = false;
    if (turn != _turn) return;
    _ttsSpoke = true;
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    _turn++;
    try {
      await _player.stop();
    } catch (_) {}
    await _tts.stop();
  }
}
