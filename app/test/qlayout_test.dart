// प्रश्न-पाठ की बनावट: सुमेलन parser (Dart = build.py/qlayout.py की नकल), कथन/क्रम/अभिकथन, विकल्प-कूट।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/qlayout.dart';

/// pack के सारे प्रश्न (`q/<subject>/<n>.json.gz`) — exam → records
Map<String, List<Map<String, dynamic>>> packRecords() {
  final out = <String, List<Map<String, dynamic>>>{};
  for (final exam in ['sipahi', 'daroga', 'ntpc', 'sscgd']) {
    final dir = Directory('assets/content/$exam/q');
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json.gz') && !f.path.endsWith('index.json.gz'))) {
      final j = jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync())));
      final list = j is List ? j : (j is Map ? (j['questions'] ?? j['q'] ?? const []) as List : const []);
      for (final r in list) {
        if (r is Map && r['id'] is String && r['a'] != null) out.putIfAbsent(exam, () => []).add(r.cast<String, dynamic>());
      }
    }
  }
  return out;
}

List<String>? _ls(Object? v) => v is List ? v.cast<String>() : null;

void main() {
  final packs = packRecords();
  Map<String, dynamic> rec(String id) => packs.values.expand((x) => x).firstWhere((r) => r['id'] == id);

  group('सुमेलन: pack का ml/mle = Dart parser (build.py से हूबहू)', () {
    for (final exam in ['sipahi', 'daroga', 'ntpc']) {
      test(exam, () {
        final match = [for (final r in packs[exam] ?? const <Map<String, dynamic>>[]) if (r['qt'] == 'match') r];
        expect(match, isNotEmpty);
        var ok = 0, notOk = 0;
        for (final r in match) {
          for (final (tk, ok0, out) in [('q', 'o', 'ml'), ('qe', 'oe', 'mle')]) {
            final text = r[tk] as String?;
            if (text == null) {
              expect(r[out], isNull, reason: '${r['id']} $out बिना पाठ');
              continue;
            }
            final p = parseMatch(text, _ls(r[ok0]) ?? _ls(r['o']) ?? _ls(r['oe']));
            if (r[out] == null) {
              expect(p.status, isNot(ParseStatus.ok), reason: '${r['id']} $tk: build.py ने नहीं बनाया, Dart ने बना दिया');
              notOk++;
            } else {
              expect(p.status, ParseStatus.ok, reason: '${r['id']} $tk: ${p.reason}');
              expect(jsonEncode(p.layout!.toJson()), jsonEncode(r[out]), reason: '${r['id']} $tk');
              // pack से पढ़ा लेआउट भी वही
              expect(jsonEncode(MatchLayout.fromJson(r[out])!.toJson()), jsonEncode(r[out]));
              ok++;
            }
          }
        }
        // ignore: avoid_print
        print('$exam: match पाठ ${ok + notOk}, लेआउट बने $ok, नहीं बने $notOk');
        expect(ok, greaterThan(notOk * 4), reason: 'कवरेज बहुत कम');
      });
    }
  });

  group('एक पंक्ति में ठुँसे कथन/निष्कर्ष: केवल पंक्ति-विराम जुड़ते हैं', () {
    test('कथन, निष्कर्ष और (I): वाले क्रमांक', () {
      expect(breakLines('दिए गए कथन पढ़िए। कथन: सभी चाकू औजार हैं। कुछ कटर चाकू हैं। निष्कर्ष: I. कुछ कटर औजार हैं। II. सभी चाकू कटर हैं।'),
          'दिए गए कथन पढ़िए।\nकथन: सभी चाकू औजार हैं। कुछ कटर चाकू हैं।\nनिष्कर्ष:\nI. कुछ कटर औजार हैं।\nII. सभी चाकू कटर हैं।');
      expect(breakLines('Read the statements. Statements: All lakes are ponds. Conclusions: (I): All lakes are rivers. (II): All rivers are ponds.'),
          'Read the statements.\nStatements: All lakes are ponds.\nConclusions:\n(I): All lakes are rivers.\n(II): All rivers are ponds.');
    });
    test('साधारण पाठ, दशमलव और अधूरा क्रम जैसा का तैसा', () {
      for (final x in ['एक आयत की लंबाई 7.5 सेमी और चौड़ाई 2.3 सेमी है, तो क्षेत्रफल कितना होगा? सही उत्तर चुनिए।', 'संविधान की अनुसूची 1. में क्या दिया गया है और उसका महत्त्व क्या है?']) {
        expect(breakLines(x), x);
      }
    });
    test('सारी परीक्षाएँ: एक भी अक्षर नहीं बदलता', () {
      final ws = RegExp(r'\s');
      for (final r in packs.values.expand((x) => x)) {
        for (final t in [r['q'], r['qe']].whereType<String>()) {
          if (breakLines(t).replaceAll(ws, '') != t.replaceAll(ws, '')) fail('${r['id']}');
        }
      }
    });
  });

  group('सुमेलन: असली नमूने', () {
    test('सिपाही, पंक्ति-दर-पंक्ति + शीर्षक में स्तंभ-विवरण (हिंदी और English)', () {
      final r = rec('sipahi-q-007259');
      final hi = parseMatch(r['q'] as String, _ls(r['o'])).layout!;
      expect(hi.stem, 'सूची-I (मेला) को सूची-II (पहचान) से सुमेलित कीजिए:');
      expect(hi.h1, 'सूची-I (मेला)');
      expect(hi.h2, 'सूची-II (पहचान)');
      expect(hi.l1.map((x) => x.label), ['A', 'B', 'C', 'D']);
      expect(hi.l1.first.text, 'सोनपुर मेला');
      expect(hi.l2.map((x) => x.label), ['1', '2', '3', '4']);
      expect(hi.l2.last.text, 'पिंडदान');
      final en = parseMatch(r['qe'] as String, _ls(r['o'])).layout!;
      expect(en.h1, 'List-I (Fair)');
      expect(en.l1[2].text, 'Saurath Sabha');
      expect(en.l2[0].text, 'Fixing marriages');
    });

    test('सिपाही, एक पंक्ति में ";" से अलग आइटम, अपने शीर्षक "उपनाम:" / "देश:"', () {
      final p = parseMatch('उपनाम और देश को सुमेलित कीजिए।\nउपनाम: A. उगते सूरज की भूमि; B. मध्यरात्रि के सूर्य की भूमि; C. हजार झीलों की भूमि; D. वज्र ड्रैगन की भूमि\n'
          'देश: 1. भूटान; 2. जापान; 3. नॉर्वे; 4. फिनलैंड', ['A-4, B-2, C-1, D-3', 'A-1, B-4, C-2, D-3', 'A-2, B-3, C-4, D-1', 'A-4, B-2, C-3, D-1']);
      expect(p.status, ParseStatus.ok);
      final m = p.layout!;
      expect((m.stem, m.h1, m.h2), ('उपनाम और देश को सुमेलित कीजिए।', 'उपनाम', 'देश'));
      expect(m.l1[1].text, 'मध्यरात्रि के सूर्य की भूमि');
      expect(m.l2.map((x) => x.text), ['भूटान', 'जापान', 'नॉर्वे', 'फिनलैंड']);
    });

    test('सिपाही, पूरी तरह एक पंक्ति: "(A) … — 1. …" और सादे कूट "4, 3, 2, 1"', () {
      final p = parseMatch('सूची-I का सूची-II से मिलान कीजिए: (A) चिनूक (B) हरमट्टन (C) मिस्ट्रल (D) बोरा — 1. इटली 2. फ्रांस 3. सहारा मरुस्थल 4. हिम भक्षिणी (Snow Eater)',
          ['4, 3, 2, 1', '3, 4, 2, 1', '2, 1, 3, 4', '1, 2, 3, 4']);
      final m = p.layout!;
      expect(m.stem, 'सूची-I का सूची-II से मिलान कीजिए:');
      expect(m.h1, isNull); // विजेट "सूची-I" दिखाता है
      expect(m.l1.last.text, 'बोरा');
      expect(m.l2.last.text, 'हिम भक्षिणी (Snow Eater)');
    });

    test('निर्देश का उदाहरण: "सूची-I A. x … सूची-II 1. a …" (एक पंक्ति)', () {
      final m = parseMatch('सूची-I को सूची-II से सुमेलित कीजिए: सूची-I A. x B. y C. z D. w सूची-II 1. a 2. b 3. c 4. d', ['A-2, B-1, C-4, D-3', 'A-1, B-2, C-3, D-4']).layout!;
      expect((m.h1, m.h2), ('सूची-I', 'सूची-II'));
      expect(m.l1.map((x) => '${x.label}${x.text}').join(), 'AxByCzDw');
      expect(m.l2.map((x) => '${x.label}${x.text}').join(), '1a2b3c4d');
      final noStem = parseMatch('सूची-I A. x B. y C. z D. w सूची-II 1. a 2. b 3. c 4. d', ['2 1 4 3', '1 2 3 4']);
      expect(noStem.status, ParseStatus.ok);
      expect(noStem.layout!.stem, '');
    });

    test('दारोगा, पंक्ति-जोड़ी "a. x 1. y" (हर पंक्ति में दोनों स्तंभ)', () {
      final m = parseMatch('मुगलकालीन साहित्यिक कृतियों और उनके लेखकों को सुमेलित कीजिए:\na. हुमायूँनामा 1. गुलबदन बेगम\nb. तुजुक-ए-बाबरी 2. बाबर\nc. अकबरनामा 3. अबुल फजल\nd. पादशाहनामा 4. अब्दुल हमीद लाहौरी',
          ['a-1, b-2, c-3, d-4', 'a-2, b-1, c-4, d-3']).layout!;
      expect(m.l1.map((x) => x.text), ['हुमायूँनामा', 'तुजुक-ए-बाबरी', 'अकबरनामा', 'पादशाहनामा']);
      expect(m.l2.map((x) => x.text), ['गुलबदन बेगम', 'बाबर', 'अबुल फजल', 'अब्दुल हमीद लाहौरी']);
    });

    test('दारोगा, "(a)…(d)" और "(i)…(iv)", बाद में "कूट:" (हिंदी और English)', () {
      final r = rec('daroga-q-003857');
      final hi = parseMatch(r['q'] as String, _ls(r['o'])).layout!;
      expect(hi.l1.map((x) => x.label), ['a', 'b', 'c', 'd']);
      expect(hi.l2.map((x) => x.label), ['i', 'ii', 'iii', 'iv']);
      expect(hi.tail, 'कूट:');
      final en = parseMatch(r['qe'] as String, _ls(r['o'])).layout!;
      expect(en.h2, 'List-II (Definition)');
      expect(en.tail, 'Codes:');
    });

    test('दारोगा, सब एक पंक्ति में "स्तम्भ–I स्तम्भ–II A. … 1. …" और "कूटः A B C D"', () {
      final m = parseMatch(
              'नीचे दिये गये दो स्तम्भों में राज्यों के नाम और वहाँ अवस्थित न्यूक्लियर रिएक्टरों के नाम दिये गये हैं। सही मिलान दिये गये विकल्पों में क्या है? स्तम्भ–I स्तम्भ–II A. कर्नाटक 1. नरोरा B. तमिलनाडु 2. कैगा C. उत्तर प्रदेश 3. काकरापार D. गुजरात 4. कुडनकुलम कूटः A B C D',
              ['4 3 1 2', '2 4 1 3'])
          .layout!;
      expect((m.h1, m.h2), ('स्तम्भ–I', 'स्तम्भ–II'));
      expect(m.l1.map((x) => x.text), ['कर्नाटक', 'तमिलनाडु', 'उत्तर प्रदेश', 'गुजरात']);
      expect(m.l2.last.text, 'कुडनकुलम');
      expect(m.tail, 'कूटः A B C D');
    });

    test('दारोगा, रोमन "I." वाली सूची-II और हिंदी अक्षर "क. ख." वाली सूची', () {
      final r = rec('daroga-q-003163');
      expect(parseMatch(r['q'] as String, _ls(r['o'])).status, ParseStatus.ok);
      final m = parseMatch("क्रांतिकारी घटना को उसके व्यक्ति से मिलाइए:\nसूची I: 1. चटगाँव शस्त्रागार कांड | 2. मुज़फ़्फ़रपुर बम कांड | 3. रैंड की हत्या | 4. माइकल ओ'डायर की हत्या\nसूची II: क. चापेकर बंधु | ख. उधम सिंह | ग. सूर्य सेन | घ. खुदीराम बोस",
          ['1-ग, 2-घ, 3-क, 4-ख', '1-घ, 2-ग, 3-क, 4-ख']).layout!;
      expect((m.h1, m.h2), ('सूची I', 'सूची II'));
      expect(m.l2.map((x) => x.label), ['क', 'ख', 'ग', 'घ']);
      expect(m.l1[3].text, "माइकल ओ'डायर की हत्या");
    });

    test('NTPC English, "1. Navreh — a. …" + प्रश्न-पंक्ति बाद में', () {
      final r = rec('ntpc-q-001236');
      final m = parseMatch(r['qe'] as String, _ls(r['oe']) ?? _ls(r['o'])).layout!;
      expect(m.l1.map((x) => x.text), ['Navreh', 'Ugadi', 'Vishu', 'Pana Sankranti']);
      expect(m.l2.first.text, 'Malayali New year');
      expect(m.tail, 'Which of the following options presents the correct match?');
    });

    test('English "List-I … (a) … List-II (i) …" एक पंक्ति, "Column A/B" शीर्षक', () {
      final a = parseMatch('Match List-I with List-II: List-I (a) Lothal (b) Ropar (c) Kalibangan List-II (i) Gujarat (ii) Punjab (iii) Rajasthan',
          ['a-i, b-ii, c-iii', 'a-ii, b-i, c-iii']).layout!;
      expect((a.h1, a.h2), ('List-I', 'List-II'));
      expect(a.l2.map((x) => x.text), ['Gujarat', 'Punjab', 'Rajasthan']);
      final b = parseMatch('Match the following:\nColumn A\n1) Iron\n2) Copper\nColumn B\n(a) Fe\n(b) Cu', ['1-a, 2-b', '1-b, 2-a']).layout!;
      expect((b.h1, b.h2), ('Column A', 'Column B'));
      expect(b.l1.map((x) => x.text), ['Iron', 'Copper']);
    });

    test('सूची-II में ज़्यादा आइटम (5 बनाम 4) — सब दिखें', () {
      final m = parseMatch('सुमेलित कीजिए:\nसूची-I\nA. उगते सूरज की भूमि\nB. मध्यरात्रि सूर्य की भूमि\nC. हजार झीलों की भूमि\nD. वज्र की भूमि\nसूची-II\n1. कोरिया\n2. फिनलैंड\n3. जापान\n4. नॉर्वे\n5. भूटान',
          ['A-3, B-4, C-2, D-5', 'A-1, B-3, C-2, D-4']).layout!;
      expect(m.l1.length, 4);
      expect(m.l2.length, 5);
      expect(m.l2.last.text, 'भूटान');
    });

    test('सूची-II के आइटम में सूची-I जैसा अक्षर ("Robert E. Hall") सूची-I में न जुड़े', () {
      final r = rec('sipahi-q-004689');
      final m = parseMatch(r['qe'] as String, _ls(r['o'])).layout!;
      expect(m.l1.length, 4);
      expect(m.l2[1].text, 'Robert E. Hall and Michael Woodford');
    });
  });

  group('सुमेलन: साफ़ न टूटे तो कोई लेआउट नहीं (मूल पाठ)', () {
    test('सूची-II ही नहीं', () {
      expect(parseMatch('सूची-I को सूची-II से सुमेलित कीजिए।\nA. ऐल्केन; B. ऐल्कीन; C. ऐल्काइन; D. बेंजीन', ['A-3, B-4, C-1, D-2', 'A-4, B-3, C-1, D-2']).status, ParseStatus.failed);
    });
    test('व्यक्ति के नाम में लेबल-अक्षर ("D. C. Khanduri") = दो तरह से पढ़ा जा सकता है', () {
      // पैक में यह नाम अब "BC Khanduri" है; नियम पुराने पाठ पर परखें
      final p = parseMatch('Match List-I (Person) with List-II (Date of death):\nList-I\nA. Asha Bhosle\nB. Dharmendra\nC. Ajit Pawar\nD. C. Khanduri\nList-II\n1. 28 January 2026\n2. 19 May 2026\n3. 12 April 2026\n4. 24 November 2025',
          ['A-3, B-1, C-4, D-2', 'A-4, B-3, C-1, D-2', 'A-3, B-4, C-2, D-1', 'A-3, B-4, C-1, D-2']);
      expect(p.status, ParseStatus.ambiguous);
      expect(p.layout, isNull);
    });
    test('विकल्प-कूट (1–4) और सूची के लेबल (i–iv) मेल नहीं खाते', () {
      expect(parseMatch('निम्नलिखित को सुमेलित कीजिए– आश्रम आयु A. ब्रह्मचर्य i. जन्म से 25 वर्ष B. गृहस्थ ii. 25 से 50 वर्ष C. वानप्रस्थ iii. 50 से 75 वर्ष D. संन्यास iv. 75 से 100 वर्ष',
              ['A–4, B–3, C–2, D–1', 'A–3, B–4, C–2, D–1']).status,
          ParseStatus.failed);
    });
    test('लेबल अधूरा (C नहीं) — कूट में C है', () {
      expect(parseMatch('सुमेलित कीजिए:\nसूची-I\nA. x\nB. y\nD. w\nसूची-II\n1. a\n2. b\n3. c', ['A-1, B-2, C-3', 'A-2, B-1, C-3']).status, isNot(ParseStatus.ok));
    });
    test('लेबल दोहराया', () {
      expect(parseMatch('सुमेलित कीजिए:\nसूची-I\nA. x\nB. y\nB. z\nसूची-II\n1. a\n2. b\n3. c', null).status, isNot(ParseStatus.ok));
    });
    test('PDF के कॉलम आपस में मिले ("The mean of the 1. 8.485 distribution")', () {
      // स्कैन का पुराना पाठ (अब content/fixes/match_text.json में साफ़ है): parser अंदाज़ा न लगाए
      expect(parseMatch("The following frequency table gives the marks obtained by 48 students in a class test. Marks Frequenc y 7 12 8 13 9 12 10 11 With reference to the frequency table, match the following statements: (Values are rounded off to three decimal places.) Column P Column Q i. The mean of the 1. 8.485 distribution ii. The standard 2. 1.207 deviation of the distribution iii. The variance of the 3. 1.099 distribution", const ["i - 1, ii - 2 and iii - 3", "i - 3, ii - 1 and iii - 2", "i - 1, ii - 3 and iii - 2", "i - 2, ii - 3 and iii - 1"]).status, ParseStatus.failed);
    });
    test('ख़ाली पाठ', () {
      expect(parseMatch(null).status, ParseStatus.failed);
      expect(parseMatch('  ').status, ParseStatus.failed);
    });
    test('ख़राब ml (pack) को न मानें', () {
      expect(MatchLayout.fromJson({'l1': [['A', 'x']], 'l2': [['1', 'a']]}), isNull);
      expect(MatchLayout.fromJson({'l1': [['A', 'x'], ['B', 'y']], 'l2': [['1', 'a']]}), isNull);
      expect(MatchLayout.fromJson('x'), isNull);
    });
  });

  group('कथन / क्रम / अभिकथन', () {
    test('कथन, नई पंक्तियों में, प्रश्न-पंक्ति बाद में', () {
      final l = parseList(rec('sipahi-q-013010')['q'] as String)!;
      expect(l.stem, 'बिहार में राष्ट्रपति शासन के संबंध में निम्नलिखित कथनों पर विचार कीजिए:');
      expect(l.items.map((x) => x.label), ['1.', '2.', '3.']);
      expect(l.items[1].text, 'दूसरा राष्ट्रपति शासन जुलाई 1969 में आरंभ हुआ।');
      expect(l.tail, 'उपर्युक्त में से कौन-से कथन सही हैं?');
    });
    test('कथन, एक पंक्ति में (NTPC हिंदी) — "इनमें से" से प्रश्न-पंक्ति अलग', () {
      final l = parseList('निम्नलिखित विटामिनों पर विचार कीजिए। 1. विटामिन D 2. विटामिन B12 3. विटामिन K 4. विटामिन C इनमें से कौन-से विटामिन, जल में विलेय हैं?')!;
      expect(l.items.map((x) => x.text), ['विटामिन D', 'विटामिन B12', 'विटामिन K', 'विटामिन C']);
      expect(l.tail, 'इनमें से कौन-से विटामिन, जल में विलेय हैं?');
    });
    test('रोमन "I. II. III. IV." और "सही कूट चुनिये"', () {
      final l = parseList(rec('daroga-q-002780')['q'] as String)!;
      expect(l.items.map((x) => x.label), ['I.', 'II.', 'III.', 'IV.']);
      expect(l.tail, 'सही कूट चुनिये-');
    });
    test('English statements inline (NTPC) — "4.3%" is not a marker', () {
      final l = parseList('Consider the following:\n1. The fiscal deficit has been projected at\n4.3% of GDP.\n2. Capex is over Rs. 12 lakh crore.\nWhich of the statements given above is/are correct?')!;
      expect(l.items.length, 2);
      expect(l.items[0].text, 'The fiscal deficit has been projected at 4.3% of GDP.');
      expect(l.tail, 'Which of the statements given above is/are correct?');
    });
    test('"कथन 1: … कथन 2: …" और "Statement I: … Statement II: …"', () {
      final hi = parseList('निम्नलिखित पर विचार कीजिए:\nकथन 1: गंगा सबसे लंबी नदी है।\nकथन 2: कोसी को बिहार का शोक कहते हैं।')!;
      expect(hi.items.map((x) => x.label), ['कथन 1', 'कथन 2']);
      expect(hi.items[1].text, 'कोसी को बिहार का शोक कहते हैं।');
      final en = parseList('Statement I: The Ganga is long. Statement II: The Kosi is called the sorrow of Bihar.')!;
      expect(en.items.map((x) => x.label), ['Statement I', 'Statement II']);
      expect(en.items[0].text, 'The Ganga is long.');
    });
    test('क्रम: "I. … IV." एक पंक्ति में, "5 शब्द" एक पंक्ति में', () {
      expect(parseList(rec('daroga-q-002807')['q'] as String)!.items.map((x) => x.text), ['चैतन्य', 'रामानुजाचार्य', 'तुलसीदास', 'नामदेव']);
      final l = parseList(rec('sscgd-q-000014')['q'] as String)!;
      expect(l.items.map((x) => x.text), ['Patrol', 'Patient', 'Pattern', 'Pause', 'Pave']);
    });
    test('सामान्य प्रश्न: सिर्फ़ पंक्ति के शुरू वाले क्रमांक (newlineOnly)', () {
      expect(parseList('धारा 1. और धारा 2. किसके बारे में हैं?', newlineOnly: true), isNull);
      expect(parseList('इनमें से कौन?\n1. क\n2. ख', newlineOnly: true)!.items.length, 2);
    });
    test('क्रमांक एक ही बार हो, वरना सादा पाठ', () {
      expect(parseList('1. क 2. ख 2. ग'), isNull);
      expect(parseList('बस एक 1. वाक्य'), isNull);
    });
    test('अभिकथन (A) / कारण (R) — हिंदी, "तर्क (R)", English', () {
      final r = rec('daroga-q-003359');
      final hi = parseAssertion(r['q'] as String)!;
      expect(hi.aLabel, 'कथन (A)');
      expect(hi.rLabel, 'कारण (R)');
      expect(hi.a, 'लोहे की वस्तुओं पर जस्ते की परत चढ़ाकर उनका गैल्वनीकरण किया जाता है।');
      final en = parseAssertion(r['qe'] as String)!;
      expect((en.aLabel, en.rLabel), ('Assertion (A)', 'Reason (R)'));
      final t = parseAssertion('नीचे दो कथन दिए गए हैं:\nअभिकथन (A): बर्फ तैरती है।\nतर्क (R): बर्फ हल्की है।\nसही उत्तर चुनिए:')!;
      expect((t.stem, t.rLabel, t.r, t.tail), ('नीचे दो कथन दिए गए हैं:', 'तर्क (R)', 'बर्फ हल्की है।', 'सही उत्तर चुनिए:'));
      expect(parseAssertion('बस एक कथन है।'), isNull);
    });
  });

  group('विकल्प-कूट', () {
    test('जोड़े', () {
      expect(parseCodeOption('A-2, B-1, C-4, D-3')!.pairs, [('A', '2'), ('B', '1'), ('C', '4'), ('D', '3')]);
      expect(parseCodeOption('(a)-(iii) (b)-(i) (c)-(iv) (d)- (ii)')!.pairs!.last, ('d', 'ii'));
      expect(parseCodeOption('P - 3, Q - 4, R - 2, S - 1')!.pairs!.length, 4);
      expect(parseCodeOption('i - 1, ii - 2 and iii - 3')!.pairs!.length, 3);
      expect(parseCodeOption('1-ग, 2-घ, 3-क, 4-ख')!.pairs!.first, ('1', 'ग'));
    });
    test('सादे टोकन', () {
      expect(parseCodeOption('2 1 4 3')!.tokens, ['2', '1', '4', '3']);
      expect(parseCodeOption('4, 3, 2, 1')!.tokens, ['4', '3', '2', '1']);
      expect(parseCodeOption('2-4-3-1')!.tokens, ['2', '4', '3', '1']);
      expect(parseCodeOption('II, IV, I, III')!.tokens, ['II', 'IV', 'I', 'III']);
      expect(parseCodeOption('21345')!.tokens, ['2', '1', '3', '4', '5']);
    });
    test('कूट नहीं', () {
      expect(parseCodeOption('केवल 1 और 2'), isNull);
      expect(parseCodeOption('1998'), isNull);
      expect(parseCodeOption('विटामिन A'), isNull);
      expect(parseCodeOption('11223'), isNull);
    });
  });

  test('Question.fromJson ml/mle पढ़े, permuted में बने रहें', () {
    final r = rec('sipahi-q-007259');
    final q = Question.fromJson(r);
    expect(q.ml, isNotNull);
    expect(q.mle, isNotNull);
    expect(q.permuted([1, 0, 2, 3]).ml, same(q.ml));
  });
}
