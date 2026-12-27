// प्रगति रिपोर्ट के चित्र: सही नाप, हर परीक्षा और हर मात्रा के डेटा पर बिना गड़बड़ी, और रिपोर्ट के आँकड़े पन्ने वाले ही।
// नीचे के नाम और आँकड़े केवल टेस्ट के लिए हैं।
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'support.dart';

const m = PetGender.male, f = PetGender.female;
final today = DateTime(2026, 12, 27);

PetTestEntry entry(DateTime d, PetExam e, PetGender g, Map<PetEvent, num> v) =>
    PetTestEntry(date: d, exam: e, gender: g, results: PetResults.fromValues(v));

/// [n] अभ्यास, हर बार थोड़ा बेहतर (बीच में एक बार कमज़ोर)।
List<PetTestEntry> practice(PetExam e, PetGender g, int n, {int every = 2}) {
  final rules = PetEngine.rules(e, g).events;
  return [
    for (var i = 0; i < n; i++)
      entry(today.subtract(Duration(days: 1 + (n - 1 - i) * every)), e, g, {
        for (final r in rules)
          r.event: r.boolean
              ? 1
              : r.lowerIsBetter
                  ? r.passBand.limit * (1.02 - (i == 2 ? 0 : i) * .025) ~/ 1
                  : r.event == PetEvent.pullUps
                      ? r.passBand.limit + i ~/ 2
                      : r.passBand.limit + (i == 2 ? 0 : i) * 2 + 1,
      }),
  ];
}

/// पोस्टर वाला नमूना
List<PetTestEntry> sipahiSample() => [
      for (final (d, run, hj, sp) in [(13, 352, 48, 198), (15, 338, 49, 206), (18, 343, 50, 210), (21, 333, 51, 214), (24, 322, 52, 221), (26, 316, 53, 224)])
        entry(DateTime(2026, 12, d), PetExam.sipahi, m, {PetEvent.run: run, PetEvent.highJump: hj, PetEvent.shotPut: sp}),
    ];

