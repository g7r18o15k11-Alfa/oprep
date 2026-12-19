/// एकवचन नियम (समीक्षा 12 🟠4): "1 times", "1 full papers", "1 पूरे पेपर" जैसी ग़लतियाँ न हों।
///
/// strings में गिनती `{n}` से आती है; `n == 1` हो तो `{n}` के ठीक बाद के (अधिकतम 2) शब्दों में से जो
/// जाने-पहचाने बहुवचन हैं, उन्हें एकवचन कर दिया जाता है ("{n} wrong questions" → "{n} wrong question",
/// "{n} पूरे पेपर" → "{n} पूरा पेपर")। जहाँ क्रिया भी बदलनी हो ("are" → "is"), वहाँ key का अलग `_one` रूप रखें।
library;

const Map<String, String> _enOne = {
  'times': 'time', 'questions': 'question', 'papers': 'paper', 'days': 'day', 'coins': 'coin',
  'topics': 'topic', 'subtopics': 'subtopic', 'cards': 'card', 'mistakes': 'mistake', 'subjects': 'subject',
  'notes': 'note', 'decks': 'deck', 'kits': 'kit', 'members': 'member', 'students': 'student', 'badges': 'badge',
  'posts': 'post', 'answers': 'answer', 'doubts': 'doubt', 'files': 'file', 'parts': 'part', 'runs': 'run',
  'mocks': 'mock', 'recruitments': 'recruitment', 'exams': 'exam', 'minutes': 'minute', 'hours': 'hour',
  'challenges': 'challenge', 'notifications': 'notification', 'friends': 'friend', 'vacancies': 'vacancy',
  'tasks': 'task', 'points': 'point', 'words': 'word', 'sentences': 'sentence', 'levels': 'level',
  'stars': 'star', 'pairs': 'pair', 'stages': 'stage', 'sets': 'set', 'seconds': 'second', 'weeks': 'week',
  'months': 'month', 'years': 'year', 'attempts': 'attempt', 'games': 'game', 'wins': 'win', 'rounds': 'round',
  'chapters': 'chapter', 'lessons': 'lesson', 'shields': 'shield', 'mins': 'min',
};

const Map<String, String> _hiOne = {
  'सिक्के': 'सिक्का', 'पूरे': 'पूरा', 'नए': 'नया', 'छूटे': 'छूटा', 'अधूरे': 'अधूरा', 'बिल्ले': 'बिल्ला',
  'पक्के': 'पक्का', 'कच्चे': 'कच्चा', 'सितारे': 'सितारा',
};

final RegExp _afterN = RegExp(r"\{n\}((?: [^\s·,.;:!?—()'{}/+]+){1,2})");

/// [v] गिनती "1" है?
bool isCountOne(Object? v) => v is num ? v == 1 : '$v'.trim() == '1';

/// [template] (`{n}` भरने से पहले) का एकवचन रूप — केवल `n == 1` पर बुलाएँ
String singularAfterCount(String template, {required bool en}) {
  final dict = en ? _enOne : _hiOne;
  return template.replaceAllMapped(_afterN, (m) {
    final words = m.group(1)!.split(' ').map((w) => dict[w] ?? w).join(' ');
    return '{n}$words';
  });
}
