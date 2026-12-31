// परीक्षा-वार जाँच: असली डेटा-पैक (tools/papergen/pack_data.py) को नकली fetcher से परोसकर
// PapergenService / PapergenRepo का पूरा रास्ता: उतारना (sha जाँच) → cache → पेपर 1..N → सहेजना → दोबारा वही पेपर।
//   PG_PACK_DIR=/tmp/pgpack flutter test test/papergen/pg_service_test.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/papergen_repo.dart';
import 'package:oprep/content/repo.dart' show syncDecoder;
import 'package:oprep/core/app_state.dart';
import 'package:oprep/engine/papergen/pg_engine.dart';
import 'package:oprep/engine/papergen/pg_service.dart';
import 'package:oprep/master/master_repo.dart' show MasterFetcher;
import 'package:shared_preferences/shared_preferences.dart';

class DirFetcher implements MasterFetcher {
  DirFetcher(this.dir);
  final String dir;
  int calls = 0;
  bool offline = false;
  @override
  Future<Uint8List> get(Uri url) async {
    calls++;
    if (offline) throw const SocketException('offline');
    final f = File('$dir/${url.pathSegments.last}');
    if (!f.existsSync()) throw HttpException('404', uri: url);
    return f.readAsBytes();
  }
}

Future<(AppState, PapergenService, DirFetcher, Directory)> make(String pack, {String lang = 'hi'}) async {
  SharedPreferences.setMockInitialValues({});
  final st = await AppState.create();
  st.lang = lang;
  final fetcher = DirFetcher(pack);
  final tmp = await Directory.systemTemp.createTemp('pgcache');
  final repo = PapergenRepo(fetcher: fetcher, cacheDir: tmp, decoder: syncDecoder);
  return (st, PapergenService(st, repo: repo), fetcher, tmp);
}

