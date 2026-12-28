// फ़ोन-जाँच 3, लहर 2, खंड F1 बिंदु 5 (निदेशक): "MCQ खेलते समय back जाने पर संगीत बंद नहीं होता; 'रिकॉर्ड करके खेलें'
// से दोबारा खेलने पर आवाज़ बिगड़ती है।"
//
// जड़-कारण (GameMusic): `start()` का `port.play` उत्तर आने तक `playing` false रहता था; उसी बीच आया `stop()` (back →
// dispose, नतीजा, रिकॉर्ड-फ़्लो) `if (!playing) return` से native तक पहुँचता ही नहीं था, और फिर उत्तर "ok" आते ही
// `playing = true` — खेल बंद, native संगीत चालू। बीच का pause (ऐप पीछे) भी खो जाता था, और ऐप लौटने पर `resume()` खेल के
// अपने pause को भी हटा देता था।
//
// [NativeSim] असली platform channel जैसा: हर call native पर उसी क्रम में तुरंत लागू होती है, पर play का उत्तर
// (Dart तक) देर से आता है — जैसे फ़ोन पर main thread रिकॉर्डिंग/कैमरा/AudioTrack बनाने में व्यस्त हो।
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import 'helpers.dart';

class NativeSim implements MusicPort {
  bool nativePlaying = false, nativePaused = false;
  String? current;
  final List<String> calls = [];

  /// null = play का उत्तर तुरंत; वरना यह completer पूरा होने पर
  Completer<void>? hold;

  @override
  Future<bool> has(String id) async => true;
  @override
  Future<void> load(String id, List<Uint8List> layers) async {}
  @override
  Future<String> play(String id, List<double> gains, double volume, {bool force = false}) async {
    calls.add('play:$id');
    nativePlaying = true;
    nativePaused = false;
    current = id;
    final h = hold;
    if (h != null) await h.future;
    return 'ok';
  }

  @override
  Future<void> gains(List<double> g) async {}
  @override
  Future<void> duck(int ms) async {}
  @override
  Future<void> pause() async {
    calls.add('pause');
    nativePaused = true;
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    if (nativePlaying) nativePaused = false;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    nativePlaying = false;
    nativePaused = false;
    current = null;
  }

  /// कान को सुनाई दे रहा है?
  bool get audible => nativePlaying && !nativePaused;
}

GameMusic musicOn(NativeSim p) => GameMusic(p, enabled: () => true, retryDelay: Duration.zero, renderer: (s) async => [Uint8List(2)]);

