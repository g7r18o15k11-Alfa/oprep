// v0.3.9 (निदेशक): सही = ऊँची होती "डिंग"; 5 लगातार = बड़ा बैनर + बोनस + आवाज़; 10 = और बड़ा + confetti।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/ui/env.dart';
import 'package:oprep_arcade/src/ui/fx.dart';
import 'helpers.dart';

class _Sound implements ArcadeSound {
  final played = <Sfx>[];
  @override
  Future<void> play(Sfx s) async => played.add(s);
  @override
  Future<void> dispose() async {}
}

DrillItem _q(int i) => DrillItem(id: 'q$i', prompt: '$i + 1 = ?', options: ['${i + 1}', '${i + 50}', '${i + 60}', '${i + 70}'], correctIndex: 0, subject: 'math');
Finder _opt(String text) => find.descendant(of: find.byType(PressButton), matching: find.text(text));

void main() {
  setUpAll(loadFonts);

  testWidgets('ding rises a semitone per answer in a row; 5 → big banner with coins + voice; 10 → bigger + confetti', (t) async {
    final sound = _Sound();
    final said = <String>[];
    final env = ArcadeEnv(
      gameId: ArcadeGames.fastFire,
      lang: 'hi',
      progress: sampleProgress(),
      sound: sound,
      haptics: false,
      reduceMotion: true,
      now: testNow,
      seed: 1,
      hooks: ArcadeStudyHooks(speak: (text, lang) async => said.add(text)),
    );
    phone(t, size: const Size(360, 800));
    final src = ListDrillSource(id: 'test', titleHi: 'टेस्ट', subject: 'math', list: [for (var i = 0; i < 12; i++) _q(i)], kind: DrillKind.fact, shuffle: false);
    await show(t, DrillPlayPage(env: env, source: src, config: DrillPlayConfig(recordKey: 'r', title: 'टेस्ट', roundSize: 12, shields: null, streakCoins: (n) => n == 5 ? 10 : (n == 10 ? 20 : 0))));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await t.tap(_opt('${i + 1}'));
      await t.pump(const Duration(milliseconds: 50));
      expect(sound.played.where((s) => s.name.startsWith('ding')).last, Sfx.values[Sfx.ding0.index + (i).clamp(0, 7)], reason: 'answer ${i + 1}');
      if (i == 4) {
        expect(find.byType(BigStreakBanner), findsOneWidget);
        expect(find.text('🔥 5 STREAK!'), findsOneWidget);
        expect(find.textContaining('बोनस +10 ₵'), findsOneWidget);
      }
      if (i == 9) {
        expect(find.text('⚡ 10 STREAK!'), findsOneWidget);
        expect(find.textContaining('बोनस +20 ₵'), findsOneWidget);
      }
      await t.pump(const Duration(milliseconds: 2400));
    }
    expect(said, containsAllInOrder(['शाबाश! लगातार पाँच सही', 'ज़बरदस्त! लगातार दस सही!']));
    await teardownWidget(t);
  });
}
