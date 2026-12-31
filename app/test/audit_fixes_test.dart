// 24–25 दिसंबर 2026 की सामग्री-जाँच के सुधार: पैक सच में ठीक हैं, और English मोड के छोटे लेबल English में हैं।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/feeds.dart';
import 'package:oprep/content/label_en.dart';

dynamic gz(String p) => jsonDecode(utf8.decode(gzip.decode(File(p).readAsBytesSync())));
final _dev = RegExp(r'[\u0900-\u097F]');

Iterable<(String, Map<String, dynamic>)> questions() sync* {
  for (final d in Directory('assets/content').listSync().whereType<Directory>()) {
    final exam = d.path.split('/').last;
    for (final sub in ['q', 'mocks']) {
      final dir = Directory('${d.path}/$sub');
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.json.gz') || f.path.endsWith('index.json.gz')) continue;
        final j = gz(f.path);
        for (final q in (j is List ? j : (j as Map)['questions'] as List)) {
          yield (exam, (q as Map).cast<String, dynamic>());
        }
      }
    }
  }
}

void main() {
  final all = questions().toList();

  test('जाँच के सब उत्तर और विकल्प-क्रम अभ्यास और पेपर दोनों में लगे हैं', () {
    final fix = jsonDecode(File('../content/fixes/audit_2026-12-24.json').readAsStringSync()) as Map;
    final ans = {for (final x in fix['answers'] as List) x['id']: x};
    final ord = {for (final x in fix['option_order'] as List) x['id']: x};
    final hidden = {...(jsonDecode(File('../content/fixes/hidden_questions.json').readAsStringSync()) as List).cast<String>()};
    final seen = <String>{};
    for (final (_, q) in all) {
      final a = ans[q['id']], o = ord[q['id']];
      if (a != null) {
        seen.add(q['id'] as String);
        expect(q['a'], a['a'], reason: q['id'] as String);
        // उत्तर "इनमें से कोई नहीं": व्याख्या सही मिलान बताती है (27 दिसं को हाथ से जाँची)
        if (q['id'] == 'daroga-q-001463') continue;
        expect(q['x'], anyOf(startsWith('(${'abcde'[a['a'] as int]})'), startsWith('सही उत्तर: '), contains((q['o'] as List)[a['a'] as int].toString().split(' ').first)), reason: q['id'] as String); // विकल्प खेल में बदलते हैं, इसलिए अक्षर की जगह पाठ भी ठीक
      }
      if (o != null) {
        seen.add(q['id'] as String);
        expect(q['oe'], o['oe'], reason: q['id'] as String);
      }
    }
    // केवल असली पेपर में रखे प्रश्न (doubt_hold), जिनका असली पेपर पैक में नहीं
    final hold = {...((jsonDecode(File('../content/fixes/doubt_hold_2026-12-25.json').readAsStringSync()) as Map)['app']['paper_only'] as List).cast<String>()};
    expect(seen.union(hold), containsAll({...ans.keys, ...ord.keys}.difference(hidden)));
  });

  test('PDF का कचरा कहीं नहीं: टूटा ₹, छिपे ब्रैकेट-चिह्न, अलग पड़ी मात्रा, स्रोत-पेपर की पहचान', () {
    final junk = RegExp(r'`\s*\d(?!.*@)|[\uE000-\uF8FF]|\u200B|\u094D\u094D|आॅ|([×÷√π])\1\1|(?:^|\s)ाली-\d|\d{4}-\d+ SSC क|Held on \d\d-|हल प्रश्न पत्र|जगह WORK|(?:^|[\s(])[\u093E-\u094D](?=\s|$|[\u0900-\u097F])');
    for (final (_, q) in all) {
      for (final k in ['p', 'q', 'qe', 'o', 'oe', 'x', 'xe']) {
        for (final v in q[k] is List ? q[k] as List : [q[k]]) {
          if (v is String) expect(junk.firstMatch(v)?.group(0), isNull, reason: '${q['id']}.$k: $v');
        }
      }
    }
  });

  test('हर प्रश्न: उत्तर विकल्पों के भीतर, हिंदी और English विकल्प बराबर संख्या में', () {
    for (final (_, q) in all) {
      final o = (q['o'] ?? q['oe']) as List;
      expect(q['a'] as int, lessThan(o.length), reason: '${q['id']}');
      if (q['o'] != null && q['oe'] != null) expect((q['oe'] as List).length, (q['o'] as List).length, reason: '${q['id']}');
    }
  });

  test('NTPC: 95% से ज़्यादा प्रश्न हिंदी में और 98% टॉपिक से जुड़े; manifest की गिनती सही', () {
    final m = gz('assets/content/ntpc/manifest.json.gz') as Map;
    var n = 0, hi = 0, linked = 0;
    for (final s in m['subjects'] as List) {
      final byTopic = <String, int>{};
      final parts = <String, Set<int>>{};
      for (var i = 0; i < (s['parts'] as int); i++) {
        for (final q in gz('assets/content/ntpc/q/${s['id']}/$i.json.gz') as List) {
          n++;
          if (q['q'] != null) hi++;
          if (q['t'] != null) {
            linked++;
            byTopic.update(q['t'] as String, (v) => v + 1, ifAbsent: () => 1);
            (parts[q['t'] as String] ??= {}).add(i);
          }
        }
      }
      for (final c in s['chapters'] as List) {
        for (final t in c['topics'] as List) {
          expect(t['q'], byTopic[t['id']] ?? 0, reason: '${t['hi']}');
          expect((t['parts'] as List).toSet(), parts[t['id']] ?? <int>{}, reason: '${t['hi']}');
        }
      }
    }
    expect(n, (m['counts'] as Map)['q']);
    expect(hi / n, greaterThan(.95));
    expect(linked / n, greaterThan(.98));
  });

  test('सिपाही: भौतिकी, रसायन, जीव विज्ञान के हर टॉपिक में कोई न कोई नोट', () {
    for (final s in (gz('assets/content/sipahi/manifest.json.gz') as Map)['subjects'] as List) {
      if (!const ['physics', 'chemistry', 'bio'].contains(s['id'])) continue;
      for (final c in s['chapters'] as List) {
        for (final t in c['topics'] as List) {
          expect(t['notes'] == true || ((t['nk'] as List?)?.isNotEmpty ?? false), isTrue, reason: '${t['hi']}');
        }
      }
    }
  });

  test('English मोड: पेपर के नाम, वन-लाइनर के साल और नौकरी की योग्यता में हिंदी नहीं बचती', () {
    final left = <String>{};
    for (final (_, q) in all) {
      final pl = q['pl'] as String?;
      if (pl != null && _dev.hasMatch(pyqLabelEn(pl))) left.add(pl.replaceAll(RegExp(r'\d+'), '#'));
    }
    for (final d in Directory('assets/content').listSync(recursive: true).whereType<File>()) {
      if (!d.path.contains('/ol/')) continue;
      for (final o in gz(d.path) as List) {
        final x = o['x'] as String, i = x.lastIndexOf('★');
        if (i >= 0 && _dev.hasMatch(paperTagEn(x.substring(i + 1).trim()))) left.add(x.substring(i));
      }
    }
    final dict = parseFeedDict(jsonDecode(File('assets/feeds/en.json').readAsStringSync()));
    final feed = feedToEnglish(jsonDecode(File('assets/feeds/jobs.json').readAsStringSync()), dict).json;
    for (final j in feed is List ? feed : (feed as Map).values.whereType<List>().first) {
      final q = j['qual'] as String?;
      if (q != null && _dev.hasMatch(jobQualEn(q))) left.add(q);
    }
    expect(left, isEmpty);
  });

  test('रेपो दर: 4 दिसंबर 2026 की ताज़ा दर प्रश्न, नोट और वन-लाइनर में; असली पेपर का प्रश्न जस का तस', () {
    final by = {for (final (_, q) in all) q['id']: q};
    final now = by['sipahi-q-004809']!, m = by['sipahi-q-004796']!, pyq = by['ntpc-q-017034']!;
    expect(now['o'][now['a']], '6.00%');
    expect(m['ml']['l2'], m['mle']['l2']);
    expect(m['ml']['l2'].map((r) => r[1]), ['18%', '6.25%', '6.00%', '5.75%']);
    expect(m['o'][m['a']], 'A-3, B-4, C-2, D-1');
    expect(pyq['o'][pyq['a']], contains('5.50%'));
    final n = gz('assets/content/sipahi/notes/economy-3-1.json.gz') as Map;
    expect(n['md'], contains('| रेपो दर | 6.00% (4 दिसंबर 2026 से) |'));
    expect(n['md_en'], contains('| Repo rate | 6.00% (since 4 December 2026) |'));
    final o = (gz('assets/content/sipahi/ol/economy.json.gz') as List).firstWhere((o) => o['id'] == 'sipahi-ol-000229');
    expect(o['x'], endsWith('6.00%'));
    expect(o['xe'], endsWith('6.00% from 4 December 2026'));
  });
}
