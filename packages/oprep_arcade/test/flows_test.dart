import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/math_dash.dart';
import 'package:oprep_arcade/src/games/math_grid.dart';
import 'package:oprep_arcade/src/games/math_gym.dart';
import 'package:oprep_arcade/src/games/sentence_builder.dart';
import 'package:oprep_arcade/src/ui/env.dart';
import 'package:oprep_arcade/src/ui/learning.dart';

import 'helpers.dart';

class FakeSound implements ArcadeSound {
  final played = <Sfx>[];
  @override
  Future<void> play(Sfx s) async => played.add(s);
  @override
  Future<void> dispose() async {}
}

class Calls {
  final needs = <ArcadeNeed>[];
  final unlocks = <(String, int)>[];
  final starts = <(String, int)>[];
  final ended = <(String, ArcadeResult)>[];
  bool earn = false;
}

Widget hubWith(
  Calls c, {
  String lang = 'hi',
  WarriorLevel level = WarriorLevel.bronze,
  int coins = 100,
  Set<String> unlocked = const {},
  int minutes = 0,
  int bonus = 0,
  bool pro = false,
  bool trial = false,
  bool handler = true,
  bool proOffer = false,
  ArcadeProgress? progress,
}) => ArcadeHome(
  lang: lang,
  level: level,
  spendableCoins: coins,
  unlocked: unlocked,
  playMinutesToday: minutes,
  bonusMinutesEarned: bonus,
  isPro: pro,
  trialAllFree: trial,
  showProOffer: proOffer,
  progress: progress ?? sampleProgress(),
  onUnlock: (id, p) => c.unlocks.add((id, p)),
  onStartPlay: (id, e) async {
    c.starts.add((id, e));
    return true;
  },
  onPlayEnded: (id, r) => c.ended.add((id, r)),
  onNeedMore: handler ? c.needs.add : null,
  onEarnCoins: () => c.earn = true,
  sound: const SilentArcadeSound(),
  now: testNow,
  haptics: false,
);

Finder card(String id, String lang) => find.text(ArcadeStrings(lang).t('g.$id'));

