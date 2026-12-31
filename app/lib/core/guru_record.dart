import 'dart:convert';
import 'dart:math' as math;

import 'app_state.dart';
import 'guru_store.dart';
import 'guru_trend.dart';
import 'storage.dart';
import 'study_time.dart' show StudyTracker;

/// गुरुजी का "केंद्रीय रिकॉर्ड" — एक छात्र की पूरी तस्वीर एक जगह (चरण 1)।
/// दायरा: पढ़ाई/अभ्यास/ग़लती/ऑडियो-वीडियो सब **चालू परीक्षा** के; Study Bot और फ़िज़िकल सारी परीक्षाओं के साझा।
/// यह नया डेटा नहीं रखता: [build] ऐप के असली स्टोर (प्रोफ़ाइल, प्रगति, ग़लती-डायरी, पढ़ाई-समय, एसेंशियल, फ़िज़िकल)
/// और [GuruStore] (टॉपिक-समय, नोट-पूरा, ऑडियो/वीडियो, छुअन, तारीख़ें, Study Bot सार) को **पढ़कर** एक snapshot बनाता है।
/// हर आँकड़ा असली घटनाओं की गिनती है; कोई अनुमान/AI नहीं। फ़िज़िकल का दौड़ का रास्ता यहाँ नहीं आता (निजता: केवल गिनती/वज़न)।
class GuruRecord {
  GuruRecord._(this.json);

  /// पूरा रिकॉर्ड, JSON में चलने लायक (गुरुजी के नियम-इंजन और आगे के चरणों का इनपुट)
  final Map<String, Object?> json;

  T _at<T>(String section, String key, T fallback) {
    final s = json[section];
    if (s is Map && s[key] is T) return s[key] as T;
    return fallback;
  }

  // ---- सुविधा-getters (UI और नियम-इंजन के लिए)
  String get exam => _at('profile', 'exam', 'sipahi');
  String get name => _at('profile', 'name', '');
  int get streak => _at('rhythm', 'streak', 0);
  int get todayMin => _at('rhythm', 'todayMin', 0);
  int get weekMin => _at('rhythm', 'weekMin', 0);
  int get allMin => _at('rhythm', 'allMin', 0);
  int get daysAway => _at('rhythm', 'daysAway', 0);
  int? get daysToExam => json['goal'] is Map ? (json['goal'] as Map)['daysToExam'] as int? : null;
  int get notesDone => _at('study', 'notesDone', 0);
  int get notesTotalRead => _at('study', 'notesRead', 0);
  int get answered => _at('practice', 'answered', 0);
  int get mistakesOpen => _at('practice', 'mistakesOpen', 0);
  int get mistakesDue => _at('practice', 'mistakesDue', 0);
  int get pakka => _at('practice', 'pakka', 0);
  int get tests => _at('practice', 'tests', 0);
  double? get accuracy => _at<num?>('practice', 'accuracyPct', null)?.toDouble();
  List<String> get untouched => List<String>.from(_at('features', 'untouched', <String>[]));
  List<String> get touched => List<String>.from(_at('features', 'touched', <String>[]));
  List<Map<String, Object?>> get weak => [for (final e in _at('practice', 'weak', <Object?>[])) Map<String, Object?>.from(e as Map)];
  List<Map<String, Object?>> get topTopics => [for (final e in _at('study', 'topTopics', <Object?>[])) Map<String, Object?>.from(e as Map)];
  List<Map<String, Object?>> get examMix => [for (final e in _at('trend', 'mix', <Object?>[])) Map<String, Object?>.from(e as Map)];

  String toJsonString() => const JsonEncoder.withIndent(' ').convert(json);

  /// फ़ीचर-नाम → (नाम, किस टैब/पन्ने से खुलता है) की सूची नियम-इंजन में; यहाँ सिर्फ़ पहचान-सूची
  static const featureOrder = [...GuruStore.features, 'physical'];