Future<void> save(ui.Image img, String name) async {
  if (!autoUpdateGoldenFiles) return;
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File('test/goldens/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

/// कोई पन्ना ख़ाली न हो: कितने अलग रंग
Future<int> colours(ui.Image img) async {
  final d = (await img.toByteData())!.buffer.asUint32List();
  return {for (var i = 0; i < d.length; i += 7) d[i]}.length;
}

void main() {
  setUpAll(loadFonts);

  ReportInput input(PetExam e, PetGender g, List<PetTestEntry> l, {String name = 'राहुल कुमार', String lang = 'hi', List<RunSession> runs = const [], PetRegion region = PetRegion.general}) =>
      ReportInput(exam: e, gender: g, region: region, entries: l, runs: runs, studentName: name, lang: lang, date: today);

  Future<void> render(ReportInput d, {String? shot}) async {
    final poster = await renderReportPoster(d);
    expect((poster.width, poster.height), (1080, 1920));
    expect(await colours(poster), greaterThan(50));
    if (shot != null) await save(poster, 'R_${shot}_png');
    poster.dispose();
    final pages = await renderReportPages(d);
    expect(pages.length, d.log.hasData ? 2 : 1);
    for (final (i, p) in pages.indexed) {
      expect((p.width, p.height), (1240, 1754));
      expect(await colours(p), greaterThan(50));
      if (shot != null) await save(p, 'R_${shot}_p${i + 1}');
      p.dispose();
    }
  }

  testWidgets('सिपाही: पोस्टर और दो पन्ने', (t) async {
    await t.runAsync(() => render(input(PetExam.sipahi, m, sipahiSample()), shot: 'sipahi'));
  });

  testWidgets('हर परीक्षा, दोनों लिंग, 0/1/2/3/40 अभ्यास, दोनों भाषाएँ', (t) async {
    await t.runAsync(() async {
      for (final e in PetExam.values) {
        for (final g in [m, f]) {
          if (!PetEngine.rules(e, g).available) continue;
          for (final n in [0, 1, 2, 3, 40]) {
            final shot = switch (n) { 1 when g == m => '${e.id}_1', 3 when g == f => '${e.id}_f3', 40 when g == m => '${e.id}_40', _ => null };
            await render(input(e, g, practice(e, g, n), lang: g == f ? 'en' : 'hi'), shot: shot);
          }
        }
      }
    });
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('अधूरा, फ़ेल, बिना नाम, बहुत लंबा नाम, GPS दौड़, लद्दाख', (t) async {
    await t.runAsync(() async {
      final day = DateTime(2026, 12, 20);
      await render(input(PetExam.sipahi, m, [entry(day, PetExam.sipahi, m, {PetEvent.run: 330})], name: ''), shot: 'incomplete');
      await render(
          input(
              PetExam.daroga,
              m,
              [
                for (var i = 0; i < 4; i++)
                  entry(day.add(Duration(days: i)), PetExam.daroga, m, {PetEvent.run: 420 + i * 5, PetEvent.highJump: 44, PetEvent.longJump: 150, PetEvent.shotPut: 200}),
              ],
              name: 'अभिमन्यु प्रताप नारायण सिंह चौहान उर्फ़ छोटू कुमार'),
          shot: 'fail');
      RunSession run(int d, int h, double sec, double dist, PetRegion r) => RunSession(
          startedAt: DateTime(2026, 12, d, h), exam: PetExam.sscgd, gender: m, targetMeters: dist, distanceMeters: dist, elapsedMs: (sec * 1000).round(), targetTimeMs: (sec * 1000).round(), reachedTarget: true);
      await render(ReportInput(exam: PetExam.sscgd, gender: m, region: PetRegion.ladakh, runs: [for (var i = 1; i < 9; i++) run(i, 6, 430 - i * 4.3, 1600, PetRegion.ladakh)], studentName: 'Rahul', date: today, showGender: false),
          shot: 'ladakh');
    });
  });

  test('आँकड़े: पंक्तियाँ, कुल, बदलाव का वाक्य', () {
    final d = input(PetExam.sipahi, m, sipahiSample());
    expect(d.status.text, '${d.log.standing.total}');
    expect(d.rows.length, 6);
    expect(d.rows.first.day, DateTime(2026, 12, 26));
    expect(d.rows.first.total, d.log.standing.total);
    final x = d.series(null, max: 12);
    expect(x.change!.$1, startsWith('13 दिन में '));
    expect(x.change!.$2, 1);
    expect([for (final r in x.refs) r.label], ['100', '42']);
    expect(d.series(PetEvent.run, max: 4).capped, isTrue);
    expect(d.series(PetEvent.run, max: 4).points.length, 4);
    expect([for (final r in d.series(PetEvent.run, max: 12).refs) r.label], ['<5:00', '6:00']);
    expect(d.short(PetEvent.highJump, 53), "4'5\"");
    // दो अभ्यास: न ग्राफ़, न बदलाव का दावा
    final two = input(PetExam.sipahi, m, sipahiSample().take(2).toList()).series(null, max: 12);
    expect((two.enough, two.change), (false, null));
    // एक ही दिन दो दौड़: दो पंक्तियाँ, कुल केवल आख़िरी के साथ
    RunSession run(int h, int sec) => RunSession(
        startedAt: DateTime(2026, 12, 26, h), exam: PetExam.sipahi, gender: m, targetMeters: oneMileMeters, distanceMeters: oneMileMeters, elapsedMs: sec * 1000, targetTimeMs: sec * 1000, reachedTarget: true);
    final gps = input(PetExam.sipahi, m, sipahiSample(), runs: [run(7, 330), run(8, 310)]);
    expect([for (final r in gps.rows.take(3)) r.values[PetEvent.run]], [310, 330, 316]);
    expect([for (final r in gps.rows.take(3)) r.total != null], [true, false, false]);
    expect(gps.rows.first.values[PetEvent.highJump], 53);
  });
}
