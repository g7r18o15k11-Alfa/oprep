// प्रश्न के साथ के औज़ार (निदेशक, 27 दिसं 2026): ⭐ पसंदीदा, "इससे जुड़े तथ्य", "AI टीचर से समझें", टॉपिक का नोट।
import 'package:oprep_style/plain.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show DrillItem, FavoriteHook;

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/favorites.dart';
import '../core/mcq_resume.dart' show questionToJson;
import '../core/pro_access.dart';
import '../screens/ai_teacher.dart' show AiTeacherScreen, AitQuestion;
import '../screens/notes.dart' show NotesScreen;
import '../screens/test_runner.dart' show FactsList;
import 'common.dart';
import 'gfx/game.dart';

bool _outside(String kind) => kind.startsWith('master') || kind == 'ca_quiz';

/// एक पंक्ति में प्रश्न की पहचान
String questionHead(Question q, String lang) => q.text(q.showLang(lang)).replaceAll(RegExp(r'\s+'), ' ').trim();

/// [kind] = TestSpec.kind: मास्टर बैंक/करंट अफ़ेयर्स के प्रश्न पैक में id से नहीं मिलते, इसलिए पूरा प्रश्न साथ
Fav favOfQuestion(Question q, {required String exam, required String lang, String kind = 'topic'}) =>
    Fav(kind: FavKind.q, ref: q.id, exam: exam, subject: q.subject, topic: q.topic, head: questionHead(q, lang), body: _outside(kind) ? questionToJson(q) : null);

Fav favOfTopic(String exam, Topic t, String lang) => Fav(kind: FavKind.note, ref: '$exam/${t.id}', exam: exam, subject: t.chapter.subject.id, topic: t.id, head: t.name(lang));
Fav favOfOneLiner(OneLiner o, String exam, String lang) =>
    Fav(kind: FavKind.ol, ref: o.id, exam: exam, subject: o.subject, topic: o.topic, head: o.text(lang).replaceAll(RegExp(r'\s*★.*$'), ''), body: null);

/// बदलो; छोटा संदेश भी (सूची भरी हो तो साफ़ बात)। true = अब पसंदीदा
bool toggleFav(BuildContext context, Fav f) {
  final st = AppScope.read(context);
  final on = st.fav.toggle(f);
  HapticFeedback.selectionClick();
  toast(context, st.s.t(on == null ? 'fv_full' : (on ? 'fv_added' : 'fv_removed')));
  return on ?? false;
}

/// MCQ खेल (package) का ⭐
FavoriteHook favoriteHook(AppState st, {required String exam, required String kind}) => FavoriteHook(
      isFav: (item) => st.fav.has(FavKind.q, item.id),
      toggle: (item) {
        final q = item.body;
        if (q is! Question) return false;
        final c = navigatorKey.currentContext;
        final f = favOfQuestion(q, exam: exam, lang: st.lang, kind: kind);
        if (c != null && c.mounted) return toggleFav(c, f);
        return st.fav.toggle(f) ?? false;
      },
    );

/// खेल के रफ़ पन्ने की पहचान ("मेरी डायरी" में विषय, टॉपिक और प्रश्न के साथ)
Map<String, String> roughMetaFor(AppState st, DrillItem it, {required String exam}) {
  final q = it.body;
  final m = st.repo.manifestIfLoaded(exam);
  final t = q is Question && q.topic != null ? m?.topicById[q.topic] : null;
  final sub = q is Question ? q.subject : it.subject;
  final name = t?.chapter.subject.name(st.lang) ?? m?.subject(sub)?.name(st.lang);
  return {
    'kind': 'q',
    'exam': exam,
    if (sub.isNotEmpty) 'subject': sub,
    'subjectName': ?name,
    if (q is Question) 'topic': ?q.topic,
    'topicName': ?t?.name(st.lang),
    'qid': it.id,
    'about': _cut(q is Question ? questionHead(q, st.lang) : it.prompt, 160),
  };
}

String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;

/// ⭐ (भरा = पसंदीदा); छूने की जगह 44
class FavStar extends StatelessWidget {
  const FavStar(this.fav, {super.key, this.size = 22, this.onGold = false, this.onPage = false, this.width = 40, this.color});
  final double width;

  /// रंगीन पट्टी पर: दोनों हाल में यही रंग
  final Color? color;
  final Fav fav;
  final double size;

  /// सुनहरी पट्टी पर: गहरा चिह्न
  final bool onGold;

  /// सीधे पन्ने की पृष्ठभूमि पर (लाइट थीम में वह गहरी है)
  final bool onPage;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final on = st.fav.has(fav.kind, fav.ref);
    final label = st.s.t(on ? 'fv_del' : 'fv_add');
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        key: ValueKey('fav_${fav.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => toggleFav(context, fav),
        child: SizedBox(
          width: width,
          height: Plain.h(44),
          child: Icon(on ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: color ?? (onGold ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : null) ?? (on ? (onPage ? C.gold.pg : C.gold) : (onPage ? C.muted.pg : C.muted))),
        ),
      ),
    );
  }
}

/// व्याख्या के नीचे: जुड़े तथ्य (हों तो), "AI टीचर से समझें", टॉपिक का नोट। [chosen] = छात्र का चुना विकल्प (पाठ)
class QExtras extends StatelessWidget {
  const QExtras({super.key, required this.q, required this.exam, required this.lang, this.chosen, this.facts = true, this.options, this.answer});
  final Question q;
  final String exam, lang;
  final String? chosen;
  final bool facts;

  /// खेल में दिखा विकल्प-क्रम (null = प्रश्न का अपना)
  final List<String>? options;
  final int? answer;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final show = q.showLang(lang);
    final f = facts ? q.factsIn(show) : const <String>[];
    final t = q.topic == null ? null : st.repo.manifestIfLoaded(exam)?.topicById[q.topic];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (f.isNotEmpty) ...[const SizedBox(height: 8), FactsList(facts: f, reasoning: q.subject.contains('reason'))],
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: GameBtn(
            key: ValueKey('q_ai_${q.id}'),
            label: s.t('ax_ask'),
            icon: Icons.school_rounded,
            height: Plain.h(36),
            onTap: () => Navigator.push(
              context,
              page(AiTeacherScreen(question: AitQuestion.of(q, lang: show, options: options ?? q.options(show), answer: answer ?? q.answer, chosen: chosen))),
            ),
          ),
        ),
        if (t != null && t.hasNotes && ProAccess.topicOpen(t)) ...[
          const SizedBox(width: 8),
          Expanded(
            child: GameBtn(
              key: ValueKey('q_note_${q.id}'),
              label: s.t('ax_note'),
              icon: Icons.menu_book_rounded,
              kind: GameBtnKind.dark,
              color: G.notes,
              height: Plain.h(36),
              onTap: () => Navigator.push(context, page(NotesScreen(exam: exam, topic: t))),
            ),
          ),
        ],
      ]),
    ]);
  }
}
