// कोच की रिकॉर्ड की हुई आवाज़: हर पंक्ति क्लिप से वही बनती है जो लिखी है; न बने तो फ़ोन की आवाज़।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show CachingAssetBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/coach_clips.dart';
import 'package:oprep_physical/src/run_coach.dart';

const _dir = '../oprep_coach_voice/assets/coach/hi', _hi = PStrings('hi');
const _sipahi = PetExam.sipahi, _m = PetGender.male;

final _list = jsonDecode(File('tool/coach_clips/clips.json').readAsStringSync()) as Map<String, dynamic>;
final _plan = _list.map((k, v) => MapEntry(k, v['text'] as String));

/// Clips the coach can do without until they are recorded: it has another recorded line, or the phone says that one line.
final _extra = {for (final MapEntry(:key, :value) in _list.entries) if (value['extra'] == true) key};
Future<ByteData> _file(String key) async => ByteData.sublistView(File('$_dir/$key.wav').readAsBytesSync());

/// What is recorded now.
final recorded = CoachClips.fromManifest(File('$_dir/manifest.json').readAsStringSync(), _file);

/// The whole list; a clip that is not recorded yet counts with an estimated length.
final planned = CoachClips(
    {for (final MapEntry(:key, :value) in _plan.entries) key: (text: value, ms: recorded.clips[key]?.ms ?? speechMs(value, 'hi') - 400, pre: 30, post: 40)},
    rate: recorded.rate, missing: 0, read: _file);

/// Letters and digits only.
String _bare(String x) => x.replaceAll(RegExp('[।, ]'), '');

/// A run without widgets, one fix a second: (ms, line).
List<(int, String)> _sim(PetExam e, PetGender g, double Function(double d) speed,
    {RunTarget? target, String? name = 'मनोज', int variant = 0, int? bestMs, CoachClips? timing}) {
  final rule = PetEngine.rules(e, g).run!;
  var ms = 0, d = 0.0;
  final said = <(int, String)>[];
  late final RunCoach coach;
  final tr = RunTracker(
      targetMeters: rule.distanceMeters!,
      checkpointMeters: RunCoach.everyMeters,
      clock: () => Duration(milliseconds: ms),
      grade: (x) {
        final sc = projectedScore(rule, x);
        return !sc.passed ? -1 : (rule.scored ? sc.marks : 1);
      },
      onEvent: (x) => coach.onEvent(x));
  coach = RunCoach(
      rule: rule, tracker: tr, lang: 'hi', name: name, target: target ?? RunTarget.pick(e, g, rule, null), variant: variant, bestMs: bestMs,
      lineMs: timing == null ? null : (x) => switch (timing.lineOf(x)) { final l? => timing.lineMs(l), null => null },
      speak: (x) => said.add((ms, x)));
  void fix() => tr.addFix(RunFix(lat: 25.6 + d / 111195.0802, lon: 87.9, accuracy: 4));
  tr.start();
  fix();
  coach.start();
  while (tr.state == RunState.running) {
    ms += 1000;
    d += speed(d);
    fix();
    coach.tick();
  }
  return said;
}

/// The four runs of coach_transcripts.txt.
final _four = [
  (_sipahi, (double d) => 400 / 70),
  (_sipahi, (double d) => 400 / (d < 400 ? 62 : d < 800 ? 74 : 80)),
  (_sipahi, (double d) => d ~/ 100 % 2 == 0 ? 100 / 17 : 100 / 21),
  (PetExam.homeguard, (double d) => 400 / 80),
];

