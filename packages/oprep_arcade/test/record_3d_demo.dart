// Records the two 3D games as real frames (not part of the test suite: no _test suffix).
//   flutter test test/record_3d_demo.dart --dart-define=OUT=/tmp/rec
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/math_dash.dart';
import 'package:oprep_arcade/src/games/monster_battle.dart';
import 'package:oprep_arcade/src/ui/common.dart';

import 'helpers.dart';

const out = String.fromEnvironment('OUT', defaultValue: '/tmp/rec');
const fps = 30;

class _Src implements ArcadeQuestionSource {
  @override
  Future<List<ArcadeQuestion>> fetch({required int count, required String lang}) async => const [
    ArcadeQuestion(text: 'बिहार की राजधानी कौन-सी है?', options: ['गया', 'पटना', 'भागलपुर', 'दरभंगा'], answerIndex: 1),
    ArcadeQuestion(text: 'मानव हृदय में कितने कक्ष होते हैं?', options: ['2', '3', '4', '5'], answerIndex: 2),
    ArcadeQuestion(text: 'भारत का राष्ट्रीय पशु कौन-सा है?', options: ['बाघ', 'शेर', 'हाथी', 'गैंडा'], answerIndex: 0),
    ArcadeQuestion(text: 'रक्त को लाल रंग कौन देता है?', options: ['इंसुलिन', 'प्लाज़्मा', 'कैल्सियम', 'हीमोग्लोबिन'], answerIndex: 3),
  ];
}

/// Notes when each effect plays, and writes its WAV once, so the video can carry the game's own sound.
class _Log implements ArcadeSound {
  _Rec? rec;
  final lines = <String>[];
  final waves = <Sfx>{};
  @override
  Future<void> play(Sfx s) async {
    if (rec == null) return;
    lines.add('${rec!.n / fps} ${s.name}');
    waves.add(s);
  }

  void save() {
    File('$out/${rec!.name}.sfx').writeAsStringSync(lines.join('\n'));
    for (final s in waves) {
      File('$out/${s.name}.wav').writeAsBytesSync(SfxSynth.wav(s));
    }
  }

  @override
  Future<void> dispose() async {}
}

final _key = GlobalKey();

class _Rec {
  _Rec(this.t, this.name) {
    Directory('$out/$name').createSync(recursive: true);
  }
  final WidgetTester t;
  final String name;
  int n = 0;

  Future<void> play(double seconds, {bool rec = true}) async {
    for (var i = 0; i < (seconds * fps).round(); i++) {
      await t.pump(const Duration(microseconds: 1000000 ~/ fps));
      if (rec) await snap();
    }
  }

  Future<void> snap() => t.runAsync(() async {
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    File('$out/$name/${(n++).toString().padLeft(4, '0')}.rgba').writeAsBytesSync(d!.buffer.asUint8List());
    img.dispose();
  });
}

Future<void> _open(WidgetTester t, Widget w) async {
  phone(t, dpr: 2);
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
  await t.pumpWidget(RepaintBoundary(key: _key, child: app(w)));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
  await t.pump();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('dash', (t) async {
    final log = _Log();
    await _open(t, MathDashScreen(env: makeEnv(ArcadeGames.mathDash, 'hi', reduceMotion: false, sound: log)));
    final st = t.state(find.byType(MathDashScreen)) as dynamic;
    final r = log.rec = _Rec(t, 'dash');
    await r.play(2.6, rec: false);
    for (final right in [true, false, true]) {
      var guard = 0;
      while (st.debugQuestion() == null && guard++ < 400) {
        await r.play(1 / fps);
      }
      await r.play(1.0);
      final q = st.debugQuestion();
      final k = (right ? q.answerIndex : (q.answerIndex + 1) % 4) as int;
      await t.tap(find.byType(OptionTile).at(k));
      await r.play(right ? 1.6 : 2.8);
    }
    await r.play(1.5);
    log.save();
    await teardownWidget(t);
  }, timeout: const Timeout(Duration(minutes: 9)));

  testWidgets('battle', (t) async {
    final log = _Log();
    await _open(t, MonsterBattleScreen(env: makeEnv(ArcadeGames.monsterBattle, 'hi', source: _Src(), reduceMotion: false, sound: log), debugStage: 6));
    final r = log.rec = _Rec(t, 'battle');
    await r.play(1.6);
    for (final k in [1, 0, 0, 3]) {
      await r.play(1.3);
      await t.tap(find.byType(OptionTile).at(k));
      await r.play(k == 0 && r.n < 200 ? 2.7 : 1.5);
    }
    await r.play(2.6);
    log.save();
    await teardownWidget(t);
  }, timeout: const Timeout(Duration(minutes: 9)));
}
