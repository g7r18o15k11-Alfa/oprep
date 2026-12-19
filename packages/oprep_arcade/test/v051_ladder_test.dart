// v0.5.1 (निदेशक, APK v0.5.0 फ़ीडबैक 19 दिसं): शब्द-भंडार की सीढ़ी, असली गतिविधि के नाम, टैब-भाषा के नाम,
// फ़्लैश कार्ड के इफ़ेक्ट + संगीत, MCQ की सुनहरी पट्टी।
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/math_gym.dart';
import 'package:oprep_arcade/src/games/vocab_builder.dart';
import 'package:oprep_arcade/src/ui/learning.dart';

import 'helpers.dart';

(ArcadeStudyHooks, FakeMusicPort) musicHooks() {
  final port = FakeMusicPort();
  return (ArcadeStudyHooks(music: GameMusic(port, enabled: () => true, renderer: (s) async => [Uint8List(2)])), port);
}

Finder stage(String title) => find.descendant(of: find.byType(WindingPath), matching: find.text(title)).first;

void main() {
  setUpAll(loadFonts);

  group('सीढ़ी: स्टेज छूने पर popup', () {
    testWidgets('खुला स्टेज 1 छूते ही 3 बटन वाला popup — फ़्लैश कार्ड्स / मैचिंग / MCQ', (t) async {
      phone(t);
      final env = makeEnv(ArcadeGames.vocabBuilder, 'hi');
      await show(t, VbTrackPage(env: env, track: vocabTrack('en.syn')));
      expect(find.byKey(const ValueKey('mode_sheet')), findsNothing);
      // नीचे की पट्टी पर संकेत "इनमें से चुनें"
      expect(find.byKey(const ValueKey('dock_hint')), findsOneWidget);
      expect(find.text('इनमें से चुनें'), findsOneWidget);
      // स्टेज 1 (पहले से चुना हुआ) — पहले इस पर कुछ नहीं होता था
      await t.tap(stage('सेट 1'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final sheet = find.byKey(const ValueKey('mode_sheet'));
      expect(sheet, findsOneWidget);
      for (final l in ['फ़्लैश कार्ड्स', 'मैचिंग', 'MCQ']) {
        expect(find.descendant(of: sheet, matching: find.text(l)), findsOneWidget, reason: l);
      }
      // पुराने नाम कहीं नहीं
      for (final l in ['सीखें', 'अभ्यास', 'परीक्षा']) {
        expect(find.text(l), findsNothing, reason: l);
      }
      // popup का "फ़्लैश कार्ड्स" → फ़्लैश कार्ड पन्ना
      await t.tap(find.descendant(of: sheet, matching: find.byKey(const ValueKey('mode_learn'))));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(VbLearnPage), findsOneWidget);
      await teardownWidget(t);
    });

    testWidgets('बंद स्टेज: popup नहीं, छोटा संदेश "पहले पिछला स्टेज पूरा करें"', (t) async {
      phone(t);
      final env = makeEnv(ArcadeGames.vocabBuilder, 'hi');
      await show(t, VbTrackPage(env: env, track: vocabTrack('en.syn')));
      // sampleProgress: en.syn unlocked = 2 → स्टेज 4 बंद
      await t.tap(stage('सेट 4'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('mode_sheet')), findsNothing);
      expect(find.text('पहले पिछला स्टेज पूरा करें'), findsOneWidget);
      await teardownWidget(t);
    });

    testWidgets('वाक्य/वर्तनी वाले खेल में अभ्यास = "अभ्यास MCQ" (मैचिंग नहीं होती)', (t) async {
      phone(t);
      final env = makeEnv(ArcadeGames.vocabBuilder, 'hi');
      await show(t, VbTrackPage(env: env, track: vocabTrack('hi.var')));
      await t.tap(stage('सेट 1'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final sheet = find.byKey(const ValueKey('mode_sheet'));
      expect(find.descendant(of: sheet, matching: find.text('अभ्यास MCQ')), findsOneWidget);
      expect(find.text('मैचिंग'), findsNothing);
      await teardownWidget(t);
    });

    testWidgets('गणित-शाला की सीढ़ी भी: स्टेज छुएँ = popup', (t) async {
      phone(t);
      final env = makeEnv(ArcadeGames.mathGym, 'hi');
      await show(t, GymTrackPage(env: env, track: gymTrack('mul')));
      await t.tap(stage(const ArcadeStrings('hi').t('gym.lv.mul.0')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('mode_sheet')), findsOneWidget);
      await teardownWidget(t);
    });
  });

  group('टैब-भाषा के नाम', () {
    test('अंग्रेज़ी टैब: केवल "Synonyms" (हिंदी नाम अलग, dim के लिए); हिंदी टैब: हिंदी नाम पहले', () {
      final syn = vocabTrack('en.syn');
      expect(syn.name, 'Synonyms');
      expect(syn.altName('hi'), 'समानार्थी');
      expect(syn.altName('en'), isNull);
      final par = vocabTrack('hi.par');
      expect(par.name, 'पर्यायवाची');
      expect(par.altName('hi'), isNull);
      expect(par.altName('en'), 'Hindi synonyms');
      for (final t in kVocabTracks.where((t) => t.lang == 'en')) {
        expect(RegExp(r'[\u0900-\u097F]').hasMatch(t.name), isFalse, reason: '${t.id}: अंग्रेज़ी टैब पर हिंदी नहीं');
      }
    });

    testWidgets('हिंदी UI, अंग्रेज़ी टैब: "समानार्थी (Synonyms)" नहीं दिखता', (t) async {
      phone(t);
      await show(t, VbHome(env: makeEnv(ArcadeGames.vocabBuilder, 'hi'), initialLang: 'en'));
      expect(find.textContaining('समानार्थी (Synonyms)', findRichText: true), findsNothing);
      expect(find.textContaining('Synonyms', findRichText: true), findsOneWidget);
      await teardownWidget(t);
    });
  });

  group('फ़्लैश कार्ड', () {
    testWidgets('खुलते ही शांत संगीत, 🎵 से बंद/चालू (याद रहता है), पन्ना छोड़ते ही बंद', (t) async {
      phone(t);
      final (hooks, port) = musicHooks();
      final env = makeEnv(ArcadeGames.vocabBuilder, 'hi', hooks: hooks);
      await show(t, VbLearnPage(env: env, track: vocabTrack('en.syn'), level: 0));
      expect(port.calls.where((c) => c.startsWith('play:focus')), isNotEmpty);
      await t.tap(find.byKey(const ValueKey('music_toggle')));
      await t.pump();
      expect(env.progress.studyMusicOn, isFalse);
      expect(port.calls.last, 'stop');
      expect(ArcadeProgress.fromJson(env.progress.toJson()).studyMusicOn, isFalse);
      await t.tap(find.byKey(const ValueKey('music_toggle')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(port.calls.where((c) => c.startsWith('play:focus')).length, 2);
      await t.pumpWidget(const SizedBox());
      expect(port.calls.last, 'stop');
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('छूने पर पलटता (पीछे का चेहरा), "याद है" की लड़ी गिनती', (t) async {
      phone(t);
      final env = makeEnv(ArcadeGames.vocabBuilder, 'hi');
      await show(t, VbLearnPage(env: env, track: vocabTrack('en.syn'), level: 0));
      expect(find.byKey(const ValueKey('vb_face_front')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('vb_flashcard')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('vb_face_back')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('vb_known')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('vb_known')));
      await t.pump();
      expect(find.text('लगातार 2'), findsOneWidget);
      expect(find.text('कार्ड 3 / 10'), findsOneWidget);
      await teardownWidget(t);
    });
  });

  testWidgets('MCQ: सुनहरी "प्रश्न n / N" पट्टी और तेज़ संगीत (परीक्षा)', (t) async {
    phone(t);
    final (hooks, port) = musicHooks();
    final env = makeEnv(ArcadeGames.vocabBuilder, 'hi', hooks: hooks);
    await show(t, VbTestPage(env: env, track: vocabTrack('en.syn'), level: 0));
    expect(find.byKey(const ValueKey('mcq_band')), findsOneWidget);
    expect(port.calls.where((c) => c.startsWith('play:race')), isNotEmpty);
    await teardownWidget(t);
  });
}