/// Every line the coach can say in a run that ends within 40 minutes.
Set<String> _everyLine() {
  final out = <String>{
    'मनोज, दौड़ शुरू।',
    for (final k in ['v_start', 'v_safety', 'v_vehicle', 'v_not_track', 'v_countdown', 'v_cool_stretch', 'v_drop_fail', 'v_c_unsteady', 'v_c_steady', for (final q in RunCoach.quarterCues) ...q]) ...[_hi.t(k), if (k.startsWith('v_c_')) 'मनोज, ${_hi.t(k)}'],
    'शाबाश मनोज, लय बढ़िया है, यही बनाए रखें।',
    'मनोज, ${_hi.f('v_c_final', {'k': 200})}',
  };
  for (final line in File('test/coach_transcripts.txt').readAsLinesSync()) {
    if (!line.startsWith('#')) out.add(line.split(' · ').sublist(2).join(' · '));
  }
  for (final e in PetExam.values) {
    for (final g in PetGender.values) {
      final rule = PetEngine.rules(e, g).run;
      if (rule == null) continue;
      final dist = rule.distanceMeters!;
      out.add(RunCoach.sample(rule, 'hi'));
      if (rule.scored) {
        out.addAll([for (final b in rule.bands) _hi.f('v_drop_marks', {'m': b.marks})]);
      }
      for (final t in RunTarget.choices(e, g, rule)) {
        for (final k in [.8, .87, .97, 1.0, 1.03, 1.08, 1.2, 1.5]) {
          for (var variant = 0; variant < 3; variant++) {
            final v = dist / t.seconds / k;
            final said = _sim(e, g, (_) => v, target: t, variant: variant, name: variant == 1 ? null : 'मनोज', bestMs: ((t.seconds * k + 9 + variant * 30) * 1000).round());
            out.addAll([for (final x in said) x.$2]);
          }
        }
        for (var mark = 200.0; dist - mark >= 60; mark += 200) {
          for (var x = 24.0; x < 160 && x * dist / 200 < 2400; x += dist > 2000 ? 2.3 : .7) {
            for (final before in [x, t.evenSec(200)]) {
              final sec = (mark / 200 - 1) * before + x + (dist - mark) / 200 * x;
              if (sec >= 2459) continue;
              final ev = CheckpointEvent(meters: mark, atMs: 0, lastMs: (x * 1000).round(), projectedSec: sec);
              final verdict = RunCoach.verdictOf(rule, 'hi', t, ev, beforeMs: (before * 1000).round(), name: 'मनोज');
              out
                ..add(RunCoach.pointText(rule, 'hi', ev, full: true))
                ..add(RunCoach.pointText(rule, 'hi', ev, full: false))
                ..add(RunCoach.pointText(rule, 'hi', ev, full: false, verdict: verdict));
            }
          }
        }
      }
    }
  }
  for (var n = 1; n <= RunCoach.maxLaps; n++) {
    out.add(_hi.f('v_lap', {'n': n, 't': '1 मिनट 15 सेकंड'}));
  }
  return out;
}

class _Bundle extends CachingAssetBundle {
  _Bundle({this.broken = const {}, this.missing});
  final Set<String> broken;
  final int? missing;
  @override
  Future<ByteData> load(String key) async {
    expect(key, startsWith('packages/oprep_coach_voice/assets/coach/'));
    final path = key.replaceFirst('packages/oprep_coach_voice/', '../oprep_coach_voice/');
    if (broken.contains(path.split('/').last)) throw StateError('no such asset');
    final data = File(path).readAsBytesSync();
    if (missing != null && path.endsWith('.json')) {
      return ByteData.sublistView(utf8.encode(jsonEncode({...jsonDecode(utf8.decode(data)) as Map<String, dynamic>, 'missing': missing})));
    }
    return ByteData.sublistView(data);
  }
}

class _Tts implements RunVoice {
  _Tts(this.log, {this.speaks});
  Completer<void>? gate;
  final List<String> log;
  final String? speaks;
  @override
  Future<String> init(String lang) async => speaks ?? lang;
  @override
  Future<void> speak(String text) async {
    log.add('tts: $text');
    await gate?.future;
  }

  @override
  Future<void> stop() async => stops++;
  int stops = 0;
}

class _Player implements ClipPlayer {
  _Player(this.log);
  final List<String> log;
  bool fails = false;
  Uint8List? wav;
  @override
  Future<void> play(Uint8List x) async {
    if (fails) throw StateError('no player');
    // like the real one: [stop] during the start means no sound
    final turn = _turn;
    await gate?.future;
    if (turn != _turn) return;
    wav = x;
    log.add('clips');
  }

  Completer<void>? gate;
  int get stops => _turn;
  int _turn = 0;

  @override
  Future<void> stop() async {
    _turn++;
  }
}

