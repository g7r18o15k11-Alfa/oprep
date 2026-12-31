// v0.3.6 दोस्तों के साथ लाइव मैच: घड़ी-मिलान, समय-सारिणी (lockstep), अंक, समाप्ति (2 मिनट), ग़ायब (15 s),
// दो नक़ली फ़ोन का simulation (घड़ी ±5 मिनट, नेटवर्क 50–800 ms, एक तुरंत/एक धीरे, एक कट जाए), service (MemoryDocStore),
// और पन्ने/मैच-रूम के goldens (हिं/EN × 360, कुछ 320)।
// चलाएँ: flutter test test/v036_live_test.dart   (goldens: --update-goldens)
// सुरक्षा-नियम: firebase/tests/live.test.mjs (emulator)। Cloud Function का हिसाब: firebase/functions/src/duel.test.ts।
import 'dart:async';
import 'dart:io';
import 'support/test_fonts.dart';
import 'dart:math';

// fake_async flutter_test के साथ आता है (pubspec में अलग से नहीं जोड़ा — निदेशक pubspec ख़ुद बदलते हैं)
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/clock_sync.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/live_logic.dart';
import 'package:oprep/cloud/live_service.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/challenges.dart';
import 'package:oprep/screens/invite_popups.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/screens/live_match.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _t0 = DateTime(2026, 12, 2, 10);
const _a = 'u_a', _b = 'u_b';

Future<AppState> _user(DocStore db, String uid, String name, Clock clock, {String lang = 'hi'}) async {
  SharedPreferences.setMockInitialValues({});
  final st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: clock, cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid)));
  st.lang = lang;
  st.onboarded = true;
  st.profile = Profile()
    ..name = name
    ..dob = '2005-06-15'
    ..gender = 'M'
    ..domicile = 'BR'
    ..exams = ['sipahi']
    ..createdAt = '2026-11-28';
  st.currentExam = 'sipahi';
  expect(await st.cloud.signIn(), isNull);
  expect(await st.cloud.createAccount(name), isNull);
  return st;
}

void _befriend(Map<String, Map<String, dynamic>> docs) {
  docs['friends/$_a/list/$_b'] = {'status': 'ok', 'username': 'rahul_bpsc', 'at': _t0};
  docs['friends/$_b/list/$_a'] = {'status': 'ok', 'username': 'aarav_kne', 'at': _t0};
}

/// गणित का सेट (repo की ज़रूरत नहीं) — सही विकल्प हमेशा i % 4
LiveMatch _mathDraft({int n = 10, int seed = 7}) => LiveMatch(
      id: '', a: '', b: '', an: '', bn: '', kind: LiveKind.math, title: 'गुणा · पहाड़े 2–10', seed: seed, n: n, ref: 'mr.mul.0',
      items: [for (var i = 0; i < n; i++) LiveItem(prompt: '$i × 7 = ?', options: ['${i * 7}', '${i * 7 + 1}', '${i * 7 + 2}', '${i * 7 + 3}'].rotated(i), answer: i % 4)],
    );

extension on List<String> {
  /// सही उत्तर (पहला) को i%4 पर
  List<String> rotated(int i) {
    final out = [...this];
    final first = out.removeAt(0);
    out.insert(i % 4, first);
    return out;
  }
}

const _friendB = FriendRow(uid: _b, username: 'rahul_bpsc', status: 'ok');

// ================================================================ नक़ली नेटवर्क (simulation)

/// हर फ़ोन का अपना रास्ता सर्वर तक: ऊपर (लिखना/पढ़ना) और नीचे (उत्तर/listener) की देरी अलग-अलग; क्रम नहीं बदलता
class _Holder {
  late MemoryDocStore server;
}

class _LatencyStore implements DocStore {
  _LatencyStore(this.h);
  final _Holder h;
  int Function() up = () => 0, down = () => 0;
  bool offline = false;

  Future<void> _wait(int ms) => ms <= 0 ? Future<void>.value() : Future<void>.delayed(Duration(milliseconds: ms));

  Future<T> _rt<T>(Future<T> Function() f) async {
    await _wait(up());
    if (offline) throw const CloudError('unavailable');
    final v = await f();
    await _wait(down());
    if (offline) throw const CloudError('unavailable');
    return v;
  }

  @override
  Future<Map<String, dynamic>?> get(String path) => _rt(() => h.server.get(path));
  @override
  Future<List<Doc>> query(Q q) => _rt(() => h.server.query(q));
  @override
  Future<int> count(Q q) => _rt(() => h.server.count(q));
  @override
  Future<void> commit(List<WriteOp> ops) => _rt(() => h.server.commit(ops));
  @override
  String newId() => h.server.newId();