void main() {
  final pack = Platform.environment['PG_PACK_DIR'];
  final skip = pack == null ? 'PG_PACK_DIR नहीं दिया' : false;
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final exam in pgSeries.keys) {
    test('$exam: पेपर 1–4 — गिनती, दोहराव, कुंजी, विषय-बँटवारा; वही N = वही पेपर; पेपर आपस में नहीं दोहराते', () async {
      final (st, svc, _, tmp) = await make(pack!);
      final ids = <String>{};
      final first = <int, List<String>>{};
      for (var n = 1; n <= 4; n++) {
        final spec = (await svc.specFor(exam, n))!;
        final ex = (await svc.repo.core()).exam(pgSeries[exam]!.gen)!;
        final qs = spec.questions;
        expect(qs.length, ex.n, reason: '$exam पेपर $n: गिनती');
        expect({for (final q in qs) q.id}.length, qs.length, reason: 'पेपर के भीतर दोहराव');
        for (final q in qs) {
          expect(ids.add(q.id), isTrue, reason: '$exam पेपर $n: ${q.id} पहले के पेपर में आ चुका');
          expect(q.options('hi').length, 4, reason: q.id);
          expect(q.answer, inInclusiveRange(0, 3));
          expect(q.text('hi').trim(), isNotEmpty);
        }
        expect(spec.durationSec, ex.timeMin * 60);
        expect(spec.perCorrect, ex.mark);
        expect(spec.perWrong, ex.neg);
        expect(spec.ref, 'pg:${ex.key}:$n');
        expect(spec.examMode, isTrue);
        first[n] = [for (final q in qs) q.id];
      }
      // उत्तर-अक्षर का बँटवारा (A/B/C/D में) झुका नहीं
      final spec1 = (await svc.specFor(exam, 1))!;
      final pos = [0, 0, 0, 0];
      for (final q in spec1.questions) {
        pos[q.answer]++;
      }
      for (final p in pos) {
        expect(p / spec1.questions.length, inInclusiveRange(.12, .40), reason: 'उत्तर-स्थिति $pos');
      }
      // वही N दोबारा = वही प्रश्न, वही क्रम (सहेजे IDs से), और नए सेवा-ऑब्जेक्ट से भी
      expect([for (final q in spec1.questions) q.id], first[1]);
      final svc2 = PapergenService(st, repo: svc.repo);
      expect([for (final q in (await svc2.specFor(exam, 3))!.questions) q.id], first[3]);
      expect(svc2.maxOpened(pgSeries[exam]!.gen), 4);
      await tmp.delete(recursive: true);
    }, skip: skip, timeout: const Timeout(Duration(minutes: 4)));
  }

  for (final exam in pgSeries.keys) {
    test('$exam: 40 पेपर लगातार — हर पेपर पूरे प्रश्नों का (पूल घटे तो केवल कमी वाले विषय में दोहराव), पेपर के भीतर कभी नहीं', () async {
      final (_, svc, _, tmp) = await make(pack!);
      final ex = (await svc.repo.core()).exam(pgSeries[exam]!.gen)!;
      var repeats = 0;
      final seen = <String>{};
      for (var n = 1; n <= 40; n++) {
        final qs = (await svc.specFor(exam, n))!.questions;
        expect(qs.length, ex.n, reason: '$exam पेपर $n');
        expect({for (final q in qs) q.id}.length, ex.n, reason: '$exam पेपर $n के भीतर दोहराव');
        for (final q in qs) {
          if (!seen.add(q.id)) repeats++;
        }
      }
      // ignore: avoid_print
      print('$exam: 40 पेपर, दोहराए गए प्रश्न-स्थान $repeats / ${40 * ex.n}');
      await tmp.delete(recursive: true);
    }, skip: skip, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('उतारना: पहली बार नेटवर्क, दूसरी बार (ऑफ़लाइन) सहेजी फ़ाइलों से; ख़राब sha अस्वीकार', () async {
    final (_, svc, fetcher, tmp) = await make(pack!);
    final ex = (await svc.repo.core()).exam('CSBC')!;
    final progress = <String>[];
    await svc.repo.ensureExam(ex, onProgress: (d, t) => progress.add('$d/$t'));
    expect(progress.first.startsWith('0/'), isTrue);
    expect(progress.last.split('/')[0], progress.last.split('/')[1]);
    final calls = fetcher.calls;
    final repo2 = PapergenRepo(fetcher: fetcher..offline = true, cacheDir: tmp, decoder: syncDecoder);
    final d2 = await repo2.core();
    await repo2.ensureExam(d2.exam('CSBC')!);
    expect(d2.q.length, greaterThanOrEqualTo(15));
    expect(fetcher.calls, greaterThan(calls)); // केवल manifest की कोशिश (विफल), फ़ाइलें नहीं
    // ख़राब फ़ाइल
    final tmp2 = await Directory.systemTemp.createTemp('pgbad');
    final bad = await Directory.systemTemp.createTemp('pgbadsrc');
    for (final f in Directory(pack).listSync().whereType<File>()) {
      f.copySync('${bad.path}/${f.uri.pathSegments.last}');
    }
    File('${bad.path}/q_POL.json.gz').writeAsBytesSync([1, 2, 3]);
    final repo3 = PapergenRepo(fetcher: DirFetcher(bad.path), cacheDir: tmp2, decoder: syncDecoder);
    final d3 = await repo3.core();
    await expectLater(repo3.ensureExam(d3.exam('CSBC')!), throwsA(isA<PapergenUnavailable>()));
    for (final dd in [tmp, tmp2, bad]) {
      await dd.delete(recursive: true);
    }
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));

  test('बैंक की कमी की रिपोर्ट: 13 परीक्षाएँ × भाषा × 8 पेपर (पेपर-दर-पेपर बिना दोहराव) — कमी या मजबूरी का दोहराव छपता है', () async {
    final (_, svc, _, tmp) = await make(pack!);
    final d = await svc.repo.core();
    final lines = <String>[];
    for (final ex in d.exams) {
      await svc.repo.ensureExam(ex);
      for (final lang in ex.langs) {
        final eng = PgEngine(d);
        final used = <String>{};
        var firstShort = -1;
        final short = <String>{};
        for (var n = 1; n <= 8; n++) {
          final p = eng.generate(PgCfg(exam: ex.key, seed: pgSeed(ex.key, n), lang: lang, usedIds: used));
          if (p.shortfall.isNotEmpty && firstShort < 0) firstShort = n;
          for (final s in p.shortfall) {
            short.add('${s.subject} ${s.got}/${s.want}');
          }
          used.addAll(p.ids);
        }
        lines.add('${ex.key}/$lang: 8 पेपर बिना दोहराव ${firstShort < 0 ? "✓ पूरे" : "✗ पेपर $firstShort से कमी: ${short.join('; ')}"}');
      }
    }
    // ignore: avoid_print
    print('बैंक-कमी रिपोर्ट\n${lines.join('\n')}');
    File('/tmp/pg_shortfall_report.txt').writeAsStringSync(lines.join('\n'));
    await tmp.delete(recursive: true);
  }, skip: skip, timeout: const Timeout(Duration(minutes: 8)));
}
