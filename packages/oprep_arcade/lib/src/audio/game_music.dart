import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;

import 'music_synth.dart';

/// v0.3.4 native संगीत-player से बात (ऐप में MethodChannel `oprep/music`, टेस्ट में [FakeMusicPort])।
abstract class MusicPort {
  Future<bool> has(String id);
  Future<void> load(String id, List<Uint8List> layers);

  /// "ok" | "silent" (फ़ोन silent/vibrate) | "busy" (दूसरा ऐप संगीत बजा रहा; [force] = छात्र ने ख़ुद बटन दबाया, तब भी बजे) |
  /// "missing" | "error"
  Future<String> play(String id, List<double> gains, double volume, {bool force = false});
  Future<void> gains(List<double> g);
  Future<void> duck(int ms);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
}

class SilentMusicPort implements MusicPort {
  const SilentMusicPort();
  @override
  Future<bool> has(String id) async => true;
  @override
  Future<void> load(String id, List<Uint8List> layers) async {}
  @override
  Future<String> play(String id, List<double> gains, double volume, {bool force = false}) async => 'silent';
  @override
  Future<void> gains(List<double> g) async {}
  @override
  Future<void> duck(int ms) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async {}
}

/// टेस्ट: हर call दर्ज
class FakeMusicPort implements MusicPort {
  final List<String> calls = [];
  final Set<String> loaded = {};
  String playResult = 'ok';
  int forced = 0;
  @override
  Future<bool> has(String id) async => loaded.contains(id);
  @override
  Future<void> load(String id, List<Uint8List> layers) async {
    loaded.add(id);
    calls.add('load:$id:${layers.length}');
  }

  @override
  Future<String> play(String id, List<double> gains, double volume, {bool force = false}) async {
    if (force) forced++;
    calls.add('play:$id:${gains.join(',')}');
    return playResult;
  }

  @override
  Future<void> gains(List<double> g) async => calls.add('gains:${g.join(',')}');
  @override
  Future<void> duck(int ms) async => calls.add('duck:$ms');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> resume() async => calls.add('resume');
  @override
  Future<void> stop() async => calls.add('stop');
}

/// 🎵 बटन की सच्ची हालत: [on] केवल तब जब native ने सच में बजाना शुरू किया। बाक़ी तीन = चाहा, पर नहीं बजा (और क्यों)
enum MusicState { off, starting, on, silent, busy, failed }

/// खेल का संगीत: शैली चुनें, intensity (0 शांत · 1 लड़ी · 2 चरम) से परतें, stinger पर duck।
/// [enabled] = सेटिंग "खेल का संगीत" (बंद = कुछ नहीं बजता)। संगीत सजावट है: कोई गड़बड़ी खेल नहीं रोकती।
class GameMusic {
  GameMusic(this.port, {required this.enabled, this.volume = 0.8, this.retryDelay = const Duration(milliseconds: 1500), Future<List<Uint8List>> Function(MusicStyle s)? renderer, this.trackOf})
      : _render = renderer ?? ((s) => Isolate.run(() => MusicSynth.renderPcm(s)));
  final MusicPort port;

  /// host की अपनी धुन: कौन-सी शैली पर कौन-सी (null = शैली का नाम); [renderer] उसी का PCM देता है
  final String Function(MusicStyle s)? trackOf;
  final bool Function() enabled;
  final double volume;

  /// v0.3.9: wait between tries when the native player answers "busy".
  final Duration retryDelay;
  final Future<List<Uint8List>> Function(MusicStyle s) _render;

  MusicStyle? style;
  int intensity = 0;
  bool get playing => state.value == MusicState.on;

  /// बटन इसी को सुनता है
  final state = ValueNotifier<MusicState>(MusicState.off);
  bool paused = false;
  int _gen = 0;

  /// परतों के gain हर intensity पर
  ///
  /// v0.3.9 ROOT-CAUSE FIX (निदेशक: "MCQ में संगीत आता ही नहीं"): the base layer is kick + bass + pad at 45–250 Hz with only
  /// faint ticks above — a phone speaker reproduces almost none of it, and level 1 needed 3 right in a row (or 70 % of a
  /// 30 s timer). So in practice the student heard silence. Level 0 now always carries the bell melody (drive) softly.
  static List<double> gainsFor(int level) => switch (level.clamp(0, 2)) {
        0 => const [1.0, 0.6, 0.0],
        1 => const [1.0, 1.0, 0.0],
        _ => const [1.0, 1.0, 1.0],
      };

  /// लड़ी और बचे समय से intensity: ग़लत (streak 0) = 0; लड़ी ≥ 3 = 1; लड़ी ≥ 6 या समय ≥ 70% बीता = 2
  static int levelFor({required int streak, required double timeUsed}) {
    if (streak >= 6 || (timeUsed >= 0.7 && streak >= 1)) return 2;
    if (streak >= 3 || timeUsed >= 0.7) return 1;
    return 0;
  }

  /// F1 (फ़ोन-जाँच 3, निदेशक: "MCQ में back पर संगीत बंद नहीं होता; रिकॉर्ड करके दोबारा खेलने पर आवाज़ बिगड़ती है")।
  /// जड़-कारण: [start] का `port.play` उत्तर आने तक [playing] false रहता था। उसी बीच (फ़ोन का main thread रिकॉर्डिंग/कैमरा/
  /// AudioTrack बनाने में व्यस्त — सैकड़ों ms) back/नतीजा/dispose का [stop] आता तो `if (!playing) return` से native तक
  /// पहुँचता ही नहीं था, फिर उत्तर "ok" आते ही playing = true — खेल बंद, संगीत चालू (अगला खेल उसी पर दूसरा गाना लादता)।
  /// इसी तरह बीच का [pause] (ऐप पीछे) खो जाता था। अब: start चलते समय stop/pause native तक जाते हैं (platform channel
  /// क्रम से चलता है — play के बाद stop), और पुराना उत्तर किसी नए stop/start के बाद हालत नहीं बदलता।
  int _starting = 0;

