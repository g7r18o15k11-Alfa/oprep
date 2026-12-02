import '../core/profile.dart';
import '../core/storage.dart';

enum Check { pass, fail, unknown }

class EligCheck {
  EligCheck(this.key, this.state, [this.args = const {}]);
  final String key; // l10n key
  final Check state;
  final Map<String, Object> args;
}

class EligResult {
  EligResult(this.rule, this.checks, this.effectiveCategory);
  final Map<String, dynamic> rule;
  final List<EligCheck> checks;
  final String effectiveCategory;
  String get id => rule['id'] as String;
  String label(String lang) => (lang == 'en' ? rule['label_en'] : rule['label_hi']) as String;
  bool get secondary => rule['secondary'] == true;
  bool get physicalSecondary => rule['physical_secondary'] == true;
  List<String> notes(String lang) => List<String>.from((lang == 'en' ? rule['notes_en'] : rule['notes_hi']) as List? ?? const []);
  Map<String, String> get sources => ((rule['sources'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v'));

  bool get failed => checks.any((c) => c.state == Check.fail);
  bool get incomplete => !failed && checks.any((c) => c.state == Check.unknown);
  bool get eligible => !failed && !incomplete;
}

String _fmtDate(String iso) {
  final p = iso.split('-');
  return '${p[2]}.${p[1]}.${p[0]}';
}

num _n(Object v) => v as num;
String _fmtNum(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// info.json के नियमों से योग्यता — सिर्फ़ वही जाँचें जो नियम में साफ़ लिखी हैं।
EligResult evaluateRule(Map<String, dynamic> rule, Profile p) {
  final checks = <EligCheck>[];
  final biharRes = rule['bihar_reservation'] == true;
  final cat = (biharRes && !p.domicileBihar) ? 'UR' : p.category;
  final g = p.gender;

  // लिंग
  final gs = List<String>.from(rule['genders'] as List? ?? const ['M', 'F', 'T']);
  checks.add(EligCheck('el_gender', gs.contains(g) ? Check.pass : Check.fail));

  // पढ़ाई
  final need = rule['education'] as String;
  checks.add(EligCheck('el_edu', eduRank(p.education) >= eduRank(need) ? Check.pass : Check.fail, {'need': need}));

  // आयु
  final age = rule['age'] as Map<String, dynamic>?;
  if (age != null) {
    if (p.dob == null) {
      checks.add(EligCheck('el_age_missing', Check.unknown));
    } else if (age['dob_from'] != null) {
      final ok = p.dob!.compareTo(age['dob_from'] as String) >= 0 && p.dob!.compareTo(age['dob_to'] as String) <= 0;
      checks.add(EligCheck('el_age_dob', ok ? Check.pass : Check.fail,
          {'from': _fmtDate(age['dob_from'] as String), 'to': _fmtDate(age['dob_to'] as String)}));
    } else {
      final minOn = parseDay(age['min_on'] as String);
      final maxOn = parseDay(age['max_on'] as String);
      final minAge = _n(age['min']).toInt();
      int maxAge;
      if (age['max'] is Map) {
        final byG = (age['max'] as Map)[g] as Map?;
        maxAge = byG == null ? -1 : _n(byG[cat] ?? byG['UR']).toInt();
      } else {
        final relax = (age['relax'] as Map?) ?? const {};
        maxAge = _n(age['max_base']).toInt() + _n(relax[cat] ?? 0).toInt();
      }
      final aMin = p.ageOn(minOn)!;
      final aMax = p.ageOn(maxOn)!;
      checks.add(EligCheck('el_age_min', aMin >= minAge ? Check.pass : Check.fail,
          {'min': minAge, 'date': _fmtDate(age['min_on'] as String), 'age': aMin}));
      if (maxAge >= 0) {
        checks.add(EligCheck('el_age_max', aMax <= maxAge ? Check.pass : Check.fail,
            {'max': maxAge, 'date': _fmtDate(age['max_on'] as String), 'age': aMax, 'cat': cat}));
      }
    }
  }

  // शारीरिक माप (जहाँ नियम में है)
  final height = rule['height'] as Map?;
  if (height != null && height[g] != null) {
    final needH = _n((height[g] as Map)[cat] ?? (height[g] as Map)['UR']);
    if (p.heightCm == null) {
      checks.add(EligCheck('el_height_missing', Check.unknown, {'need': _fmtNum(needH)}));
    } else {
      checks.add(EligCheck('el_height', p.heightCm! >= needH ? Check.pass : Check.fail,
          {'need': _fmtNum(needH), 'have': _fmtNum(p.heightCm!)}));
    }
  }
  final chest = rule['chest_m'] as Map?;
  if (chest != null && g == 'M') {
    final needC = _n(chest[cat] ?? chest['UR']);
    if (p.chestCm == null) {
      checks.add(EligCheck('el_chest_missing', Check.unknown, {'need': _fmtNum(needC)}));
    } else {
      checks.add(EligCheck('el_chest', p.chestCm! >= needC ? Check.pass : Check.fail, {'need': _fmtNum(needC), 'have': _fmtNum(p.chestCm!)}));
    }
  }
  final weight = rule['weight_min'] as Map?;
  if (weight != null && weight[g] != null) {
    final needW = _n(weight[g]);
    if (p.weightKg == null) {
      checks.add(EligCheck('el_weight_missing', Check.unknown, {'need': _fmtNum(needW)}));
    } else {
      checks.add(EligCheck('el_weight', p.weightKg! >= needW ? Check.pass : Check.fail, {'need': _fmtNum(needW), 'have': _fmtNum(p.weightKg!)}));
    }
  }
  if (biharRes && !p.domicileBihar && p.category != 'UR') {
    checks.add(EligCheck('el_domicile_ur', Check.pass));
  }
  return EligResult(rule, checks, cat);
}

/// सारी परीक्षाओं के नियम → परिणाम
List<EligResult> evaluateAll(List<Map<String, dynamic>> rules, Profile p) => [for (final r in rules) evaluateRule(r, p)];
