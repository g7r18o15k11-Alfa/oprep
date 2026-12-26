// "एक टॉपिक, तीन तरीक़े" (REPORT §5) — पढ़ाई टैब और स्टडी रूम का साझा चुनाव-तर्क (बिना UI)।
// विषय ▾ → भाग ▾ → टॉपिक ▾ → (नोट्स | वन-लाइनर | MCQ)।
//  • भाग के नाम manifest के अध्याय-नाम हैं; 1 ही भाग हो तो भाग ▾ छिपा; भाग न हों (NTPC/SSC GD) तो चुनाव विषय पर रुके
//    और सिर्फ़ MCQ (पूरा विषय) खुले।
//  • "पूरा भाग / पूरा विषय" = किसी टॉपिक से न जुड़े प्रश्न भी (सिपाही के 40%) — MCQ/वन-लाइनर के लिए; बॉस चैलेंज यहीं।
//  • 🎯 सिर्फ़ ज़रूरी: rec_basis=topic → ज़रूरी टॉपिक "N बार" के क्रम में + भाग ▾ में "सभी भाग";
//    rec_basis=chapter → ज़रूरी भाग 🔥 के साथ ऊपर; rec_basis=none → switch ही नहीं।
import '../content/models.dart';
import 'progress.dart';

/// भाग ▾ का ख़ास मान: "सभी भाग" (सिर्फ़ ज़रूरी + rec_basis=topic)
const allParts = '*';

/// टॉपिक ▾ का ख़ास मान: पूरा भाग (या भाग न हों तो पूरा विषय)
const wholePart = '*';

enum PickScope { topic, chapter, subject }

/// एक चुनाव का पूरा रूप (manifest से मिलाकर)
class StudyPick {
  const StudyPick({required this.subject, this.chapter, this.topic, required this.scope, required this.tab, this.lvl, this.recOnly = false, this.allPartsView = false});
  final Subject subject;

  /// null = भाग नहीं (विषय में अध्याय नहीं) या "सभी भाग"
  final Chapter? chapter;
  final Topic? topic;
  final PickScope scope;

  /// 0 नोट्स · 1 वन-लाइनर · 2 MCQ
  final int tab;
  final int? lvl;
  final bool recOnly;

  /// भाग ▾ = "सभी भाग" (ज़रूरी टॉपिक, सब भागों से)
  final bool allPartsView;

  bool get noChapters => subject.chapters.isEmpty;
  bool get hidePart => subject.chapters.length <= 1;
}

/// विषय के भाग (क्रम): ज़रूरी-मोड + rec_basis=chapter में ज़रूरी भाग ऊपर
List<Chapter> chaptersFor(Subject s, {bool recOnly = false}) {
  if (!recOnly || s.recBasis != 'chapter') return s.chapters;
  final rec = s.chapters.where((c) => c.rec != null).toList()..sort((a, b) => a.rec!.compareTo(b.rec!));
  return [...rec, ...s.chapters.where((c) => c.rec == null)];
}

/// टॉपिक ▾ की सूची
List<Topic> topicsFor(Subject s, Chapter? c, {bool recOnly = false}) {
  if (recOnly && s.recBasis == 'topic') {
    final all = (c == null ? s.topics : c.topics).where((t) => t.rec != null).toList()..sort((a, b) => a.rec!.compareTo(b.rec!));
    return all;
  }
  return c?.topics ?? (s.chapters.isEmpty ? const [] : s.topics.toList());
}

/// 🎯 switch दिखे? (rec_basis=none पर नहीं)
bool recAvailable(Subject s) => s.recBasis == 'topic' || s.recBasis == 'chapter';

/// सहेजे चुनाव (FinderSel का JSON) को manifest से मिलाकर पूरा, सुरक्षित रूप — टूटे id चुपचाप पहले विकल्प पर
StudyPick resolvePick(Manifest m, {String? sub, String? chapter, String? topic, String kind = 'notes', int? lvl, bool recOnly = false}) {
  final subject = (sub == null ? null : m.subject(sub)) ?? m.subjects.first;
  final rec = recOnly && recAvailable(subject);
  final tabFor = {'notes': 0, 'ol': 1, 'mcq': 2}[kind] ?? 0;
  if (subject.chapters.isEmpty) {
    return StudyPick(subject: subject, scope: PickScope.subject, tab: 2, lvl: lvl, recOnly: false);
  }
  final allView = rec && subject.recBasis == 'topic' && chapter == allParts;
  Chapter? ch;
  if (!allView) {
    ch = (chapter == null ? null : m.chapterById[chapter]);
    if (ch == null || ch.subject != subject) ch = chaptersFor(subject, recOnly: rec).first;
  }
  final list = topicsFor(subject, ch, recOnly: rec);
  Topic? t;
  var scope = PickScope.topic;
  if (topic == wholePart && ch != null) {
    scope = PickScope.chapter;
  } else {
    t = topic == null ? null : m.topicById[topic];
    if (t == null || !list.contains(t)) t = list.isEmpty ? null : list.first;
    if (t == null) scope = ch != null ? PickScope.chapter : PickScope.subject;
  }
  final p = StudyPick(subject: subject, chapter: ch, topic: t, scope: scope, tab: tabFor, lvl: lvl, recOnly: rec, allPartsView: allView);
  // चुना टैब बंद हो तो पहला खुला टैब (v0.3.2: पूरे भाग वाला विकल्प हो तो वह टैब भी खुला)
  final open = {...enabledTabs(p), ...fallbackTabs(p).keys};
  final tab = open.contains(tabFor) ? tabFor : (open.isEmpty ? tabFor : open.first);
  return StudyPick(subject: subject, chapter: ch, topic: t, scope: scope, tab: tab, lvl: lvl, recOnly: rec, allPartsView: allView);
}

