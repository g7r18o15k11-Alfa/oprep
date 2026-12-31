// v0.3.4: खेल-संगीत (MusicSynth/GameMusic), नई धुनें (jingle/afsos/fanfare) और DrillPlayPage के रिकॉर्ड-hooks
// (beforePlay, pause दोनों तरफ़, onPlayEnd, onPlayLeave)। WAV फ़ाइलें build/v034_audio/ में बनती हैं (सुनकर/नापकर समीक्षा)।
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/audio/sfx_synth.dart' show dingFor;
import 'package:oprep_arcade/src/ui/env.dart';
import 'package:oprep_arcade/src/ui/fx.dart';


import 'helpers.dart';

/// −1 dBFS
const peakLimit = 0.891;

double peakOf(List<double> s) => s.fold(0.0, (m, v) => max(m, v.abs()));

Float32List mixOf(List<Float32List> l) {
  final out = Float32List(l.first.length);
  for (final x in l) {
    for (var i = 0; i < out.length; i++) {
      out[i] += x[i];
    }
  }
  return out;
}

double maxStep(Float32List s) {
  var m = 0.0;
  for (var i = 1; i < s.length; i++) {
    m = max(m, (s[i] - s[i - 1]).abs());
  }
  return m;
}

class _Sound implements ArcadeSound {
  final played = <Sfx>[];
  @override
  Future<void> play(Sfx s) async => played.add(s);
  @override
  Future<void> dispose() async {}
}

DrillItem fact(String id, String prompt, List<String> opts) => DrillItem(id: id, prompt: prompt, options: opts, correctIndex: 0, subject: 'math');
final items = [
  fact('a', '2 + 3 = ?', ['5', '6', '4', '7']),
  fact('b', '4 + 4 = ?', ['8', '9', '7', '6']),
];
ListDrillSource list(List<DrillItem> l) => ListDrillSource(id: 'test', titleHi: 'टेस्ट', subject: 'math', list: l, kind: DrillKind.fact, shuffle: false);
Finder opt(String text) => find.descendant(of: find.byType(PressButton), matching: find.text(text));

