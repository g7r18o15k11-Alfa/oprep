// alfaacademy.in feeds (करंट अफ़ेयर्स, नौकरी सूचना) और v0.2.1 सामग्री-सुधारों के tests
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/feeds.dart';
import 'package:oprep/content/label_en.dart';
import 'package:oprep/core/feed_service.dart';
import 'package:oprep/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Object? asset(String name) => jsonDecode(File('assets/feeds/$name').readAsStringSync());

List<Map<String, dynamic>> part(String exam, String subject) {
  final out = <Map<String, dynamic>>[];
  final dir = Directory('assets/content/$exam/q/$subject');
  for (final f in dir.listSync().whereType<File>()) {
    out.addAll((jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync()))) as List).cast<Map<String, dynamic>>());
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CA parsers', () {
    test('valid bundled issue parses: 5 issues (15 → 11), 10 cards, 47 one-liners, 31 MCQ', () {
      final issues = parseCaIndex(asset('ca-index.json'))!;
      expect([for (final i in issues) i.ank], [15, 14, 13, 12, 11]);
      expect(issues.first.label, 'अंक 15 · 14–20 दिसंबर 2026');
      expect(issues.first.cards, '/data/ca-cards/2026-12-20.json');
      expect(parseCaCards(asset('ca-cards.json'))!.length, 10);
      final p = parseCaPractice(asset('ca-practice.json'))!;
      expect(p.oneLiners.length, 47);
      expect(p.mcq.length, 31);
      expect(p.mcq.every((m) => m.options.length == 4 && m.answer >= 0 && m.answer < 4), true);
    });

    test('malformed rows are dropped, malformed roots return null', () {
      expect(parseCaIndex(null), isNull);
      expect(parseCaIndex({'issues': 'x'}), isNull);
      expect(parseCaIndex({'issues': [{'id': 'a'}]}), isNull); // ज़रूरी fields नहीं
      expect(parseCaIndex({'issues': [{'id': 'a', 'ank': 1, 'from': '2026-11-01', 'to': '2026-11-07', 'label': 'L', 'cards': 'https://evil.example/x.json'}]}), isNull);
      expect(parseCaCards({'cards': [{'id': 1}, 'x', null]}), isNull);
      final p = parseCaPractice({
        'ol': [['q', 'a'], ['only-q'], 5],
        'mcq': [
          ['q1', ['a', 'b', 'c', 'd'], 2, 'e'],
          ['q2', ['a', 'b', 'c'], 0, 'e'], // 3 विकल्प
          ['q3', ['a', 'b', 'c', 'd'], 4, 'e'], // उत्तर सीमा से बाहर
          ['q4', ['a', '', 'c', 'd'], 1], // ख़ाली विकल्प
          ['q5', ['a', 'b', 'c', 'd'], '1'], // उत्तर पाठ
        ],
      })!;
      expect(p.oneLiners.length, 1);
      expect(p.mcq.single.q, 'q1');
    });

    test('empty inputs return null', () {
      expect(parseCaIndex({'issues': []}), isNull);
      expect(parseCaCards({'cards': []}), isNull);
      expect(parseCaPractice({'ol': [], 'mcq': []}), isNull);
      expect(parseCaPractice('[]'), isNull);
    });
  });

  group('jobs parser + fit', () {
    test('valid bundled feed: 25 items, ranges parsed, updated date', () {
      final f = parseJobs(asset('jobs.json'), live: false)!;
      expect(f.items.length, 25);
      expect(f.updated, DateTime(2026, 12, 25));
      final jsa = f.items.firstWhere((j) => j.id == 'bihar-vidhansabha-jsa-01-2026');
      expect(jsa.ageMax, 42);
      expect(jsa.ageMaxText, '37–42');
      expect(jsa.lastDate, DateTime(2026, 12, 6));
      expect(jsa.openOn(DateTime(2026, 12, 2)), false); // stage = exam: आवेदन बंद
      expect(f.items.any((j) => j.openOn(DateTime(2026, 12, 25))), true);
      expect(jsa.daysLeft(DateTime(2026, 12, 2, 18)), 4);
      expect(jsa.detailUrl, 'https://www.alfaacademy.in/job.html?id=bihar-vidhansabha-jsa-01-2026');
    });

    test('malformed / empty', () {
      expect(parseJobs(null, live: true), isNull);
      expect(parseJobs({'items': 3}, live: true), isNull);
      final f = parseJobs({'items': [{'id': 'a'}, {'id': 'b', 'title': 'T', 'org': 'O', 'last_date': '06-12-2026'}, {'id': 'b', 'title': 'dup', 'org': 'O'}]}, live: true)!;
      expect(f.items.single.title, 'T');
      expect(f.items.single.lastDate, isNull); // ग़लत तारीख़-रूप
      expect(parseJobs({'items': []}, live: true)!.items, isEmpty);
    });

    test('fit: qualification, age where all three fields exist, ranges → check', () {
      Job j({String q = '12', Object? amin, Object? amax, String? on}) => parseJobs({
            'items': [
              {'id': 'x', 'title': 't', 'org': 'o', 'min_qual': q, 'age_min': amin, 'age_max': amax, 'age_on': on}
            ]
          }, live: true)!
              .items
              .single;
      expect(jobFit(j(q: 'grad'), education: '12', dob: '2005-01-01'), JobFit.no);
      expect(jobFit(j(), education: '12', dob: '2005-01-01'), JobFit.yes);
      expect(jobFit(j(amin: 18, amax: 25, on: '2026-12-23'), education: '12', dob: '2005-01-01'), JobFit.yes);
      expect(jobFit(j(amin: 18, amax: 25, on: '2026-12-23'), education: '12', dob: '1999-01-01'), JobFit.check); // 27: छूट संभव
      expect(jobFit(j(amin: 18, amax: 25, on: '2026-12-23'), education: '12', dob: '1990-01-01'), JobFit.no);
      expect(jobFit(j(amin: 18, amax: 25, on: '2026-12-23'), education: '12', dob: '2010-01-01'), JobFit.no);
      expect(jobFit(j(amin: 18, amax: '37–42', on: '2026-08-01'), education: '12', dob: '2000-01-01'), JobFit.check);
      expect(jobFit(j(amin: 18, amax: 25), education: '12', dob: '2005-01-01'), JobFit.check); // age_on नहीं
      expect(jobFit(j(q: 'x'), education: '12', dob: null), JobFit.check);
    });
  });

  group('FeedService', () {
    Future<(FeedService, SharedPreferences, Clock)> svc(Map<String, String?> web) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final calls = <String>[];
      final f = FeedService(prefs, clock, http: (u) async {
        calls.add(u.toString());
        return web[u.toString()];
      });
      return (f, prefs, clock);
    }

    test('offline: bundled copy, marked not live', () async {
      final (f, _, _) = await svc({});
      await f.load();
      expect(f.ca!.live, false);
      expect(f.ca!.issue.ank, 15);
      expect(f.jobs!.live, false);
      await f.refresh();
      expect(f.ca!.live, false); // नेटवर्क विफल → वही प्रति
    });

    test('live fetch → validated → cached; malformed later fetch keeps cache; 6-hour throttle', () async {
      final newIndex = {
        'issues': [
          {'id': '2026-11-29', 'ank': 12, 'from': '2026-11-23', 'to': '2026-11-29', 'label': 'अंक 12 · 23–29 नवंबर 2026', 'cards': '/data/ca-cards/2026-11-29.json', 'practice': 'https://abc.usrfiles.com/ugd/p12.json'},
        ]
      };
      final cards = {'id': '2026-11-29', 'cards': [{'id': 'c1', 'tag': 'बिहार', 't': 'शीर्षक', 'p': ['बिंदु'], 'gk': []}]};
      final practice = {'ol': [['q', 'a']], 'mcq': [['q', ['a', 'b', 'c', 'd'], 1, 'e']]};
      final web = <String, String?>{
        'https://www.alfaacademy.in/data/ca-cards/index.json': jsonEncode(newIndex),
        'https://www.alfaacademy.in/data/ca-cards/2026-11-29.json': jsonEncode(cards),
        'https://abc.usrfiles.com/ugd/p12.json': jsonEncode(practice),
        'https://www.alfaacademy.in/data/jobs.json': jsonEncode({'updated': '2026-12-01', 'items': [{'id': 'j', 'title': 'T', 'org': 'O'}]}),
      };
      final (f, prefs, clock) = await svc(web);
      await f.load();
      await f.refresh();
      expect(f.ca!.issue.ank, 12);
      expect(f.ca!.live, true);
      expect(f.ca!.practice!.mcq.single.answer, 1);
      expect(f.jobs!.items.single.id, 'j');
      // नई प्रति cache से लौटती है
      final f2 = FeedService(prefs, clock, http: (_) async => null);
      await f2.load();
      expect(f2.ca!.issue.ank, 12);
      // 6 घंटे के भीतर दोबारा नहीं
      web['https://www.alfaacademy.in/data/ca-cards/index.json'] = '{broken';
      web['https://www.alfaacademy.in/data/jobs.json'] = jsonEncode({'items': []});
      clock.advance(const Duration(hours: 2));
      await f.refresh();
      expect(f.ca!.issue.ank, 12);
      clock.advance(const Duration(hours: 5));
      await f.refresh(); // ख़राब JSON → मौजूदा प्रति बनी रहती है
      expect(f.ca!.issue.ank, 12);
      expect(f.jobs!.items.single.id, 'j');
    });

    test('hash वेबसाइट जैसा: 12 असली जोड़े', () {
      final l = jsonDecode(File('test/fixtures/feed_hash.json').readAsStringSync()) as List;
      expect(l.length, 12);
      for (final x in l) {
        expect(feedHash(x['hi'] as String), x['hash']);
      }
    });

    test('English मोड: वेबसाइट के शब्दकोश से; न मिले तो हिंदी; शब्दकोश cache में रहता है', () async {
      const site = 'https://www.alfaacademy.in', wix = 'https://a.usrfiles.com/ugd';
      String dict(Map<String, String> m, [Map? extra]) => jsonEncode({'v': 1, 'k': 'fnv', 't': {for (final e in m.entries) feedHash(e.key): e.value}, ...?extra});
      final web = <String, String?>{
        '$site/data/ca-cards/index.json': jsonEncode({'issues': [{'id': 'i', 'ank': 12, 'from': '2026-11-23', 'to': '2026-11-29', 'label': 'अंक 12', 'cards': '/data/ca-cards/i.json', 'practice': '$wix/p.json'}]}),
        '$site/data/ca-cards/i.json': jsonEncode({'id': 'i', 'cards': [{'id': 'c1', 'tag': 'बिहार', 't': 'शीर्षक', 'p': ['एक  दो', 'दो', '6.17%।', 'तीन।'], 'gk': ['तीन']}]}),
        '$wix/p.json': jsonEncode({'ol': [['प्र', 'उ', 'बिहार']], 'mcq': [['प्र', ['क', 'ख', 'ग', 'घ'], 1, 'व्या', 'बिहार']]}),
        '$site/data/jobs.json': jsonEncode({'items': [{'id': 'j', 'title': 'भर्ती', 'org': 'आयोग', 'fee': [{'k': 'सामान्य', 'v': '₹100'}]}]}),
        '$site/data/i18n/en.json': dict({'भर्ती': 'base', 'बिहार': 'Bihar'}, {'m': {'/data/i18n/d/jobs.json': '$wix/old.json'}}),
        '$wix/old.json': dict({'भर्ती': 'old', 'सामान्य': 'General'}),
        '$site/data/i18n/d/jobs.json': dict({'भर्ती': 'Recruitment'}),
        '$site/data/i18n/d/ca-cards/i.json': dict({'शीर्षक': 'Title', 'एक दो': 'one two', 'तीन': 'three'}),
        '$site/data/i18n/u/p.json': dict({'प्र': 'q', 'उ': 'a', 'क': 'A', 'ख': 'B', 'ग': 'C', 'घ': 'D', 'व्या': 'x'}),
      };
      final (f, prefs, clock) = await svc(web);
      var lang = 'hi';
      f.lang = () => lang;
      await f.load();
      await f.refresh();
      expect(f.ca!.cards.single.title, 'शीर्षक');
      expect(f.jobs!.english, false);
      lang = 'en';
      final c = f.ca!.cards.single;
      expect(c.title, 'Title');
      expect(c.points, ['one two', 'दो', '6.17%.', 'three.']); // दूसरा शब्दकोश में नहीं → हिंदी
      expect(c.tag, 'बिहार'); // फ़िल्टर की चाबी नहीं बदलती
      final m = f.ca!.practice!.mcq.single;
      expect([m.q, ...m.options, m.answer, f.ca!.practice!.oneLiners.single.$2], ['q', 'A', 'B', 'C', 'D', 1, 'a']);
      final j = f.jobs!.items.single;
      expect([j.title, j.org, j.fee.single.k], ['Recruitment', 'आयोग', 'General']);
      expect(f.jobs!.english, false); // तीन में से दो ही English
      final f2 = FeedService(prefs, clock, http: (_) async => null)..lang = () => 'en';
      await f2.load();
      expect([f2.jobs!.items.single.title, f2.ca!.cards.single.title], ['Recruitment', 'Title']);
      // अगली बार शब्दकोश न उतरे तो पहले वाली English बनी रहे
      web.removeWhere((k, _) => k.contains('i18n') || k.endsWith('old.json'));
      clock.advance(const Duration(hours: 7));
      await f.refresh();
      expect(f.jobs!.items.single.title, 'Recruitment');
    });

    test('APK की प्रति: 25 नौकरियाँ और अंक 15 English मोड में पूरे English', () async {
      final (f, _, _) = await svc({});
      f.lang = () => 'en';
      await f.load();
      final dev = RegExp('[\u0900-\u097F]');
      expect([f.ca!.english, f.jobs!.english], [true, true]);
      final left = <String>[
        for (final c in f.ca!.cards) ...[c.title, ...c.points, ...c.gk, caTagLabel(c.tag, 'en')],
        for (final o in f.ca!.practice!.oneLiners) ...[o.$1, o.$2],
        for (final m in f.ca!.practice!.mcq) ...[m.q, ...m.options, m.exp ?? ''],
        for (final j in f.jobs!.items) ...[j.title, j.org, j.qual ?? '', j.summary ?? '', j.ageNote ?? '', ...j.fee.expand((x) => [x.k, x.v]), ...j.datesMore.expand((x) => [x.k, x.v])],
      ].where(dev.hasMatch).toList();
      expect(left, isEmpty);
    });

    test('only alfaacademy.in and usrfiles practice URLs are allowed', () {
      expect(FeedService.allowedUrl(Uri.parse('https://www.alfaacademy.in/data/jobs.json')), true);
      expect(FeedService.allowedUrl(Uri.parse('https://63a7.usrfiles.com/ugd/x.json')), true);
      expect(FeedService.allowedUrl(Uri.parse('http://www.alfaacademy.in/data/jobs.json')), false);
      expect(FeedService.allowedUrl(Uri.parse('https://evil.example/data.json')), false);
      expect(FeedService.allowedUrl(Uri.parse('https://alfaacademy.in.evil.example/x')), false);
    });
  });

  group('v0.2.1 content fixes (built pack)', () {
    test('override: sipahi-q-012658 (राजकीय पशु) excluded', () {
      final all = [for (final s in Directory('assets/content/sipahi/q').listSync().whereType<Directory>()) ...part('sipahi', s.uri.pathSegments[s.uri.pathSegments.length - 2])];
      expect(all.any((q) => q['id'] == 'sipahi-q-012658'), false);
      expect(all.length, greaterThan(17000));
    });

    // वेब-आयात की कच्ची फ़ाइलें (/home/claude/web_import) उसी मशीन पर हैं जहाँ पैक बना था; न हों तो कच्चे-बनाम-पैक मिलान नहीं हो सकता
    const enrichRaw = '/home/claude/web_import/work/enrich_patch.jsonl', dailyRaw = '/home/claude/web_import/data/questions/questions.jsonl';

    test('enrich: only empty fields filled, never overwritten', skip: File(enrichRaw).existsSync() ? null : 'कच्ची फ़ाइल इस मशीन पर नहीं: $enrichRaw', () {
      // एक id की कई पंक्तियाँ: पहली पंक्ति का मान (build.py का नियम)
      final patchById = <String, Map<String, dynamic>>{};
      for (final l in File(enrichRaw).readAsLinesSync()) {
        final r = jsonDecode(l) as Map<String, dynamic>;
        final t = patchById.putIfAbsent('${r['exam']}|${r['id']}', () => {});
        r.forEach((k, v) => t.putIfAbsent(k, () => v));
      }
      final patch = patchById.values.toList();
      final raw = <String, Map<String, dynamic>>{
        for (final l in File('/home/claude/oprep/content/sipahi/questions.jsonl').readAsLinesSync())
          if (l.isNotEmpty) (jsonDecode(l) as Map<String, dynamic>)['id'] as String: jsonDecode(l) as Map<String, dynamic>
      };
      final built = <String, Map<String, dynamic>>{
        for (final s in Directory('assets/content/sipahi/q').listSync().whereType<Directory>())
          for (final q in part('sipahi', s.uri.pathSegments[s.uri.pathSegments.length - 2])) q['id'] as String: q
      };
      var filled = 0, kept = 0;
      for (final p in patch.where((p) => p['exam'] == 'sipahi')) {
        final b = built[p['id']];
        final r = raw[p['id']]!;
        if (b == null) continue;
        if (p['exp_hi'] != null) {
          if ((r['exp_hi'] ?? '').toString().trim().isEmpty) {
            expect(b['x'], (p['exp_hi'] as String).trim());
            filled++;
          } else {
            expect(b['x'], (r['exp_hi'] as String).trim());
            kept++;
          }
        }
        if (p['q_en'] != null && r['q_en'] == null) expect(b['qe'] ?? b['q'], (p['q_en'] as String).trim()); // हिंदी = English हो तो एक ही बार
      }
      expect(filled, greaterThan(200));
      expect(kept, 0);
    });

    test('web daily questions added to sipahi and daroga bihar_gk; changeable facts skipped', () {
      final s = part('sipahi', 'bihar_gk').where((q) => q['or'] == 'alfa_daily').toList();
      final d = part('daroga', 'bihar_gk').where((q) => q['or'] == 'alfa_daily').toList();
      expect(s.length, 152);
      expect(d.length, 152);
      expect(s.every((q) => (q['src'] as String).startsWith('https://www.alfaacademy.in/data/daily/')), true);
      expect(s.where((q) => q['c'] == 'bihar_gk-4').length, greaterThan(0));
      if (File(dailyRaw).existsSync()) {
        final web = [for (final l in File(dailyRaw).readAsLinesSync()) jsonDecode(l) as Map<String, dynamic>];
        final changeable = web.where((w) => w['changeable_fact'] == 'हाँ').map((w) => 'sipahi-web-${(w['id'] as String).toLowerCase()}').toSet();
        expect(s.any((q) => changeable.contains(q['id'])), false);
      }
      expect(part('sipahi', 'bio').any((q) => q['id'] == 'sipahi-web-bpc-20250803-067' && q['ty'] == 'match'), true);
      expect(part('sipahi', 'chemistry').any((q) => q['id'] == 'sipahi-web-sub-rasayan-012' && q['t'] == 'chemistry-2-1'), true);
    });

    test('daroga P29/P30 papers carry the source note', () {
      final idx = jsonDecode(utf8.decode(gzip.decode(File('assets/content/daroga/mocks/index.json.gz').readAsBytesSync()))) as List;
      for (final id in ['daroga-mock-pyq-p29-2023', 'daroga-mock-pyq-p30-2024']) {
        final m = idx.firstWhere((m) => m['id'] == id) as Map;
        expect((m['note_hi'] as String).contains('प्रकाशित संकलन'), true);
      }
    });
  });
}
