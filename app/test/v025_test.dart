// v0.2.5: प्रश्न-टैग (प्रकार × स्तर), फ़िल्टर, छात्र-स्तर, स्तर-जाँच, पढ़ाई-टैब finder, सुमेलन-मरम्मत
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/engine/qfilter.dart';
import 'package:oprep/engine/shuffle.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeRules;

List<Map<String, dynamic>> chunks(String exam) => [
      for (final f in Directory('assets/content/$exam/q').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json.gz')))
        ...(jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))) as List).cast<Map<String, dynamic>>(),
    ];

Map<String, dynamic> manifestJson(String exam) =>
    jsonDecode(utf8.decode(gzip.decode(File('assets/content/$exam/manifest.json.gz').readAsBytesSync()))) as Map<String, dynamic>;

Question qq(String id, {int df = 2, String qt = 'simple'}) => Question(id: id, subject: 'gk', qHi: 'प्रश्न $id', oHi: const ['क', 'ख', 'ग', 'घ'], answer: 0, df: df, qt: qt);

void main() {
  group('टैग-मर्ज और बाहर किए प्रश्न (बना pack)', () {
    final report = jsonDecode(File('../tools/content_pack/out/build_report.json').readAsStringSync()) as Map<String, dynamic>;

    test('हर प्रश्न का स्तर 1–3 और मान्य प्रकार; manifest की गिनती = प्रश्न', () {
      for (final exam in ['sipahi', 'daroga', 'ntpc', 'sscgd']) {
        final qs = chunks(exam);
        final counts = <String, List<int>>{};
        for (final q in qs) {
          final df = q['df'] as int;
          final qt = (q['qt'] as String?) ?? 'simple';
          expect(df, inInclusiveRange(1, 3), reason: q['id'] as String);
          expect(qTypes.contains(qt), isTrue, reason: '${q['id']} $qt');
          expect(q['qt'], isNot('simple')); // simple छोड़ा जाता है (आकार)
          counts.putIfAbsent(qt, () => [0, 0, 0])[df - 1]++;
        }
        final m = Manifest.fromJson(manifestJson(exam));
        expect(m.qtc, counts, reason: exam);
        expect(countFor(sumCounts(m.subjects.map((s) => s.qtc))), qs.length, reason: exam);
      }
    });

    test('सूची-I/II मरम्मत: 748 पैच (007851 सहित), distractor-सुधार, समसामयिक जोड़ियाँ', () {
      final sip = report['sipahi'] as Map<String, dynamic>;
      expect(sip['match_list_missing_excluded'], 0);
      final mf = sip['match_fix'] as Map<String, dynamic>;
      expect(mf['patched'], 748);
      expect(mf['excluded'], isEmpty);
      expect(mf['time_sensitive'], 124);
      final byId = {for (final q in chunks('sipahi')) q['id'] as String: q};
      expect(byId['sipahi-q-007851']!['q'] as String, contains('भूटान')); // सूची-II का 5वाँ मद
      // 008375: उत्तर वही, ग़लत "b - v" बदले
      final q = byId['sipahi-q-008375']!;
      expect(q['a'], 0);
      expect((q['o'] as List)[0], 'a - ii, b - i, c - iii, d - iv');
      for (final o in q['o'] as List) {
        expect((o as String).contains(' v'), isFalse);
        final vals = RegExp(r'-\s*([ivx]+)').allMatches(o).map((m) => m.group(1)).toList();
        expect(vals.toSet().length, 4, reason: o);
      }
      expect(q['q'] as String, contains('सूची-II'));
      final q2 = byId['sipahi-q-008024']!;
      expect((q2['o'] as List)[q2['a'] as int], 'A-4, B-3, C-2, D-1');
      expect((q2['o'] as List)[0], isNot('A-2, B-4, C-4, D-1'));
      // पैच की पंक्तियों में सूची है
      final patched = byId['sipahi-q-004560']!;
      expect(patched['q'] as String, contains('सूची-II'));
      // समसामयिक: "आसान" में नहीं
      final ts = byId.values.where((x) => x['ts'] == 1).toList();
      expect(ts.length, 124);
      expect(ts.every((x) => (x['df'] as int) >= 2 && x['qt'] == 'match'), isTrue);
      // उपयोगी जोड़ी-प्रश्न ~236 से ~970
      final matches = byId.values.where((x) => x['qt'] == 'match').length;
      expect(matches, greaterThan(950));
    });

    test('दारोगा: बिना सूची वाला 1 जोड़ी-प्रश्न बाहर', () {
      expect((report['daroga'] as Map)['match_list_missing_excluded'], 1);
    });

    test('स्रोत-दोष (content/_repair) बाहर; "कम" गंभीरता वाले रहते हैं', () {
      Set<String> ids(String e) => {for (final q in chunks(e)) q['id'] as String};
      final ntpc = ids('ntpc'), dar = ids('daroga'), sip = ids('sipahi');
      for (final l in File('../content/_repair/ntpc/flags.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty)) {
        expect(ntpc.contains((jsonDecode(l) as Map)['id']), isFalse);
      }
      for (final l in File('../content/_repair/daroga/flags.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty)) {
        final r = jsonDecode(l) as Map;
        if (r['severity'] != 'कम') expect(dar.contains(r['id']), isFalse, reason: r['id'] as String);
      }
      for (final id in ['daroga-q-002912', 'daroga-q-001080', 'daroga-q-004744']) {
        expect(dar.contains(id), isTrue, reason: id);
      }
      // 25 दिसं 2026 का फ़ैसला: पेपर की कुंजी विवादित, इसलिए अभ्यास में नहीं, केवल अपने असली पेपर में (verdicts_2026-12-25.json)
      expect(dar.contains('daroga-q-002509'), isFalse);
      expect(sip.contains('sipahi-q-003427'), isFalse);
      expect(((report['ntpc'] as Map)['questions_excluded'] as Map)['source_defect'], 21);
    });

    test('NTPC: बिना पाठ (694) और चित्र/Venn वाले प्रश्न pack में नहीं', () {
      final kept = {for (final q in chunks('ntpc')) q['id'] as String};
      var empty = 0;
      for (final l in File('../content/ntpc/questions.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty)) {
        final q = jsonDecode(l) as Map;
        bool blank(Object? v) => v == null || '$v'.trim().isEmpty;
        if (blank(q['q_hi']) && blank(q['q_en'])) {
          empty++;
          expect(kept.contains(q['id']), isFalse);
        }
        final fl = '${q['flag'] ?? ''}';
        if (RegExp(r'(चित्र|figure|venn|Venn|diagram|आकृति)').hasMatch(fl)) expect(kept.contains(q['id']), isFalse, reason: fl);
      }
      expect(empty, 694);
    });
  });

  group('फ़िल्टर: गिनती और पास-स्तर fallback', () {
    test('countFor / sumCounts / countsOf', () {
      final a = {'simple': [5, 3, 1], 'statement': [0, 2, 6]};
      final b = {'statement': [1, 1, 1], 'match': [0, 4, 0]};
      final s = sumCounts([a, b]);
      expect(s, {'simple': [5, 3, 1], 'statement': [1, 3, 7], 'match': [0, 4, 0]});
      expect(countFor(s), 24);
      expect(countFor(s, types: {'statement'}), 11);
      expect(countFor(s, types: {'statement', 'match'}, level: 2), 7);
      expect(countFor(s, types: {'assertion'}), 0);
      expect(countsOf([qq('1', df: 3, qt: 'match'), qq('2', df: 3, qt: 'match'), qq('3', df: 1)]), {'match': [0, 0, 2], 'simple': [1, 0, 0]});
    });

    test('कठिन कथन-आधारित कम → मध्यम जोड़ा (बताया जाता है)', () {
      final pool = [
        for (var i = 0; i < 4; i++) qq('h$i', df: 3, qt: 'statement'),
        for (var i = 0; i < 30; i++) qq('m$i', df: 2, qt: 'statement'),
        for (var i = 0; i < 30; i++) qq('s$i', df: 3),
      ];
      final p = pickFiltered(pool, const QFilter(level: 3, types: {'statement'}), StudentLevel.intermediate, 20, Random(1));
      expect(p.qs.length, 20);
      expect(p.qs.every((q) => q.qt == 'statement'), isTrue);
      expect(p.qs.where((q) => q.df == 3).length, 4);
      expect(p.addedLevels, [2]);
      expect(p.wantedLevel, 3);
      // काफ़ी हों तो कुछ नहीं जोड़ा
      final p2 = pickFiltered(pool, const QFilter(level: 2, types: {'statement'}), StudentLevel.intermediate, 20, Random(1));
      expect(p2.addedLevels, isEmpty);
      expect(p2.qs.every((q) => q.df == 2), isTrue);
      // कुछ भी नहीं → ख़ाली (स्क्रीन "प्रश्न नहीं" दिखाती है)
      expect(pickFiltered(pool, const QFilter(types: {'assertion'}), StudentLevel.beginner, 20, Random(1)).qs, isEmpty);
    });

    test('पास वाले स्तर का क्रम', () {
      expect(nearestLevels(3), [3, 2, 1]);
      expect(nearestLevels(1), [1, 2, 3]);
      expect(nearestLevels(2), [2, 3, 1]);
    });

    test('फ़िल्टर याद रखने का JSON', () {
      const f = QFilter(level: 3, types: {'match', 'statement'});
      final back = QFilter.fromJson(jsonDecode(jsonEncode(f.toJson())));
      expect(back.level, 3);
      expect(back.types, {'match', 'statement'});
      expect(QFilter.fromJson(null).isDefault, isTrue);
      expect(QFilter.fromJson({'t': ['bogus']}).types, isEmpty);
    });
  });

  group('स्तर-मिश्रण (मिशन/दैनिक क्विज़)', () {
    final pool = [
      for (var l = 1; l <= 3; l++)
        for (var i = 0; i < 200; i++) qq('q$l-$i', df: l, qt: i % 3 == 0 ? 'statement' : 'simple'),
    ];
    for (final (lv, want) in [
      (StudentLevel.beginner, [70, 25, 5]),
      (StudentLevel.intermediate, [30, 50, 20]),
      (StudentLevel.advanced, [10, 40, 50]),
    ]) {
      test('${lv.name}: ${want.join('/')}', () {
        final got = mixPick(pool, 100, levelMix(lv), Random(7), preferComplex: lv == StudentLevel.advanced);
        expect([for (var l = 1; l <= 3; l++) got.where((q) => q.df == l).length], want);
      });
    }

    test('एडवांस: कठिन प्रकार ज़्यादा (जहाँ उपलब्ध)', () {
      final adv = mixPick(pool, 60, levelMix(StudentLevel.advanced), Random(3), preferComplex: true);
      final mid = mixPick(pool, 60, levelMix(StudentLevel.advanced), Random(3));
      int cx(List<Question> l) => l.where((q) => complexTypes.contains(q.qt)).length;
      expect(cx(adv), greaterThan(cx(mid)));
      expect(cx(adv) / adv.length, closeTo(.5, .05)); // बराबर-बराबर, जितने हों
    });

    test('किसी स्तर में कम हों तो पास वाले स्तर से भरें', () {
      final small = [for (var i = 0; i < 2; i++) qq('e$i', df: 1), for (var i = 0; i < 50; i++) qq('m$i', df: 2), for (var i = 0; i < 50; i++) qq('h$i', df: 3)];
      final got = mixPick(small, 20, levelMix(StudentLevel.beginner), Random(1));
      expect(got.length, 20);
      expect(got.where((q) => q.df == 1).length, 2);
      expect(got.where((q) => q.df == 2).length, greaterThan(got.where((q) => q.df == 3).length));
    });

    test('splitByRatio जोड़ हमेशा n', () {
      for (var n = 0; n < 60; n++) {
        for (final l in StudentLevel.values) {
          expect(splitByRatio(n, levelMix(l)).fold(0, (a, b) => a + b), n);
        }
      }
    });
  });

  group('स्तर-जाँच (placement)', () {
    test('10 प्रश्न: 3 आसान · 4 मध्यम · 3 कठिन, आसान से कठिन', () {
      final pool = [for (var l = 1; l <= 3; l++) for (var i = 0; i < 20; i++) qq('p$l-$i', df: l)];
      final set = placementSet(pool, Random(1));
      expect(set.length, 10);
      expect([for (var l = 1; l <= 3; l++) set.where((q) => q.df == l).length], [3, 4, 3]);
      expect([for (final q in set) q.df], [for (final q in set) q.df]..sort());
    });

    test('सुझाव', () {
      List<(int, bool)> ans(List<int> right) => [
            for (var l = 1; l <= 3; l++)
              for (var i = 0; i < [3, 4, 3][l - 1]; i++) (l, i < right[l - 1]),
          ];
      expect(suggestLevel(ans([3, 4, 3])), StudentLevel.advanced);
      expect(suggestLevel(ans([3, 4, 2])), StudentLevel.advanced); // 9/10, कठिन 2/3
      expect(suggestLevel(ans([3, 3, 1])), StudentLevel.intermediate);
      expect(suggestLevel(ans([3, 2, 0])), StudentLevel.intermediate); // 5/10, मध्यम 2/4
      expect(suggestLevel(ans([2, 1, 0])), StudentLevel.beginner);
      expect(suggestLevel(ans([1, 3, 3])), StudentLevel.advanced);
      expect(suggestLevel(const []), StudentLevel.beginner);
    });

    test('"अगले स्तर पर चलें?" — 7 सक्रिय दिन ≥85%, कभी अपने-आप नहीं', () {
      final now = DateTime(2026, 12, 10);
      String d(int back) => now.subtract(Duration(days: back)).toIso8601String().substring(0, 10);
      final good = {for (var i = 0; i < 7; i++) d(i): [20, 18]};
      expect(levelUpDue(good, now), isTrue);
      expect(levelUpDue({...good, d(2): [20, 15]}, now), isFalse); // एक दिन 75%
      expect(levelUpDue({for (var i = 0; i < 6; i++) d(i): [20, 19]}, now), isFalse); // 6 दिन
      expect(levelUpDue({for (var i = 0; i < 7; i++) d(i): [3, 3]}, now), isFalse); // बहुत कम प्रश्न
      expect(levelUpDue({for (var i = 0; i < 7; i++) d(i * 3): [20, 19]}, now), isFalse); // 14 दिन से पुराने
    });

    test('स्तर का id', () {
      expect(levelFromId('advanced'), StudentLevel.advanced);
      expect(levelFromId(null), StudentLevel.intermediate);
      expect(levelFromId('x'), StudentLevel.intermediate);
    });
  });

  group('पढ़ाई-टैब finder ("परीक्षा के लिए ज़रूरी")', () {
    final m = Manifest.fromJson(manifestJson('sipahi'));
    test('ज़रूरी टॉपिक PYQ-गिनती के क्रम में, ~80% PYQ ढकते हैं', () {
      final hist = m.subject('history')!;
      expect(hist.recBasis, 'topic');
      final rec = recommendedTopics(hist);
      expect(rec, isNotEmpty);
      expect([for (final t in rec) t.rec], [for (final t in rec) t.rec]..sort());
      final all = hist.topics.fold(0, (a, t) => a + t.pyq);
      final covered = rec.fold(0, (a, t) => a + t.pyq);
      expect(covered / all, inInclusiveRange(.75, 1.0));
      expect(rec.length, lessThan(hist.topics.length));
    });

    test('अध्याय-आधार वाले विषय: ज़रूरी अध्यायों के टॉपिक', () {
      // v0.3.2: content/sipahi/_topic_links (build.py → topic_links) के बाद गणित/हिंदी के PYQ भी टॉपिक से जुड़े,
      // इसलिए sipahi में अब कोई "chapter" आधार वाला विषय नहीं — तब हर "topic" आधार वाले विषय की सूची जाँचें।
      final chs = m.subjects.where((s) => s.recBasis == 'chapter').toList();
      for (final ch in chs) {
        final rec = recommendedTopics(ch);
        expect(rec.every((t) => t.chapter.rec != null), isTrue);
      }
      if (chs.isEmpty) {
        for (final s in m.subjects.where((s) => s.recBasis == 'topic')) {
          final rec = recommendedTopics(s);
          expect(rec, isNotEmpty, reason: s.id);
          expect(rec.every((t) => t.rec != null && t.chapter.subject == s), isTrue, reason: s.id);
        }
      }
    });

    test('गिनती: स्तर के साथ घटती है; ज़रूरी < पूरा', () {
      final all = finderCounts(m, const FinderSel(kind: 'mcq'));
      expect(all.mcq, m.subjects.fold(0, (a, s) => a + s.q));
      final hard = finderCounts(m, const FinderSel(kind: 'mcq', lvl: 3));
      expect(hard.mcq, lessThan(all.mcq));
      final rec = finderCounts(m, const FinderSel(kind: 'mcq', mode: 'rec'));
      expect(rec.mcq, lessThan(all.mcq));
      expect(rec.mcq, greaterThan(0));
      final sub = finderCounts(m, const FinderSel(sub: 'polity', kind: 'ol'));
      expect(sub.ol, m.subject('polity')!.ol);
      expect(FinderSel.fromJson(const FinderSel(sub: 'bio', kind: 'mcq', lvl: 2, mode: 'rec').toJson()).toJson(),
          const FinderSel(sub: 'bio', kind: 'mcq', lvl: 2, mode: 'rec').toJson());
    });

    test('NTPC: टॉपिक नहीं → ज़रूरी ख़ाली (पूरा अध्याय का सुझाव)', () {
      final n = Manifest.fromJson(manifestJson('ntpc'));
      expect(n.subjects.every((s) => s.recBasis == 'none'), isTrue);
      expect(finderTopics(n, const FinderSel(mode: 'rec')), isEmpty);
    });
  });

  group('विकल्प-क्रम: सुमेलन-प्रश्न (v0.3.2)', () {
    test('कोड प्रश्न की सूचियों से मिलें तो क्रम बदलता है, सही कोड वही रहता है; न मिलें तो ताला', () {
      final ms = chunks('sipahi').where((q) => q['qt'] == 'match').map(Question.fromJson).take(200).toList();
      var free = 0;
      for (final q in ms) {
        final l = questionLock(q);
        if (l == OrderLock.full) continue;
        free++;
        final d = displayQuestion(q, 'm-${q.id}');
        expect(d.options('hi')[d.answer], q.options('hi')[q.answer], reason: q.id);
        // हर कोड-विकल्प के चिह्न प्रश्न की सूची में हैं
        final labels = questionListLabels(q.qHi ?? q.qEn);
        for (final o in q.options('hi')) {
          expect(optionTokens(o).every(labels.contains), isTrue, reason: '${q.id} $o');
        }
      }
      expect(free, greaterThan(ms.length * .6), reason: 'ज़्यादातर सुमेलन अब बदलते हैं');
    });
  });

  group('OP आर्केड खेल-समय', () {
    test('मुफ़्त 10 + पढ़ाई/मिशन से +5, अधिकतम 30; Pro 60', () {
      expect(ArcadeRules.funCapMinutes(isPro: false, bonusMinutes: ArcadeRules.bonusMinutesFor(studyMinutes: 0, missionItemsDone: 0)), 10);
      expect(ArcadeRules.funCapMinutes(isPro: false, bonusMinutes: ArcadeRules.bonusMinutesFor(studyMinutes: 65, missionItemsDone: 1)), 25);
      expect(ArcadeRules.funCapMinutes(isPro: false, bonusMinutes: ArcadeRules.bonusMinutesFor(studyMinutes: 600, missionItemsDone: 5)), 30);
      expect(ArcadeRules.funCapMinutes(isPro: true), 60);
    });
  });
}