void main() {
  group('music engine', () {
    test('deterministic, equal-length layers, loop = 4 bars', () {
      for (final st in MusicStyle.values) {
        final a = MusicSynth.render(st), b = MusicSynth.render(st);
        expect(a.length, MusicSynth.layers);
        final n = MusicSynth.loopLength(st);
        expect(n, (16 * 60 / MusicSynth.spec(st).bpm * MusicSynth.sampleRate).round());
        for (var k = 0; k < a.length; k++) {
          expect(a[k].length, n);
          expect(listEquals(a[k], b[k]), isTrue, reason: '${st.name} layer $k must be deterministic');
        }
      }
    });

    test('peak ≤ −1 dBFS with every layer on; each layer alone is audible', () {
      for (final st in MusicStyle.values) {
        final l = MusicSynth.render(st);
        expect(peakOf(mixOf(l)), lessThanOrEqualTo(peakLimit));
        for (final x in l) {
          expect(peakOf(x), greaterThan(0.05));
        }
      }
    });

    test('loop seam is click-free: the jump end→start is no bigger than inside the loop', () {
      for (final st in MusicStyle.values) {
        for (final layer in [...MusicSynth.render(st), mixOf(MusicSynth.render(st))]) {
          final seam = (layer.first - layer.last).abs();
          expect(seam, lessThanOrEqualTo(maxStep(layer) + 1e-9));
          expect(seam, lessThan(0.25));
        }
      }
    });

    test('v0.5.1 focus loop (flash cards): calm 60–90 bpm, quieter than the game styles', () {
      expect(MusicSynth.spec(MusicStyle.focus).bpm, inInclusiveRange(60, 90));
      final f = peakOf(mixOf(MusicSynth.render(MusicStyle.focus)));
      expect(f, lessThan(peakOf(mixOf(MusicSynth.render(MusicStyle.race)))));
    });

    test('bpm 110–130 and three different styles', () {
      final bpms = {for (final s in MusicStyle.values.where((s) => s != MusicStyle.focus)) MusicSynth.spec(s).bpm};
      expect(bpms.length, 3);
      for (final b in bpms) {
        expect(b, inInclusiveRange(110, 130));
      }
    });

    test('GameMusic: render once, play base layer, intensity → layers, duck, pause/resume, stop', () async {
      final port = FakeMusicPort();
      var on = true;
      var renders = 0;
      final m = GameMusic(port, enabled: () => on, renderer: (s) async {
        renders++;
        return [Uint8List(4), Uint8List(4), Uint8List(4)];
      });
      await m.start(MusicStyle.race);
      expect(port.calls, ['load:race:3', 'play:race:1.0,0.6,0.0']);
      m.setIntensity(1);
      m.setIntensity(1); // बदलाव नहीं = कोई call नहीं
      m.setIntensity(2);
      m.duck(600);
      m.pause();
      m.duck(); // रुका = duck नहीं
      m.resume();
      m.stop();
      await Future<void>.delayed(Duration.zero);
      expect(port.calls.sublist(2), ['gains:1.0,1.0,0.0', 'gains:1.0,1.0,1.0', 'duck:600', 'pause', 'resume', 'stop']);
      await m.start(MusicStyle.race);
      expect(renders, 1, reason: 'loaded once');
      on = false;
      m.stop();
      port.calls.clear();
      await m.start(MusicStyle.chase);
      expect(port.calls, isEmpty, reason: 'switch off = silent');
    });

    test('GameMusic: phone silent → not playing, later calls do nothing', () async {
      final port = FakeMusicPort()..playResult = 'silent';
      final m = GameMusic(port, enabled: () => true, renderer: (s) async => [Uint8List(2)]);
      await m.start(MusicStyle.puzzle);
      expect(m.playing, isFalse);
      m.setIntensity(2);
      m.duck();
      expect(port.calls.where((c) => c.startsWith('gains') || c.startsWith('duck')), isEmpty);
    });

    test('v0.3.9 GameMusic: "busy" (our own sound still playing) is retried, then plays', () async {
      final port = _BusyThenOk(2);
      final m = GameMusic(port, enabled: () => true, retryDelay: Duration.zero, renderer: (s) async => [Uint8List(2)]);
      await m.start(MusicStyle.race);
      expect(port.plays, 3);
      expect(m.playing, isTrue);
    });

    test('v0.3.9 effects render in an isolate even when the player pool is busy (no captured `this`)', () async {
      for (final s in [Sfx.ding0, Sfx.ding7, Sfx.afsos]) {
        final b = await renderSfxWav(s);
        expect(b.length, greaterThan(44));
      }
      expect(dingFor(1), Sfx.ding0);
      expect(dingFor(3), Sfx.ding2);
      expect(dingFor(40), Sfx.ding7);
    });

    test('intensity rule: wrong = 0, streak 3 = 1, streak 6 or timer low = 2', () {
      expect(GameMusic.levelFor(streak: 0, timeUsed: 0), 0);
      expect(GameMusic.levelFor(streak: 3, timeUsed: 0.1), 1);
      expect(GameMusic.levelFor(streak: 6, timeUsed: 0), 2);
      expect(GameMusic.levelFor(streak: 1, timeUsed: 0.8), 2);
      expect(GameMusic.levelFor(streak: 0, timeUsed: 0.8), 1);
    });
  });

  group('jingles', () {
    test('lengths, peaks ≤ −1 dBFS, rising pitch with streak, afsos is softer', () {
      double secs(Sfx s) => SfxSynth.render(s).length / SfxSynth.sampleRate;
      for (var t = 0; t <= 4; t++) {
        expect(secs(jingleFor(t)), inInclusiveRange(0.6, 1.0));
      }
      expect(secs(Sfx.jingleBig), inInclusiveRange(0.8, 1.2));
      expect(secs(Sfx.afsos), inInclusiveRange(0.6, 0.8));
      expect(secs(Sfx.fanfare), inInclusiveRange(1.3, 2.0));
      for (final s in [...Sfx.values]) {
        expect(peakOf(SfxSynth.render(s)), lessThanOrEqualTo(peakLimit), reason: s.name);
      }
      expect(peakOf(SfxSynth.render(Sfx.afsos)), lessThan(peakOf(SfxSynth.render(Sfx.jingle0))));
      expect(jingleFor(9), Sfx.jingle4);
    });

    test('render WAVs for review (build/v034_audio)', () {
      final dir = Directory('build/v034_audio')..createSync(recursive: true);
      for (final s in [Sfx.jingle0, Sfx.jingle4, Sfx.jingleBig, Sfx.afsos, Sfx.fanfare]) {
        File('${dir.path}/${s.name}.wav').writeAsBytesSync(SfxSynth.wav(s));
      }
      for (final st in MusicStyle.values) {
        final l = MusicSynth.render(st);
        // पूरा mix, दो बार (seam सुनने के लिए) + हर परत
        final two = Float32List(l.first.length * 2);
        final m = mixOf(l);
        two.setAll(0, m);
        two.setAll(m.length, m);
        File('${dir.path}/music_${st.name}_full_x2.wav').writeAsBytesSync(SfxSynth.encodeWav(two, MusicSynth.sampleRate));
        File('${dir.path}/music_${st.name}_base.wav').writeAsBytesSync(SfxSynth.encodeWav(l[0], MusicSynth.sampleRate));
      }
      expect(dir.listSync().length, greaterThanOrEqualTo(11));
    });
  });

  group('record hooks in DrillPlayPage', () {
    setUpAll(loadFonts);

    Future<void> open(WidgetTester t, ArcadeEnv env) async {
      phone(t, size: const Size(360, 800));
      await show(t, DrillPlayPage(env: env, source: list(items), config: const DrillPlayConfig(recordKey: 'rec', title: 'टेस्ट', roundSize: 2)));
      await t.pump(const Duration(milliseconds: 100));
    }

    testWidgets('beforePlay is awaited before the first item; summary at the end; leave on pop', (t) async {
      final gate = Completer<void>();
      ArcadePlayInfo? seen;
      ArcadePlaySummary? sum;
      var left = 0;
      final music = FakeMusicPort();
      final env = makeEnv(ArcadeGames.fastFire, 'hi',
          hooks: ArcadeStudyHooks(
            music: GameMusic(music, enabled: () => true, renderer: (s) async => [Uint8List(2), Uint8List(2), Uint8List(2)]),
            record: ArcadeRecordHooks(
              beforePlay: (c, info) {
                seen = info;
                return gate.future;
              },
              onPlayEnd: (s) => sum = s,
              onPlayLeave: () => left++,
            ),
          ));
      await open(t, env);
      expect(find.text('2 + 3 = ?'), findsNothing, reason: 'waits for the intro');
      expect(seen?.gameId, ArcadeGames.fastFire);
      expect(seen?.titleHi, 'झटपट सवाल');
      gate.complete();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('2 + 3 = ?'), findsOneWidget);
      expect(music.calls.any((c) => c.startsWith('play:')), isTrue);
      await t.tap(opt('5'));
      await t.pump(const Duration(milliseconds: 900));
      await t.tap(opt('9')); // ग़लत
      await t.pump(const Duration(milliseconds: 2500));
      expect(sum, isNotNull);
      expect(sum!.correct, 1);
      expect(sum!.answered, 2);
      expect(sum!.points, greaterThan(0));
      expect(sum!.newBest, isFalse, reason: 'first play is not a "new best" achievement');
      expect(music.calls, contains('stop'));
      await teardownWidget(t);
      expect(left, 1);
    });

    testWidgets('host pause pauses the game (clock + pause card); game pause tells the host', (t) async {
      final req = ValueNotifier(false);
      final told = <bool>[];
      final env = makeEnv(ArcadeGames.fastFire, 'hi', hooks: ArcadeStudyHooks(record: ArcadeRecordHooks(pauseRequests: req, onGamePause: told.add)));
      await open(t, env);
      expect(find.text('2 + 3 = ?'), findsOneWidget);
      req.value = true;
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('रुका हुआ'), findsWidgets);
      expect(told, isEmpty, reason: 'host-initiated: no echo back');
      // रुके रहने में समय नहीं बीतता: 20 s बाद भी सवाल वही
      await t.pump(const Duration(seconds: 20));
      expect(find.text('2 + 3 = ?'), findsOneWidget);
      req.value = false;
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(DrillPlayPage), findsOneWidget);
      // खेल का अपना ⏸
      await t.tap(find.byIcon(Icons.pause_rounded).first);
      await t.pump(const Duration(milliseconds: 50));
      expect(told, [true]);
      await t.tap(find.text('जारी रखें').first);
      await t.pump(const Duration(milliseconds: 50));
      expect(told, [true, false]);
      await teardownWidget(t);
    });

    testWidgets('correct = jingle, wrong = afsos, music ducks', (t) async {
      final sound = _Sound();
      final music = FakeMusicPort();
      final env = ArcadeEnv(
        gameId: ArcadeGames.fastFire,
        lang: 'hi',
        progress: sampleProgress(),
        sound: sound,
        haptics: false,
        reduceMotion: true,
        now: testNow,
        seed: 1,
        hooks: ArcadeStudyHooks(music: GameMusic(music, enabled: () => true, renderer: (s) async => [Uint8List(2)])),
      );
      await open(t, env);
      await t.tap(opt('5'));
      await t.pump(const Duration(milliseconds: 900));
      expect(sound.played, contains(Sfx.ding0));
      await t.tap(opt('9'));
      await t.pump(const Duration(milliseconds: 50));
      expect(sound.played, contains(Sfx.afsos));
      expect(music.calls.where((c) => c.startsWith('duck')).length, greaterThanOrEqualTo(2));
      await teardownWidget(t);
    });
  });
}

class _BusyThenOk extends FakeMusicPort {
  _BusyThenOk(this.busy);
  int busy;
  int plays = 0;
  @override
  Future<String> play(String id, List<double> gains, double volume, {bool force = false}) async {
    plays++;
    return plays <= busy ? 'busy' : 'ok';
  }
}