/// किस टैब में सामग्री है (0 नोट्स, 1 वन-लाइनर, 2 MCQ)
Set<int> enabledTabs(StudyPick p) {
  switch (p.scope) {
    case PickScope.topic:
      final t = p.topic!;
      return {if (t.hasNotes) 0, if (t.ol > 0) 1, if (t.q > 0) 2};
    case PickScope.chapter:
      final c = p.chapter!;
      final ol = c.topics.fold<int>(0, (a, t) => a + t.ol);
      return {if (ol > 0) 1, if (c.q > 0) 2};
    case PickScope.subject:
      return {if (p.subject.ol > 0 && p.subject.chapters.isNotEmpty) 1, if (p.subject.q > 0) 2};
  }
}

/// v0.3.2 (निदेशक): टॉपिक में अपनी सामग्री न हो तो ख़ाली टैब नहीं — पूरे भाग की सामग्री का रास्ता।
/// 0 नोट्स → उसी भाग का सबसे पास का टॉपिक जिसके नोट्स हैं; 2 MCQ → पूरे भाग के प्रश्न (≥ [minFallbackQ])।
/// खंड K (निदेशक, 20 दिसं: "कोई बटन ख़ाली/धुँधला न रहे"): भाग में भी न हों तो पूरे विषय के प्रश्न; वन-लाइनर भी
/// टॉपिक → भाग → विषय; "पूरा भाग / पूरा विषय" चुना हो तो नोट्स = उसके पहले नोट्स वाले टॉपिक के।
/// कुछ गढ़ा नहीं जाता — सिर्फ़ मौजूदा सामग्री की तरफ़ इशारा।
const minFallbackQ = 10;

class TabFallback {
  const TabFallback.notes(Topic this.nearTopic)
      : chapterQ = 0,
        olCount = 0,
        wider = null;

  /// MCQ: [wider] = खोलने वाला बड़ा चुनाव (भाग या विषय); [chapterQ] = उसके प्रश्न (नाम पुराना, अर्थ "बड़े चुनाव के प्रश्न")
  const TabFallback.mcq(this.chapterQ, {this.wider})
      : nearTopic = null,
        olCount = 0;

  /// वन-लाइनर: भाग या विषय के
  const TabFallback.ol(StudyPick this.wider, this.olCount)
      : nearTopic = null,
        chapterQ = 0;
  final Topic? nearTopic;
  final int chapterQ, olCount;
  final StudyPick? wider;
}

StudyPick _widerPick(StudyPick p, PickScope scope, int tab) => scope == PickScope.chapter
    ? StudyPick(subject: p.subject, chapter: p.chapter ?? p.topic?.chapter, scope: PickScope.chapter, tab: tab, lvl: p.lvl)
    : StudyPick(subject: p.subject, scope: PickScope.subject, tab: tab, lvl: p.lvl);