  Stream<T> _delayed<T>(Stream<T> Function() src) {
    late StreamController<T> c;
    StreamSubscription<T>? sub;
    var last = 0;
    final sw = Stopwatch()..start();
    c = StreamController<T>(
      onListen: () {
        sub = src().listen((v) {
          if (offline) return;
          final now = sw.elapsedMilliseconds;
          final at = max(last, now + down());
          last = at;
          Timer(Duration(milliseconds: at - now), () {
            if (!offline && !c.isClosed) c.add(v);
          });
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return c.stream;
  }

  @override
  Stream<List<Doc>> watch(Q q) => _delayed(() => h.server.watch(q));
  @override
  Stream<Map<String, dynamic>?> watchDoc(String path) => _delayed(() => h.server.watchDoc(path));
}

class _SimResult {
  final Map<int, (int, String)> shownA = {}, shownB = {};
  LiveResult? ra, rb;
  int bothQuestionMismatch = 0;
  Map<String, dynamic>? finalDoc;
}

/// दो फ़ोन, एक सर्वर — सब नक़ली समय में
Future<_SimResult> _simulate({
  required int skewA,
  required int skewB,
  required (int, int) latA,
  required (int, int) latB,
  required int seed,
  bool function = true,
  int n = 10,
  int? disconnectBAt,
}) async {
  final out = _SimResult();
  final h = _Holder();
  final clock = Clock(_t0);
  final setup = MemoryDocStore(now: clock.now);
  h.server = setup;
  final la = _LatencyStore(h), lb = _LatencyStore(h);
  final a = await _user(la, _a, 'aarav_kne', clock);
  final b = await _user(lb, _b, 'rahul_bpsc', clock);
  final docs = Map.of(setup.docs);
  _befriend(docs);
  fakeAsync((fa) {
    final base = _t0.millisecondsSinceEpoch;
    int trueNow() => base + fa.elapsed.inMilliseconds;
    final server = MemoryDocStore(now: () => DateTime.fromMillisecondsSinceEpoch(trueNow()));
    server.docs.addAll(docs);
    h.server = server;
    final r = Random(seed);
    int lat((int, int) range) => range.$1 + r.nextInt(range.$2 - range.$1 + 1);
    la.up = () => lat(latA);
    la.down = () => lat(latA);
    lb.up = () => lat(latB);
    lb.down = () => lat(latB);
    final sa = LiveService.of(a.cloud)..localNowFn = () => trueNow() + skewA;
    final sb = LiveService.of(b.cloud)..localNowFn = () => trueNow() + skewB;

    // नक़ली Cloud Function: स्वीकार होते ही (ठंडी शुरुआत 1.2 s) सर्वर-समय + 4 s
    if (function) {
      server.watchDoc('duel/${_a}_$_b').listen((d) {
        if (d == null || d['state'] != 'accepted' || d['startAt'] != null) return;
        Timer(const Duration(milliseconds: 1200), () {
          final cur = server.docs['duel/${_a}_$_b']!;
          if (cur['state'] != 'accepted' || cur['startAt'] != null) return;
          final p = server.docs['duel/${_a}_$_b/p/$_a'];
          final fresh = p != null && trueNow() - (p['seen'] as DateTime).millisecondsSinceEpoch <= liveGoneMs;
          server.docs['duel/${_a}_$_b'] = {...cur, if (fresh) ...{'state': 'live', 'startAt': DateTime.fromMillisecondsSinceEpoch(trueNow() + liveStartLeadMs)} else ...{'state': 'done', 'why': 'left', 'gone': _a}};
          unawaited(server.commit([WriteOp.merge('_sim/tick', {'x': trueNow()})]));
        });
      });
    }

    void watch(LiveService s, Map<int, (int, String)> shown, {required bool fast}) {
      s.addListener(() {
        final mo = s.moment;
        if (mo.phase == LivePhase.question && !shown.containsKey(mo.i) && s.questions != null) {
          shown[mo.i] = (trueNow(), s.questions![mo.i].id);
          final i = mo.i;
          // तेज़ खिलाड़ी 0.3 s में सही; धीमा 9 s में (हर तीसरा ग़लत, हर पाँचवाँ बिना उत्तर)
          if (fast) {
            Timer(const Duration(milliseconds: 300), () => s.answer(i, s.keys[i]));
          } else if (i % 5 != 4) {
            Timer(const Duration(seconds: 9), () => s.answer(i, i % 3 == 0 ? (s.keys[i] + 1) % 4 : s.keys[i]));
          }
        }
        if (s.result != null) {
          if (identical(s, sa)) out.ra ??= s.result;
          if (identical(s, sb)) out.rb ??= s.result;
        }
      });
    }

    watch(sa, out.shownA, fast: true);
    watch(sb, out.shownB, fast: false);
    // b: न्योते का listener (NotifyService जैसा), 1.2 s में "स्वीकार करें"
    var accepted = false;
    void maybeAccept() {
      final inv = sb.invites;
      if (!accepted && inv.isNotEmpty) {
        accepted = true;
        Timer(const Duration(milliseconds: 1200), () => sb.accept(inv.first));
      }
    }

    sb.addListener(maybeAccept);
    lb.watch(Q('duel', where: [Where('b', '==', _b)])).listen(sb.applyIncoming);
    // login के बाद घड़ी-मिलान (NotifyService.start जैसा)
    sa.warmUp();
    sb.warmUp();
    sa.send(f: _friendB, draft: _mathDraft(n: n));
    // नमूना: दोनों "प्रश्न" दिखा रहे हों तो एक ही प्रश्न
    final end = (n * (liveQuestionMs + liveLateGraceMs + liveGapMs) + 120000);
    for (var tms = 0; tms < end; tms += 50) {
      fa.elapse(const Duration(milliseconds: 50));
      if (disconnectBAt != null && out.shownB.containsKey(disconnectBAt) && !lb.offline) lb.offline = true;
      final ma = sa.cur == null ? null : sa.moment, mb = sb.cur == null ? null : sb.moment;
      if (ma?.phase == LivePhase.question && mb?.phase == LivePhase.question && ma!.i != mb!.i) out.bothQuestionMismatch++;
      if (out.ra != null && (out.rb != null || disconnectBAt != null)) break;
    }
    fa.elapse(const Duration(seconds: 3)); // आख़िरी लिखावट (अंत) सर्वर तक पहुँचे
    out.finalDoc = server.docs['duel/${_a}_$_b'];
    if (Platform.environment['SIMDBG'] != null) {
      // ignore: avoid_print
      print('DBG elapsed=${fa.elapsed} doc=${out.finalDoc?['state']} startAt=${out.finalDoc?['startAt']} curA=${sa.cur?.state} curB=${sb.cur?.state} qA=${sa.questions?.length} inv=${sb.invites.length} shownA=${out.shownA.length} shownB=${out.shownB.length} keys=${server.docs.keys.where((k) => k.startsWith('duel')).toList()}');
    }
    sa.close();
    sb.close();
    fa.flushMicrotasks();
  });
  return out;
}

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

Widget _app(AppState st, Widget home, {bool layer = false}) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(
          theme: buildTheme(),
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          builder: layer ? (c, child) => AttentionHost(navigatorKey: navigatorKey, child: FriendInviteBridge(child: child!)) : null,
          home: home,
        );
      }),
    );

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async {
      if (call.method == 'simCountry') return 'in';
      if (call.method == 'notifStatus') return 'granted';
      return true;
    });
  });
  setUp(() {
    Speaker.instance = FakeSpeaker();
    NotifyService.port = FakeNotifyPort();
    NotifyService.foreground = () => false;
    LiveService.autoTimers = true;
    LiveService.localNowOverride = null;
  });

  // ================================================================ घड़ी-मिलान
  group('घड़ी-मिलान (NTP जैसा)', () {
    test('बराबर आने-जाने पर offset सटीक; सबसे छोटा round-trip चुना जाता है; ग़लती ≤ round-trip/2', () {
      final c = ClockSync();
      expect(c.ready, isFalse);
      expect(c.offsetMs, 0);
      // फ़ोन 300 000 ms (5 मिनट) पीछे: सर्वर = फ़ोन + 300000
      c.add(const ClockSample(1000, 1400, 301200)); // rtt 400, offset 300000
      expect(c.offsetMs, 300000);
      expect(c.errorMs, 200);
      c.add(const ClockSample(5000, 5900, 305100)); // rtt 900 (असमान) — नहीं चुना
      expect(c.offsetMs, 300000);
      c.add(const ClockSample(9000, 9100, 309070)); // rtt 100, offset 300020
      expect(c.offsetMs, 300020);
      expect(c.serverNow(10000), 310020);
      expect(c.localAt(310020), 10000);
      c.add(const ClockSample(10, 5, 100)); // उल्टा (बेतुका) — नहीं लिया
      expect(c.samples.length, 3);
    });

    test('±5 मिनट की घड़ी, असमान नेटवर्क 50–800 ms: 8 नमूनों से ग़लती छोटे round-trip की आधी से कम', () {
      final r = Random(3);
      for (final skew in [-300000, -61000, 0, 45000, 300000]) {
        final c = ClockSync();
        for (var k = 0; k < 8; k++) {
          final t = 1000000 + k * 3000; // सच्चा समय
          final up = 50 + r.nextInt(751), down = 50 + r.nextInt(751);
          c.add(ClockSample(t + skew, t + up + down + skew, t + up));
        }
        final err = (c.offsetMs - (-skew)).abs();
        expect(err, lessThanOrEqualTo(c.errorMs), reason: 'skew $skew');
      }
    });

    test('ClockSyncService: probe विफल हो तो बाकी नमूने; ensure दोबारा नहीं नापता (2 मिनट तक)', () async {
      var local = 50000, calls = 0;
      final svc = ClockSyncService(
        localNow: () => local,
        probe: (ack) async {
          calls++;
          if (calls == 2) throw const CloudError('unavailable');
          local += 40;
          ack();
          return local - 20 + 7000; // सर्वर 7 s आगे
        },
      );
      await svc.measure(samples: 4);
      expect(svc.sync.samples.length, 3);
      expect(svc.sync.offsetMs, 7000);
      await svc.ensure();
      expect(calls, 4);
      local += 200000;
      await svc.ensure(samples: 2);
      expect(calls, 6);
    });
  });

  // ================================================================ समय-सारिणी
  group('समय-सारिणी (lockstep)', () {
    LiveAnswer ans(String u, int i, int c, int at) => LiveAnswer(uid: u, i: i, c: c, at: at);
    test('दोनों जल्दी: अगला = बाद वाले उत्तर + 2.5 s; एक ही: सीमा + 1.5 s छूट + 2.5 s; कोई नहीं: वही', () {
      const s0 = 1000000;
      final s = liveSchedule(startAt: s0, n: 3, a: 'A', b: 'B', answers: [
        ans('A', 0, 1, s0 + 400),
        ans('B', 0, 2, s0 + 7000),
        ans('A', 1, 0, s0 + 7000 + liveGapMs + 1000),
      ]);
      expect(s[0].start, s0);
      expect(s[0].end, s0 + 7000);
      expect(s[0].closedEarly, isTrue);
      expect(s[1].start, s0 + 7000 + liveGapMs);
      expect(s[1].end, s[1].deadline + liveLateGraceMs);
      expect(s[1].lockAt, s[1].deadline);
      expect(s[2].start, s[1].deadline + liveLateGraceMs + liveGapMs);
      expect(s[2].end, s[2].deadline + liveLateGraceMs);
      expect(liveMatchEnd(s, s0), s[2].next);
    });

    test('बहुत देर से पहुँचा / प्रश्न से पहले का / दूसरा उत्तर — नहीं गिना; क्रम बदलें तो भी एक ही सारिणी', () {
      const s0 = 0;
      final list = [
        ans('A', 0, 1, s0 + liveQuestionMs + liveLateGraceMs + 1), // बहुत देर
        ans('B', 0, 1, s0 - liveEarlyTolMs - 1), // पहले
        ans('B', 0, 3, s0 + 5000),
        ans('B', 0, 2, s0 + 6000), // दूसरा — पहला ही गिना
      ];
      final x = liveSchedule(startAt: s0, n: 1, a: 'A', b: 'B', answers: list);
      final y = liveSchedule(startAt: s0, n: 1, a: 'A', b: 'B', answers: list.reversed);
      expect(x[0].a, isNull);
      expect(x[0].b!.c, 3);
      expect(x[0].end, y[0].end);
      expect(x[0].end, liveQuestionMs + liveLateGraceMs);
      // सीमा के ठीक बाद (छूट में) पहुँचा उत्तर गिना जाता है
      final z = liveSchedule(startAt: s0, n: 1, a: 'A', b: 'B', answers: [ans('A', 0, 1, liveQuestionMs + 900), ans('B', 0, 1, 3000)]);
      expect(z[0].a, isNotNull);
      expect(z[0].end, liveQuestionMs + 900);
      expect(z[0].lockAt, liveQuestionMs);
    });

    test('अभी क्या दिखे: कमरा → 3-2-1 → प्रश्न → सही उत्तर → अगला → अंत', () {
      const s0 = 10000;
      final s = liveSchedule(startAt: s0, n: 2, a: 'A', b: 'B', answers: [ans('A', 0, 1, s0 + 1000), ans('B', 0, 1, s0 + 2000)]);
      expect(liveMomentAt(null, const [], 0).phase, LivePhase.room);
      final cd = liveMomentAt(s0, s, s0 - 2500);
      expect(cd.phase, LivePhase.countdown);
      expect(cd.left, 2500);
      expect(cd.until, s0);
      final q = liveMomentAt(s0, s, s0 + 1500);
      expect((q.phase, q.i, q.left, q.until), (LivePhase.question, 0, liveQuestionMs - 1500, s0 + 2000));
      final rv = liveMomentAt(s0, s, s0 + 2100);
      expect((rv.phase, rv.i, rv.until), (LivePhase.reveal, 0, s0 + 2000 + liveGapMs));
      expect(liveMomentAt(s0, s, s0 + 2000 + liveGapMs).i, 1);
      expect(liveMomentAt(s0, s, liveMatchEnd(s, s0)).phase, LivePhase.done);
    });

    test('अंक: सही +10, जल्दी +0…5; दोस्त का सही/ग़लत सही उत्तर दिखने से पहले नहीं गिना जाता', () {
      const s0 = 0;
      final s = liveSchedule(startAt: s0, n: 2, a: 'A', b: 'B', answers: [ans('A', 0, 1, 0), ans('B', 0, 1, 10000), ans('A', 1, 0, 20000 + liveGapMs + 2000)]);
      expect(livePoints(ans('A', 0, 1, 0), s[0], 1), 15);
      expect(livePoints(ans('A', 0, 1, 10000), s[0], 1), 13); // 10 + round(2.5)
      expect(livePoints(ans('A', 0, 1, 20000), s[0], 1), 10);
      expect(livePoints(ans('A', 0, 2, 0), s[0], 1), 0);
      final keys = [1, 0];
      // प्रश्न 0 का ताला 10 s पर — उससे पहले दोनों के अंक 0
      expect(liveTotals(uid: 'A', a: 'A', s: s, keys: keys, serverNow: 9000).score, 0);
      expect(liveTotals(uid: 'A', a: 'A', s: s, keys: keys, serverNow: 10000).score, 15);
      final ta = liveTotals(uid: 'A', a: 'A', s: s, keys: keys), tb = liveTotals(uid: 'B', a: 'A', s: s, keys: keys);
      expect((ta.score, ta.correct, ta.answered), (15 + 12, 2, 2)); // प्रश्न 2: 12.5 s पर शुरू, 12 s में उत्तर
      expect((tb.score, tb.correct, tb.answered), (13, 1, 1));
      expect(compareTotals(ta, tb), LiveOutcome.win);
      expect(compareTotals(const LiveTotals(score: 10, correct: 1, ms: 5000), const LiveTotals(score: 10, correct: 1, ms: 4000)), LiveOutcome.lose);
      expect(compareTotals(const LiveTotals(score: 10, correct: 1, ms: 5000), const LiveTotals(score: 10, correct: 1, ms: 5000)), LiveOutcome.tie);
    });

    test('न्योता 2 मिनट; ग़ायब 15 s; छोड़ने/कटने पर जीत दूसरे की (शुरुआत से पहले — कोई नहीं)', () {
      final m = LiveMatch.from('A_B', {'a': 'A', 'b': 'B', 'kind': 'math', 'seed': 1, 'n': 5, 'state': 'invite', 'at': DateTime.fromMillisecondsSinceEpoch(1000)});
      expect(m.inviteOpenAt(1000 + liveInviteMs - 1), isTrue);
      expect(m.inviteOpenAt(1000 + liveInviteMs), isFalse);
      expect(m.inviteLeft(1000 + 30000), liveInviteMs - 30000);
      expect(m.inviteLeft(1000 + liveInviteMs + 5), 0);
      expect(liveIsGone(100, 100 + liveGoneMs), isFalse);
      expect(liveIsGone(100, 101 + liveGoneMs), isTrue);
      expect(liveIsGone(null, 0), isTrue);
      expect(liveLastSign('A', seen: 10, answers: [const LiveAnswer(uid: 'A', i: 0, c: 0, at: 50), const LiveAnswer(uid: 'B', i: 0, c: 0, at: 90)]), 50);
      final s = liveSchedule(startAt: 5000, n: 5, a: 'A', b: 'B', answers: const []);
      final left = LiveMatch.from('A_B', {'a': 'A', 'b': 'B', 'kind': 'math', 'seed': 1, 'n': 5, 'state': 'done', 'why': 'left', 'gone': 'B', 'startAt': DateTime.fromMillisecondsSinceEpoch(5000), 'endAt': DateTime.fromMillisecondsSinceEpoch(30000)});
      expect(liveResult(m: left, me: 'A', s: s, keys: const [0, 0, 0, 0, 0], serverNow: 31000)!.outcome, LiveOutcome.win);
      expect(liveResult(m: left, me: 'B', s: s, keys: const [0, 0, 0, 0, 0], serverNow: 31000)!.forfeit, isTrue);
      expect(liveResult(m: left, me: 'B', s: s, keys: const [0, 0, 0, 0, 0], serverNow: 31000)!.outcome, LiveOutcome.lose);
      final early = LiveMatch.from('A_B', {'a': 'A', 'b': 'B', 'kind': 'math', 'seed': 1, 'n': 5, 'state': 'done', 'why': 'left', 'gone': 'B', 'startAt': DateTime.fromMillisecondsSinceEpoch(5000), 'endAt': DateTime.fromMillisecondsSinceEpoch(4000)});
      expect(liveResult(m: early, me: 'A', s: s, keys: const [0, 0, 0, 0, 0], serverNow: 6000), isNull);
      // पहले से "ख़त्म" लिख देना काम नहीं आता — सारिणी पूरी होने तक नतीजा नहीं
      final ended = LiveMatch.from('A_B', {'a': 'A', 'b': 'B', 'kind': 'math', 'seed': 1, 'n': 5, 'state': 'done', 'why': 'end', 'startAt': DateTime.fromMillisecondsSinceEpoch(5000)});
      expect(liveResult(m: ended, me: 'A', s: s, keys: const [0, 0, 0, 0, 0], serverNow: 9000), isNull);
      expect(liveResult(m: ended, me: 'A', s: s, keys: const [0, 0, 0, 0, 0], serverNow: liveMatchEnd(s, 5000)), isNotNull);
    });
  });

  // ================================================================ simulation: दो फ़ोन
  group('दो नक़ली फ़ोन (simulation)', () {
    void expectInSync(_SimResult r, int n, {int? upto}) {
      final last = upto ?? n;
      for (var i = 0; i < last; i++) {
        expect(r.shownA.containsKey(i), isTrue, reason: 'A ने प्रश्न $i नहीं दिखाया');
        expect(r.shownB.containsKey(i), isTrue, reason: 'B ने प्रश्न $i नहीं दिखाया');
        final (ta, ida) = r.shownA[i]!;
        final (tb, idb) = r.shownB[i]!;
        expect(ida, idb, reason: 'प्रश्न $i: अलग प्रश्न');
        expect((ta - tb).abs(), lessThanOrEqualTo(300), reason: 'प्रश्न $i: ${ta - tb} ms का अंतर');
      }
      expect(r.bothQuestionMismatch, 0);
      if (Platform.environment['SIMDBG'] != null) {
        final d = [for (var i = 0; i < last; i++) (r.shownA[i]!.$1 - r.shownB[i]!.$1).abs()];
        // ignore: avoid_print
        print('SYNC max=${d.reduce(max)} ms, avg=${d.reduce((x, y) => x + y) ~/ d.length} ms');
      }
    }

    test('घड़ियाँ +5/−5 मिनट, नेटवर्क 50–150 बनाम 300–800 ms, एक तुरंत, एक धीरे (कुछ बिना उत्तर): हर प्रश्न ≤300 ms; नतीजा दोनों पर एक', () async {
      final r = await _simulate(skewA: 300000, skewB: -300000, latA: (50, 150), latB: (300, 800), seed: 11);
      expectInSync(r, 10);
      expect(r.ra, isNotNull);
      expect(r.rb, isNotNull);
      expect(r.ra!.mine.score, r.rb!.theirs.score);
      expect(r.ra!.theirs.score, r.rb!.mine.score);
      expect(r.ra!.outcome, LiveOutcome.win);
      expect(r.rb!.outcome, LiveOutcome.lose);
      expect(r.ra!.mine.correct, 10);
      expect(r.rb!.mine.answered, 8); // हर पाँचवाँ बिना उत्तर
      expect(r.finalDoc!['state'], 'done');
      expect(r.finalDoc!['why'], 'end');
    });

    test('उल्टा: धीमा नेटवर्क + आगे की घड़ी वाला तेज़ खिलाड़ी; दूसरा seed — फिर भी ≤300 ms', () async {
      final r = await _simulate(skewA: -287000, skewB: 213000, latA: (400, 800), latB: (50, 800), seed: 29);
      expectInSync(r, 10);
      expect(r.ra!.mine.score, r.rb!.theirs.score);
    });

    test('Cloud Function नहीं (अभी deploy नहीं): फ़ोन ख़ुद शुरुआत लिखता है — फिर भी एक साथ', () async {
      final r = await _simulate(skewA: 120000, skewB: -240000, latA: (80, 300), latB: (200, 700), seed: 5, function: false);
      expectInSync(r, 10);
      expect(r.finalDoc!['why'], 'end');
    });

    test('12 अलग-अलग संयोग (घड़ी ±5 मिनट, हर फ़ोन का नेटवर्क 50–800 ms के अंदर अपनी सीमा): हर बार ≤300 ms', () async {
      final r = Random(2026);
      for (var k = 0; k < 12; k++) {
        int lo() => 50 + r.nextInt(400);
        final la = lo(), lb = lo();
        final res = await _simulate(
          skewA: r.nextInt(600001) - 300000,
          skewB: r.nextInt(600001) - 300000,
          latA: (la, min(800, la + 50 + r.nextInt(400))),
          latB: (lb, min(800, lb + 50 + r.nextInt(400))),
          seed: 100 + k,
          function: k.isEven,
          n: 6,
        );
        expectInSync(res, 6);
        expect(res.ra!.mine.score, res.rb!.theirs.score);
      }
    });

    test('एक खिलाड़ी प्रश्न 4 पर कट गया: तब तक सब एक साथ; 15 s बाद दूसरा जीतता है (साफ़ संदेश)', () async {
      final r = await _simulate(skewA: 300000, skewB: -300000, latA: (50, 150), latB: (300, 800), seed: 17, disconnectBAt: 4);
      expectInSync(r, 10, upto: 5);
      expect(r.ra, isNotNull);
      expect(r.ra!.forfeit, isTrue);
      expect(r.ra!.outcome, LiveOutcome.win);
      expect(r.finalDoc!['state'], 'done');
      expect(r.finalDoc!['why'], 'left');
      expect(r.finalDoc!['gone'], _b);
    });
  });

  // ================================================================ service (MemoryDocStore, हाथ से समय)
  group('LiveService', () {
    late Clock clock;
    late MemoryDocStore db;
    late AppState a, b;
    late LiveService sa, sb;
    Future<void> make() async {
      LiveService.autoTimers = false;
      clock = Clock(_t0);
      LiveService.localNowOverride = () => clock.now().millisecondsSinceEpoch;
      db = MemoryDocStore(now: clock.now);
      a = await _user(db, _a, 'aarav_kne', clock);
      b = await _user(db, _b, 'rahul_bpsc', clock);
      _befriend(db.docs);
      sa = LiveService.of(a.cloud);
      sb = LiveService.of(b.cloud);
    }

    Future<void> incoming() async => sb.applyIncoming(await db.query(Q('duel', where: [Where('b', '==', _b)])));

    Future<void> go(Duration d) async {
      await _flush(); // पिछली लिखावटें listeners तक पहुँचें
      clock.advance(d);
      sa.tick();
      sb.tick();
      await _flush();
      sa.tick();
      sb.tick();
      await _flush();
    }

    /// पूरा मैच: a हर प्रश्न सही (0.5 s), b [bRight] सही (3 s)
    Future<void> play({required bool bRight}) async {
      final m = sa.cur!;
      await go(const Duration(seconds: 4) + const Duration(milliseconds: 100));
      for (var i = 0; i < m.n; i++) {
        expect(sa.moment.phase, LivePhase.question, reason: 'A प्रश्न $i');
        expect(sb.moment.i, i);
        await go(const Duration(milliseconds: 500));
        await sa.answer(i, sa.keys[i]);
        await go(const Duration(milliseconds: 2500));
        await sb.answer(i, bRight ? sb.keys[i] : (sb.keys[i] + 1) % 4);
        await go(const Duration(milliseconds: 100));
        expect(sa.moment.phase, LivePhase.reveal);
        await go(const Duration(milliseconds: liveGapMs));
      }
      await go(const Duration(seconds: 1));
    }

    Future<void> matchStarts() async {
      expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5)), isNull);
      await _flush();
      await incoming();
      expect(sb.invites.length, 1);
      expect(await sb.accept(sb.invites.single), isNull);
      await _flush();
      await go(const Duration(milliseconds: liveStartFallbackB + 100)); // Function नहीं — b का फ़ोन शुरुआत लिखे
      expect(db.docs['duel/${_a}_$_b']!['state'], 'live', reason: '${db.docs['duel/${_a}_$_b']}');
    }

    test('भेजें → b को न्योता → स्वीकार → शुरुआत (fallback, सर्वर +4 s) → उत्तर → नतीजा; जीत का बोनस एक बार, रैंक में नहीं', () async {
      await make();
      expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5)), isNull);
      final doc = db.docs['duel/${_a}_$_b']!;
      expect(doc['state'], 'invite');
      expect(doc['an'], 'aarav_kne');
      expect((doc['items'] as List).length, 5);
      expect(doc.containsKey('ids'), isFalse);
      expect(db.docs['duel/${_a}_$_b/p/$_a']!['g'], doc['seed']);
      expect(db.docs['clock/$_a']!['t'], isA<DateTime>()); // घड़ी-मिलान का नमूना
      await incoming();
      expect(sb.badge, 1);
      expect(await sb.accept(sb.invites.single), isNull);
      await _flush();
      expect(db.docs['duel/${_a}_$_b']!['state'], 'accepted');
      expect(sa.otherHere, isTrue);
      expect(sb.otherHere, isTrue);
      await go(const Duration(milliseconds: liveStartFallbackB + 100));
      final start = (db.docs['duel/${_a}_$_b']!['startAt'] as DateTime).millisecondsSinceEpoch;
      expect(start - clock.now().millisecondsSinceEpoch, inInclusiveRange(liveStartLeadMs - 100, liveStartLeadMs));
      expect(sa.moment.phase, LivePhase.countdown);
      final rank0 = a.coins.rankEarned;
      await play(bRight: false);
      expect(sa.result!.outcome, LiveOutcome.win);
      expect(sb.result!.outcome, LiveOutcome.lose);
      expect(sa.result!.mine.score, sb.result!.theirs.score);
      expect(a.coins.challengeEarned, liveWinCoins);
      expect(b.coins.challengeEarned, 0);
      expect(a.coins.rankEarned, rank0); // बोनस रैंक/लेवल/लीडरबोर्ड में नहीं
      expect(db.docs['duel/${_a}_$_b']!['state'], 'done');
      expect(sa.history.single.outcome, LiveOutcome.win);
      expect(sb.history.single.otherName, 'aarav_kne');
      sa.tick();
      expect(a.coins.challengeEarned, liveWinCoins); // दोबारा नहीं
      // दोस्त के उत्तर "✓" दिखते हैं पर विकल्प नहीं — totals सिर्फ़ ताले के बाद
      expect(sa.otherAnswered(0), isTrue);
      await sa.close();
      await sb.close();
    });

    test('दिन में अधिकतम 3 जीत का बोनस; उसी दोस्त को ख़त्म मैच के बाद फिर से भेज सकते हैं, चलते में नहीं', () async {
      await make();
      for (var k = 0; k < 4; k++) {
        await matchStarts();
        if (k == 0) expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5)), 'lv_busy');
        await play(bRight: false);
        expect(sa.result!.outcome, LiveOutcome.win);
        await sa.close();
        await sb.close();
      }
      expect(a.coins.challengeEarned, liveWinCoins * liveWinsPerDay);
      expect(sa.history.length, 4);
    });

    test('मना करना; वापस लेना; 2 मिनट बाद न्योता बंद (b को दिखे नहीं, a "उपलब्ध नहीं")', () async {
      await make();
      expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5)), isNull);
      await incoming();
      await sb.decline(sb.invites.single);
      await _flush();
      expect(db.docs['duel/${_a}_$_b']!['state'], 'declined');
      expect(sb.invites, isEmpty);
      expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5, seed: 8)), isNull);
      await sa.cancel();
      expect(db.docs['duel/${_a}_$_b']!['state'], 'cancelled');
      expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5, seed: 9)), isNull);
      await incoming();
      expect(sb.invites.length, 1);
      await go(const Duration(seconds: 121));
      expect(sb.invites, isEmpty);
      expect(db.docs['duel/${_a}_$_b']!['state'], 'expired');
      expect(await sb.accept(LiveMatch.from('${_a}_$_b', db.docs['duel/${_a}_$_b']!)), 'lv_inv_gone');
      // ग़ैर-मित्र को नहीं
      expect(await sa.send(f: const FriendRow(uid: 'u_x', username: 'x', status: 'out'), draft: _mathDraft()), 'lv_friends_only');
      await sa.close();
    });

    test('ग़ायब 15 s → दूसरा जीतता है; बीच में छोड़ना = हार (दोस्त को तुरंत पता)', () async {
      await make();
      await matchStarts();
      await go(const Duration(seconds: 5));
      await sa.heartbeat(); // a मौजूद; b की तरफ़ से कोई "मैं हूँ" नहीं (timers बंद) — a 15 s बाद जीत लिखे
      await go(const Duration(seconds: 12));
      final d = db.docs['duel/${_a}_$_b']!;
      expect(d['state'], 'done');
      expect(d['why'], 'left');
      expect(d['gone'], _b);
      expect(sa.result!.forfeit, isTrue);
      expect(sa.result!.outcome, LiveOutcome.win, reason: '$d ${sa.seen} ${sa.serverNow()}');
      await sa.close();
      await sb.close();

      await matchStarts();
      await go(const Duration(seconds: 5));
      await sb.resign();
      await go(Duration.zero);
      expect(db.docs['duel/${_a}_$_b']!['gone'], _b);
      expect(sa.result!.outcome, LiveOutcome.win);
      expect(sb.result!.outcome, LiveOutcome.lose);
      await sa.close();
      await sb.close();
    });

    test('पुराने (48 घंटे वाले) challenges दस्तावेज़ से कुछ नहीं टूटता; खाता मिटाना/दोस्ती हटाना = मैच भी मिटें', () async {
      await make();
      db.docs['challenges/${_a}_${_b}_0'] = {'a': _a, 'b': _b, 'state': 'open', 'kind': 'math', 'at': _t0};
      db.docs['challenges/u_c_${_a}_0'] = {'a': 'u_c', 'b': _a, 'state': 'playing', 'at': _t0};
      NotifyService.of(a).start();
      await _flush();
      expect(await sa.send(f: _friendB, draft: _mathDraft(n: 5)), isNull);
      await a.cloud.removeFriend(_friendB);
      expect(db.docs.keys.where((k) => k.startsWith('duel/')), isEmpty);
      NotifyService.of(a).stop();
      expect(await a.cloud.deleteAccount(), isNull);
      expect(db.docs.keys.where((k) => k.startsWith('challenges/')), isEmpty);
      expect(db.docs.containsKey('clock/$_a'), isFalse);
    });
  });

  // ================================================================ ध्यान-popup (आम component — भर्ती आदि भी इसे इस्तेमाल करेंगे)
  group('ध्यान-popup (AttentionQueue / AttentionHost)', () {
    test('कतार: ऊँची priority पहले, बराबर में नया; वही id = बदलता है; हटाना', () {
      final q = AttentionQueue();
      q.show(AttentionItem(id: 'a', title: 'a', primaryLabel: 'ok', priority: 10));
      q.show(AttentionItem(id: 'b', title: 'b', primaryLabel: 'ok', priority: 30));
      q.show(AttentionItem(id: 'c', title: 'c', primaryLabel: 'ok', priority: 30));
      expect(q.next!.id, 'c');
      q.show(AttentionItem(id: 'b', title: 'b2', primaryLabel: 'ok', priority: 30));
      expect(q.next!.title, 'b2');
      expect(q.items.length, 3);
      q.remove('b');
      expect(q.next!.id, 'c');
      q.clear();
      expect(q.next, isNull);
    });

    testWidgets('एक समय पर एक ही popup; बंद → अगला; countdown पूरा = अपने-आप बंद; बाहर से हटाया = बंद; gate बंद = कुछ नहीं', (t) async {
      _phone(t);
      final q = AttentionQueue();
      late AppState st;
      await t.runAsync(() async => st = await _user(MemoryDocStore(now: () => _t0), _a, 'aarav_kne', Clock(_t0)));
      var gate = false;
      final log = <String>[];
      var left = 3000;
      await t.pumpWidget(AppScope(
        notifier: st,
        child: MaterialApp(
          theme: buildTheme(),
          navigatorKey: navigatorKey,
          builder: (c, child) => AttentionHost(navigatorKey: navigatorKey, queue: q, gate: () => gate, child: child!),
          home: const Scaffold(body: Text('home')),
        ),
      ));
      q.show(AttentionItem(id: 'job:1', title: 'नई भर्ती', body: 'आप इसके योग्य हैं', primaryLabel: 'देखें', priority: 5, onPrimary: (_) => log.add('job'), onClose: (_) => log.add('job×')));
      q.show(AttentionItem(id: 'x', title: 'X', primaryLabel: 'ठीक', priority: 50, remainingMs: () => left, totalMs: 3000, onExpire: (_) => log.add('x-exp'), onPrimary: (_) => log.add('x')));
      await t.pump();
      await t.pump();
      expect(find.byKey(const ValueKey('attn_title')), findsNothing); // gate बंद (जैसे onboarding)
      gate = true;
      q.show(AttentionItem(id: 'y', title: 'Y', primaryLabel: 'ok', priority: 1));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('X'), findsOneWidget);
      expect(find.byKey(const ValueKey('attn_title')), findsOneWidget); // एक ही
      left = 0;
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 300));
      expect(log, ['x-exp']);
      expect(find.text('नई भर्ती'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('attn_close')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(log, ['x-exp', 'job×']);
      expect(find.text('Y'), findsOneWidget);
      q.remove('y'); // बाहर से हटाया
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('attn_title')), findsNothing);
      expect(log.length, 2);
      await t.pumpWidget(const SizedBox());
    });
  });

  // ================================================================ पन्ना, popup, मैच-रूम (goldens)
  group('दोस्तों के साथ खेलें — UI', () {
    late Clock clock;
    late MemoryDocStore db;

    Future<(AppState, LiveService)> me(WidgetTester t, String lang) async {
      late AppState st;
      await t.runAsync(() async {
        LiveService.autoTimers = false;
        clock = Clock(_t0);
        LiveService.localNowOverride = () => clock.now().millisecondsSinceEpoch;
        db = MemoryDocStore(now: clock.now);
        st = await _user(db, _b, 'rahul_bpsc', clock, lang: lang);
        db.docs['users/$_a'] = {'username': 'aarav_kne', 'level': 4, 'equipped': <String>[]};
        db.docs['users/$_b'] = {...?db.docs['users/$_b'], 'level': 2, 'equipped': <String>[]};
        _befriend(db.docs);
        await st.repo.manifest('sipahi');
      });
      return (st, LiveService.of(st.cloud));
    }

    Map<String, dynamic> inviteDoc() => {
          ..._mathDraft().toInviteJson(), 'a': _a, 'b': _b, 'an': 'aarav_kne', 'bn': 'rahul_bpsc',
          'at': _t0.subtract(const Duration(seconds: 25)),
        };

    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} पन्ना: न्योता (स्वीकार/अभी नहीं), बड़ा बटन, हाल के नतीजे', (t) async {
          _phone(t, w: w);
          await t.runAsync(_fonts);
          final (st, svc) = await me(t, lang);
          db.docs['duel/${_a}_$_b'] = inviteDoc();
          await t.runAsync(() async {
            svc.applyIncoming(await db.query(Q('duel', where: [Where('b', '==', _b)])));
            st.store.write(LiveService.keyFor(_b), {
              'h': [
                LiveHistory(id: 'x1', other: _a, otherName: 'aarav_kne', title: 'गुणा · पहाड़े 2–10', kind: LiveKind.math, n: 10, mine: 112, theirs: 96, outcome: LiveOutcome.win, forfeit: false, atMs: 1).toJson(),
                LiveHistory(id: 'x2', other: 'u_c', otherName: 'neha_2026', title: lang == 'hi' ? 'भारतीय राजव्यवस्था' : 'Indian Polity', kind: LiveKind.mcq, n: 20, mine: 140, theirs: 151, outcome: LiveOutcome.lose, forfeit: false, atMs: 1).toJson(),
              ],
            });
          });
          await t.pumpWidget(_app(st, const PlayFriendsScreen()));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await _settle(t);
          expect(find.byKey(const ValueKey('lv_inv_${_a}_$_b')), findsOneWidget);
          expect(find.byKey(const ValueKey('ch_new')), findsOneWidget);
          expect(find.byKey(const ValueKey('lv_hist_x1')), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_${w.toInt()}_page.png'));
          // "अभी नहीं" = मना
          await t.tap(find.byKey(const ValueKey('lv_later_${_a}_$_b')));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await _settle(t, 3);
          expect(db.docs['duel/${_a}_$_b']!['state'], 'declined');
          expect(find.byKey(const ValueKey('lv_inv_${_a}_$_b')), findsNothing);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 1));
        });
      }

      testWidgets('$lang न्योता = हर पन्ने के ऊपर popup (2:00, स्वीकार / अभी नहीं / ×); × = बाद में, पन्ने पर बना रहे; "स्वीकार करें" = मैच-रूम', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        AttentionQueue.instance = AttentionQueue();
        final (st, svc) = await me(t, lang);
        await t.pumpWidget(_app(st, Scaffold(appBar: AppBar(title: const Text('OPrep')), body: const SizedBox()), layer: true));
        db.docs['duel/${_a}_$_b'] = inviteDoc();
        db.docs['duel/u_c_$_b'] = {...inviteDoc(), 'a': 'u_c', 'an': 'neha_2026', 'at': _t0.subtract(const Duration(seconds: 50))};
        await t.runAsync(() async => svc.applyIncoming(await db.query(Q('duel', where: [Where('b', '==', _b)]))));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await _settle(t, 6);
        // सबसे नया (aarav) + "और 1 चैलेंज"
        expect(find.byKey(const ValueKey('attn_lv:${_a}_$_b:7')), findsOneWidget);
        expect(find.text(st.s.f('lv_inv_title', {'u': 'aarav_kne'})), findsOneWidget);
        expect(find.text('1:35'), findsOneWidget);
        expect(find.byKey(const ValueKey('attn_link')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_popup.png'));
        // × = बाद में: popup बंद, न्योता अब भी खुला (पन्ने पर) — फिर अगला न्योता (neha) सामने
        await t.tap(find.byKey(const ValueKey('attn_close')));
        await _settle(t, 6);
        expect(db.docs['duel/${_a}_$_b']!['state'], 'invite');
        expect(svc.invites.length, 2);
        expect(find.byKey(const ValueKey('attn_lv:u_c_$_b:7')), findsOneWidget);
        // अभी नहीं = मना
        await t.tap(find.byKey(const ValueKey('attn_secondary')));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await _settle(t, 6);
        expect(db.docs['duel/u_c_$_b']!['state'], 'declined');
        expect(find.byKey(const ValueKey('attn_primary')), findsNothing);
        // ऐप पीछे से लौटा → × वाला फिर सामने; "स्वीकार करें" → मैच-रूम
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await _settle(t, 6);
        expect(find.byKey(const ValueKey('attn_lv:${_a}_$_b:7')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('attn_primary')));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await _settle(t, 6);
        expect(db.docs['duel/${_a}_$_b']!['state'], 'accepted');
        expect(find.byType(LiveMatchScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('attn_primary')), findsNothing);
        await t.runAsync(svc.close);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });

      testWidgets('$lang भेजने की sheet: दोस्त → खेल → विषय → 10/20/30 → भेजें; पिछली पसंद याद', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        final (st, svc) = await me(t, lang);
        final man = st.repo.manifestIfLoaded('sipahi')!;
        LiveSendPick? got;
        await t.pumpWidget(_app(
            st,
            Scaffold(
              body: Builder(
                builder: (c) => Center(
                  child: TextButton(
                    onPressed: () async => got = await showModalBottomSheet<LiveSendPick>(
                        context: c, isScrollControlled: true, showDragHandle: true,
                        builder: (_) => LiveSendSheet(friends: const [FriendRow(uid: _a, username: 'aarav_kne', status: 'ok')], manifest: man)),
                    child: const Text('go'),
                  ),
                ),
              ),
            )));
        await t.tap(find.text('go'));
        await _settle(t);
        expect(find.byKey(const ValueKey('lv_send_sheet')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('lv_friend_$_a')));
        await _settle(t, 4);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_send_kind.png'));
        await t.tap(find.byKey(const ValueKey('lv_kind_mcq')));
        await _settle(t, 4);
        final sub = man.subjects.firstWhere((x) => x.q >= 30);
        await t.tap(find.byKey(ValueKey('lv_subj_${sub.id}')));
        await _settle(t, 4);
        await t.tap(find.byKey(const ValueKey('lv_whole_subject')));
        await _settle(t, 4);
        await t.tap(find.byKey(const ValueKey('lv_count_20')));
        await _settle(t, 3);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_send_count.png'));
        await t.tap(find.byKey(const ValueKey('lv_send')));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
        await _settle(t);
        expect(got, isNotNull);
        expect(got!.friend.uid, _a);
        expect(got!.draft.kind, LiveKind.mcq);
        expect(got!.draft.n, 20);
        expect(got!.draft.ids.every((x) => x.startsWith('${sub.id}|')), isTrue);
        expect(got!.choice.subject, sub.id);
        // याद: अगली बार सीधे आख़िरी क़दम
        svc.rememberChoice(got!.choice);
        expect(svc.lastChoice.n, 20);
        expect(svc.lastChoice.subject, sub.id);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });

      testWidgets('$lang इंतज़ार: 2:00 घड़ी + वापस लें; समय पूरा = "उपलब्ध नहीं — फिर से भेजें"', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        final (st, svc) = await me(t, lang);
        // यहाँ "मैं" = भेजने वाला b (b → a)
        await t.runAsync(() async {
          expect(await svc.send(f: const FriendRow(uid: _a, username: 'aarav_kne', status: 'ok'), draft: _mathDraft()), isNull);
        });
        await t.pumpWidget(_app(st, const Scaffold(body: LiveWaitSheet(friend: FriendRow(uid: _a, username: 'aarav_kne', status: 'ok')))));
        clock.advance(const Duration(seconds: 15));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await _settle(t, 6);
        expect(find.text('1:45'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_wait.png'));
        clock.advance(const Duration(seconds: 110));
        await t.runAsync(() async {
          svc.tick();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await _settle(t, 6);
        expect(find.byKey(const ValueKey('lv_wait_msg')), findsOneWidget);
        expect(find.text(st.s.t('lv_unavailable')), findsOneWidget);
        expect(db.docs['duel/${_b}_$_a']!['state'], 'expired');
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_wait_expired.png'));
        await t.runAsync(svc.close);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });

      testWidgets('$lang इंतज़ार-शीट बंद होते समय सूचना आए तो नीचे का पन्ना न हटे', (t) async {
        _phone(t);
        final (st, svc) = await me(t, lang);
        const f = FriendRow(uid: _a, username: 'aarav_kne', status: 'ok');
        await t.runAsync(() async => expect(await svc.send(f: f, draft: _mathDraft()), isNull));
        await t.pumpWidget(_app(st, const Scaffold(body: Text('home'))));
        navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: LiveWaitSheet(friend: f))));
        await _settle(t, 6);
        expect(find.byType(LiveWaitSheet), findsOneWidget);
        navigatorKey.currentState!.pop();
        await t.pump(const Duration(milliseconds: 20));
        expect(find.byType(LiveWaitSheet), findsOneWidget);
        await t.runAsync(() async {
          await svc.cancel();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        expect(svc.cur?.state, 'cancelled');
        await _settle(t, 10);
        expect(find.byType(LiveWaitSheet), findsNothing);
        expect(find.text('home'), findsOneWidget);
        await t.runAsync(svc.close);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });

      for (final w in lang == 'hi' ? [360.0, 320.0] : [360.0]) {
        testWidgets('$lang ${w.toInt()} मैच-रूम: कमरा → 3-2-1 → प्रश्न (दोस्त ✓) → सही उत्तर → नतीजा', (t) async {
          _phone(t, w: w);
          await t.runAsync(_fonts);
          final (st, svc) = await me(t, lang);
          final id = '${_a}_$_b';
          final now = _t0.millisecondsSinceEpoch;
          db.docs['duel/$id'] = {...inviteDoc(), 'state': 'accepted', 'acceptedAt': _t0};
          db.docs['duel/$id/p/$_a'] = {'g': 7, 'seen': _t0};
          db.docs['duel/$id/p/$_b'] = {'g': 7, 'seen': _t0};
          await t.runAsync(() => svc.open(id));
          await t.pumpWidget(_app(st, LiveMatchScreen(matchId: id, looks: const {_a: (4, <String>[]), _b: (2, <String>[])})));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await _settle(t, 6);
          expect(find.byKey(const ValueKey('lv_joined')), findsOneWidget);
          expect(find.byKey(const ValueKey('lv_howto')), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_${w.toInt()}_room.png'));
          // शुरुआत (सर्वर-समय + 4 s) → 3-2-1
          Future<void> set(Map<String, Object?> m) => t.runAsync(() async {
                await db.commit([WriteOp.merge('duel/$id', m)]);
                await Future<void>.delayed(const Duration(milliseconds: 30));
              });
          await set({'state': 'live', 'startAt': DateTime.fromMillisecondsSinceEpoch(now + 4000)});
          clock.advance(const Duration(milliseconds: 1500));
          await t.runAsync(() async => svc.tick());
          await _settle(t, 3);
          expect(find.byKey(const ValueKey('lv_countdown')), findsOneWidget);
          expect(find.text('3'), findsOneWidget);
          // प्रश्न 1: मैंने चुना, दोस्त ने भी (✓ — विकल्प नहीं)
          clock.advance(const Duration(milliseconds: 2500 + 3000));
          await t.runAsync(() async => svc.tick());
          await _settle(t, 3);
          expect(find.byKey(const ValueKey('lv_q_index')), findsOneWidget);
          await t.runAsync(() async {
            await db.commit([WriteOp.set('duel/$id/ans/7_0_$_a', {'uid': _a, 'i': 0, 'c': 1, 'g': 7, 'at': clock.now()})]);
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await _settle(t, 3);
          expect(find.byKey(const ValueKey('lv_other_answered')), findsOneWidget);
          await t.tap(find.byKey(const ValueKey('opt_0')));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await _settle(t, 3);
          expect(db.docs['duel/$id/ans/7_0_$_b']!['c'], 0);
          clock.advance(const Duration(milliseconds: 100));
          await t.runAsync(() async => svc.tick());
          await _settle(t, 3);
          expect(svc.moment.phase, LivePhase.reveal);
          expect(find.byKey(const ValueKey('lv_other_result')), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_${w.toInt()}_reveal.png'));
          // प्रश्न 2 पर (दोनों के उत्तर बाकी)
          clock.advance(const Duration(milliseconds: liveGapMs + 4000));
          await t.runAsync(() async => svc.tick());
          await _settle(t, 3);
          expect(svc.moment.i, 1);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_${w.toInt()}_question.png'));
          // बाकी सब प्रश्न: दोस्त सही, मैं कुछ नहीं → अंत
          final ms = <WriteOp>[];
          var q = svc.slots[1].start;
          for (var i = 1; i < 10; i++) {
            ms.add(WriteOp.set('duel/$id/ans/7_${i}_$_a', {'uid': _a, 'i': i, 'c': i % 4, 'g': 7, 'at': DateTime.fromMillisecondsSinceEpoch(q + 2000)}));
            ms.add(WriteOp.set('duel/$id/ans/7_${i}_$_b', {'uid': _b, 'i': i, 'c': (i + 1) % 4, 'g': 7, 'at': DateTime.fromMillisecondsSinceEpoch(q + 3000)}));
            q = q + 3000 + liveGapMs;
          }
          await t.runAsync(() async {
            await db.commit(ms);
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          clock.set(DateTime.fromMillisecondsSinceEpoch(liveMatchEnd(svc.slots, svc.cur!.startAt!) + 500));
          await t.runAsync(() async {
            svc.tick();
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await _settle(t, 6);
          expect(find.byKey(const ValueKey('lv_result')), findsOneWidget);
          expect(svc.result!.outcome, LiveOutcome.lose);
          expect(find.text(st.s.f('lv_lost', {'u': 'aarav_kne'})), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v36/${lang}_${w.toInt()}_result.png'));
          await t.runAsync(svc.close);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 1));
        });
      }
    }
  });
}
