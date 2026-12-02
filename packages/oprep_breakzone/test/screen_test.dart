// ब्रेक ज़ोन — widget tests + screenshots (golden)।
// Screenshots दोबारा बनाने के लिए: flutter test --update-goldens test/screen_test.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_breakzone/oprep_breakzone.dart';

/// Fonts मुख्य ऐप से (package अपने fonts नहीं रखता)।
const _appFonts = '/home/claude/oprep/app/assets/fonts';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(file('$_appFonts/Mukta-Regular.ttf'))
        ..addFont(file('$_appFonts/Mukta-SemiBold.ttf'))
        ..addFont(file('$_appFonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(file('$_appFonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')
        ..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')))
      .load();
}

/// नक़ली player — असली audio plugin के बिना, बस calls गिनता है।
class FakePlayer implements NatureSoundPlayer {
  final calls = <String>[];
  NatureSound? playing;
  double volume = -1;
  @override
  Future<void> play(NatureSound sound, double v) async {
    calls.add('play:${sound.name}');
    playing = sound;
    volume = v;
  }

  @override
  Future<void> setVolume(double v) async {
    calls.add('volume');
    volume = v;
  }

  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> resume() async => calls.add('resume');
  @override
  Future<void> stop() async {
    calls.add('stop');
    playing = null;
  }

  @override
  Future<void> dispose() async => calls.add('dispose');
}

ThemeData _theme() => ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Mukta',
      scaffoldBackgroundColor: const Color(0xFF0B0E14),
      colorScheme: const ColorScheme.dark(primary: Color(0xFFC9F24D), surface: Color(0xFF151A23)),
    );

void _phone(WidgetTester t, {Size logical = const Size(393, 852)}) {
  t.view.physicalSize = logical * 3;
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
}

Future<void> _pumpScreen(
  WidgetTester t, {
  String lang = 'hi',
  BreakGame game = BreakGame.wordSudoku,
  FakePlayer? player,
  VoidCallback? onFinished,
  VoidCallback? onBack,
  int seed = 4,
  int duration = 300,
}) async {
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: _theme(),
    home: BreakZoneScreen(
      lang: lang,
      durationSeconds: duration,
      initialGame: game,
      soundPlayer: player ?? FakePlayer(),
      onFinished: onFinished,
      onBackToStudy: onBack,
      seed: seed,
    ),
  ));
  await t.pump(const Duration(milliseconds: 50));
}

BreakZoneScreenState _st(WidgetTester t) => t.state<BreakZoneScreenState>(find.byType(BreakZoneScreen));

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await _settle(t);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