Future<void> flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('F1 बिंदु 5: GameMusic — कोई stop/pause खोए नहीं', () {
    test('play का उत्तर आने से पहले stop (back) → native सच में रुके', () async {
      final p = NativeSim()..hold = Completer<void>();
      final m = musicOn(p);
      final f = m.start(MusicStyle.race);
      await flush();
      expect(p.audible, isTrue, reason: 'native ने play शुरू कर दिया, उत्तर अभी रास्ते में');
      m.stop(); // खेल छोड़ा
      p.hold!.complete();
      await f;
      await flush();
      expect(p.audible, isFalse, reason: 'पुराने कोड में stop native तक पहुँचा ही नहीं — संगीत बजता रहा');
      expect(m.playing, isFalse);
    });

    test('उत्तर से पहले ऐप पीछे गया (hold) → उत्तर आते ही native थमे; लौटने पर फिर बजे', () async {
      final p = NativeSim()..hold = Completer<void>();
      final m = musicOn(p);
      final f = m.start(MusicStyle.race);
      await flush();
      expect(m.hold('app'), isFalse, reason: 'अभी Dart के हिसाब से बज नहीं रहा था');
      p.hold!.complete();
      await f;
      await flush();
      expect(p.audible, isFalse);
      m.release('app');
      await flush();
      expect(p.audible, isTrue);
    });

    test('खेल ख़ुद रुका (pause-पर्दा) → ऐप पीछे/लौटना संगीत फिर न चलाए', () async {
      final p = NativeSim();
      final m = musicOn(p);
      await m.start(MusicStyle.race);
      m.pause();
      m.hold('app');
      m.release('app');
      await flush();
      expect(p.audible, isFalse, reason: 'पहले लौटते ही resume() — खेल रुका हो तब भी संगीत');
      m.resume();
      await flush();
      expect(p.audible, isTrue);
    });

    test('मार्गदर्शन-क्लिप का hold और ऐप का hold अलग-अलग: दोनों हटें तभी बजे', () async {
      final p = NativeSim();
      final m = musicOn(p);
      await m.start(MusicStyle.race);
      expect(m.hold('voice'), isTrue);
      m.hold('app');
      m.release('voice');
      await flush();
      expect(p.audible, isFalse);
      m.release('app');
      await flush();
      expect(p.audible, isTrue);
    });

    test('पुराने पन्ने का देर से आया stop(owner) नए पन्ने का संगीत न काटे; owner-रहित stop सब रोके', () async {
      final p = NativeSim();
      final m = musicOn(p);
      final oldPage = Object(), newPage = Object();
      await m.start(MusicStyle.race, owner: oldPage);
      await m.start(MusicStyle.chase, owner: newPage); // रिकॉर्ड करके दोबारा: नया खेल पहले शुरू
      m.stop(owner: oldPage); // पुराने खेल का dispose बाद में
      await flush();
      expect(p.audible, isTrue);
      expect(p.current, 'chase');
      m.pause(owner: oldPage);
      await flush();
      expect(p.audible, isTrue, reason: 'पुराना पन्ना नए का संगीत रोक नहीं सकता');
      m.stop(owner: newPage);
      await flush();
      expect(p.audible, isFalse);
    });

    test('दो start लगातार (दोबारा खेलें): पुराना देर से आया उत्तर नई हालत न बिगाड़े, native पर एक ही गाना', () async {
      final p = NativeSim()..hold = Completer<void>();
      final m = musicOn(p);
      final first = m.start(MusicStyle.race);
      await flush();
      m.stop();
      final firstHold = p.hold!;
      p.hold = null;
      await m.start(MusicStyle.chase);
      firstHold.complete();
      await first;
      await flush();
      expect(p.audible, isTrue);
      expect(p.current, 'chase');
      expect(m.style, MusicStyle.chase);
      expect(m.playing, isTrue);
    });
  });

  group('F1 बिंदु 5: DrillPlayPage (MCQ खेल) — back पर संगीत बंद', () {
    final items = [
      for (var i = 0; i < 6; i++) DrillItem(id: 'a$i', prompt: '$i + 1 = ?', options: ['${i + 1}', '${i + 9}', '${i + 7}', '${i + 3}'], correctIndex: 0, subject: 'math'),
    ];
    ListDrillSource src() => ListDrillSource(id: 'l', titleHi: 'l', subject: 'math', list: items, kind: DrillKind.fact, shuffle: false);

    testWidgets('खेल शुरू होते ही (play का उत्तर अभी रास्ते में) back → native संगीत रुके', (t) async {
      final p = NativeSim()..hold = Completer<void>();
      final env = makeEnv(ArcadeGames.fastFire, 'hi', hooks: ArcadeStudyHooks(music: musicOn(p)));
      phone(t, size: const Size(360, 800));
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold(body: Text('घर'))));
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => DrillPlayPage(env: env, source: src(), config: const DrillPlayConfig(recordKey: 'r', title: 'टेस्ट', roundSize: 6))));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(DrillPlayPage), findsOneWidget);
      expect(p.audible, isTrue);
      // back
      nav.currentState!.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(DrillPlayPage), findsNothing);
      p.hold!.complete();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(p.audible, isFalse, reason: 'खेल बंद, संगीत भी बंद');
    });

    testWidgets('खेल का अपना ⏸ + ऐप पीछे-आगे → संगीत रुका ही रहे; back → बंद', (t) async {
      final p = NativeSim();
      final music = musicOn(p);
      final env = makeEnv(ArcadeGames.fastFire, 'hi', hooks: ArcadeStudyHooks(music: music));
      phone(t, size: const Size(360, 800));
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold(body: Text('घर'))));
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => DrillPlayPage(env: env, source: src(), config: const DrillPlayConfig(recordKey: 'r', title: 'टेस्ट', roundSize: 6))));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(p.audible, isTrue);
      await t.tap(find.byIcon(Icons.pause_rounded).first);
      await t.pump(const Duration(milliseconds: 50));
      expect(p.audible, isFalse);
      music.hold('app');
      music.release('app');
      await t.pump(const Duration(milliseconds: 50));
      expect(p.audible, isFalse);
      nav.currentState!.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(p.nativePlaying, isFalse);
    });
  });
}
