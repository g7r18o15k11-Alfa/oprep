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
    // [stop] while this is still on its way: nothing may start after it
    bool gone() => !identical(p, _p);
    await p.stop();
    if (gone()) return;
    await p.setReleaseMode(ReleaseMode.stop);
    // music of another app gets quieter while the coach speaks, it does not stop
    await _focus(p, _focusRefused ? AndroidAudioFocus.none : AndroidAudioFocus.gainTransientMayDuck);
    if (gone()) return;
    await p.play(BytesSource(wav, mimeType: 'audio/wav'), volume: 1);
    if (!_focusRefused) unawaited(_check(p, gone));
  }

  /// Android refused the audio focus once: from then on without it.
  bool _focusRefused = false;

  Future<void> _focus(AudioPlayer p, AndroidAudioFocus focus) => p.setAudioContext(AudioContext(
        android: AudioContextAndroid(contentType: AndroidContentType.speech, usageType: AndroidUsageType.media, audioFocus: focus),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.playback, options: const {AVAudioSessionOptions.duckOthers}),
      ));

  /// The plugin stays silent, without an error, when Android refuses the focus: then the line is played without it.
  Future<void> _check(AudioPlayer p, bool Function() gone) async {
    try {
      final mine = ++_plays;
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (gone() || mine != _plays || p.state != PlayerState.playing) return;
      final at = await p.getCurrentPosition();
      if (gone() || mine != _plays || (at != null && at > Duration.zero)) return;
      _focusRefused = true;
      await p.pause();
      await _focus(p, AndroidAudioFocus.none);
      if (!gone() && mine == _plays) await p.resume();
    } catch (_) {}
  }

  int _plays = 0;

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
  bool _ready = false, _ttsSpoke = false, _played = false;
  int _turn = 0;

  Future<String>? _init;

  @override
  Future<String> init(String lang) => _init = _load(lang);

  Future<String> _load(String lang) async {
    _ready = true;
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
    final turn = ++_turn;
    if (!_ready) {
      // the voice was off at the start of the run and is switched on now
      await init(RegExp(r'[\u0900-\u097F]').hasMatch(text) ? 'hi' : 'en');
      if (turn != _turn) return;
    }
    // still loading: a line said now would be lost
    if (_init case final f?) {
      try {
        await f;
      } catch (_) {}
      _init = null;
      if (turn != _turn) return;
    }
    final clips = _clips, line = clips?.lineOf(text);
    // an English voice cannot read the few Hindi lines that are not recorded
    if (clips != null && line == null && !_names) return;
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
        _ttsSpoke = false;
        _played = true;
        return await _player.play(sound).timeout(const Duration(seconds: 3));
      } catch (e) {
        if (turn != _turn) return; // switched off, or a newer line: that is no failure
        debugPrint('coach clips: $e');
        _clips = null; // the rest of this run with the phone's voice, so that the coach's timing is right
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
