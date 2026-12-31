import '../content/models.dart';
import '../engine/qfilter.dart';
import '../engine/study_pick.dart';

export '../widgets/topic_picker.dart' show StudyFinder, StudyPicker, SlimPickField, ActionStrip, AlfaSoonStrip, CaFinder, CaShortcutCard, caSubjectId, openCa, StudyActions, showMcqStartSheet, mcqSpec, availableFor, openPick, showTopicSheet, TopicReaderHeader, PyqBadge, openTabFallback;

/// पढ़ाई टैब और स्टडी रूम का चुनाव (हर परीक्षा के लिए याद): विषय · भाग · टॉपिक · टैब · स्तर · 🎯 सिर्फ़ ज़रूरी।
/// JSON पुराने (v0.3.0) रूप से मेल खाता है: sub/kind/lvl/mode वही; v0.3.1 में ch (भाग) और tp (टॉपिक) जुड़े।
class FinderSel {
  const FinderSel({this.sub, this.chapter, this.topic, this.kind = 'notes', this.lvl, this.mode = 'full'});
  final String? sub; // null = पहला विषय
  final String? chapter; // अध्याय-id · '*' = सभी भाग (ज़रूरी)
  final String? topic; // टॉपिक-id · '*' = पूरा भाग / पूरा विषय
  final String kind; // notes | ol | mcq (टैब)
  final int? lvl; // null = सभी (मिला-जुला); 1–3
  final String mode; // full | rec (🎯 सिर्फ़ ज़रूरी)

  bool get recOnly => mode == 'rec';

  /// v0.3.2: करंट अफ़ेयर्स चुना है (topic_picker.dart → caSubjectId)
  bool get isCa => sub == '_ca';

  Map<String, Object?> toJson() => {'sub': sub, 'kind': kind, 'lvl': lvl, 'mode': mode, if (chapter != null) 'ch': chapter, if (topic != null) 'tp': topic};
  static FinderSel fromJson(Map<String, Object?>? j) => j == null
      ? const FinderSel()
      : FinderSel(
          sub: j['sub'] as String?,
          chapter: j['ch'] as String?,
          topic: j['tp'] as String?,
          kind: const ['notes', 'ol', 'mcq'].contains(j['kind']) ? j['kind'] as String : 'notes',
          lvl: (j['lvl'] as num?)?.toInt(),
          mode: j['mode'] == 'rec' ? 'rec' : 'full',
        );

  FinderSel copyWith(
          {String? sub, bool allSubjects = false, String? chapter, bool clearChapter = false, String? topic, bool clearTopic = false, String? kind, int? lvl, bool allLevels = false, String? mode}) =>
      FinderSel(
        sub: allSubjects ? null : (sub ?? this.sub),
        chapter: clearChapter ? null : (chapter ?? this.chapter),
        topic: clearTopic ? null : (topic ?? this.topic),
        kind: kind ?? this.kind,
        lvl: allLevels ? null : (lvl ?? this.lvl),
        mode: mode ?? this.mode,
      );

  /// manifest से मिलाकर पूरा चुनाव
  StudyPick resolve(Manifest m) => resolvePick(m, sub: sub, chapter: chapter, topic: topic, kind: kind, lvl: lvl, recOnly: recOnly);

  /// चुनाव को [p] के हिसाब से पक्का करें (टूटे id ठीक)
  static FinderSel of(StudyPick p, {String mode = 'full'}) => FinderSel(
        sub: p.subject.id,
        chapter: p.allPartsView ? allParts : p.chapter?.id,
        topic: p.scope == PickScope.topic ? p.topic?.id : wholePart,
        kind: const ['notes', 'ol', 'mcq'][p.tab],
        lvl: p.lvl,
        mode: mode,
      );
}

List<Subject> finderSubjects(Manifest m, String? sub) {
  final one = sub == null ? null : m.subject(sub);
  return one != null ? [one] : m.subjects.toList();
}

/// "परीक्षा के लिए ज़रूरी" टॉपिक (PYQ-आवृत्ति से, build.py) — टॉपिक-आधार: rec क्रम; अध्याय-आधार: ज़रूरी अध्यायों के टॉपिक
List<Topic> recommendedTopics(Subject s) {
  switch (s.recBasis) {
    case 'topic':
      return s.topics.where((t) => t.rec != null).toList()..sort((a, b) => a.rec!.compareTo(b.rec!));
    case 'chapter':
      final ch = s.chapters.where((c) => c.rec != null).toList()..sort((a, b) => a.rec!.compareTo(b.rec!));
      return [for (final c in ch) ...c.topics];
    default:
      return const [];
  }
}

/// चुनाव के टॉपिक (क्रम सहित)
List<Topic> finderTopics(Manifest m, FinderSel sel) => [
      for (final s in finderSubjects(m, sel.sub)) ...(sel.mode == 'rec' ? recommendedTopics(s) : s.topics),
    ];

/// गिनती: MCQ (स्तर सहित) · वन-लाइनर · नोट्स
({int mcq, int ol, int notes}) finderCounts(Manifest m, FinderSel sel) {
  final subs = finderSubjects(m, sel.sub);
  if (sel.mode == 'full') {
    final topics = subs.expand((s) => s.topics);
    return (
      mcq: countFor(sumCounts(subs.map((s) => s.qtc)), level: sel.lvl),
      ol: subs.fold(0, (a, s) => a + s.ol),
      notes: topics.where((t) => t.hasNotes).length,
    );
  }
  final topics = finderTopics(m, sel);
  return (
    mcq: countFor(sumCounts(topics.map((t) => t.qtc)), level: sel.lvl),
    ol: topics.fold(0, (a, t) => a + t.ol),
    notes: topics.where((t) => t.hasNotes).length,
  );
}
