// जाँच के साझा औज़ार (पुराने और नए दोनों संस्करण में बनते हैं)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/mcq_resume.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/attention_popup.dart';

// ignore: avoid_print
void say(String s) => print('QA $s');
final errs = <String>[];

void catchErrors() {
  FlutterError.onError = (d) {
    final x = '${d.exceptionAsString().split('\n').first} @ ${'${d.stack}'.split('\n').where((l) => l.contains('package:oprep')).take(3).join(' < ')}';
    errs.add(x);
    say('ERR $x');
  };
  PlatformDispatcher.instance.onError = (e, st) {
    errs.add('$e');
    say('ERR async ${'$e'.split('\n').first} @ ${'$st'.split('\n').where((l) => l.contains('package:oprep')).take(3).join(' < ')}');
    return true;
  };
}

Future<String> prop(String name) async => (await Process.run('getprop', [name])).stdout.toString().trim();

Future<void> wait(WidgetTester t, int ms) async {
  final w = Stopwatch()..start();
  while (w.elapsedMilliseconds < ms) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> until(WidgetTester t, String what, bool Function() ok, {int sec = 60, bool must = true}) async {
  final w = Stopwatch()..start();
  while (!ok() && w.elapsed.inSeconds < sec) {
    await t.pump(const Duration(milliseconds: 100));
  }
  say('${ok() ? 'OK' : must ? 'FAIL' : 'NOTE नहीं'} $what (${w.elapsedMilliseconds} ms)');
  return ok();
}

void check(String what, bool ok, [Object? more]) => say('${ok ? 'OK' : 'FAIL'} $what${more == null ? '' : ' [$more]'}');

Finder k(String key) => find.byKey(ValueKey(key));
bool has(Finder f) => f.evaluate().isNotEmpty;
Finder typeNamed(String n) => find.byWidgetPredicate((w) => w.runtimeType.toString() == n);

String texts([int n = 40]) => find
    .byType(Text)
    .evaluate()
    .map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '')
    .where((x) => x.trim().isNotEmpty)
    .take(n)
    .join(' ~ ')
    .replaceAll('\n', ' ');

Future<void> shot(WidgetTester t, String name) async {
  await wait(t, 500);
  say('SHOT $name');
  await wait(t, 2500);
}

Future<void> tapF(WidgetTester t, Finder f, {int then = 1200}) async {
  for (var i = 0; i < 100 && !has(f); i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  try {
    await t.ensureVisible(f.first);
    await wait(t, 300);
  } catch (_) {}
  await t.tap(f.first, warnIfMissed: false);
  await wait(t, then);
}

Future<void> closePopups(WidgetTester t, {bool shots = false, int first = 45}) async {
  for (var i = 0; i < 4; i++) {
    final w = Stopwatch()..start();
    while (!has(find.byType(AttentionPopup)) && w.elapsed.inSeconds < (i == 0 ? first : 12)) {
      await t.pump(const Duration(milliseconds: 100));
    }
    if (!has(find.byType(AttentionPopup))) return;
    await wait(t, 800);
    say('popup ${i + 1}: ${find.descendant(of: find.byType(AttentionPopup), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').take(4).join(' ~ ').replaceAll('\n', ' ')}');
    if (shots) await shot(t, 'popup_$i');
    final n = find.byType(AttentionPopup).evaluate().length;
    say('KEY BACK');
    await until(t, 'popup ${i + 1} बैक से बंद', () => find.byType(AttentionPopup).evaluate().length < n, sec: 15);
    await wait(t, 1200);
    check('popup के बाद मुख्य पन्ना', has(find.byType(HomeShell)));
  }
}

String snap(AppState st) {
  final p = st.progress, bank = st.store.read(McqResumeBank.key) ?? {};
  return jsonEncode({
    'exam': st.exam,
    'lang': st.lang,
    'look': st.look,
    'name': st.profile.name,
    'sound': st.soundOn,
    'readSize': st.readSize,
    'mcqLang': st.mcqLangFor('sipahi'),
    'earned': st.coins.earned,
    'spent': st.coins.spent,
    'balance': st.coins.balance,
    'qa': p.qa.length,
    'qaRight': p.qa.values.where((x) => x.last).length,
    'agg': {for (final e in p.agg.entries) e.key: [e.value.attempted, e.value.lastCorrect]},
    'mistakes': (p.mistakes.keys.toList()..sort()),
    'notes': (p.notesRead.keys.toList()..sort()),
    'ol': p.olSeen,
    'quizBest': p.quizBest,
    'tests': [for (final r in p.tests) [r.id, r.kind, r.n, r.correct, r.wrong, r.score]],
    'streak': st.streak,
    'mocks': PracticeMocks.of(st).made('sipahi').length,
    'resume': {for (final e in bank.entries) e.key: ((e.value as Map)['a'] as List).length},
    'pet': st.physical.pet.length,
    'runs': st.physical.runs.length,
    'kg': st.physical.weights.map((w) => w.kg).toList(),
    'pro': st.store.prefs.getString('premium_exp'),
    'proOn': Premium.instance.active(),
    'appId': Premium.instance.appId.length,
  });
}

void saySnap(AppState st) {
  final s = base64Encode(gzip.encode(utf8.encode(snap(st))));
  // logcat की एक पंक्ति छोटी होती है
  for (var i = 0; i < s.length; i += 700) {
    say('SNAP ${s.substring(i, i + 700 > s.length ? s.length : i + 700)}');
  }
  say('SNAPEND');
}
