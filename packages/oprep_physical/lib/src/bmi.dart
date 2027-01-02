// BMI, WHO categories and exam height–weight standards.
//
// Adult cut-offs (WHO): underweight < 18.5, overweight >= 25, obesity >= 30.
//   https://www.who.int/data/gho/data/themes/topics/topic-details/GHO/body-mass-index
//   https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight
// Age 5–19 (WHO Growth Reference 2007, separate tables for boys and girls):
//   thinness < -2 SD, overweight > +1 SD, obesity > +2 SD — data in data/who_bmi_for_age.dart.

import 'data/army_weight_chart.dart';
import 'data/who_bmi_for_age.dart';
import 'models.dart';
import 'rule_book.dart';

enum BmiCategory { thinness, underweight, normal, overweight, obesity }

enum BmiMethod {
  /// WHO BMI-for-age (5 y 1 m – 19 y 0 m), sex-specific.
  whoTeen,

  /// WHO adult cut-offs (same for men and women).
  adult,
}

class BmiResult {
  const BmiResult({required this.bmi, required this.category, required this.method, this.teenRow});
  final double bmi;
  final BmiCategory category;
  final BmiMethod method;

  /// The WHO row used: [months, SD3neg, SD2neg, median, SD1, SD2].
  final List<num>? teenRow;
}

class Bmi {
  Bmi._();

  static const whoAdultSource = 'https://www.who.int/data/gho/data/themes/topics/topic-details/GHO/body-mass-index';
  static const whoTeenSource = 'https://www.who.int/tools/growth-reference-data-for-5to19-years/indicators/bmi-for-age';

  static double value(double weightKg, double heightCm) {
    final m = heightCm / 100;
    return weightKg / (m * m);
  }

  /// Adult category (WHO): <18.5 underweight, 18.5–<25 normal, 25–<30 overweight, >=30 obesity.
  static BmiCategory adultCategory(double bmi) {
    if (bmi < 18.5) return BmiCategory.underweight;
    if (bmi < 25) return BmiCategory.normal;
    if (bmi < 30) return BmiCategory.overweight;
    return BmiCategory.obesity;
  }

  /// WHO row for an age in completed months (61–228), or null outside the table.
  static List<num>? teenRow(PetGender gender, int months) {
    final table = gender == PetGender.male ? whoBmiBoys : whoBmiGirls;
    if (months < table.first[0] || months > table.last[0]) return null;
    return table[months - (table.first[0] as int)];
  }

  static BmiCategory teenCategory(double bmi, List<num> row) {
    if (bmi < row[2]) return BmiCategory.thinness; // < -2 SD
    if (bmi > row[5]) return BmiCategory.obesity; // > +2 SD
    if (bmi > row[4]) return BmiCategory.overweight; // > +1 SD
    return BmiCategory.normal;
  }

  /// Uses WHO BMI-for-age (by sex) up to 19 y 0 m, adult cut-offs after that.
  static BmiResult classify({required double weightKg, required double heightCm, required PetGender gender, int? ageMonths}) {
    final b = value(weightKg, heightCm);
    final row = ageMonths == null ? null : teenRow(gender, ageMonths);
    if (row != null) return BmiResult(bmi: b, category: teenCategory(b, row), method: BmiMethod.whoTeen, teenRow: row);
    return BmiResult(bmi: b, category: adultCategory(b), method: BmiMethod.adult);
  }

  /// Weight range (kg) for the "normal" band at this height/age/sex.
  static (double, double) normalWeightRange({required double heightCm, required PetGender gender, int? ageMonths}) {
    final m2 = (heightCm / 100) * (heightCm / 100);
    final row = ageMonths == null ? null : teenRow(gender, ageMonths);
    if (row != null) return (row[2] * m2, row[4] * m2);
    return (18.5 * m2, 25 * m2);
  }
}

/// Army (Agniveer) weight-for-height from the official notification, para 3.2.
class ArmyWeightStandard {
  const ArmyWeightStandard({required this.heightCm, required this.minKg, required this.maxKg, required this.ageBand});
  final int heightCm;
  final double minKg;
  final double maxKg;

  /// '17-20' or '20-30'.
  final String ageBand;

  static const source = armyChartSource;

  /// Chart rows are per whole centimetre (155–210). Height is rounded down; ages outside 17–30 years return null.
  static ArmyWeightStandard? lookup(double heightCm, int ageMonths) {
    final h = heightCm.floor();
    if (h < 155 || h > 210 || ageMonths < 17 * 12 || ageMonths >= 31 * 12) return null;
    final row = armyWeightChart[h - 155];
    // "Age 17 to 20 Yrs" vs "Age 20+01 day-30 Yrs". We only know completed months, so exactly 20 y 0 m
    // is put in the first column; from 20 y 1 m onward the second.
    final young = ageMonths <= 20 * 12;
    return ArmyWeightStandard(
        heightCm: h, minKg: row[1].toDouble(), maxKg: (young ? row[2] : row[3]).toDouble(), ageBand: young ? '17-20' : '20-30');
  }
}

/// Height / chest / weight standards as given in `content/<exam>/info.json` (physical_standards); Home Guard: the advert.
class BodyStandardRow {
  const BodyStandardRow({required this.groupKey, this.heightCm, this.chestCm, this.chestExpandedCm, this.minWeightKg});
  final String groupKey;
  final double? heightCm;
  final double? chestCm;
  final double? chestExpandedCm;
  final double? minWeightKg;
}

class BodyStandards {
  const BodyStandards({required this.rows, required this.source, this.noteKeys = const [], this.secondary = false});
  final List<BodyStandardRow> rows;
  final String source;
  final List<String> noteKeys;
  final bool secondary;