Map<int, TabFallback> fallbackTabs(StudyPick p) {
  final out = <int, TabFallback>{};
  final s = p.subject;
  final open = enabledTabs(p);
  Topic? firstWithNotes(Iterable<Topic> ts) {
    for (final t in ts) {
      if (t.hasNotes) return t;
    }
    return null;
  }

  switch (p.scope) {
    case PickScope.topic:
      final t = p.topic!;
      final ch = t.chapter;
      if (!t.hasNotes) {
        final i = ch.topics.indexOf(t);
        Topic? best;
        var d = 1 << 30;
        for (var k = 0; k < ch.topics.length; k++) {
          final x = ch.topics[k];
          if (x == t || !x.hasNotes) continue;
          if ((k - i).abs() < d) {
            d = (k - i).abs();
            best = x;
          }
        }
        if (best != null) out[0] = TabFallback.notes(best);
      }
      if (t.ol == 0) {
        final chOl = ch.topics.fold<int>(0, (a, x) => a + x.ol);
        if (chOl > 0) {
          out[1] = TabFallback.ol(_widerPick(p, PickScope.chapter, 1), chOl);
        } else if (s.ol > 0) {
          out[1] = TabFallback.ol(_widerPick(p, PickScope.subject, 1), s.ol);
        }
      }
      if (t.q == 0) {
        if (ch.q >= minFallbackQ) {
          out[2] = TabFallback.mcq(ch.q, wider: _widerPick(p, PickScope.chapter, 2));
        } else if (s.q > 0) {
          out[2] = TabFallback.mcq(s.q, wider: _widerPick(p, PickScope.subject, 2));
        }
      }
    case PickScope.chapter:
      final near = firstWithNotes(p.chapter!.topics);
      if (near != null) out[0] = TabFallback.notes(near);
      if (!open.contains(1) && s.ol > 0) out[1] = TabFallback.ol(_widerPick(p, PickScope.subject, 1), s.ol);
      if (!open.contains(2) && s.q > 0) out[2] = TabFallback.mcq(s.q, wider: _widerPick(p, PickScope.subject, 2));
    case PickScope.subject:
      final near = firstWithNotes(s.topics);
      if (near != null) out[0] = TabFallback.notes(near);
      if (!open.contains(1) && s.ol > 0) out[1] = TabFallback.ol(_widerPick(p, PickScope.subject, 1), s.ol);
  }
  return out;
}

/// बंद टैब का सादा कारण (l10n key)
String disabledReasonKey(StudyPick p, int tab) {
  if (p.scope != PickScope.topic && tab == 0) return 'pk_no_notes_part';
  return const ['pk_no_notes', 'pk_no_ol', 'pk_no_mcq'][tab];
}

/// "पढ़ो → याद करो → परखो" — नोट्स पढ़े · सारे वन-लाइनर देखे · टॉपिक-क्विज़ 80%+
List<bool> pathDone(Progress pr, String exam, Topic t) => pr.starSteps(exam, t);

/// टॉपिक-सूची के निशान: ✓ पढ़ लिया · 🔴 ग़लतियाँ बाकी · 🔥 पिछले पेपरों में N बार
class TopicMarks {
  const TopicMarks({required this.read, required this.mistakes, required this.pyq});
  final bool read;
  final int mistakes, pyq;
}

TopicMarks marksFor(Progress pr, String exam, Topic t, {Iterable<Mistake>? open}) => TopicMarks(
      read: pr.noteRead(exam, t.id),
      mistakes: (open ?? pr.openMistakes(exam)).where((m) => m.topic == t.id).length,
      pyq: t.pyq,
    );

/// उसी भाग का अगला टॉपिक (null = भाग का आख़िरी — तब बॉस चैलेंज का सुझाव)
Topic? nextTopicInChapter(Topic t) {
  final list = t.chapter.topics;
  final i = list.indexOf(t);
  return i >= 0 && i + 1 < list.length ? list[i + 1] : null;
}

/// विषय का अगला भाग (भाग पूरा होने के बाद)
Chapter? nextChapter(Chapter c) {
  final list = c.subject.chapters;
  final i = list.indexOf(c);
  return i >= 0 && i + 1 < list.length ? list[i + 1] : null;
}

/// भाग में पढ़े टॉपिक (नोट्स) — "प्राचीन भारत 2/7"
(int done, int total) chapterNotesProgress(Progress pr, String exam, Chapter c) {
  final withNotes = c.topics.where((t) => t.hasNotes).toList();
  return (withNotes.where((t) => pr.noteRead(exam, t.id)).length, withNotes.length);
}

/// "पूरा पढ़ा" (REPORT §6.2): अंत-चिह्न दिखा (95%+) और असली पढ़ने का समय ≥ अनुमानित समय का 40%
/// (अनुमान = शब्द ÷ 120 प्रति मिनट), फिर भी कम-से-कम 60 सेकंड, ज़्यादा-से-ज़्यादा 6 मिनट।
int notesMinSeconds(int words) => (0.4 * words / 120 * 60).round().clamp(60, 360);

bool notesComplete({required double scrolled, required int activeSeconds, required int words}) =>
    scrolled >= .95 && activeSeconds >= notesMinSeconds(words);

/// नोट्स के शब्द (markdown चिह्न हटाकर) — "लगभग N मिनट" और पूरा-पढ़ा नियम के लिए
int wordCount(String md) => RegExp(r'[^\s|#*\-_>`]+').allMatches(md).length;

/// पढ़ने का अनुमानित समय (मिनट, कम-से-कम 1)
int readMinutes(int words) => (words / 120).ceil().clamp(1, 99);
