// माइंड मैप का ताला = ऐप का ताला। दोनों सूचियों में एक भी टॉपिक का फ़र्क आए तो यह टेस्ट गिरेगा।
import 'dart:io';
// चलाएँ: flutter test test/mind_map_access_test.dart
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/mind_map_access.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/master/master_models.dart';
import 'package:oprep/screens/mind_map.dart';

import 'screens_test.dart' show app, seeded, settle, teardown;

Future<Map<String, dynamic>> _js(String f, int head, int tail) async {
  final raw = (await rootBundle.loadString('assets/mindmap/www/data/$f', cache: false)).trim();
  return jsonDecode(raw.substring(head, raw.length - tail)) as Map<String, dynamic>;
}

Future<Map<String, dynamic>> _catalog() => _js('catalog.js', 'window.ALFA_CAT='.length, 1);

void _locks(bool on) {
  ProAccess.debugEnforce = on ? true : null;
  ProAccess.debugPaid = on ? false : null;
  ProAccess.debugTrial = on ? false : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    _locks(false);
    MindMapScreen.debugWebOverride = null;
  });

  late AppState st;
  late MasterTree tree;
  Future<void> open(WidgetTester t) async {
    st = await seeded(t);
    await t.runAsync(() async => tree = await st.master.tree());
  }

  testWidgets('मैप के 209 टॉपिक = मास्टर बैंक के 209 NCERT नोट, हर एक सही नोट से जुड़ा', (t) async {
    await open(t);
    await t.runAsync(() async {
      final titles = {
        for (final s in tree.subjects)
          for (final c in s.chapters)
            for (final x in c.topics)
              for (final n in x.notes)
                if (n.kind == 'ncert') x.code: n.title.replaceFirst(RegExp(r'^[\d.]+\s*'), ''),
      };
      final seen = <String>{};
      var checked = 0;
      for (final s in (await _catalog())['subjects'] as List) {
        for (final c in s['ch'] as List) {
          final body = await _js('${c['id']}.js', 'alfaChap('.length, 2);
          for (final (i, x) in (c['t'] as List).indexed) {
            final k = x['k'] as String;
            expect(seen.add(k), isTrue, reason: '$k दो बार');
            expect(k.toLowerCase(), startsWith('${c['id']}-'));
            // क्रमांक पर भरोसा नहीं (जीव विज्ञान अ.1 का क्रम अलग है): नोट का नाम ही मिलाओ
            final want = titles[k]!;
            if (want.length <= 60) {
              expect(((body['topics'] as List)[i] as Map)['note_title'], want, reason: k);
              checked++;
            }
          }
        }
      }
      expect(seen, titles.keys.toSet());
      expect(seen.length, 209);
      expect(checked, greaterThan(150));
    });
    await teardown(t);
  });

  testWidgets('हर परीक्षा: मैप में खुला ⇔ ऐप में NCERT नोट मुफ़्त खुलता है', (t) async {
    await open(t);
    _locks(true);
    await t.runAsync(() async {
      final exams = [for (final e in (await st.repo.index())) if (e.available) e.id];
      expect(exams.length, greaterThan(10));
      for (final e in exams) {
        final m = await st.repo.manifest(e);
        // ऐप की ओर से, उन्हीं जाँचों से जो पन्ने लगाते हैं (मास्टर सूची की पट्टी, पढ़ाई टैब का टॉपिक)
        final want = <String>{};
        for (final s in tree.subjects) {
          for (final c in s.chapters) {
            for (final x in c.topics) {
              if (x.notes.any((n) => n.kind == 'ncert') && ProAccess.masterTopicOpen(s.topicRank(x))) want.add('ncert-${x.code}');
            }
          }
        }
        for (final x in m.topicById.values) {
          if (ProAccess.topicOpen(x)) want.addAll(ncertRefsOf(tree, e, x).map((r) => r.id));
        }
        final got = mindMapFreeCodes(tree, exam: e, manifest: m);
        expect({for (final k in got) 'ncert-$k'}, want, reason: e);
        expect(got.length, inInclusiveRange(14, 34), reason: '$e: मुफ़्त सूची अचानक बड़ी या छोटी');
        for (final sj in ['BIO', 'PHY', 'CHE', 'HIS', 'GEO', 'POL', 'ECO']) {
          expect(got.where((k) => k.startsWith(sj)).length, greaterThanOrEqualTo(2), reason: '$e $sj');
        }
      }
    });
    await teardown(t);
  });

  testWidgets('MCQ अभ्यास: गिनती केवल असली प्रश्नों की; बंद टॉपिक पैक के रास्ते नहीं खुलता', (t) async {
    await open(t);
    _locks(true);
    await t.runAsync(() async {
      for (final e in (await st.repo.index()).where((e) => e.available)) {
        final m = await st.repo.manifest(e.id), p = await st.master.profile(e.id);
        final n = mindMapPractice(tree, manifest: m, profile: p);
        var pack = 0;
        for (final k in n.keys) {
          final x = mindMapPackTopic(m, k);
          if (x == null) {
            expect(p.forTopic(tree.topicByCode[k]!).q, n[k], reason: '${e.id} $k');
          } else {
            pack++;
            expect(ProAccess.topicOpen(x), isTrue);
            expect(await st.repo.topicQuestions(e.id, x), isNotEmpty, reason: '${e.id} $k');
          }
        }
        // ignore: avoid_print
        print('${e.id}: बटन ${n.length}/209 (पैक से $pack), मुफ़्त ${mindMapFreeCodes(tree, exam: e.id, manifest: m).length}');
      }
    });
    await teardown(t);
  });

  testWidgets('मास्टर बैंक के प्रश्न: अपनी परीक्षा के PYQ पहले, सीमा के अंदर, दोहराव नहीं', (t) async {
    await open(t);
    await t.runAsync(() async {
      final p = await st.master.profile('sipahi');
      var done = 0;
      for (final s in tree.subjects) {
        for (final c in s.chapters) {
          for (final x in c.topics) {
            if (x.file == null || p.forTopic(x).q == 0) continue;
            try {
              await rootBundle.load('assets/master/${x.file}');
            } catch (_) {
              continue; // यह फ़ाइल APK में नहीं (इंटरनेट से आती है)
            }
            final q = mindMapQuestions(x, await st.master.topic(x), p, max: 100);
            expect(q, isNotEmpty, reason: x.code);
            expect(q.length, lessThanOrEqualTo(100));
            expect(q.map((e) => e.id).toSet().length, q.length);
            final r = [for (final e in q) e.ownIn('sipahi') ? 0 : (e.isPyq ? 1 : 2)];
            expect(r, [...r]..sort(), reason: x.code);
            done++;
          }
        }
      }
      expect(done, greaterThan(0));
    });
    await teardown(t);
  });

  for (final locked in [true, false]) {
    testWidgets(locked ? 'ताला लगा: पन्ने को ऐप की मुफ़्त-सूची मिलती है' : 'PRO या मुफ़्त महीना: सब खुला, सूची नहीं जाती', (t) async {
      await open(t);
      _locks(true);
      if (!locked) ProAccess.debugPaid = true;
      String? url;
      MindMapScreen.debugWebOverride = (u) {
        url = u;
        return const SizedBox.expand();
      };
      await t.runAsync(() => st.repo.manifest(st.exam));
      await t.pumpWidget(app(st, const MindMapScreen()));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await settle(t);
      expect(t.takeException(), isNull);
      final q = Uri.parse(url!).queryParameters;
      if (locked) {
        final m = await t.runAsync(() => st.repo.manifest('sipahi'));
        expect(q['pro'], '0');
        expect(q['free']!.split(',').toSet(), mindMapFreeCodes(tree, exam: 'sipahi', manifest: m));
      } else {
        expect(q['pro'], '1');
        expect(q.containsKey('free'), isFalse);
      }
      await teardown(t);
    });
  }

  test('मैप के पैकेज में कोई चाबी, अनलॉक-कोड या भुगतान नहीं (APK और repo दोनों से पढ़ा जा सकता है)', () {
    for (final f in ['app.js', 'index.html', 'data/catalog.js']) {
      final s = File('assets/mindmap/www/$f').readAsStringSync();
      expect(RegExp(r'secret|sha256|checkCode|codeHash|upi://', caseSensitive: false).firstMatch(s)?.group(0), isNull, reason: f);
    }
  });
}
