// v0.5.1 proof: शब्द-भंडार (नक्शा + popup, फ़्लैश कार्ड, मैचिंग, MCQ), वाक्य-बनाओ, गणित-शाला/ग्रिड — hi 360, hi 320, en 360।
// चलाएँ: flutter test --update-goldens test/v051_golden_test.dart   (PNG: test/goldens/v051/, gitignored)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/math_grid.dart';
import 'package:oprep_arcade/src/games/math_gym.dart';
import 'package:oprep_arcade/src/games/sentence_builder.dart';
import 'package:oprep_arcade/src/games/vocab_builder.dart';
import 'package:oprep_arcade/src/ui/env.dart';
import 'package:oprep_arcade/src/ui/learning.dart';

import 'helpers.dart';

Future<void> _shot(WidgetTester t, String name, Size size, Widget w, {Future<void> Function()? then, Duration settle = const Duration(milliseconds: 400)}) async {
  phone(t, size: size);
  await show(t, w, settle: settle);
  if (then != null) await then();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v051/$name.png'));
  expect(t.takeException(), isNull, reason: 'no overflow / errors in $name');
  await teardownWidget(t);
}

void main() {
  setUpAll(loadFonts);

  for (final (tag, lang, size) in [('hi360', 'hi', Size(360, 640)), ('hi320', 'hi', Size(320, 640)), ('en360', 'en', Size(360, 640))]) {
    group(tag, () {
      ArcadeEnv vb() => makeEnv(ArcadeGames.vocabBuilder, lang);
      testWidgets('vb home en tab', (t) => _shot(t, '${tag}_01_शब्द-भंडार_अंग्रेज़ी', size, VbHome(env: vb(), initialLang: 'en')));
      testWidgets('vb home hi tab', (t) => _shot(t, '${tag}_02_शब्द-भंडार_हिंदी', size, VbHome(env: vb(), initialLang: 'hi')));
      testWidgets('vb ladder', (t) => _shot(t, '${tag}_03_सीढ़ी', size, VbTrackPage(env: vb(), track: vocabTrack('en.syn'))));
      testWidgets('vb ladder popup', (t) async {
        await _shot(
          t,
          '${tag}_04_सीढ़ी_popup',
          size,
          VbTrackPage(env: vb(), track: vocabTrack('en.syn')),
          then: () async {
            await t.tap(find.descendant(of: find.byType(WindingPath), matching: find.text(ArcadeStrings(lang).f('vb.set', {'n': 1}))).first);
            await t.pump();
            await t.pump(const Duration(milliseconds: 500));
          },
        );
      });
      testWidgets('vb ladder locked', (t) async {
        await _shot(
          t,
          '${tag}_05_सीढ़ी_बंद_स्टेज',
          size,
          VbTrackPage(env: vb(), track: vocabTrack('en.syn')),
          then: () async {
            await t.tap(find.descendant(of: find.byType(WindingPath), matching: find.text(ArcadeStrings(lang).f('vb.set', {'n': 4}))).first);
            await t.pump();
            await t.pump(const Duration(milliseconds: 500));
          },
        );
      });
      testWidgets('vb flash front', (t) => _shot(t, '${tag}_06_फ़्लैश_कार्ड', size, VbLearnPage(env: vb(), track: vocabTrack('en.syn'), level: 0, debugStreak: 3)));
      testWidgets(
        'vb flash back',
        (t) => _shot(t, '${tag}_07_फ़्लैश_कार्ड_पलटा', size, VbLearnPage(env: vb(), track: vocabTrack('hi.muh'), level: 0, debugFlipped: true)),
      );
      testWidgets(
        'vb match',
        (t) => _shot(
          t,
          '${tag}_08_मैचिंग',
          size,
          VbPracticePage(env: vb(), track: vocabTrack(lang == 'hi' ? 'hi.par' : 'en.ant'), level: 0, debugMatched: const {0}, debugSelected: 2),
        ),
      );
      testWidgets(
        'vb mcq',
        (t) => _shot(t, '${tag}_09_MCQ', size, VbTestPage(env: vb(), track: vocabTrack('en.idm'), level: 0, debugAnswered: 1), settle: const Duration(milliseconds: 900)),
      );
      testWidgets('sb levels', (t) => _shot(t, '${tag}_10_वाक्य-बनाओ', size, SbHome(env: makeEnv(ArcadeGames.sentenceBuilder, lang))));
      testWidgets(
        'sb learn',
        (t) => _shot(t, '${tag}_11_वाक्य-बनाओ_सीखें', size, SbLearnPage(env: makeEnv(ArcadeGames.sentenceBuilder, lang), topic: kGrammarTopics[1])),
      );
      testWidgets(
        'sb practice',
        (t) => _shot(
          t,
          '${tag}_12_वाक्य-बनाओ_अभ्यास',
          size,
          SbPlayPage(
            env: makeEnv(ArcadeGames.sentenceBuilder, lang),
            level: 1,
            timed: false,
            items: [kGrammarTopics[1].sentences[1]],
            debugPlaced: const [0, 1, 2],
          ),
        ),
      );
      testWidgets('gym track', (t) => _shot(t, '${tag}_13_गणित-शाला_सीढ़ी', size, GymTrackPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'))));
      testWidgets(
        'gym tables',
        (t) => _shot(t, '${tag}_14_गणित-शाला_पहाड़े', size, GymLearnPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'), level: 0, initialPage: 5)),
      );
      testWidgets(
        'gym test',
        (t) => _shot(t, '${tag}_15_गणित-शाला_परीक्षा', size, GymRunPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'), level: 1, test: true)),
      );
      testWidgets(
        'grid',
        (t) => _shot(t, '${tag}_16_गणित-ग्रिड', size, MathGridScreen(env: makeEnv(ArcadeGames.mathGrid, lang), debugSize: 6, debugFill: 15, debugNotes: true)),
      );
    });
  }
}