/// Sudoku को "आधा खेला हुआ" दिखाएँ: दो सही खाने, एक ग़लत (टकराव), एक चुना हुआ।
void _playSudokuALittle(WidgetTester t) {
  final g = _st(t).sudokuState!;
  final blanks = [for (var i = 0; i < 16; i++) if (!g.game.isGiven(i)) i];
  g.debugPlace(blanks[0], g.game.solution[blanks[0]]);
  g.debugPlace(blanks[1], g.game.solution[blanks[1]]);
  // ग़लत: उसी पंक्ति के किसी दिए गए/भरे अर्थ को दोहराएँ।
  final b = blanks[2];
  final row = [for (var c = 0; c < 4; c++) g.game.cells[(b ~/ 4) * 4 + c]].where((v) => v >= 0).toList();
  g.debugPlace(b, row.isNotEmpty ? row.first : (g.game.solution[b] + 1) % 4);
  g.debugSelect(blanks[3]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final lang in ['hi', 'en']) {
    testWidgets('$lang 01 word sudoku', (t) async {
      _phone(t);
      await _pumpScreen(t, lang: lang);
      _playSudokuALittle(t);
      await _shot(t, '${lang}_01_sudoku');
    });

    testWidgets('$lang 02 sudoku solved + pairs', (t) async {
      _phone(t);
      await _pumpScreen(t, lang: lang);
      final g = _st(t).sudokuState!;
      for (var i = 0; i < 16; i++) {
        if (!g.game.isGiven(i)) g.debugPlace(i, g.game.solution[i]);
      }
      expect(g.game.isSolved, isTrue);
      await _settle(t);
      await t.drag(find.byType(SingleChildScrollView), const Offset(0, -400));
      await _shot(t, '${lang}_02_sudoku_solved');
    });

    testWidgets('$lang 03 sliding', (t) async {
      _phone(t);
      await _pumpScreen(t, lang: lang, game: BreakGame.sliding);
      final sl = _st(t).slidingState!;
      // एक टाइल खिसकाएँ ताकि चाल-गिनती दिखे।
      final movable = [for (var v = 1; v <= 8; v++) v].firstWhere((v) => sl.puzzle.canMove(sl.puzzle.positionOf(v)));
      await t.tap(find.byKey(ValueKey('tile_$movable')));
      await _settle(t);
      expect(sl.puzzle.moves, 1);
      await _shot(t, '${lang}_03_sliding');
    });

    testWidgets('$lang 04 shapes', (t) async {
      _phone(t);
      await _pumpScreen(t, lang: lang, game: BreakGame.shapes);
      final sh = _st(t).shapeState!;
      final k = sh.round.targets.first;
      // छूकर चुनें → खाँचा छूएँ।
      await t.tap(find.byKey(ValueKey('piece_${k.name}')));
      await t.pump();
      await t.tap(find.byKey(ValueKey('target_${k.name}')));
      await _settle(t);
      expect(sh.round.isPlaced(k), isTrue);
      // दूसरा टुकड़ा चुना हुआ दिखे।
      await t.tap(find.byKey(ValueKey('piece_${sh.round.targets[1].name}')));
      await _shot(t, '${lang}_04_shapes');
    });

    testWidgets('$lang 05 finished', (t) async {
      _phone(t);
      var finished = 0;
      await _pumpScreen(t, lang: lang, onFinished: () => finished++, onBack: () {});
      await t.pump(const Duration(seconds: 301));
      expect(finished, 1);
      await _shot(t, '${lang}_05_finished');
    });
  }

  testWidgets('hi small phone (360×640) has no overflow', (t) async {
    _phone(t, logical: const Size(360, 640));
    await _pumpScreen(t, lang: 'hi');
    _playSudokuALittle(t);
    await _shot(t, 'hi_06_small_phone');
    for (final g in [BreakGame.sliding, BreakGame.shapes]) {
      await t.tap(find.byKey(ValueKey('tab_${g.name}')));
      await _settle(t);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('drag a shape onto its outline', (t) async {
    _phone(t);
    await _pumpScreen(t, game: BreakGame.shapes);
    final sh = _st(t).shapeState!;
    final k = sh.round.pieces.first;
    final wrong = sh.round.targets.firstWhere((x) => x != k);
    // ग़लत जगह → वापस, ग़लती गिनी गई।
    await t.drag(find.byKey(ValueKey('piece_${k.name}')),
        t.getCenter(find.byKey(ValueKey('target_${wrong.name}'))) - t.getCenter(find.byKey(ValueKey('piece_${k.name}'))));
    await _settle(t);
    expect(sh.round.isPlaced(k), isFalse);
    expect(sh.round.mistakes, 1);
    // सही जगह → बैठ गया।
    await t.drag(find.byKey(ValueKey('piece_${k.name}')),
        t.getCenter(find.byKey(ValueKey('target_${k.name}'))) - t.getCenter(find.byKey(ValueKey('piece_${k.name}'))));
    await _settle(t);
    expect(sh.round.isPlaced(k), isTrue);
  });

  testWidgets('sudoku: tap cell, pick synonym', (t) async {
    _phone(t);
    await _pumpScreen(t);
    final g = _st(t).sudokuState!;
    final blank = [for (var i = 0; i < 16; i++) if (!g.game.isGiven(i)) i].first;
    await t.tap(find.byKey(ValueKey('cell_$blank')));
    await t.pump();
    await t.tap(find.byKey(ValueKey('pick_${g.game.solution[blank]}')));
    await t.pump();
    expect(g.game.cells[blank], g.game.solution[blank]);
    expect(find.text(g.game.pairs[g.game.solution[blank]].synonym), findsWidgets);
    await _settle(t);
  });

  testWidgets('timer counts down, finishes once, stops sound, back button works', (t) async {
    _phone(t);
    final player = FakePlayer();
    var finished = 0, back = 0;
    await _pumpScreen(t, player: player, onFinished: () => finished++, onBack: () => back++);
    expect(player.calls, contains('play:waterfall')); // खुलते ही झरना
    expect(find.text('05:00'), findsOneWidget);
    await t.pump(const Duration(seconds: 60));
    expect(find.text('04:00'), findsOneWidget);
    expect(finished, 0);
    await t.pump(const Duration(seconds: 239));
    expect(find.text('00:01'), findsOneWidget);
    expect(finished, 0);
    await t.pump(const Duration(seconds: 2));
    expect(finished, 1);
    expect(player.calls.last, 'stop');
    expect(find.text('ब्रेक पूरा — चलिए वापस पढ़ाई पर'), findsOneWidget);
    await t.pump(const Duration(seconds: 30));
    expect(finished, 1); // दोबारा नहीं
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('bz_back')));
    expect(back, 1);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('early close: onBackToStudy yes, onFinished no; sound switch + volume', (t) async {
    _phone(t);
    final player = FakePlayer();
    var finished = 0, back = 0;
    await _pumpScreen(t, player: player, onFinished: () => finished++, onBack: () => back++);
    await t.tap(find.byKey(const ValueKey('sound_rain')));
    await t.pump();
    expect(player.playing, NatureSound.rain);
    await t.drag(find.byKey(const ValueKey('bz_volume')), const Offset(-400, 0));
    await t.pump();
    expect(player.volume, lessThan(0.05));
    await t.tap(find.byKey(const ValueKey('sound_off')));
    await t.pump();
    expect(player.playing, isNull);
    await t.tap(find.byKey(const ValueKey('bz_close')));
    await t.pump(const Duration(seconds: 1));
    expect(back, 1);
    expect(finished, 0);
  });

  testWidgets('closing the screen stops (does not dispose) an injected player; pauses in background', (t) async {
    _phone(t);
    final player = FakePlayer();
    await _pumpScreen(t, player: player);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(player.calls, contains('pause'));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(player.calls, contains('resume'));
    await t.pumpWidget(const SizedBox());
    expect(player.calls.last, 'stop');
    expect(player.calls, isNot(contains('dispose')));
  });
}
