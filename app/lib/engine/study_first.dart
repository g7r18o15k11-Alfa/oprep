// v0.3.2 (निदेशक): फ़ास्ट-फ़ायर / गणित-बारिश का राउंड OP Essential Kit के डेक (या उससे मिलते गणित-जनरेटर) से हो और
// छात्र कमज़ोर रहे (70% से कम सही, या 3+ बार समय ख़त्म) — "पहले ये याद कर लें → OP Essential Kit: वर्ग 1–25 (पढ़ें)"।
// वही सुझाव सिक्का-हब के "आपके लिए सुझाव" और पढ़ाई-सुझाव popup में, जब उस डेक के पिछले 2 राउंड दोनों 70% से कम हों।
// शुद्ध logic (UI नहीं) — test/v032_test.dart।

/// गणित-जनरेटर (oprep_arcade source id) → मिलता-जुलता Essentials डेक (जो सच में मौजूद हो वही)
const Map<String, List<String>> mathDeckFor = {
  'tables': ['maths-tables-1-10', 'maths-tables-11-20'],
  'gym.mul': ['maths-tables-1-10', 'maths-tables-11-20'],
  'gym.div': ['maths-tables-1-10', 'maths-tables-11-20'],
  'squares': ['maths-squares-1-25', 'maths-squares-26-50'],
  'cubes': ['maths-cubes-1-15', 'maths-cubes-16-30'],
  'gym.sqcube': ['maths-squares-1-25', 'maths-cubes-1-15'],
  'roots': ['maths-sqrt-perfect'],
  'sqrt': ['maths-sqrt-perfect'],
  'percent': ['maths-frac-pct-basic'],
  'gym.pct': ['maths-frac-pct-basic'],
  'fracpct': ['maths-frac-pct-basic'],
  'powers': ['maths-powers'],
};

/// राउंड का Essentials डेक: स्रोत `ess:<deck>`, या items के `deckId` में `ess:<deck>`, या गणित-जनरेटर का मेल।
String? studyDeckFor(String sourceId, Set<String> deckIds, Set<String> available) {
  String? ok(String? d) => d != null && available.contains(d) ? d : null;
  if (sourceId.startsWith('ess:')) return ok(sourceId.substring(4));
  for (final d in deckIds) {
    if (d.startsWith('ess:') && available.contains(d.substring(4))) return d.substring(4);
  }
  for (final e in mathDeckFor.entries) {
    if (sourceId == e.key || sourceId.startsWith('${e.key}.') || sourceId.startsWith('mr.${e.key.replaceFirst('gym.', '')}')) {
      for (final d in e.value) {
        if (available.contains(d)) return d;
      }
    }
  }
  return null;
}

class StudyFirstRule {
  StudyFirstRule._();
  static const accuracyBelow = 0.7;
  static const timeoutsAtLeast = 3;

  /// इसी राउंड के बाद (परिणाम-स्क्रीन का कार्ड)
  static bool weakRound(double accuracy, int timeouts, int answered) => answered > 0 && (accuracy < accuracyBelow || timeouts >= timeoutsAtLeast);

  /// सिक्का-हब / पढ़ाई-सुझाव: उस डेक के पिछले 2 राउंड दोनों 70% से कम
  static bool weakDeck(List<double> lastRounds) => lastRounds.length >= 2 && lastRounds.reversed.take(2).every((a) => a < accuracyBelow);
}
