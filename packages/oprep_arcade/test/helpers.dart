import 'dart:io';

import '../../../app/test/support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/ui/env.dart';

/// Fonts come from the host app (the package ships none).
const appFonts = '/home/claude/oprep/app/assets/fonts';

Future<void> loadFonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(file('$appFonts/Mukta-Regular.ttf'))
        ..addFont(file('$appFonts/Mukta-SemiBold.ttf'))
        ..addFont(file('$appFonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(file('$appFonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await loadEmojiFonts('/home/user/oprep/app/test/fonts');
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

/// 360×640 budget phone.
void phone(WidgetTester t, {Size size = const Size(360, 640), double dpr = 1.5}) {
  t.view.physicalSize = size * dpr;
  t.view.devicePixelRatio = dpr;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

final testNow = DateTime(2026, 12, 2, 10);

/// A student who has been studying for a while (test fixture only).
ArcadeProgress sampleProgress({bool howToSeen = true}) {
  final p = ArcadeProgress(session: ArcadeProgress.dayNumber(testNow));
  void tr(String id, int unlocked, List<int> stars, int q, int c, int ms, int best) {
    p.tracks[id] = TrackProgress(unlocked: unlocked, stars: stars, tests: stars.length, questions: q, correct: c, totalMs: ms, bestScore: best);
  }

  tr('gym.add', 3, [3, 3, 2], 36, 34, 36 * 3200, 260);
  tr('gym.sub', 2, [3, 2], 24, 22, 24 * 3500, 210);
  tr('gym.mul', 2, [2, 1], 24, 20, 24 * 3900, 190);
  tr('gym.div', 1, [1], 12, 10, 12 * 4100, 120);
  tr('gym.pct', 0, [], 12, 7, 12 * 6000, 60);
  tr('sent', 3, [3, 2, 1], 24, 21, 24 * 9000, 900);
  tr('voc.en.syn', 2, [3, 2], 20, 18, 20 * 5000, 300);
  tr('voc.hi.vil', 1, [2], 10, 9, 10 * 5200, 140);
  for (final k in ['mul|7|8', 'mul|6|9', 'mul|8|7', 'div|56|7']) {
    p.review['gym:${k.startsWith('div') ? 'div' : 'mul'}:$k'] = ReviewEntry(
      key: 'gym:${k.startsWith('div') ? 'div' : 'mul'}:$k',
      lastSession: p.session - 1,
      misses: 2,
    );
  }
  p.review['gym:pct:pof|15|240'] = ReviewEntry(key: 'gym:pct:pof|15|240', lastSession: p.session, misses: 1);
  p.review['sent:pc03'] = ReviewEntry(key: 'sent:pc03', lastSession: p.session - 1);
  p.review['sent:ps01'] = ReviewEntry(key: 'sent:ps01', lastSession: p.session - 1);
  p.best.addAll({'math_dash': 412, 'math_grid': 455, 'monster_battle': 1830});
  if (howToSeen) p.howToSeen.addAll(kArcadeCatalog.map((g) => g.id));
  return p;
}

ArcadeEnv makeEnv(
  String gameId,
  String lang, {
  ArcadeProgress? progress,
  int seed = 7,
  ArcadeQuestionSource? source,
  int? funSecondsLeft,
  ArcadeMissionTask? mission,
  ArcadeStudyHooks hooks = const ArcadeStudyHooks(),
  bool reduceMotion = true,
  ArcadeSound? sound,
}) => ArcadeEnv(
  sound: sound,
  gameId: gameId,
  lang: lang,
  progress: progress ?? sampleProgress(),
  warriorLevel: WarriorLevel.gold,
  equipped: const {'headband', 'tactical_jacket'},
  now: testNow,
  seed: seed,
  haptics: false,
  reduceMotion: reduceMotion,
  hooks: hooks,
  questionSource: source,
  funSecondsLeft: funSecondsLeft,
  missionTask: mission,
  chargePreview: (m) => arcadeGame(gameId).energyFor(m),
);

Widget app(Widget child) => MaterialApp(debugShowCheckedModeBanner: false, theme: arcadeTheme(), home: child);

/// Pumps [child] and lets layout, fonts and post-frame callbacks run (no pumpAndSettle:
/// timers/tickers may be running).
Future<void> show(WidgetTester t, Widget child, {Duration settle = const Duration(milliseconds: 400)}) async {
  await t.pumpWidget(app(child));
  await t.pump(const Duration(milliseconds: 50));
  await t.pump(settle);
}

/// Unmount and flush timers so the test ends clean.
Future<void> teardownWidget(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}
