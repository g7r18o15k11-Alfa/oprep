import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

final _ph = RegExp(r'\{(\w+)\}');

void main() {
  test('hi/en parity: both present, same placeholders', () {
    for (final e in kArcadeStrings.entries) {
      final (hi, en) = e.value;
      expect(hi.trim(), isNotEmpty, reason: e.key);
      expect(en.trim(), isNotEmpty, reason: e.key);
      Set<String> ph(String s) => {for (final m in _ph.allMatches(s)) m.group(1)!};
      expect(ph(hi), ph(en), reason: 'placeholders differ: ${e.key}');
    }
  });

  test('every game, track, level and trick has its text', () {
    for (final g in kArcadeCatalog) {
      for (final k in ['g.${g.id}', 'gd.${g.id}', 'how.${g.id}.1', 'how.${g.id}.2', 'how.${g.id}.3']) {
        expect(kArcadeStrings.containsKey(k), isTrue, reason: k);
      }
    }
    for (final t in kGymTracks) {
      expect(kArcadeStrings.containsKey('gym.track.${t.id}'), isTrue);
      if (t.id != 'tricks') expect(kArcadeStrings.containsKey('gym.rule.${t.id}'), isTrue);
      for (var l = 0; l < t.levels.length; l++) {
        expect(kArcadeStrings.containsKey('gym.lv.${t.id}.$l'), isTrue, reason: 'gym.lv.${t.id}.$l');
      }
    }
    for (final id in Tricks.ids) {
      expect(kArcadeStrings.containsKey('gym.rule.$id'), isTrue, reason: id);
    }
    expect(const ArcadeStrings('hi').t('hub.footer1'), contains('खेल से सिक्के नहीं मिलते'));
    expect(const ArcadeStrings('en').f('card.moreCoins', {'n': 40}), 'Just 40 more coins!');
  });
}