void main() {
  test('every sentence of the coach is exactly its clips, joined', () {
    final all = _everyLine();
    final used = <String>{};
    var named = 0;
    for (final x in all) {
      final line = planned.lineOf(x);
      expect(line, isNotNull, reason: x);
      final name = line!.name;
      if (name != null) named++;
      expect(name, x.contains('मनोज') ? 'मनोज' : null);
      expect(_bare([for (final p in line.parts) p.text].join()), _bare(name == null ? x : x.replaceFirst(name, '')), reason: x);
      expect(line.parts.any((p) => p.text.contains('मनोज')), isFalse);
      used.addAll([for (final p in line.parts) p.key]);
    }
    expect(all.length, greaterThan(3000));
    expect(named, greaterThan(20));
    final never = {for (final k in _plan.keys) if (!used.contains(k)) k};
    debugPrint('${all.length} lines; clips no line used here: $never');
    // every fixed phrase really occurs (a changed template would leave its old clip behind)
    expect(never.where((k) => !RegExp(r'\d$').hasMatch(k)), isEmpty);
  });

  test('the parts of a 200 m line, and the pauses', () {
    final x = planned.lineOf('1000 मीटर। 200 मीटर 35 सेकंड। पूरी दौड़ 4 मिनट 42 सेकंड, 50 अंक। मनोज, रफ़्तार लक्ष्य से तेज़ है। 35 सेकंड की लय रखें।')!;
    expect(x.name, 'मनोज');
    // what is heard: the clips' own silence counts
    const stop = CoachClips.stopMs, comma = CoachClips.commaMs, join = CoachClips.joinMs;
    int heard(int i) => i == x.parts.length - 1 ? 0 : planned.clips[x.parts[i].key]!.post + x.parts[i].gapMs + planned.clips[x.parts[i + 1].key]!.pre;
    expect([for (final (i, p) in x.parts.indexed) (p.key, heard(i))], [
      ('d_1000', stop), ('k200', join), ('sec_35', stop), ('whole_4', join), ('sec_42', comma), ('marks_50', stop), ('too_fast', stop), ('pace_35', 0), //
    ]);
    // the countdown: a number a second, from voice to voice
    final count = planned.lineOf(RunCoach.countdown('hi'))!;
    expect([for (final p in count.parts) p.key], ['count_3', 'count_2', 'count_1', 'go']);
    for (final (i, p) in count.parts.take(3).indexed) {
      final a = planned.clips[p.key]!, b = planned.clips[count.parts[i + 1].key]!;
      expect(a.ms - a.pre + p.gapMs + b.pre, CoachClips.beatMs);
    }
    expect(planned.lineOf('कुछ और।'), isNull);
    expect(planned.lineOf('Run started.'), isNull);
    expect(planned.lineOf('5000 मीटर। 200 मीटर 35 सेकंड। पूरी दौड़ 61 मिनट 2 सेकंड, पास।'), isNull);
  });

  test('the manifest is the list and the files; what is not recorded is counted, and such a line is left to the phone', () async {
    final files = {for (final f in Directory(_dir).listSync()) if (f.path.endsWith('.wav')) f.uri.pathSegments.last.replaceAll('.wav', '')};
    expect(files, recorded.clips.keys.toSet());
    expect(_plan.keys, containsAll(files));
    expect(recorded.missing, _plan.keys.where((k) => !files.contains(k) && !_extra.contains(k)).length);
    var ms = 0, bytes = 0;
    for (final MapEntry(:key, :value) in recorded.clips.entries) {
      expect(value.text, _plan[key]);
      final wav = await _file(key);
      final pcm = pcmOf(wav, recorded.rate);
      expect(pcm.length / 2 / recorded.rate * 1000, closeTo(value.ms, 1));
      expect(value.ms, inInclusiveRange(250, 6000), reason: key);
      ms += value.ms;
      bytes += wav.lengthInBytes;
    }
    expect(bytes, lessThan(11e6));
    final lost = {for (final k in _plan.keys) if (!files.contains(k)) k};
    var phone = 0;
    final all = _everyLine();
    for (final x in all) {
      final line = recorded.lineOf(x);
      if (line == null) {
        phone++;
        expect(planned.lineOf(x)!.parts.any((p) => lost.contains(p.key)), isTrue, reason: x);
      }
    }
    debugPrint('${files.length} of ${_plan.length} clips, ${ms / 1000} s, ${bytes / 1e6} MB; $phone of ${all.length} different lines still by the phone');
  });

  test('one WAV: header, length, order, silences', () async {
    const rate = 16000;
    Uint8List tone(int n, int v) => Uint8List.sublistView(Int16List(n)..fillRange(0, n, v));
    final w = joinWav([(tone(100, 7), 10), (tone(50, 9), 0)], rate, leadMs: 5, tailMs: 2);
    expect(w.length, 44 + (80 + 100 + 160 + 50 + 32) * 2);
    final pcm = Int16List.sublistView(Uint8List.fromList(pcmOf(ByteData.sublistView(w), rate)));
    expect([pcm[79], pcm[80], pcm[179], pcm[180], pcm[339], pcm[340], pcm[389], pcm[390]], [0, 7, 7, 0, 0, 9, 9, 0]);
    // below 0: the end is cut off and faded, the next part follows at once
    final c = joinWav([(tone(200, 1000), -5), (tone(50, 9), 0)], rate);
    expect(c.length, 44 + (120 + 50) * 2);
    final cut = Int16List.sublistView(Uint8List.fromList(pcmOf(ByteData.sublistView(c), rate)));
    expect([cut[0], cut[39], cut[119], cut[120]], [1000, 1000, 0, 9]);
    expect(cut[80], inExclusiveRange(400, 600));
    expect(() => pcmOf(ByteData.sublistView(w), 24000), throwsFormatException);
    expect(() => pcmOf(ByteData(60), rate), throwsFormatException);
    final line = recorded.lineOf('शाबाश, लय बढ़िया है, यही बनाए रखें।')!;
    final real = await recorded.wavOf(line);
    expect((real.length - 44) / 32, closeTo(recorded.msOf(line), 2));
  });

  test('no line starts before the clips of the previous one are over', () {
    for (final (e, v) in _four) {
      final said = _sim(e, _m, v, timing: planned);
      expect(said.length, greaterThan(9));
      expect(said.last.$2, contains('दौड़ पूरी'));
      for (var i = 1; i < said.length - 1; i++) {
        final gap = said[i].$1 - said[i - 1].$1;
        expect(gap, greaterThanOrEqualTo(RunCoach.minGapMs));
        expect(gap, greaterThanOrEqualTo(planned.lineMs(planned.lineOf(said[i - 1].$2)!)), reason: said[i - 1].$2);
      }
    }
    // the coach waits as long as the voice says, not as long as it guesses
    final rule = PetEngine.rules(_sipahi, _m).run!;
    var ms = 0;
    final said = <String>[];
    final tr = RunTracker(targetMeters: rule.distanceMeters!, clock: () => Duration(milliseconds: ms))..start();
    final coach = RunCoach(rule: rule, tracker: tr, lang: 'hi', speak: said.add, encourage: false, lineMs: (_) => 20000)..start();
    for (final (at, n) in [(19000, 1), (20000, 2)]) {
      ms = at;
      coach.onEvent(CheckpointEvent(meters: 200, atMs: at, lastMs: 41000, projectedSec: 328));
      coach.tick();
      expect(said.length, n);
    }
  });

  group('ClipRunVoice', () {
    const cue = 'गहरी साँस लें, शरीर ढीला रखें।';
    late List<String> log;
    late _Player player;
    late _Tts tts;
    ClipRunVoice voice({_Bundle? bundle, String? speaks, bool recorded = true}) {
      log = [];
      player = _Player(log);
      tts = _Tts(log, speaks: speaks);
      return ClipRunVoice(tts: tts, player: player, bundle: bundle ?? _Bundle(), recorded: recorded);
    }

    test('a recorded line is played; the name comes first, from the phone', () async {
      final v = voice();
      expect(await v.init('hi'), 'hi');
      await v.speak(cue);
      expect(log, ['clips']);
      expect(player.wav!.length, 44 + (recorded.msOf(recorded.lineOf(cue)!) * 32).round());
      expect(v.lineMs(cue), greaterThan(recorded.msOf(recorded.lineOf(cue)!)));
      log.clear();
      await v.speak('मनोज, $cue');
      expect(log, ['tts: मनोज,', 'clips']);
      expect(v.lineMs('मनोज, $cue')! - v.lineMs(cue)!, speechMs('मनोज', 'hi'));
    });

    test('the phone reads: a line with an unknown word, English, recorded: false, no clips at all', () async {
      final v = voice();
      await v.init('hi');
      await v.speak('एक नई बात।');
      expect(v.lineMs('एक नई बात।'), isNull);
      expect(log, ['tts: एक नई बात।']);
      final en = voice();
      expect(await en.init('en'), 'en');
      await en.speak('Run started.');
      expect(log, ['tts: Run started.']);
      expect(en.lineMs('Run started.'), isNull);
      for (final v in [() => voice(recorded: false), () => voice(bundle: _Bundle(broken: {'manifest.json'}))]) {
        final x = v();
        expect(await x.init('hi'), 'hi');
        await x.speak(cue);
        expect(log, ['tts: $cue']);
        expect(x.lineMs(cue), isNull);
      }
    });

    test('a clip file that is gone or a player that fails: the whole line by the phone, and so the rest of the run', () async {
      for (final file in [true, false]) {
        final v = voice(bundle: file ? _Bundle(broken: {'c_early3.wav'}) : null);
        await v.init('hi');
        player.fails = !file;
        await v.speak(cue);
        expect(log, ['tts: $cue']);
        expect(v.lineMs('दौड़ शुरू।'), isNull);
      }
    });

    test('a phone without a Hindi voice: clips without the name once all are recorded; until then English as before', () async {
      final v = voice(speaks: 'en', bundle: _Bundle(missing: 0));
      expect(await v.init('hi'), 'hi');
      await v.speak('मनोज, $cue');
      expect(log, ['clips']);
      expect(v.lineMs('मनोज, $cue'), v.lineMs(cue));
      final part = voice(speaks: 'en', bundle: _Bundle(missing: 3));
      expect(await part.init('hi'), 'en');
      await part.speak('Run started.');
      expect(log, ['tts: Run started.']);
    });

    test('a later line replaces one that is still being prepared', () async {
      final v = voice();
      await v.init('hi');
      final first = v.speak(cue);
      await Future.wait([first, v.speak('दौड़ शुरू।')]);
      expect(log, ['clips']);
      expect(player.wav!.length, 44 + recorded.msOf(recorded.lineOf('दौड़ शुरू।')!) * 32);
      final last = v.speak(cue);
      await v.stop();
      await last;
      expect(log, ['clips']);
    });

    test('voice off in the middle of a line: silent at once; on again: only what comes next, no old line', () async {
      final v = voice();
      await v.init('hi');
      await v.speak('मनोज, $cue');
      log.clear();
      final before = (player.stops, tts.stops);
      await v.stop();
      expect((player.stops, tts.stops), (before.$1 + 1, before.$2 + 1));
      // while the voice was off the coach went on, but nothing was handed over; nothing is kept here either
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(log, isEmpty);
      await v.speak('दौड़ शुरू।');
      expect(log, ['clips']);
      expect(player.wav!.length, 44 + recorded.msOf(recorded.lineOf('दौड़ शुरू।')!) * 32);
    });

    test('off at every moment of a line on its way (name, file, player): nothing starts afterwards, and the clips stay in use', () async {
      for (final hold in ['name', 'player', 'fails late']) {
        final v = voice();
        await v.init('hi');
        final gate = Completer<void>();
        if (hold == 'name') tts.gate = gate;
        if (hold != 'name') player.gate = gate;
        final line = v.speak('मनोज, $cue');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        log.clear();
        await v.stop();
        hold == 'fails late' ? gate.completeError(StateError('player is gone')) : gate.complete();
        await line;
        expect(log, isEmpty, reason: hold);
        tts.gate = player.gate = null;
        await v.speak(cue);
        expect(log, ['clips'], reason: hold);
      }
    });

    test('switched on for the first time during the run: the voice gets ready by itself', () async {
      final v = voice();
      await v.speak(cue);
      expect(log, ['clips']);
    });

    test('a phone without a Hindi voice says nothing for a line that is not recorded', () async {
      final v = voice(speaks: 'en');
      await v.init('hi');
      await v.speak('एक नई बात।');
      expect(log, isEmpty);
    });
  });

  // ---- for the director (tool/coach_clips/samples.sh): the lines as the app joins them
  final out = Platform.environment['COACH_SAMPLES'];
  test('samples', () async {
    final run = [for (final x in _sim(_sipahi, _m, _four.first.$2, timing: planned)) x.$2, _hi.t('v_cool_stretch')];
    final lines = <String, List<String>>{
      for (final (i, x) in (Platform.environment['COACH_LINES'] ?? '').split('|').indexed)
        if (x.isNotEmpty) 'joined_line_${i + 1}': [x],
      'joined_run_sipahi': run,
    };
    for (final MapEntry(:key, :value) in lines.entries) {
      final parts = [for (final x in value) (x, recorded.lineOf(x))];
      final lost = [for (final (x, l) in parts) if (l == null) x];
      if (lost.isNotEmpty) {
        debugPrint('$key NOT written, not recorded yet:\n  ${lost.join('\n  ')}');
        continue;
      }
      final wavs = [for (final (_, l) in parts) pcmOf(ByteData.sublistView(await recorded.wavOf(l!)), recorded.rate)];
      File('$out/$key.wav').writeAsBytesSync(joinWav([for (final w in wavs) (w, value.length > 1 ? 900 : 0)], recorded.rate));
      debugPrint('$key: ${[for (final (x, l) in parts) '$x (${recorded.msOf(l!)} ms)'].join('\n  ')}');
    }
  }, skip: out == null ? 'only with COACH_SAMPLES=<folder>' : false);
}
