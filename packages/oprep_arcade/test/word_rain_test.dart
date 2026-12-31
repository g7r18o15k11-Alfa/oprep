import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

void main() {
  for (final lang in ['en', 'hi']) {
    group('शब्द-बारिश content ($lang)', () {
      final items = rainItems(lang);

      test('counts', () {
        expect(items.length, lang == 'en' ? greaterThanOrEqualTo(300) : greaterThanOrEqualTo(150));
        final ids = items.map((i) => i.id).toSet();
        expect(ids.length, items.length, reason: 'ids are unique');
        final texts = items.map((i) => i.text).toSet();
        expect(texts.length, items.length, reason: 'no duplicate sentence');
      });

      test('every item is well-formed (frame cues, lexicon, allow-lists)', () {
        final bad = <String>[];
        for (final it in items) {
          final p = RainCheck.problems(it.spec);
          if (p.isNotEmpty) bad.add('${it.id} "${it.text}": ${p.join('; ')}');
        }
        expect(bad, isEmpty, reason: bad.join('\n'));
      });

      test('exactly one option fits each gap: the answer; no distractor is acceptable', () {
        final bad = <String>[];
        for (final it in items) {
          if (!RainCheck.acceptable(it.spec, it.answer)) bad.add('${it.id}: answer "${it.answer}" not acceptable in "${it.text}"');
          for (final d in it.distractors) {
            if (RainCheck.acceptable(it.spec, d)) bad.add('${it.id}: distractor "$d" is ALSO acceptable in "${it.text}"');
          }
          if (it.options.toSet().length != it.options.length) bad.add('${it.id}: duplicate options ${it.options}');
          if (it.distractors.length < 2) bad.add('${it.id}: needs ≥ 2 wrong options, has ${it.distractors}');
        }
        expect(bad, isEmpty, reason: bad.join('\n'));
      });

      test('the full sentence is the gap filled with the answer', () {
        for (final it in items) {
          expect(it.full.contains('_'), isFalse, reason: it.id);
          expect(it.full, contains(it.answer), reason: it.id);
        }
      });

      test('every level has items and a learn card in both UI languages', () {
        for (final l in rainLevels(lang)) {
          if (l.isBuilder) {
            expect(builderItems(l.builder, ui: 'hi', tier: 3).length, greaterThanOrEqualTo(12), reason: l.id);
          } else if (!l.irregular) {
            expect(rainLevelItems(l).length, greaterThanOrEqualTo(12), reason: l.id);
          }
          for (final ui in ['hi', 'en']) {
            expect(l.lesson.title(ui), isNotEmpty);
            expect(l.lesson.rule(ui).length, greaterThan(20));
          }
          expect(l.lesson.examples.length, greaterThanOrEqualTo(2));
          for (final e in l.lesson.examples) {
            expect(lessonSpans(e).any((s) => s.$2.isNotEmpty), isTrue, reason: 'colour-coded example in ${l.id}');
          }
        }
      });
    });
  }

  test('English average wrong options ≈ 4+ (close forms)', () {
    final items = rainItems('en');
    final avg = items.fold<int>(0, (a, i) => a + i.distractors.length) / items.length;
    expect(avg, greaterThan(3.5));
  });

  test('the checker catches a wrong frame / an acceptable distractor', () {
    // "went" is acceptable with "yesterday": a past item must reject "goes"…
    const past = RainSpec(RainKind.verb, 'Yesterday I _ home.', 'went', key: 'go', frame: 'past');
    expect(RainCheck.acceptable(past, 'went'), isTrue);
    expect(RainCheck.acceptable(past, 'goes'), isFalse);
    // …and "every day" alone does not pin the present (past is possible) → problem reported.
    const loose = RainSpec(RainKind.verb, 'She _ to school every day.', 'goes', key: 'go', frame: 's');
    expect(RainCheck.problems(loose), isNotEmpty);
    // A two-object verb after "is" admits a passive V3 → rejected.
    const ditr = RainSpec(RainKind.verb, 'She is _ a book.', 'giving', key: 'give', frame: 'ing');
    expect(RainCheck.acceptable(ditr, 'given'), isTrue);
    expect(RainCheck.problems(ditr), isNotEmpty);
    // "good in maths" is in the allow-list → "in" can never be a distractor for good _.
    const good = RainSpec(RainKind.prep, 'She is good _ maths.', 'at', key: 'good', distractors: ['in']);
    expect(RainCheck.acceptable(good, 'in'), isTrue);
    // Hindi: का agrees with a masculine singular noun, की with a feminine one.
    const g = RainSpec(RainKind.hiGen, 'यह राम _ घर है।', 'का');
    expect(RainCheck.acceptable(g, 'का'), isTrue);
    expect(RainCheck.acceptable(g, 'की'), isFalse);
    expect(RainCheck.acceptable(g, 'के'), isFalse);
  });

  test('irregular-verb trainer: answer is the asked form, options are the verb\'s forms', () {
    final items = irregularItems(Random(1));
    expect(items.length, greaterThan(40));
    for (final it in items) {
      expect(it.isValid, isTrue, reason: it.id);
      final base = it.id.split('.')[1];
      final v = kVerbs[base]!;
      expect(it.answer, it.id.endsWith('v2') ? v.past : v.v3);
      expect(it.options.every(v.distinct.contains), isTrue);
    }
  });

  test('rain level source: tiers change the number of falling words; rule + speech present', () async {
    final src = RainLevelSource(kRainLevelsEn.first, index: 0, ui: 'hi');
    final t1 = await src.items(count: 12, lang: 'hi', rnd: Random(2), tier: 1);
    final t3 = await src.items(count: 12, lang: 'hi', rnd: Random(2), tier: 3);
    expect(t1.length, 12);
    expect(t1.every((i) => i.options.length == 3), isTrue);
    expect(t3.every((i) => i.options.length >= 4), isTrue);
    for (final it in [...t1, ...t3]) {
      expect(it.isValid, isTrue);
      expect(it.prompt, contains('____'));
      expect(it.speak, isNot(contains('_')));
      expect(it.speakLang, 'en-IN');
      expect(it.rule, isNotEmpty);
    }
    final hi = await RainLevelSource(kRainLevelsHi.first, index: 0, ui: 'hi').items(count: 5, lang: 'hi', rnd: Random(3));
    expect(hi.first.speakLang, 'hi-IN');
  });

  test('new topics: about 20–25 items each, all checked above', () {
    int n(String lang, String topic) => rainItems(lang).where((i) => i.topic == topic).length;
    for (final t in ['comp', 'voice', 'narr', 'ows']) {
      expect(n('en', t), inInclusiveRange(20, 30), reason: t);
    }
    for (final t in ['kaal', 'vartani']) {
      expect(n('hi', t), inInclusiveRange(20, 30), reason: t);
    }
    expect(kWordRainReviewed, isFalse, reason: 'teacher review pending');
  });

  test('Hindi spelling: answers are certain standard spellings; every distractor a known misspelling', () {
    for (final it in rainItems('hi').where((i) => i.topic == 'vartani')) {
      expect(kHiSpellCorrect, contains(it.answer));
      for (final d in it.distractors) {
        expect(kHiSpellWrong, contains(d));
        expect(kHiSpellCorrect, isNot(contains(d)));
      }
    }
    expect(kHiSpellCorrect.intersection(kHiSpellWrong), isEmpty);
  });

  test('Hindi tense: कल is never used (it means both yesterday and tomorrow); gender is checked', () {
    const masc = RainSpec(RainKind.hiTense, 'पिछले साल राम दिल्ली _।', 'गया', target: 'राम', distractors: ['गई']);
    expect(RainCheck.acceptable(masc, 'गया'), isTrue);
    expect(RainCheck.acceptable(masc, 'गई'), isFalse);
    const kal = RainSpec(RainKind.hiTense, 'कल राम दिल्ली _।', 'गया', target: 'राम', distractors: ['जाएगा']);
    expect(RainCheck.problems(kal), isNotEmpty);
  });

  group('type-b falling sentence-builder', () {
    test('every builder level item is valid; the canonical order is accepted, a swap is not', () {
      for (final l in kRainLevelsEn.where((l) => l.isBuilder)) {
        for (final it in builderItems(l.builder, ui: 'hi', tier: 3)) {
          expect(it.isValid, isTrue, reason: it.id);
          final o = it.order!;
          expect(o.accepts(o.tiles), isTrue);
          final swapped = [...o.tiles];
          final t = swapped[0];
          swapped[0] = swapped[1];
          swapped[1] = t;
          if (swapped[0] != swapped[1]) expect(o.accepts(swapped), isFalse, reason: '${it.id} $swapped');
          expect(it.speak, o.answerText);
          expect(it.rule, startsWith('Meaning: '));
        }
      }
    });
    test('only a final time/place/reason phrase may move to the front (वाक्य बनाओ R2)', () {
      final it = builderItems(const ['ps'], ui: 'en', tier: 3).firstWhere((i) => i.order!.accepted.length == 2);
      final o = it.order!;
      expect(o.accepts(o.accepted[1]), isTrue);
      expect(o.answerText, endsWith('.'));
      expect(o.firstWrong(o.tiles), -1);
      expect(o.firstWrong([o.tiles[0], o.tiles[2], o.tiles[1], ...o.tiles.skip(3)]), 1);
    });
    test('tiers limit the sentence length', () {
      expect(builderItems(const ['sp', 'pc', 'ps'], ui: 'hi', tier: 1).every((i) => i.order!.tiles.length <= 5), isTrue);
      expect(builderItems(const ['sp', 'pc', 'ps'], ui: 'hi', tier: 2).every((i) => i.order!.tiles.length <= 7), isTrue);
      expect(builderItems(const ['sp', 'pc', 'ps'], ui: 'hi', tier: 3).length, 60);
    });
    test('builder items use the builder skin; one comes about every third level', () {
      final it = builderItems(const ['sp'], ui: 'hi').first;
      expect(DrillRules.skinFor(it, DrillSkin.rain), DrillSkin.builder);
      final idx = [
        for (var i = 0; i < kRainLevelsEn.length; i++)
          if (kRainLevelsEn[i].isBuilder) i,
      ];
      expect(idx.length, 4);
      for (var k = 1; k < idx.length; k++) {
        expect(idx[k] - idx[k - 1], lessThanOrEqualTo(5));
      }
    });
  });

  test('v0.3.2 (director): English-game titles are English (even in a Hindi app); Hindi-game titles are Hindi', () {
    final deva = RegExp(r'[\u0900-\u097F]');
    // English grammar game — level titles, course label, sentence-builder topics: no Devanagari at all
    // दौर 2 (19 दिसं 2026): टैब-लेबल ऐप की भाषा में ("अंग्रेज़ी व्याकरण") — हिंदी मोड में अंग्रेज़ी UI-शब्द नहीं;
    // खेल के अंदर के शीर्षक/नियम अंग्रेज़ी ही रहते हैं
    expect(wordRainCourse('en', 'hi').label, 'अंग्रेज़ी व्याकरण');
    expect(wordRainCourse('en', 'en').label, 'English grammar');
    for (final c in [wordRainCourse('en', 'hi'), wordRainCourse('en', 'en')]) {
      for (final l in c.levels) {
        expect(deva.hasMatch(l.lesson.title('hi')), isFalse, reason: '${l.id}: ${l.lesson.title('hi')}');
        expect(deva.hasMatch(l.lesson.rule('hi')), isFalse, reason: l.id);
        // the Hindi app gets ONE short Hindi help line under the English rule
        expect(l.lesson.note('hi'), isNotNull);
        expect(l.lesson.note('en'), isNull);
      }
    }
    for (final t in kGrammarTopics) {
      expect(deva.hasMatch(t.title('hi')), isFalse, reason: t.id);
      expect(deva.hasMatch(t.explain('hi')), isFalse, reason: t.id);
      for (final p in t.parts) {
        expect(deva.hasMatch(p.en), isFalse, reason: '${t.id} ${p.en}');
      }
    }
    expect(kGrammarTopics.first.title('hi'), 'Present Simple');
    expect(kGrammarTopics[1].title('hi'), 'Present Continuous');
    // no Hindi gloss in English titles, e.g. "Present Continuous (चल रहा काम)"
    for (final l in kRainLevelsEn) {
      expect(l.lesson.withContent('en').title('hi').contains('('), l.lesson.titleEn.contains('('), reason: l.id);
    }
    // wrong-answer rule line: English first; Hindi app → a Hindi help line under it
    final it = rainItems('en').first;
    final d = rainDrillItem(it, ui: 'hi', words: 3, rnd: Random(1));
    expect(deva.hasMatch(d.rule!.split('\n').first), isFalse);
    expect(d.rule!.split('\n'), hasLength(2));
    expect(deva.hasMatch(rainDrillItem(it, ui: 'en', words: 3, rnd: Random(1)).rule!), isFalse);
    // Hindi grammar game stays fully Hindi; maths follows the app language
    for (final c in [wordRainCourse('hi', 'hi'), mathRainCourse('hi')]) {
      expect(deva.hasMatch(c.label), isTrue);
      for (final l in c.levels) {
        expect(deva.hasMatch(l.lesson.title('hi')), isTrue, reason: l.id);
      }
    }
    for (final d in BuiltinDrills.all()) {
      expect(deva.hasMatch(d.title('hi')), isTrue, reason: d.id);
    }
  });
}