  /// किसने चलाया (DrillPlay का State, पढ़ाई-पन्ना…) — `stop(owner: x)` केवल अपना संगीत रोके; पुराने पन्ने का देर से
  /// आया dispose नए पन्ने का संगीत न काटे।
  Object? owner;

  /// ऐप पीछे गया / आवाज़-मार्गदर्शन की क्लिप — खेल के अपने [pause] से अलग: लौटने पर केवल यही हटे; खेल ख़ुद रुका हो तो
  /// संगीत रुका ही रहे (पहले ऐप लौटते ही resume हो जाता था, खेल का pause-पर्दा खुला हो तब भी)।
  final Set<String> _holds = {};
  bool get held => _holds.isNotEmpty;

  /// native अभी बजा रहा है (हमारी जानकारी में): चालू, न खेल ने रोका, न किसी hold ने
  bool get audible => playing && !paused && _holds.isEmpty;

  Future<void> start(MusicStyle s, {Object? owner, bool force = false}) async {
    if (!enabled()) return;
    final gen = ++_gen;
    this.owner = owner;
    style = s;
    intensity = 0;
    paused = false;
    _starting++;
    if (!playing) state.value = MusicState.starting;
    try {
      final id = trackOf?.call(s) ?? s.name;
      if (!await port.has(id)) {
        final layers = await _render(s);
        if (gen != _gen) return;
        await port.load(id, layers);
      }
      if (gen != _gen) return;
      if (!enabled()) return _none(MusicState.off);
      // v0.3.9: native "busy" = AudioManager.isMusicActive — true also while OUR OWN effect/voice (a ding, the guide clip,
      // TTS) is still sounding when the round starts. Before, one "busy" meant no music for the whole round. Try again a
      // few times; the student's own song keeps it "busy", so it is still never interrupted.
      var r = await port.play(id, gainsFor(0), volume, force: force);
      for (var k = 0; r == 'busy' && k < 4; k++) {
        await Future<void>.delayed(retryDelay);
        if (gen != _gen) return;
        if (!enabled()) return _none(MusicState.off);
        r = await port.play(id, gainsFor(0), volume);
      }
      // बीच में stop / नया start हो चुका: उसका port.stop/play native पर इस play के बाद चला — यहाँ हालत न बदलें
      if (gen != _gen) return;
      if (r != 'ok') return _none(switch (r) { 'silent' => MusicState.silent, 'busy' => MusicState.busy, _ => MusicState.failed });
      state.value = MusicState.on;
      // बीच में खेल रुका (pause) या ऐप पीछे गया (hold) — native को भी रोकें
      if (paused || _holds.isNotEmpty) {
        unawaited(_safe(port.pause));
      }
    } catch (_) {
      if (gen == _gen) _none(MusicState.failed);
    } finally {
      _starting--;
    }
  }

  void _none(MusicState s) {
    paused = false;
    state.value = s;
  }

  void setIntensity(int level) {
    final l = level.clamp(0, 2);
    if (!playing || l == intensity) return;
    intensity = l;
    unawaited(_safe(() => port.gains(gainsFor(l))));
  }

  /// सही/ग़लत/जीत की धुन के नीचे संगीत धीमा
  void duck([int ms = 750]) {
    if (audible) unawaited(_safe(() => port.duck(ms)));
  }

  /// प्रश्न बोला जा रहा हो तब तक संगीत नीचे
  void dim(bool on) {
    if (playing) unawaited(_safe(() => port.duck(on ? 120000 : 1)));
  }

  /// खेल का अपना रुकना (pause-पर्दा)
  /// start अभी चल रहा हो तब भी याद रहता है (उत्तर आते ही native रुके)
  void pause({Object? owner}) {
    if (owner != null && !identical(owner, this.owner)) return;
    if (paused || (!playing && _starting == 0)) return;
    paused = true;
    if (playing && _holds.isEmpty) unawaited(_safe(port.pause));
  }

  void resume({Object? owner}) {
    if (owner != null && !identical(owner, this.owner)) return;
    if (!paused) return;
    paused = false;
    if (playing && _holds.isEmpty) unawaited(_safe(port.resume));
  }

  /// [reason] ('app' = ऐप पीछे, 'voice' = मार्गदर्शन-क्लिप) से संगीत थामें — true = अभी सुनाई दे रहा था और थमा
  bool hold(String reason) {
    final wasAudible = audible;
    if (!_holds.add(reason)) return false;
    if (wasAudible) unawaited(_safe(port.pause));
    return wasAudible;
  }

  /// [hold] हटाएँ; और कोई hold न हो, खेल ने ख़ुद न रोका हो और संगीत चालू हो तभी native फिर बजे
  void release(String reason) {
    if (!_holds.remove(reason)) return;
    if (audible) unawaited(_safe(port.resume));
  }

  /// [owner] दिया हो और संगीत अब किसी और का हो (नए पन्ने ने start किया) → कुछ नहीं
  void stop({Object? owner}) {
    if (owner != null && !identical(owner, this.owner)) return;
    _gen++;
    this.owner = null;
    final wasStarting = _starting > 0;
    final native = playing || wasStarting;
    paused = false;
    // पन्ना हटते समय (dispose) भी बुलाया जाता है: सुनने वाले बटन तब तक हट चुके होते हैं
    state.value = MusicState.off;
    if (!native) return;
    unawaited(_safe(port.stop));
  }

  Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }
}
