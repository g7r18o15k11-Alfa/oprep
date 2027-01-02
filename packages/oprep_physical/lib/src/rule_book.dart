// Exams that are not built in, read from the rules file (pet_rules.json: official adverts, checked by hand; built and
// tested outside this package). Only entries marked ready, and only those whose every event this app can measure, can be
// run as a test. Nothing is guessed: what cannot be read is left out.

import 'dart:convert';

import 'bmi.dart';
import 'models.dart';
import 'pet_rules.dart';
import 'strings.dart';

/// A word in both languages.
typedef Both = ({String hi, String en});

class BookExam {
  const BookExam({required this.exam, required this.name, required this.region, required this.rules, required this.notes, required this.body, required this.source, required this.advert, required this.standards});
  final PetExam exam;
  final Both name, body;

  /// 'central' or the id of a state.
  final String region;
  final Map<PetGender, ExamPetRules> rules;
  final List<Both> notes;
  final Map<PetGender, BodyStandards> standards;
  final String source, advert;

  /// Can be run as a test here.
  bool get testable => rules.values.any((r) => r.available);

  /// "Bihar Police Constable (Operator)" → the same without what is in brackets.
  Both get short => (hi: _plain(name.hi), en: _plain(name.en));
  static String _plain(String x) => x.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim();
}

class BookState {
  const BookState(this.id, this.name, this.ready);
  final String id;
  final Both name;
  final bool ready;
}

abstract final class RuleBook {
  static Map<String, BookExam> _exams = {};
  static List<BookState> states = const [];
  static int dataVersion = 0;

  /// The entry of an exam; the built-in ones too, if the file names them.
  static BookExam? of(PetExam e) => _exams[e.id];
  static Iterable<BookExam> get exams => _exams.values;

  /// Reads the file. false = not usable, everything stays as it was.
  static bool load(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['schema'] != 1) return false;
      final version = (j['data_version'] as num).toInt();
      if (version < dataVersion) return false;
      final found = <String, BookExam>{}, words = <String, Both>{};
      for (final e in j['exams'] as List) {
        if (_exam((e as Map).cast<String, dynamic>(), words) case final x?) found.putIfAbsent(x.exam.id, () => x);
      }
      if (found.isEmpty) return false;
      final places = [for (final s in j['states'] as List) BookState(s['id'] as String, _both(s['name']), s['status'] == 'ready')];
      _exams = found;
      PStrings.more = words;
      states = places;
      dataVersion = version;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Both _both(Object? v) => ((v as Map)['hi'] as String, v['en'] as String).both;

  static BookExam? _exam(Map<String, dynamic> e, Map<String, Both> words) {
    if (e['ready'] != true) return null;
    final own = e['app_enum'] as String?;
    final exam = PetExam.add(own ?? e['id'] as String), sources = [for (final s in e['sources'] as List) s['url'] as String];
    final rules = <PetGender, ExamPetRules>{}, standards = <PetGender, BodyStandards>{};
    final name = _both(e['name']), notes = [for (final n in e['notes'] as List? ?? const []) _both(n)], noteKeys = <String>[];
    words['exam_${exam.id}'] = name;
    final short = (hi: BookExam._plain(name.hi), en: BookExam._plain(name.en));
    // two exams with one name without the brackets: "बिहार पुलिस सिपाही (प्रचालक)" keeps them
    final taken = words.entries.any((w) => w.key.startsWith('exam_short_') && w.value == short);
    words['exam_short_${exam.id}'] = taken ? name : short;
    for (final (i, n) in notes.indexed) {
      words['bk_${exam.id}_$i'] = n;
      noteKeys.add('bk_${exam.id}_$i');
    }
    for (final g in PetGender.values) {
      final rows = <BodyStandardRow>[];
      for (final (i, x) in (e['standards'] as List? ?? const []).indexed) {
        if (x['gender'] != g.id) continue;
        words['grp_${exam.id}_$i'] = _both(x['group']);
        double? n(String k) => (x[k] as num?)?.toDouble();
        rows.add(BodyStandardRow(groupKey: 'grp_${exam.id}_$i', heightCm: n('height_cm'), chestCm: n('chest_cm'), chestExpandedCm: n('chest_expanded_cm'), minWeightKg: n('min_weight_kg')));
      }
      if (rows.isNotEmpty) standards[g] = BodyStandards(rows: rows, source: sources.first);
    }
    if (own != null && PetExam.builtIn.contains(exam)) {
      // the built-in rules carry more detail; the file only adds the state, the name and the notes
      for (final g in PetGender.values) {
        rules[g] = petRulesFor(exam, g);
      }
    } else {
      for (final set in e['sets'] as List) {
        final events = [for (final x in set['events'] as List) _event((x as Map).cast<String, dynamic>(), sources.first)];
        // a test with a part this app cannot measure would look complete without it
        final g = PetGender.fromId(set['gender'] as String);
        if (events.isNotEmpty && !events.contains(null) && e['kind'] == 'pet') {
          rules[g] = ExamPetRules(exam: exam, gender: g, events: [for (final x in events) x!], sources: sources, meritByPet: e['pet_in_merit'] == true, noteKeys: noteKeys);
          continue;
        }
        final lines = <String>[];
        for (final (i, x) in (set['events'] as List).indexed) {
          final key = 'bk_${exam.id}_${g.id}_$i';
          words[key] = _line((x as Map).cast<String, dynamic>());
          lines.add(key);
        }
        rules[g] = _only(exam, g, sources, [...lines, ...noteKeys]);
      }
      for (final g in PetGender.values) {
        rules[g] ??= _only(exam, g, sources, noteKeys);
      }
    }
    return BookExam(
      exam: exam,
      name: name,
      region: e['region'] as String,
      rules: rules,
      notes: notes,
      standards: standards,
      body: (hi: '${e['body']}', en: '${e['body']}'),
      source: sources.first,
      advert: '${e['advert']}',
    );
  }