  /// ऐप के असली स्टोर पढ़कर रिकॉर्ड बनाएँ। [trend] = सिपाही का ट्रेंड (null हो या परीक्षा सिपाही न हो तो "trend" खंड ख़ाली)
  static GuruRecord build(AppState st, {GuruTrend? trend}) {
    final now = st.now;
    final exam = st.exam;
    final p = st.progress;
    final g = st.guru;
    final tr = st.tracker;

    // टॉपिक का छात्र को दिखने वाला नाम (आंतरिक ID कभी नहीं दिखती); सूची न खुली हो तो null
    final man = st.repo.manifestIfLoaded(exam);
    String? title(String id) => man?.topicById[id]?.hi;

    // ---------------- पढ़ाई का समय (मिनट)
    int min(int sec) => (sec / 60).round();
    final kindsToday = tr.kindByDay[st.today] ?? const <String, int>{};

    // ---------------- टॉपिक-वार: सबसे ज़्यादा समय वाले 5 (इसी परीक्षा के)
    final tops = <MapEntry<String, int>>[
      for (final e in g.topicSec.entries)
        if (e.key.startsWith('$exam|') && (e.value['all'] ?? 0) > 0) MapEntry(e.key, e.value['all']!),
    ]..sort((a, b) => b.value.compareTo(a.value));

    // ---------------- अभ्यास — सब चालू परीक्षा के दायरे में (agg की 'exam|s:विषय' पंक्तियों से:
    // हल किए अलग प्रश्न, और उनमें आख़िरी प्रयास में सही)
    var solved = 0, lastRight = 0;
    p.agg.forEach((k, a) {
      if (k.startsWith('$exam|s:')) {
        solved += a.attempted;
        lastRight += a.lastCorrect;
      }
    });
    final weak = [for (final w in p.weakTopics(exam: exam).take(5)) {'topic': w.$2, 'title': title(w.$2), 'masteryPct': (w.$3 * 100).round(), 'attempted': p.topicAttempted(exam, w.$2)}];
    final recent = p.tests.where((t) => t.exam == exam).take(5).toList();

    // ---------------- फ़ीचर-छुअन: GuruStore की दर्ज + पहले से मौजूद स्टोर से निकली
    bool essTouched() => st.ess.stepMask.isNotEmpty || st.ess.decksDone.isNotEmpty || st.ess.cards.isNotEmpty;
    final phy = st.physical;
    final derived = <String, bool>{
      'notes': p.notesRead.isNotEmpty,
      'oneliners': p.olSeen.isNotEmpty,
      'test': p.tests.isNotEmpty || p.qa.isNotEmpty,
      'essentials': essTouched(),
      'studybot': g.studyBot.isNotEmpty,
      'room': p.doneByDay.values.any((d) => d.contains('room')),
      'physical': phy.pet.isNotEmpty || phy.runs.isNotEmpty || phy.weights.isNotEmpty || phy.body != null,
    };
    bool isTouched(String f) => g.touched(f) || (derived[f] ?? false);
    final touched = [for (final f in featureOrder) if (isTouched(f)) f];
    final untouched = [for (final f in featureOrder) if (!isTouched(f)) f];

    // ---------------- ऑडियो/वीडियो का जोड़
    var aPlays = 0, aSec = 0, aDone = 0, vTaps = 0;
    for (final e in g.media.entries) {
      if (!e.key.startsWith('$exam|')) continue;
      final m = e.value;
      aPlays += m.audioPlays;
      aSec += m.audioSec;
      aDone += m.audioDone;
      vTaps += m.videoTaps;
    }

    // ---------------- सिपाही का ट्रेंड (केवल सिपाही के लिए)
    final mix = <Map<String, Object?>>[];
    if (trend != null && exam == trend.exam) {
      // ताज़ा पालियाँ मुख्य; सिपाही में अंग्रेज़ी नहीं सुझानी (निदेशक) — इसलिए सूची से बाहर
      for (final s in trend.recent.subjects.where((s) => s.name != 'अंग्रेज़ी').take(5)) {
        mix.add({'subject': s.name, 'per100': s.per100, 'before100': trend.per100Before(s.name), 'questions': s.questions});
      }
    }

    final j = <String, Object?>{
      'v': 1,
      'at': now.toIso8601String(),
      'profile': {
        'name': st.profile.name,
        'exam': exam,
        'level': st.profile.level,
        'district': st.profile.district,
        'ageYears': st.profile.ageOn(now),
        'category': st.profile.category,
      },
      'goal': {
        'examDate': g.examDate[exam],
        'daysToExam': g.daysToExam(exam),
        'dailyMinutes': g.dailyMinutes,
        'dailyAtMin': g.dailyAtMin,
      },
      'rhythm': {
        'streak': st.streak,
        'todayMin': min(tr.todaySeconds),
        'weekMin': min(tr.weekSeconds),
        'allMin': min(tr.allSeconds),
        'targetMin': StudyTracker.dailyTargetSec ~/ 60,
        'todayByKindMin': {for (final e in kindsToday.entries) e.key: min(e.value)},
        'daysAway': g.lastGapDays,
        // openDays नया स्टोर है: अपडेट के बाद पहले हफ़्ते यह streak से कम न दिखे (लगातार दिन ≤ 7 दिन में खुले दिन)।
        'openDays7': math.max(
            g.openDays.where((d) => d.compareTo(dayKey(now.subtract(const Duration(days: 7)))) > 0).length,
            math.min(st.streak, 7)),
        'selfStudyMin': tr.selfAll,
      },
      'study': {
        // notesRead = ऐप का पुराना "नोट पूरा पढ़ा" (गुरुजी से पहले का भी); noteDone = गुरुजी का नया संकेत (समय सहित)
        'notesRead': p.notesRead.keys.where((k) => k.startsWith('$exam|')).length,
        'notesDone': g.noteDone.keys.where((k) => k.startsWith('$exam|')).length,
        'notesToday': p.readOn(st.today).where((k) => k.startsWith('$exam|')).length,
        'oneLinersTopics': p.olSeen.keys.where((k) => k.startsWith('$exam|')).length,
        // केवल वही टॉपिक जिनका नाम सूची में मिला (जो पन्ने पर दिखते हैं) — गिनती वही जो दिखे
        'topicsTimed': tops.where((e) => title(e.key.substring(exam.length + 1)) != null).length,
        'topTopics': [
          for (final e in tops.where((e) => title(e.key.substring(exam.length + 1)) != null).take(5))
            {'topic': e.key.substring(exam.length + 1), 'title': title(e.key.substring(exam.length + 1)), 'min': min(e.value), 'notesDone': g.noteDone.containsKey(e.key)},
        ],
        'lastTopic': p.lastTopic,
        // मास्टर बैंक के नोट (किसी एक परीक्षा के नहीं): अलग गिनती, परीक्षा-वार खानों में नहीं मिलती
        'masterNotesDone': g.noteDone.keys.where((k) => k.startsWith('master|')).length,
        'masterMin': min(g.topicSec.entries.where((e) => e.key.startsWith('master|')).fold<int>(0, (a, e) => a + (e.value['all'] ?? 0))),
      },
      'practice': {
        'answered': solved,
        'accuracyPct': solved == 0 ? null : (lastRight * 100 / solved).round(),
        'mistakesOpen': p.openMistakes(exam).length,
        'mistakesDue': p.dueMistakes(exam).length,
        'pakka': p.mistakes.values.where((m) => m.exam == exam && m.pakka).length,
        'weak': weak,
        'tests': p.tests.where((t) => t.exam == exam).length,
        'recentTestPct': [for (final t in recent) t.pct.round()],
      },
      'media': {'audioPlays': aPlays, 'audioDone': aDone, 'audioMin': min(aSec), 'videoTaps': vTaps},
      'features': {'touched': touched, 'untouched': untouched, 'firstTouch': Map<String, String>.of(g.firstTouch)},
      'physical': {
        'petTests': phy.pet.length,
        'runs': phy.runs.length,
        'weightKg': phy.weights.isEmpty ? null : phy.weights.last.kg,
        'hasBody': phy.body != null,
      },
      // Study Bot और फ़िज़िकल सारी परीक्षाओं के साझा हैं (परीक्षा-वार नहीं बँटते)
      'studyBot': {...g.studyBot, 'at': g.studyBotAt},
      'trend': {
        'mix': mix,
        if (trend != null && exam == trend.exam) ...{'papers': trend.recent.papers, 'questions': trend.recent.questions, 'from': trend.recent.from, 'to': trend.recent.to},
      },
    };
    return GuruRecord._(j);
  }
}