void main() {
  setUpAll(loadFonts);

  group('hub', () {
    testWidgets('level-locked card → onNeedMore(level)', (t) async {
      phone(t, size: const Size(360, 1600));
      final c = Calls();
      await show(t, hubWith(c));
      expect(find.text('सिल्वर पर खुलेगा'), findsWidgets);
      await t.tap(card(ArcadeGames.mathDash, 'hi'));
      await t.pump();
      expect(c.needs.single.reason, ArcadeNeedReason.level);
      expect(c.needs.single.levelNeeded, WarriorLevel.silver.index);
      expect(c.needs.single.gameId, ArcadeGames.mathDash);
      await teardownWidget(t);
    });

    testWidgets('not enough coins to unlock → onNeedMore(coins, exact shortfall)', (t) async {
      phone(t, size: const Size(360, 1600));
      final c = Calls();
      await show(t, hubWith(c, coins: 100));
      expect(find.text('बस 50 सिक्के और!'), findsWidgets);
      await t.tap(card(ArcadeGames.mathGym, 'hi'));
      await t.pump();
      expect(c.needs.single.reason, ArcadeNeedReason.coins);
      expect(c.needs.single.coinsShort, 50);
      expect(c.unlocks, isEmpty);
      await teardownWidget(t);
    });

    testWidgets('unlock confirm → onUnlock(id, price); Pro unlocks for 0', (t) async {
      phone(t, size: const Size(360, 1600));
      final c = Calls();
      await show(t, hubWith(c, coins: 200));
      await t.tap(card(ArcadeGames.mathGym, 'hi'));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('खोलें'));
      await t.pump(const Duration(milliseconds: 300));
      expect(c.unlocks, [(ArcadeGames.mathGym, 150)]);

      final c2 = Calls();
      await show(t, hubWith(c2, coins: 0, pro: true));
      // मुफ़्त (Pro) = पूछने वाली खिड़की नहीं, सीधे खुलता है (समीक्षा 08)
      await t.tap(card(ArcadeGames.sentenceBuilder, 'hi'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('खोलें'), findsNothing);
      expect(c2.unlocks, [(ArcadeGames.sentenceBuilder, 0)]);
      await teardownWidget(t);
    });

    testWidgets('fun cap: 10 + bonus shown; cap reached blocks fun games only', (t) async {
      phone(t, size: const Size(360, 1800));
      final c = Calls();
      const u = {ArcadeGames.mathDash, ArcadeGames.mathGym};
      await show(t, hubWith(c, level: WarriorLevel.gold, coins: 500, unlocked: u, minutes: 15, bonus: 5));
      expect(find.text('आज का खेल-समय पूरा — चलिए पढ़ाई पर'), findsOneWidget);
      expect(find.text('15 / 15 मिनट खेले'), findsOneWidget);
      await t.tap(card(ArcadeGames.mathDash, 'hi'));
      await t.pump();
      expect(c.needs.single.reason, ArcadeNeedReason.timeCap);
      expect(c.starts, isEmpty);

      final c2 = Calls();
      await show(t, hubWith(c2, level: WarriorLevel.gold, coins: 500, unlocked: u, minutes: 3, bonus: 5));
      expect(find.text('आज 15 मिनट खेल सकते हैं'), findsOneWidget);
      final c3 = Calls();
      await show(t, hubWith(c3, lang: 'en', level: WarriorLevel.gold, unlocked: u, minutes: 3, pro: true));
      expect(find.text('You can play 60 min today'), findsOneWidget);
      expect(find.text('Free'), findsWidgets, reason: 'Pro: energy shows Free');
      await teardownWidget(t);
    });

    testWidgets('fallback message when the host gives no onNeedMore', (t) async {
      phone(t, size: const Size(360, 1600));
      final c = Calls();
      await show(t, hubWith(c, coins: 100, handler: false, proOffer: true));
      await t.tap(card(ArcadeGames.mathGym, 'hi'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('सिक्के कम हैं — पढ़ाई करके सिक्के कमाएँ'), findsOneWidget);
      expect(find.text('बस 50 सिक्के और चाहिए'), findsOneWidget);
      expect(find.text('या Pro में सारे खेल बिना सिक्कों के'), findsOneWidget);
      expect(find.text('पढ़ाई करें'), findsOneWidget);
      await t.tap(find.text('पढ़ाई करें'), warnIfMissed: true);
      await t.pump(const Duration(milliseconds: 400));
      expect(c.earn, isTrue);
      await teardownWidget(t);
    });

    testWidgets('filter chips: मज़ेदार shows fun games only, हिंदी shows the vocab game', (t) async {
      phone(t, size: const Size(360, 2200));
      final c = Calls();
      await show(t, hubWith(c));
      final chips = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right);
      await t.scrollUntilVisible(find.byKey(const ValueKey('arcade_filter_fun')), 120, scrollable: chips);
      await t.pump(const Duration(seconds: 1)); // let the fling settle, or the tap only stops it
      await t.tap(find.byKey(const ValueKey('arcade_filter_fun')));
      await t.pump();
      expect(card(ArcadeGames.mathGym, 'hi'), findsNothing);
      expect(card(ArcadeGames.mathDash, 'hi'), findsOneWidget);
      expect(card(ArcadeGames.monsterBattle, 'hi'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const ValueKey('arcade_filter_hindi')), -120, scrollable: chips);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(const ValueKey('arcade_filter_hindi')));
      await t.pump();
      expect(card(ArcadeGames.vocabBuilder, 'hi'), findsOneWidget);
      expect(card(ArcadeGames.mathDash, 'hi'), findsNothing);
      expect(find.text('खेल से सिक्के नहीं मिलते · मज़ेदार खेलों का समय पढ़ाई में नहीं गिना जाता'), findsOneWidget);
      await teardownWidget(t);
    });

    testWidgets('playable fun game: energy spent, game opens, result reported on leave', (t) async {
      phone(t, size: const Size(360, 1900));
      final c = Calls();
      await show(t, hubWith(c, level: WarriorLevel.gold, coins: 500, unlocked: {ArcadeGames.mathDash}, progress: sampleProgress(howToSeen: false)));
      await t.tap(card(ArcadeGames.mathDash, 'hi'));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 600));
      expect(c.starts, [(ArcadeGames.mathDash, 15)]);
      expect(find.byType(MathDashScreen), findsOneWidget);
      await t.tap(find.text('समझ गया, शुरू करें!'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.byTooltip('back').evaluate().isEmpty ? find.byIcon(Icons.arrow_back_rounded).first : find.byTooltip('back'));
      await t.pump(const Duration(milliseconds: 800));
      expect(c.ended.single.$1, ArcadeGames.mathDash);
      expect(c.ended.single.$2.countsAsStudy, isFalse);
      await teardownWidget(t);
    });
  });

  group('energy, mission, time', () {
    ArcadeConfig cfg(Calls c, {int coins = 100, bool pro = false, int? funLeft}) => ArcadeConfig(
      lang: 'hi',
      level: WarriorLevel.gold,
      spendableCoins: coins,
      progress: ArcadeProgress(),
      onStartPlay: (id, e) async {
        c.starts.add((id, e));
        return true;
      },
      onResult: (id, r) => c.ended.add((id, r)),
      onNeedMore: c.needs.add,
      isPro: pro,
      funSecondsLeft: funLeft,
      now: testNow,
      haptics: false,
    );

    test('learning modes charge 5/5/10; short coins → onNeedMore(coins, short)', () async {
      final c = Calls();
      final env = ArcadeLauncher.makeEnv(ArcadeGames.mathGym, cfg(c, coins: 12));
      expect(await env.charge(ArcadePlayMode.learn), isTrue);
      expect(await env.charge(ArcadePlayMode.test), isFalse);
      expect(c.starts, [(ArcadeGames.mathGym, 5)]);
      expect(c.needs.single.reason, ArcadeNeedReason.coins);
      expect(c.needs.single.coinsShort, 3, reason: '7 left, test costs 10');
    });

    test('Pro: 0 coins, host not asked for learning modes', () async {
      final c = Calls();
      final env = ArcadeLauncher.makeEnv(ArcadeGames.vocabBuilder, cfg(c, coins: 0, pro: true));
      expect(await env.charge(ArcadePlayMode.test), isTrue);
      expect(c.starts, isEmpty);
      expect(c.needs, isEmpty);
    });

    test('mission mode: free until done, then the normal table; result says missionDone + study', () async {
      final c = Calls();
      final task = ArcadeMissionTask.forDay(ArcadeProgress(), testNow);
      final env = ArcadeLauncher.makeEnv(task.gameId, cfg(c, coins: 50), mission: task);
      expect(await env.charge(ArcadePlayMode.test), isTrue);
      expect(await env.charge(ArcadePlayMode.practice), isTrue);
      expect(c.starts, isEmpty, reason: 'mission costs 0');
      env.checkMission(testFinished: true);
      expect(env.missionDone, isTrue);
      expect(await env.charge(ArcadePlayMode.test), isTrue);
      expect(c.starts.single.$2, 10, reason: 'after the mission the normal table applies');
      env.report();
      final r = c.ended.single.$2;
      expect(r.missionDone, isTrue);
      expect(r.countsAsStudy, isTrue);
    });

    test('mission: 10 active minutes also count', () {
      final c = Calls();
      final task = ArcadeMissionTask.forDay(ArcadeProgress(), testNow);
      final env = ArcadeLauncher.makeEnv(task.gameId, cfg(c), mission: task);
      env.clock.add(const Duration(minutes: 9, seconds: 59));
      env.checkMission();
      expect(env.missionDone, isFalse);
      env.clock.add(const Duration(seconds: 1));
      env.checkMission();
      expect(env.missionDone, isTrue);
    });

    testWidgets('fun game with no time left → onNeedMore(timeCap) and nothing spent', (t) async {
      phone(t);
      final c = Calls();
      late BuildContext ctx;
      await show(
        t,
        Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox();
          },
        ),
      );
      await ArcadeLauncher.open(ctx, ArcadeGames.mathDash, cfg(c, coins: 100, funLeft: 0));
      expect(c.needs.single.reason, ArcadeNeedReason.timeCap);
      expect(c.starts, isEmpty);
      await teardownWidget(t);
    });

    testWidgets('time runs out mid-play: the round finishes, then the play ends with timeUp', (t) async {
      phone(t);
      final env = makeEnv(ArcadeGames.mathDash, 'hi', funSecondsLeft: 0);
      ArcadeResult? got;
      final e2 = ArcadeEnv(
        gameId: env.gameId,
        lang: 'hi',
        progress: sampleProgress(),
        funSecondsLeft: 0,
        haptics: false,
        reduceMotion: true,
        seed: 4,
        onResult: (r) => got = r,
      );
      await show(t, MathDashScreen(env: e2, debugDistance: 100, debugAsking: true));
      final st = t.state(find.byType(MathDashScreen)) as dynamic;
      final q = st.debugQuestion();
      await t.tap(find.text(q.answer.show('hi') as String).first);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 800));
      expect(got?.timeUp, isTrue);
      expect(got?.correct, 1, reason: 'the current round was finished first');
      expect(find.text('आज का खेल-समय पूरा — अब पढ़ाई पर चलें'), findsOneWidget);
      await teardownWidget(t);
    });
  });

  testWidgets('Math Grid out of time: banner, the puzzle may be finished within 2 minutes, then it ends with timeUp', (t) async {
    phone(t);
    ArcadeResult? got;
    final env = ArcadeEnv(
      gameId: ArcadeGames.mathGrid,
      lang: 'hi',
      progress: sampleProgress(),
      funSecondsLeft: 0,
      haptics: false,
      reduceMotion: true,
      seed: 5,
      onResult: (r) => got = r,
    );
    await show(t, MathGridScreen(env: env, debugSize: 4));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('आज का खेल-समय पूरा — यह पहेली पूरी कर लें'), findsOneWidget);
    expect(got, isNull, reason: 'not cut off mid-puzzle');
    env.clock.add(const Duration(seconds: 121));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 200));
    expect(got?.timeUp, isTrue);
    await teardownWidget(t);
  });

  group('learning games', () {
    testWidgets('Math Gym test: all correct and fast → passed, 3 stars, next level unlocked', (t) async {
      phone(t);
      ArcadeProgress? saved;
      final env = ArcadeEnv(
        gameId: ArcadeGames.mathGym,
        lang: 'en',
        progress: ArcadeProgress(),
        onProgress: (p) => saved = p,
        haptics: false,
        reduceMotion: true,
        seed: 1,
      );
      final items = [
        for (var i = 0; i < 10; i++)
          McqItem(
            prompt: '2 × ${i + 2}',
            options: ['${2 * (i + 2)}', '${2 * (i + 2) + 1}', '${2 * (i + 2) + 3}', '${2 * (i + 2) + 5}'],
            answer: 0,
            numeric: true,
          ),
      ];
      await show(t, GymRunPage(env: env, track: gymTrack('mul'), level: 0, test: true, items: items));
      for (var i = 0; i < 10; i++) {
        await t.tap(find.text('${2 * (i + 2)}').first);
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 600));
      }
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Level passed!'), findsOneWidget);
      expect(find.text('Next level unlocked!'), findsOneWidget);
      expect(saved!.track('gym.mul').unlocked, 1);
      expect(saved!.track('gym.mul').starsAt(0), 3);
      await teardownWidget(t);
    });

    testWidgets('Sentence Builder: right order → clap + confetti + Hindi; wrong order → hint', (t) async {
      phone(t);
      final sound = FakeSound();
      final env = ArcadeEnv(
        gameId: ArcadeGames.sentenceBuilder,
        lang: 'hi',
        progress: ArcadeProgress(),
        sound: sound,
        haptics: false,
        reduceMotion: true,
        seed: 3,
      );
      final item = kGrammarTopics[0].sentences[6]; // "They work very hard."
      await show(t, SbPlayPage(env: env, level: 0, timed: false, items: [item]));
      final p = SentencePuzzle(item);
      // wrong first: tap tiles in reverse order
      String textOf(int k) => (t.widget(find.descendant(of: find.byKey(ValueKey('pool_$k')), matching: find.byType(Text))) as Text).data!;
      final words = {for (var k = 0; k < p.tiles.length; k++) k: textOf(k)};
      for (final w in p.tiles.reversed) {
        final k = words.entries.firstWhere((e) => e.value == w).key;
        await t.tap(find.byKey(ValueKey('pool_$k')));
        await t.pump();
      }
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Fix the order — start from the red word'), findsOneWidget);
      expect(sound.played, contains(Sfx.afsos));
      // clear and build the right order
      await t.tap(find.text('सब हटाएँ'));
      await t.pump();
      final used = <int>{};
      for (final w in p.tiles) {
        final k = words.entries.firstWhere((e) => e.value == w && !used.contains(e.key)).key;
        used.add(k);
        await t.tap(find.byKey(ValueKey('pool_$k')));
        await t.pump();
      }
      await t.pump(const Duration(milliseconds: 500));
      expect(sound.played, contains(Sfx.clap));
      expect(find.text('Perfect!'), findsOneWidget);
      expect(find.text(item.hi), findsWidgets);
      expect(env.progress.review.containsKey('sent:${item.id}'), isTrue, reason: 'missed on the first try → review queue');
      await teardownWidget(t);
    });
  });

  group('synth', () {
    test('applause: layered short noise bursts with random timing, valid WAV', () {
      final a = SfxSynth.applause(seed: 1);
      expect(a.length, closeTo(SfxSynth.sampleRate * 1.8, 2));
      // count onsets (rising edges above a threshold) → many separate claps
      var onsets = 0;
      var prev = 0.0;
      const win = 110; // 5 ms
      for (var i = 0; i + win < a.length; i += win) {
        var e = 0.0;
        for (var j = i; j < i + win; j++) {
          e += a[j].abs();
        }
        e /= win;
        if (e > 0.06 && prev <= 0.06) onsets++;
        prev = e;
      }
      expect(onsets, greaterThan(15));
      expect(SfxSynth.applause(seed: 2), isNot(equals(a)), reason: 'random timing');
      final w = SfxSynth.wav(Sfx.clap);
      expect(String.fromCharCodes(w.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(w.sublist(8, 12)), 'WAVE');
      for (final s in Sfx.values) {
        final x = SfxSynth.render(s);
        expect(x.any((v) => v.abs() > 0.05), isTrue, reason: '$s is audible');
        expect(x.every((v) => v.abs() <= 1.0), isTrue, reason: '$s does not clip');
      }
    });
  });
}