  /// Nothing to run here: the rules page alone.
  static ExamPetRules _only(PetExam e, PetGender g, List<String> sources, List<String> keys) =>
      ExamPetRules(exam: e, gender: g, events: const [], sources: sources, unavailableKey: 'bk_only', noteKeys: keys);

  static EventRule? _event(Map<String, dynamic> x, String source) {
    final event = PetEvent.values.where((e) => e.id == x['event']).firstOrNull;
    if (event == null || x['boolean'] == true) return null;
    final unit = switch (event) { PetEvent.run => 's', PetEvent.pullUps => 'count', _ => 'in' };
    if (x['unit'] != unit) return null;
    final scored = x['scored'] == true, feet = x['entry'] == 'crossed_foot_line', low = x['lower_is_better'] == true;
    Band band(Object? v, int marks) {
      final b = v as Map;
      // a crossed line counts as beyond it (director, 1-1-2027), as in the built-in rules
      return Band((b['limit'] as num).toDouble(), marks, inclusive: feet || b['inclusive'] == true);
    }

    final d = (x['distance_m'] as num?)?.toDouble();
    final impl = switch (event) {
      PetEvent.run => switch (d) { oneMileMeters => 'impl_1mile', 1000 => 'impl_1km', 1600 => 'impl_1_6km', 800 => 'impl_800m', 5000 => 'impl_5km', _ => null },
      PetEvent.shotPut => switch ((x['weight'] as Map?)?['value']) { 16 => 'impl_16lb', 12 => 'impl_12lb', _ => null },
      _ => null,
    };
    if (impl == null && (event == PetEvent.run || event == PetEvent.shotPut)) return null;
    return EventRule(
      event: event,
      scored: scored,
      lowerIsBetter: low,
      distanceMeters: d,
      implementKey: impl,
      wholeFeet: feet,
      zeroBelow: x['zero_below'] == true,
      noteKey: feet ? 'note_shot_whole_feet' : null,
      source: source,
      bands: scored ? [for (final b in x['bands'] as List) band(b, (b['marks'] as num).toInt())] : [band(x['pass'], 0)],
    );
  }

  /// "पैदल चाल 25 कि.मी.: 4 घंटे", for an event this app only shows in the rules.
  static Both _line(Map<String, dynamic> x) {
    final name = _both(x['name']), pass = x['pass'] as Map?, n = pass?['limit'] as num?, low = x['lower_is_better'] == true;
    final far = x['distance_text'] == null ? null : _both(x['distance_text']);
    String value(bool hi) {
      if (n == null || x['boolean'] == true) return '';
      final sec = n.round();
      return switch (x['unit']) {
        's' when sec >= 3600 => hi ? '${sec ~/ 3600} घंटे' : '${sec ~/ 3600} hours',
        's' when sec < 60 => hi ? '$sec सेकंड' : '$sec seconds',
        's' => '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}',
        'cm' => hi ? '${n / 100} मीटर' : '${n / 100} m',
        'in' => hi ? '${sec ~/ 12} फ़ीट ${sec % 12} इंच' : '${sec ~/ 12} ft ${sec % 12} in',
        _ => hi ? '$sec बार' : '$sec times',
      };
    }

    final over = pass?['inclusive'] == false;
    String join(bool hi) {
      // "25 कि.मी. पैदल" already says what it is
      final f = hi ? far?.hi : far?.en, head = f == null ? (hi ? name.hi : name.en) : '${hi ? name.hi : name.en} ($f)', v = value(hi);
      if (v.isEmpty) return head;
      final word = low ? (hi ? 'तक' : 'or less') : over ? (hi ? 'से ज़्यादा' : 'or more, not on the line') : (hi ? 'कम से कम' : 'at least');
      return hi ? (low || over ? '$head: $v $word' : '$head: $word $v') : (low || over ? '$head: $v $word' : '$head: $word $v');
    }

    return (hi: join(true), en: join(false));
  }

  static BodyStandards? standards(PetExam e, PetGender g) => _exams[e.id]?.standards[g];
}

extension on (String, String) {
  Both get both => (hi: $1, en: $2);
}
