// ⭐ "पसंदीदा" (निदेशक, 27 दिसं 2026): प्रश्न, वन-लाइनर और नोट्स एक जगह; विषय-वार और "सभी विषय"; इन्हीं प्रश्नों से अभ्यास।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/favorites.dart';
import '../core/pro_access.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/premium_gate.dart' show ensurePremium;
import '../widgets/q_tools.dart';
import '../widgets/rewards.dart' show EmptyState;
import 'game_practice.dart';
import 'notes.dart' show NotesScreen;
import 'oneliners.dart' show showFactsSheet;
import 'question_peek.dart';
import 'test_runner.dart' show TestSpec;

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  FavKind? kind;
  String? subject;
  bool _busy = false;

  String _subjectName(BuildContext context, String exam, String id) {
    final st = AppScope.read(context);
    return st.repo.manifestIfLoaded(exam)?.subject(id)?.name(st.lang) ?? st.repo.manifestIfLoaded(st.exam)?.subject(id)?.name(st.lang) ?? id;
  }

  Future<void> _open(Fav f) async {
    final st = AppScope.read(context);
    if (f.kind == FavKind.q) return openQuestionPeek(context, exam: f.exam, subject: f.subject, topic: f.topic, id: f.ref, body: f.body);
    Topic? t;
    try {
      t = (await st.repo.manifest(f.exam)).topicById[f.topic];
    } catch (_) {}
    if (!mounted) return;
    if (t == null) return toast(context, st.s.t('fv_gone'));
    final topic = t;
    if (!ProAccess.topicOpen(topic) && !await ensurePremium(context, what: topic.name)) return;
    if (!mounted) return;
    if (f.kind == FavKind.note) {
      await Navigator.push<void>(context, page(NotesScreen(exam: f.exam, topic: topic)));
      return;
    }
    OneLiner? o;
    try {
      o = (await st.repo.oneliners(f.exam, f.subject)).where((x) => x.id == f.ref).firstOrNull;
    } catch (_) {}
    if (!mounted) return;
    if (o == null) return toast(context, st.s.t('fv_gone'));
    await showFactsSheet(context,
        text: o.text(st.lang), facts: o.factsIn(st.lang), onNotes: topic.hasNotes ? () => Navigator.push(context, page(NotesScreen(exam: f.exam, topic: topic))) : null);
  }

  /// इन्हीं प्रश्नों से MCQ; बंद टॉपिक के प्रश्न ताले के बिना नहीं आते
  /// (सारे ही बंद हों तो प्रीमियम पन्ना)। एक प्रश्न या परीक्षा न खुले तो बाकी न रुकें
  Future<void> _practice(List<Fav> l) async {
    if (_busy) return;
    final st = AppScope.read(context);
    setState(() => _busy = true);
    final qs = <Question>[];
    Topic? locked;
    for (final f in l) {
      try {
        if (f.body != null) {
          qs.add(Question.fromJson(f.body!));
          continue;
        }
        final t = f.topic == null ? null : (await st.repo.manifest(f.exam)).topicById[f.topic];
        if (t != null && !ProAccess.topicOpen(t)) {
          locked ??= t;
          continue;
        }
        final q = await findQuestion(st.repo, exam: f.exam, subject: f.subject, topic: f.topic, id: f.ref);
        if (q != null) qs.add(q);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (qs.isEmpty && locked != null) {
      if (await ensurePremium(context, what: locked.name) && mounted) return _practice(l);
      return;
    }
    if (qs.isEmpty) return toast(context, st.s.t('fv_gone'));
    final exam = l.first.exam;
    await openGamePractice(context, TestSpec(kind: 'topic', exam: exam, title: st.s.t('fv_t'), pageTitle: st.s.t('fv_t'), questions: qs, count: qs.length));
  }

  Widget _chip(String key, String label, bool on, VoidCallback f) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Semantics(
            button: true,
            selected: on,
            label: label,
            excludeSemantics: true,
            child: OpGesture(
              key: ValueKey(key),
              behavior: HitTestBehavior.opaque,
              onTap: f,
              child: SizedBox(
                height: Plain.h(44),
                child: Center(
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: ShapeDecoration(
                      shape: SlantBorder(slant: 6, side: BorderSide(color: on ? G.gold2 : G.line, width: 1.2)),
                      gradient: on ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad) : null,
                      color: on ? null : const Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA),
                    ),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: ts(13.5, w: FontWeight.w800, c: on ? G.onGold : C.text, h: 1.1))),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final all = st.fav.list();
    final subs = <String, String>{};
    for (final f in all) {
      subs.putIfAbsent(f.subject, () => _subjectName(context, f.exam, f.subject));
    }
    if (subject != null && !subs.containsKey(subject)) subject = null;
    final l = st.fav.list(kind: kind, subject: subject);
    final qs = [for (final f in l) if (f.kind == FavKind.q) f];
    final icon = {FavKind.q: Icons.task_alt_rounded, FavKind.ol: Icons.bolt_rounded, FavKind.note: Icons.menu_book_rounded};
    final color = {FavKind.q: G.mcq, FavKind.ol: G.oneLiner, FavKind.note: G.notes};
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('fv_t')),
      body: SafeArea(
        top: false,
        child: all.isEmpty
            ? ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 16), children: [EmptyState(illo: 'empty', text: s.t('fv_empty'))])
            : Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: Row(children: [
                    _chip('fv_k_all', s.t('fv_all'), kind == null, () => setState(() => kind = null)),
                    _chip('fv_k_q', s.t('fv_q'), kind == FavKind.q, () => setState(() => kind = FavKind.q)),
                    _chip('fv_k_ol', s.t('fv_ol'), kind == FavKind.ol, () => setState(() => kind = FavKind.ol)),
                    _chip('fv_k_note', s.t('fv_note'), kind == FavKind.note, () => setState(() => kind = FavKind.note)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                  child: DropdownButtonFormField<String?>(elevation: Plain.on ? 0 : 8, 
                    key: const ValueKey('fv_subject'),
                    initialValue: subject,
                    isExpanded: true,
                    isDense: true,
                    decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8), border: OutlineInputBorder()),
                    items: [
                      DropdownMenuItem(value: null, child: Text('${s.t('fv_subj_all')} (${all.length})', style: ts(14.5, w: FontWeight.w700))),
                      for (final e in subs.entries)
                        DropdownMenuItem(value: e.key, child: Text('${e.value} (${all.where((f) => f.subject == e.key).length})', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w700))),
                    ],
                    onChanged: (v) => setState(() => subject = v),
                  ),
                ),
                Expanded(
                  child: l.isEmpty
                      ? Center(child: Text(s.t('dy_none'), style: small))
                      : ListView.builder(
                          key: const ValueKey('fv_list'),
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                          itemCount: l.length,
                          itemBuilder: (context, i) {
                            final f = l[i];
                            final c = color[f.kind]!;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Material(
                                color: const Duo(0xFF0F1426, 0xFFFFFDF6, 0xFFFFFFFF),
                                shape: ChamferShape(cut: 8, side: BorderSide(color: c.withValues(alpha: .6))),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  key: ValueKey('fv_row_${f.key}'),
                                  onTap: () => _open(f),
                                  child: Row(children: [
                                    Padding(padding: const EdgeInsets.only(left: 10, right: 8), child: Icon(icon[f.kind], size: 20, color: G.readable(c))),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 7),
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(f.head, maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w700, h: 1.3)),
                                          Text(
                                            [subs[f.subject]!, st.examName(f.exam)].join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ts(12, c: G.muted, h: 1.3),
                                          ),
                                        ]),
                                      ),
                                    ),
                                    FavStar(f),
                                  ]),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                if (qs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: GameBtn(key: const ValueKey('fv_practice'), label: s.f('fv_practice', {'n': qs.length}), icon: Icons.play_circle_fill_rounded, onTap: _busy ? null : () => _practice(qs)),
                  ),
              ]),
      ),
    );
  }
}
