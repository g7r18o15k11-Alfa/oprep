// v0.2.4: विकल्प-क्रम (shuffle), भाषा toggle fallback, जुड़े तथ्य/चित्र, सिक्के-hub सुझाव
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/engine/coin_advice.dart';
import 'package:oprep/engine/shuffle.dart';

Question mcq(String id, List<String> o, {int answer = 0, String type = 'mcq', String? q, List<String>? oEn, String? qEn, String? x}) =>
    Question(id: id, subject: 'gk', qHi: q ?? 'प्रश्न $id?', qEn: qEn, oHi: o, oEn: oEn, answer: answer, type: type, xHi: x);

void main() {
  group('विकल्प-क्रम ताला (शुद्ध फ़ंक्शन)', () {
    test('सामान्य विकल्प — पूरा shuffle', () {
      expect(optionOrderLock(['पटना', 'गया', 'भागलपुर', 'मुंगेर']), OrderLock.none);
      expect(optionOrderLock(['Mercury', 'Venus', 'Earth', 'Mars']), OrderLock.none);
      // शुद्ध संख्या-उत्तर सूची-चिह्न नहीं
      expect(optionOrderLock(['84', '96', '120', '144']), OrderLock.none);
      expect(optionOrderLock(['1.5', '2', '2.5', '3'], question: 'x का मान?'), OrderLock.none);
      expect(optionOrderLock(['1950', '1947', '1952', '1949']), OrderLock.none);
    });

    test('सिर्फ़ आख़िरी "सभी/कोई नहीं" — बाकी shuffle, वह आख़िर में', () {
      for (final last in ['उपर्युक्त सभी', 'इनमें से कोई नहीं', 'उपरोक्त में से कोई नहीं', 'All of the above', 'None of these', 'उपर्युक्त में से एक से अधिक', 'सभी']) {
        expect(optionOrderLock(['क', 'ख', 'ग', last]), OrderLock.keepLast, reason: last);
      }
      expect(isAllNone('(d) इनमें से कोई नहीं'), isTrue);
      expect(isAllNone('इनमें से कौन'), isFalse);
    });

    test('स्थिति-निर्भर विकल्प — कोई बदलाव नहीं', () {
      // "सभी" बीच में
      expect(optionOrderLock(['उपर्युक्त सभी', 'क', 'ख', 'ग']), OrderLock.full);
      // दोनों / न तो / केवल
      expect(optionOrderLock(['केवल 1', 'केवल 2', '1 और 2 दोनों', 'न तो 1 और न ही 2']), OrderLock.full);
      expect(optionOrderLock(['Only 1', 'Only 2', 'Both 1 and 2', 'Neither 1 nor 2']), OrderLock.full);
      expect(optionOrderLock(['a और b', 'b और c', 'a और c', 'a, b और c']), OrderLock.full);
      // मिलान-कोड
      expect(optionOrderLock(['A-1, B-2, C-3, D-4', 'A-2, B-1, C-4, D-3', 'A-3, B-4, C-1, D-2', 'A-4, B-3, C-2, D-1'], type: 'match'), OrderLock.full);
      expect(optionOrderLock(['a-ii, b-i', 'a-i, b-ii', 'a-iii, b-iv', 'a-iv, b-iii']), OrderLock.full);
      // प्रश्न की सूची के अंक/कोड
      expect(optionOrderLock(['2, 4, 1, 3', '1, 3, 2, 4', '4, 2, 3, 1', '3, 1, 4, 2']), OrderLock.full);
      // v0.3.2: प्रश्न की अपनी सूची के चिह्न — विकल्प अपना अर्थ ख़ुद बताते हैं, क्रम बदल सकता है
      expect(optionOrderLock(['1', '2', '3', '4'], question: 'कौन-सा कथन सही है?\n1. क\n2. ख\n3. ग\n4. घ'), OrderLock.none);
      expect(optionOrderLock(['(i)', '(ii)', '(iii)', '(iv)'], question: 'सूची में से चुनिए'), OrderLock.full);
      // अभिकथन-कारण
      expect(optionOrderLock(['A और R दोनों सही हैं और R, A की सही व्याख्या है', 'A सही, R ग़लत', 'A ग़लत, R सही', 'दोनों ग़लत'], type: 'assertion'), OrderLock.full);
      expect(
          optionOrderLock(['Both A and R are true and R is the correct explanation of A', 'Both A and R are true but R is not the correct explanation of A', 'A is true but R is false', 'A is false but R is true']),
          OrderLock.full);
    });

    test('v0.3.2: प्रश्न की सूची से अर्थ लेने वाले संयोजन/कोड बदल सकते हैं; विकल्पों की तरफ़ इशारा करने वाले नहीं', () {
      const stm = 'निम्न कथनों पर विचार कीजिए:\n1. क\n2. ख\n3. ग\nकौन-से सही हैं?';
      expect(optionOrderLock(['केवल 1 और 2', 'केवल 2 और 3', 'केवल 1 और 3', '1, 2 और 3 सभी'], question: stm), OrderLock.none);
      expect(optionOrderLock(['केवल 1', 'केवल 2', '1 और 2 दोनों', 'न तो 1 और न ही 2'], question: 'कथन:\n1. क\n2. ख'), OrderLock.none);
      expect(optionOrderLock(['Only 1', 'Only 2', 'Both 1 and 2', 'Neither 1 nor 2'], question: 'Statements:\n1. x\n2. y'), OrderLock.none);
      const mt = 'सूची-I को सूची-II से सुमेलित कीजिए:\nA. क\nB. ख\nC. ग\nD. घ\nसूची-II:\n1. च\n2. छ\n3. ज\n4. झ';
      expect(optionOrderLock(['A-1, B-2, C-3, D-4', 'A-2, B-1, C-4, D-3', 'A-3, B-4, C-1, D-2', 'A-4, B-3, C-2, D-1'], type: 'match', question: mt), OrderLock.none);
      expect(optionOrderLock(['2-3-1-4', '3-2-1-4', '3-1-2-4', '1-3-2-4'], question: 'सही क्रम:\n1. क\n2. ख\n3. ग\n4. घ'), OrderLock.none);
      // सूची में न हो ऐसा चिह्न ("4" जब कथन सिर्फ़ 1–3) — ताला
      expect(optionOrderLock(['केवल 1', 'केवल 4', '1 और 2', '2 और 3'], question: stm), OrderLock.full);
      // "दोनों" बिना चिह्न = पहले दो विकल्पों की तरफ़ इशारा — ताला
      expect(optionOrderLock(['पटना', 'गया', 'दोनों', 'कोई नहीं'], question: stm), OrderLock.full);
      // अभिकथन-कारण: परंपरा से हमेशा ताला
      expect(optionOrderLock(['A और R दोनों सत्य हैं तथा R, A की सही व्याख्या है', 'A और R दोनों सत्य हैं परंतु R, A की सही व्याख्या नहीं है', 'A सत्य है परंतु R असत्य है', 'A असत्य है परंतु R सत्य है'],
          question: 'कथन (A): क\nकारण (R): ख'), OrderLock.full);
      expect(questionListLabels('सूची-I: 1. भावर, 2. तराई; सूची-II: i. युवा, ii. पुराना'), containsAll(['1', '2', 'i', 'ii']));
      expect(optionTokens('(a)-(iii) (b)-(iv) (c)-(i) (d)- (ii)'), ['a', 'iii', 'b', 'iv', 'c', 'i', 'd', 'ii']);
      expect(optionTokens('Both 1 and 2'), ['1', '2']);
    });

    test('दोनों भाषाओं में से जो सख़्त', () {
      final q = mcq('x', ['क', 'ख', 'ग', 'घ'], oEn: ['a', 'b', 'c', 'None of the above']);
      expect(questionLock(q), OrderLock.keepLast);
    });
  });

  group('विकल्प-क्रम — permutation', () {
    test('4,000 बार दिखाने पर सही विकल्प हर जगह लगभग बराबर (20–30%)', () {
      final counts = List.filled(4, 0);
      for (var i = 0; i < 4000; i++) {
        final q = mcq('q$i', ['w', 'x', 'y', 'z'], answer: i % 4);
        counts[displayQuestion(q, 'attempt-${i ~/ 50}').answer]++;
      }
      for (final c in counts) {
        expect(c / 4000, inInclusiveRange(.20, .30), reason: '$counts');
      }
    });

    test('एक ही सही उत्तर (हमेशा A) भी 4,000 बार में बराबर बँटता है', () {
      final counts = List.filled(4, 0);
      final q = mcq('fixed', ['सही', 'ग़लत1', 'ग़लत2', 'ग़लत3']);
      for (var i = 0; i < 4000; i++) {
        counts[displayQuestion(q, 'a$i').answer]++;
      }
      for (final c in counts) {
        expect(c / 4000, inInclusiveRange(.20, .30), reason: '$counts');
      }
    });

    test('उत्तर-mapping हमेशा सही (हिंदी+English, व्याख्या के अक्षर भी)', () {
      final rnd = Random(3);
      for (var i = 0; i < 2000; i++) {
        final n = 3 + rnd.nextInt(3);
        final o = [for (var k = 0; k < n; k++) 'वि$k-$i'];
        final oe = [for (var k = 0; k < n; k++) 'opt$k-$i'];
        final a = rnd.nextInt(n);
        final q = mcq('m$i', o, oEn: oe, answer: a, x: 'सही उत्तर (${String.fromCharCode(97 + a)}) है।');
        final d = displayQuestion(q, 'att${rnd.nextInt(1 << 20)}');
        expect(d.oHi![d.answer], o[a]);
        expect(d.oEn![d.answer], oe[a]);
        expect(d.oHi!.toSet(), o.toSet());
        expect(d.xHi, 'सही उत्तर (${String.fromCharCode(97 + d.answer)}) है।');
        expect(d.id, q.id); // ग़लती/पकड़ प्रश्न-id से ही
      }
    });

    test('keepLast: आख़िरी विकल्प अपनी जगह, बाकी बदलते हैं', () {
      final q = mcq('k', ['क', 'ख', 'ग', 'उपर्युक्त सभी'], answer: 3);
      final firsts = <String>{};
      for (var i = 0; i < 200; i++) {
        final d = displayQuestion(q, 'a$i');
        expect(d.oHi!.last, 'उपर्युक्त सभी');
        expect(d.answer, 3);
        firsts.add(d.oHi!.first);
      }
      expect(firsts.length, 3);
    });

    test('full: क्रम वही', () {
      final q = mcq('f', ['केवल 1', 'केवल 2', '1 और 2 दोनों', 'न तो 1 न ही 2'], answer: 2);
      for (var i = 0; i < 100; i++) {
        final d = displayQuestion(q, 'a$i');
        expect(d.oHi, q.oHi);
        expect(d.answer, 2);
      }
    });

    test('वही attempt = वही क्रम (review और resume); नया attempt = नया क्रम', () {
      final q = mcq('r', ['गंगा', 'यमुना', 'कोसी', 'गंडक'], answer: 1);
      final a = displayQuestion(q, 'att-77');
      final b = displayQuestion(q, 'att-77');
      expect(b.oHi, a.oHi);
      expect(b.answer, a.answer);
      final orders = {for (var i = 0; i < 50; i++) displayQuestion(q, 'att-$i').oHi!.join()};
      expect(orders.length, greaterThan(10));
      // पहले से दिखाया प्रश्न दोबारा shuffle नहीं होता — review में वही सूची
      expect(shuffleSeed('att-77', 'r'), shuffleSeed('att-77', 'r'));
    });
  });

  group('भाषा toggle — fallback', () {
    test('English न हो तो हिंदी (ख़ाली कभी नहीं)', () {
      final hiOnly = mcq('h', ['क', 'ख']);
      expect(hiOnly.hasText('en'), isFalse);
      expect(hiOnly.showLang('en'), 'hi');
      expect(hiOnly.text(hiOnly.showLang('en')), isNotEmpty);
      final both = mcq('b', ['क', 'ख'], qEn: 'Which?', oEn: ['a', 'b']);
      expect(both.showLang('en'), 'en');
      expect(both.options('en'), ['a', 'b']);
      final enOnly = Question(id: 'e', subject: 'english', qEn: 'Synonym of big?', oEn: ['large', 'small'], answer: 0);
      expect(enOnly.showLang('hi'), 'en');
      // qEn में देवनागरी = English नहीं
      final fake = mcq('f', ['क'], qEn: 'भारत की राजधानी?');
      expect(fake.hasText('en'), isFalse);
    });

    test('तथ्य: English हो तो English, नहीं तो हिंदी', () {
      final q = Question(id: 'x', subject: 'gk', qHi: 'प्र', answer: 0, facts: const ['तथ्य 1', 'तथ्य 2'], factsEn: const ['Fact 1', null]);
      expect(q.factsIn('en'), ['Fact 1', 'तथ्य 2']);
      expect(q.factsIn('hi'), ['तथ्य 1', 'तथ्य 2']);
    });
  });

  group('बने pack में जुड़े तथ्य (build.py की सीमाएँ)', () {
    test('हर प्रश्न: ≤5 तथ्य, ≤161 अक्षर या एक पूरा वाक्य, "?" नहीं, परीक्षा-वर्ष शोर नहीं; गणित/भाषा/तर्क में नहीं', () {
      var withFacts = 0;
      for (final exam in ['sipahi', 'daroga', 'ntpc', 'sscgd']) {
        final dir = Directory('assets/content/$exam/q');
        if (!dir.existsSync()) continue;
        for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json.gz'))) {
          final list = jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))) as List;
          for (final j in list) {
            final fs = (j['f'] as List?)?.cast<String>() ?? const [];
            if (fs.isEmpty) continue;
            withFacts++;
            expect(fs.length, lessThanOrEqualTo(5));
            expect({'maths', 'hindi', 'english', 'reasoning'}.contains(j['s']), isFalse, reason: j['id'] as String);
            for (final x in fs) {
              // 161 तक, या एक ही पूरा वाक्य (बीच वाक्य में "…" पर कटी पंक्ति नहीं); सबसे लंबा 323 = सिपाही का भारत-अमेरिका शुल्क, तीन तारीख़ों वाला
              expect(x.length <= 161 || (x.length <= 330 && !RegExp(r'[।?]\s(?!→)').hasMatch(x.replaceAll(RegExp(r'\([^()]*\)'), ''))), isTrue, reason: x);
              expect(x.endsWith('…'), isFalse, reason: x);
              expect(x.contains('प्रश्न के समय'), isFalse, reason: x);
              expect(RegExp(r'\((वन|मद्य|अग्नि)\s*20\d\d\)').hasMatch(x), isFalse, reason: x);
            }
            final only = fs.where((x) => !RegExp(r'\?\s*[→—]\s').hasMatch(x));
            for (final x in only) {
              expect(x.contains('?'), isFalse, reason: x);
            }
          }
        }
      }
      expect(withFacts, greaterThan(1000));
    });

    test('चित्र: हर img id का asset मौजूद', () {
      final idx = File('assets/content/diagrams/index.json.gz');
      if (!idx.existsSync()) return;
      final ds = jsonDecode(utf8.decode(gzip.decode(idx.readAsBytesSync()))) as List;
      final ids = {for (final d in ds) d['id'] as String};
      for (final d in ds) {
        expect(File('assets/content/diagrams/${d['file']}').existsSync(), isTrue);
      }
      for (final f in Directory('assets/content/sipahi/q').listSync(recursive: true).whereType<File>()) {
        for (final j in jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))) as List) {
          if (j['img'] != null) expect(ids.contains(j['img']), isTrue, reason: j['id'] as String);
        }
      }
    });
  });

  group('सिक्के-hub "आपके लिए सुझाव" — कमज़ोरी → उपयोग', () {
    test('कमज़ोर गणित (+धीमी) → Maths Kit + गणित-शाला (प्रतिशत track)', () {
      final adv = coinAdvice([
        const SubjectSignal(subject: 'maths', attempted: 40, mastery: .42, answeredTimed: 30, secPerQ: 75, weakTopic: 'प्रतिशत', weakTopicMastery: .3),
        const SubjectSignal(subject: 'history', attempted: 40, mastery: .8),
      ]);
      expect(adv, hasLength(1));
      expect(adv.first.kind, AdviceKind.kit);
      expect(adv.first.kit, KitId.maths);
      expect(adv.first.games, ['ag_math_school']);
      expect(adv.first.track, 'pct');
      expect(adv.first.slow, isTrue);
      expect(adv.first.level, KitLevel.intermediate);
      expect(adv.first.kitPrice, 200);
    });

    test('सिर्फ़ धीमा गणित भी कमज़ोरी है', () {
      final adv = coinAdvice([const SubjectSignal(subject: 'maths', attempted: 40, mastery: .75, answeredTimed: 20, secPerQ: 95, weakTopic: 'गुणा और भाग')]);
      expect(adv.single.kit, KitId.maths);
      expect(adv.single.track, 'div');
    });

    test('English → English Kit + वाक्य बनाओ + शब्द-भंडार (English); हिंदी → हिंदी Kit + शब्द-भंडार (हिंदी)', () {
      final adv = coinAdvice([
        const SubjectSignal(subject: 'english', attempted: 30, mastery: .5),
        const SubjectSignal(subject: 'hindi', attempted: 30, mastery: .35),
      ]);
      expect(adv.map((a) => a.kit), [KitId.hindi, KitId.english]); // सबसे बड़ी ज़रूरत पहले
      expect(adv.first.games, ['ag_words_hi']);
      expect(adv.first.level, KitLevel.beginner);
      expect(adv.first.kitPrice, 0);
      expect(adv.last.games, ['ag_sentence', 'ag_words_en']);
    });

    test('reasoning → Reasoning Kit; विज्ञान के विषय एक Science Kit में (सबसे कमज़ोर वाला)', () {
      final adv = coinAdvice([
        const SubjectSignal(subject: 'reasoning', attempted: 20, mastery: .55),
        const SubjectSignal(subject: 'physics', attempted: 20, mastery: .5),
        const SubjectSignal(subject: 'chemistry', attempted: 20, mastery: .3),
        const SubjectSignal(subject: 'polity', attempted: 20, mastery: .45),
      ]);
      expect(adv, hasLength(3));
      expect(adv.map((a) => a.kit), [KitId.science, KitId.polity, KitId.reasoning]);
      expect(adv.first.subject, 'chemistry');
    });

    test('ज़्यादा से ज़्यादा 3 कार्ड, ज़रूरत के क्रम में', () {
      final adv = coinAdvice([
        for (final (s, m) in [('maths', .2), ('reasoning', .3), ('english', .4), ('hindi', .5), ('bio', .55)]) SubjectSignal(subject: s, attempted: 50, mastery: m),
      ]);
      expect(adv, hasLength(3));
      expect(adv.map((a) => a.kit), [KitId.maths, KitId.reasoning, KitId.english]);
      for (var i = 1; i < adv.length; i++) {
        expect(adv[i - 1].need, greaterThanOrEqualTo(adv[i].need));
      }
    });

    test('बहुत कम प्रश्न = अभी अनुमान नहीं; ग़लतियों का ढेर अकेले भी कमज़ोरी', () {
      expect(coinAdvice([const SubjectSignal(subject: 'maths', attempted: 4, mastery: 0)]), isEmpty);
      final adv = coinAdvice([const SubjectSignal(subject: 'geography', attempted: 50, mastery: .7, openMistakes: 14)]);
      expect(adv.single.kit, KitId.geography);
      expect(adv.single.mistakes, 14);
    });

    test('विषय ठीक पर एक टॉपिक कमज़ोर', () {
      final adv = coinAdvice([const SubjectSignal(subject: 'bio', attempted: 60, mastery: .7, weakTopic: 'मानव रक्त', weakTopicMastery: .4)]);
      expect(adv.single.kit, KitId.science);
      expect(adv.single.topic, 'मानव रक्त');
    });

    test('कुछ भी कमज़ोर नहीं — तभी अवतार की दुकान', () {
      final adv = coinAdvice([const SubjectSignal(subject: 'maths', attempted: 50, mastery: .8)], shopItemId: 'headband', shopPrice: 150, coinsShort: 20);
      expect(adv.single.kind, AdviceKind.shop);
      expect(adv.single.shopItemId, 'headband');
      final weak = coinAdvice([const SubjectSignal(subject: 'maths', attempted: 50, mastery: .3)], shopItemId: 'headband', shopPrice: 150);
      expect(weak.any((a) => a.kind == AdviceKind.shop), isFalse);
    });

    test('Kit की कीमतें एक तालिका में; ट्रायल में सब मुफ़्त', () {
      expect(KitPrices.table, {KitLevel.beginner: 0, KitLevel.intermediate: 200, KitLevel.advanced: 400});
      expect(KitPrices.charge(KitLevel.advanced), KitPrices.trialAllFree ? 0 : 400);
      expect(KitPrices.charge(KitLevel.advanced, pro: true), 0);
      expect(kitForSubject('general_awareness'), KitId.gk);
      expect(kitForSubject('general_science'), KitId.science);
      expect(mathTrackFor('लाभ और हानि'), 'pct');
      expect(mathTrackFor('काल और दूरी'), isNull);
    });

    test('Essentials catalog: ख़ाली/अमान्य = "जल्द"', () {
      expect(EssentialsCatalog.fromJson(null).ready, isFalse);
      expect(EssentialsCatalog.fromJson({'decks': []}).ready, isFalse);
      expect(EssentialsCatalog.fromJson({'decks': [{'id': 'd', 'kit': 'maths', 'level': 'beginner', 'cards': []}]}).ready, isTrue);
      expect(kitForSubject('bihar_gk'), KitId.bihar);
      expect(kitForSubject('polity'), KitId.polity);
    });
  });

}