  static BodyStandards? forExam(PetExam exam, PetGender g) {
    if (!PetExam.builtIn.contains(exam)) return RuleBook.standards(exam, g);
    final m = g == PetGender.male;
    switch (exam) {
      case PetExam.sipahi:
        return BodyStandards(
          source: 'https://csbc.bihar.gov.in/Advt/Advt-01-2025-Constables.pdf',
          noteKeys: m ? const ['std_chest_note', 'std_no_male_weight'] : const ['std_female_note'],
          rows: m
              ? const [
                  BodyStandardRow(groupKey: 'grp_ur_bc_m', heightCm: 165, chestCm: 81, chestExpandedCm: 86),
                  BodyStandardRow(groupKey: 'grp_ebc_m', heightCm: 160, chestCm: 81, chestExpandedCm: 86),
                  BodyStandardRow(groupKey: 'grp_sc_st_m', heightCm: 160, chestCm: 79, chestExpandedCm: 84),
                ]
              : const [BodyStandardRow(groupKey: 'grp_all_f', heightCm: 155, minWeightKg: 48)],
        );
      case PetExam.daroga:
        return BodyStandards(
          source: 'https://bpssc.bihar.gov.in/Notices/Advt.%2005-2025.pdf',
          noteKeys: m ? const ['std_chest_note', 'std_no_male_weight'] : const ['std_female_note'],
          rows: m
              ? const [
                  BodyStandardRow(groupKey: 'grp_ur_bc_m', heightCm: 165, chestCm: 81, chestExpandedCm: 86),
                  BodyStandardRow(groupKey: 'grp_ebc_m', heightCm: 160, chestCm: 81, chestExpandedCm: 86),
                  BodyStandardRow(groupKey: 'grp_sc_st_m', heightCm: 160, chestCm: 79, chestExpandedCm: 84),
                ]
              : const [BodyStandardRow(groupKey: 'grp_all_f', heightCm: 155, minWeightKg: 48)],
        );
      case PetExam.sscgd:
        return BodyStandards(
          source: 'https://cdn.s3waas.gov.in/s3e5841df2166dd424a57127423d276bbe/uploads/2025/12/17646730408096.pdf',
          noteKeys: m ? const ['std_ssc_chest', 'std_ssc_weight', 'std_ssc_bihar'] : const ['std_ssc_weight', 'std_ssc_bihar'],
          rows: m
              ? const [
                  BodyStandardRow(groupKey: 'grp_ssc_general', heightCm: 170, chestCm: 80),
                  BodyStandardRow(groupKey: 'grp_ssc_st', heightCm: 162.5, chestCm: 76),
                  BodyStandardRow(groupKey: 'grp_ssc_st_lwe', heightCm: 160),
                ]
              : const [
                  BodyStandardRow(groupKey: 'grp_ssc_general', heightCm: 157),
                  BodyStandardRow(groupKey: 'grp_ssc_st', heightCm: 150),
                  BodyStandardRow(groupKey: 'grp_ssc_st_lwe', heightCm: 147.5),
                ],
        );
      case PetExam.agniveer:
        // Official RY 2027: RO Danapur + ARO Katihar (men), Bihar–Jharkhand Women MP notification.
        // Weight = JIA height–age chart (169 cm → min 51.4 kg), not a fixed figure; ST minimum 48 kg.
        if (!m) {
          return const BodyStandards(
            source:
                'https://www.joinindianarmy.nic.in/writereaddata/Portal/BRAVO_NotificationPDF/RALLY_NOTIFICATION_OF_BIHAR_AND_JHARKHAND_FOR_AVWMP_FOR_YEAR_2027.pdf',
            noteKeys: ['std_agni_wmp'],
            rows: [BodyStandardRow(groupKey: 'grp_agni_wmp', heightCm: 162)],
          );
        }
        return const BodyStandards(
          source:
              'https://joinindianarmy.nic.in/writereaddata/Portal/BRAVO_NotificationPDF/RECRUITMENT_NOTIFICATION__INDIAN_ARMY__ARO_KATIHAR_RTG_YR_2027.pdf',
          noteKeys: ['std_agni_chest', 'std_agni_weight_chart'],
          rows: [
            BodyStandardRow(groupKey: 'grp_agni_bihar', heightCm: 169, chestCm: 77),
            BodyStandardRow(groupKey: 'grp_agni_clerk', heightCm: 162, chestCm: 77),
            BodyStandardRow(groupKey: 'grp_agni_st', heightCm: 162, chestCm: 77, minWeightKg: 48),
          ],
        );
      case PetExam.ntpc:
        return null;
      case PetExam.homeguard:
        // Advert 01/2025 p. 4 para 04-V: men 5'4" (162.56 cm) / 31" (79 cm); Purnia & Kosi divisions 5'2" (157.5 cm) /
        // 30" (76 cm); women 153 cm, no chest. The cm values are the ones printed there. No weight, no expansion stated.
        return BodyStandards(
          source: 'https://onlinebhg.bihar.gov.in',
          noteKeys: m ? const ['std_hg_note'] : const ['std_female_note'],
          rows: m
              ? const [
                  BodyStandardRow(groupKey: 'grp_hg_m', heightCm: 162.56, chestCm: 79),
                  BodyStandardRow(groupKey: 'grp_hg_pk_m', heightCm: 157.5, chestCm: 76),
                ]
              : const [BodyStandardRow(groupKey: 'grp_all_f', heightCm: 153)],
        );
    }
    return null;
  }
}
