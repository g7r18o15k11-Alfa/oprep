// "एक टॉपिक, तीन तरीक़े" — साझा UI (पढ़ाई टैब + स्टडी रूम + पढ़ते समय की टिकी पट्टी)। REPORT §5, §12.5।
// क्रम हमेशा: dropdown (1-2-3) → टैब → chip → मुख्य बटन। माता-पिता और बच्चा कभी एक-से नहीं दिखते।
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../engine/qfilter.dart';
import '../engine/study_pick.dart';
import '../content/feeds.dart';
import '../screens/current_affairs.dart';
import '../screens/launchers.dart';
import '../screens/notes.dart';
import '../screens/oneliners.dart';
import '../screens/qfilter_sheet.dart';
import '../screens/study_finder.dart' show FinderSel;
import '../screens/shell.dart' show HomeShell, HomeShellState;
import '../screens/test_runner.dart';
import 'common.dart';
import 'count_stepper.dart' show startCount;

/// पढ़ाई टैब का हिस्सा (v0.3.7, निदेशक): एक ही डिब्बा — क़दम 1 (विषय ▾ · भाग ▾ · टॉपिक ▾) और उसी के अंदर
/// तीन बटन: नोट्स · वन-लाइनर · MCQ। अलग टॉपिक-कार्ड ("पढ़ो → याद करो → परखो", स्तर-चुनाव) नहीं;
/// कठिनाई और प्रश्नों की गिनती MCQ दबाने के बाद की शीट में।
class StudyFinder extends StatelessWidget {
  const StudyFinder({super.key, required this.exam, required this.m});
  final String exam;
  final Manifest m;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    void set(FinderSel v) => st.setStudyFinder(exam, v.toJson());
    // v0.3.2: "करंट अफ़ेयर्स" भी एक विषय — भाग = साप्ताहिक अंक, टॉपिक = ख़बरों का विषय
    if (sel.isCa) {
      return SectionBox(
        key: const ValueKey('study_step1'),
        title: s.t('pk_heading'),
        icon: Icons.explore_rounded,
        tone: C.notes,
        child: CaFinder(key: const ValueKey('finder_picker'), m: m, sel: sel, onChanged: set),
      );
    }
    final pick = sel.resolve(m);
    return SectionBox(
      key: const ValueKey('study_step1'),
      title: s.t('pk_heading'),
      icon: Icons.explore_rounded,
      tone: C.notes,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StudyPicker(key: const ValueKey('finder_picker'), exam: exam, m: m, sel: sel, pick: pick, onChanged: set),
        const SizedBox(height: 14),
        StudyActions(
          key: const ValueKey('study_actions'),
          exam: exam,
          pick: pick,
          onOpened: (i) => set(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i])),
        ),
      ]),
    );
  }
}

/// v0.3.7: छोटी सुनहरी उप-हेडिंग (डिब्बे के अंदर)
class SubStrip extends StatelessWidget {
  const SubStrip(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.centerLeft, child: GoldStrip(text, icon: icon, size: 14.5));
}

/// v0.3.7 (निदेशक): तीन सीधे बटन — नोट्स पढ़ें · वन-लाइनर याद करें · MCQ से परखें।
/// अगला क़दम (जो अभी बाकी है) भरा और चमकता; बाकी दो रंगीन किनारे वाले। सामग्री न हो = धुँधला + कारण।
class StudyActions extends StatelessWidget {
  const StudyActions({super.key, required this.exam, required this.pick, this.onOpened, this.heading = true});
  final String exam;
  final StudyPick pick;

  /// बटन दबा (चुना तरीक़ा याद रखने के लिए)
  final ValueChanged<int>? onOpened;
  final bool heading;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final open = enabledTabs(pick);
    final fb = fallbackTabs(pick);
    bool ok(int i) => open.contains(i) || fb.containsKey(i);
    final t = pick.topic;
    final done = t == null ? const [false, false, false] : pathDone(st.progress, exam, t);
    var main = -1;
    for (var i = 0; i < 3; i++) {
      if (ok(i) && !done[i]) {
        main = i;
        break;
      }
    }
    if (main < 0) main = [0, 1, 2].firstWhere(ok, orElse: () => -1);
    final ol = studyOlCount(pick);
    final q = open.contains(2) ? studyQCount(pick) : (fb[2]?.chapterQ ?? 0);
    final subs = [
      s.t(open.contains(0) || fb.containsKey(0) ? 'pk_tab_notes_s' : (pick.scope == PickScope.topic ? 'pk_no_notes' : 'pk_no_notes_part')),
      ol > 0 ? s.f('t7_n_ol', {'n': ol}) : s.t('pk_no_ol'),
      q > 0 ? s.f('t7_n_q', {'n': q}) : s.t('pk_no_mcq'),
    ];
    final labels = [s.t('t7_go_notes'), s.t('t7_go_ol'), s.t('t7_go_mcq')];
    final mistakes = t == null ? 0 : st.progress.openMistakes(exam).where((m) => m.topic == t.id).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (heading) ...[SubStrip(s.t('t7_how_study'), icon: Icons.touch_app_rounded), const SizedBox(height: 10)],
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: ValueListenableBuilder<Object?>(
                valueListenable: launching,
                builder: (context, busy, _) => _ActionTile(
                  key: ValueKey('study_go_${const ['notes', 'ol', 'mcq'][i]}'),
                  icon: done[i] ? Icons.check_circle_rounded : TopicTabs.icons[i],
                  color: TopicTabs.colors[i],
                  label: labels[i],
                  sub: subs[i],
                  main: i == main,
                  enabled: ok(i),
                  busy: i == 2 && busy == 'study_mcq',
                  onTap: () => ok(i) ? _go(context, i, fb) : toast(context, s.t(disabledReasonKey(pick, i))),
                ),
              ),
            ),
          ],
        ]),
      ),
      // v0.3.8: MCQ की बाकी चीज़ें छोटी पंक्तियों में (एक ही खिड़की वाले नियम के साथ — कुछ हटाया नहीं)
      if (open.contains(2) && (pick.scope == PickScope.chapter || mistakes > 0 || !heading))
        const SizedBox(height: 2),
      if (open.contains(2))
        Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
          if (mistakes > 0)
            LinkBtn(s.f('tk_fix_t', {'n': mistakes}), key: const ValueKey('study_retry'), color: C.hard, icon: Icons.history_rounded, chevron: false,
                onPressed: () => startTest(context, () => Launch.weak(st, exam, t!.id))),
          if (pick.scope == PickScope.chapter)
            LinkBtn(s.t('pk_boss'), key: const ValueKey('study_boss'), color: C.mock, icon: Icons.local_fire_department_rounded, chevron: false,
                onPressed: () => startTest(context, () => Launch.boss(st, exam, pick.chapter!))),
          if (heading)
            LinkBtn(s.t('pk_more_opts'), key: const ValueKey('study_more_opts'), color: C.mcq, icon: Icons.tune_rounded, chevron: false,
                onPressed: () => _moreOptions(context, exam, pick)),
        ]),
    ]);
  }

  void _go(BuildContext context, int i, Map<int, TabFallback> fb) {
    final st = AppScope.read(context);
    onOpened?.call(i);
    final open = enabledTabs(pick);
    if (open.contains(i)) {
      if (i == 2) {
        showMcqStartSheet(context, exam, pick);
      } else {
        openPick(context, exam, pick, i);
      }
      return;
    }
    // v0.3.2: टॉपिक की अपनी सामग्री नहीं — पास वाले टॉपिक के नोट्स / पूरे भाग के प्रश्न (कुछ गढ़ा नहीं)
    final f = fb[i];
    if (f == null) return;
    if (f.nearTopic != null) {
      toast(context, st.s.f('pk_fb_notes_s', {'t': f.nearTopic!.name(st.lang)}));
      Navigator.push(context, page(NotesScreen(exam: exam, topic: f.nearTopic!)));
    } else if (i == 2) {
      final ch = pick.topic!.chapter;
      showMcqStartSheet(context, exam, StudyPick(subject: pick.subject, chapter: ch, scope: PickScope.chapter, tab: 2, lvl: pick.lvl));
    }
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({super.key, required this.icon, required this.color, required this.label, required this.sub, required this.main, required this.enabled, required this.onTap, this.busy = false});
  final IconData icon;
  final Color color;
  final String label, sub;
  final bool main, enabled;

  /// v0.3.8: खेल तैयार हो रहा है — आइकन की जगह घूमता चिह्न
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    final r = BorderRadius.circular(16);
    final fg = main ? C.bg : C.text;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$label. $sub',
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: Material(
          color: main ? color : Color.alphaBlend(color.withValues(alpha: .16), C.boxFill),
          shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: main ? Color.lerp(color, Colors.white, .35)! : Bx.edge(color), width: main ? 2 : 1.4)),
          shadowColor: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              boxShadow: main && !lite ? [BoxShadow(color: color.withValues(alpha: .40), blurRadius: 14, spreadRadius: -4)] : null,
            ),
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 104),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: main ? C.bg.withValues(alpha: .18) : color.withValues(alpha: .18)),
                      child: busy
                          ? Padding(padding: const EdgeInsets.all(9), child: CircularProgressIndicator(key: const ValueKey('study_busy'), strokeWidth: 2.4, color: main ? C.bg : color))
                          : Icon(icon, size: 21, color: main ? C.bg : color),
                    ),
                    const SizedBox(height: 6),
                    Text(label, textAlign: TextAlign.center, maxLines: 2, style: ts(14.5, w: FontWeight.w800, c: fg, h: 1.18)),
                    const SizedBox(height: 3),
                    Text(sub, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w700, c: main ? C.bg : C.muted, h: 1.2)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 1. विषय ▾  2. भाग ▾  /  3. टॉपिक ▾  — भाग 1 ही हो तो छिपा; भाग न हों तो सिर्फ़ विषय
class StudyPicker extends StatelessWidget {
  const StudyPicker({super.key, required this.exam, required this.m, required this.sel, required this.pick, required this.onChanged});
  final String exam;
  final Manifest m;
  final FinderSel sel;
  final StudyPick pick;
  final ValueChanged<FinderSel> onChanged;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.lang;
    var n = 0;
    String lbl(String key) => '${++n}. ${s.t(key)}';
    final subject = DropField(
      key: const ValueKey('finder_subject'),
      label: lbl('pk_subject_l'),
      value: pick.subject.name(lang),
      onTap: () => _pickSubject(context),
    );
    final showPart = !pick.noChapters && !pick.hidePart;
    final part = showPart
        ? DropField(
            key: const ValueKey('finder_part'),
            label: lbl('pk_part_l'),
            value: pick.allPartsView ? s.t('pk_all_parts') : pick.chapter!.name(lang),
            onTap: () => _pickPart(context),
          )
        : null;
    final topic = pick.noChapters
        ? null
        : DropField(
            key: const ValueKey('finder_topic'),
            label: lbl(showPart ? 'pk_topic_l' : 'pk_topic_l2'),
            value: pick.scope == PickScope.topic ? pick.topic!.name(lang) : s.t(pick.noChapters ? 'pk_whole_subject' : 'pk_whole_part'),
            onTap: () => showTopicSheet(context, exam: exam, m: m, sel: sel, pick: pick, onPick: onChanged),
          );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (part != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 4, child: subject),
          const SizedBox(width: 10),
          Expanded(flex: 5, child: part),
        ])
      else
        subject,
      if (topic != null) ...[const SizedBox(height: 8), topic],
      if (pick.noChapters) ...[const SizedBox(height: 6), Text(s.t('pk_no_topics'), style: small)],
    ]);
  }

  void _pickSubject(BuildContext context) => pickStudySubject(context, m: m, sel: sel, current: pick.subject.id, onChanged: onChanged);

  void _pickPart(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    final sub = pick.subject;
    final rec = pick.recOnly;
    _sheet(context, s.t('pk_part_l'), (c) => [
          if (rec && sub.recBasis == 'topic')
            _SheetRow(
              title: s.t('pk_all_parts'),
              icon: Icons.track_changes_rounded,
              selected: pick.allPartsView,
              onTap: () {
                Navigator.pop(c);
                onChanged(sel.copyWith(chapter: allParts, clearTopic: true));
              },
            ),
          for (final (i, ch) in chaptersFor(sub, recOnly: rec).indexed)
            _SheetRow(
              n: i + 1,
              title: ch.name(st.lang),
              meta: [
                s.f('pk_n_topics', {'n': ch.topics.length}),
                if (chapterNotesProgress(st.progress, exam, ch).$2 > 0)
                  s.f('pk_read_of', {'a': chapterNotesProgress(st.progress, exam, ch).$1, 'b': chapterNotesProgress(st.progress, exam, ch).$2}),
              ].join(' · '),
              hot: rec && ch.rec != null,
              selected: !pick.allPartsView && ch == pick.chapter,
              onTap: () {
                Navigator.pop(c);
                onChanged(sel.copyWith(chapter: ch.id, clearTopic: true));
              },
            ),
        ]);
  }
}

/// "विषय चुनें" शीट — सबसे ऊपर "करंट अफ़ेयर्स" (नया अंक हो तो "नया अंक"), फिर पैक के विषय
void pickStudySubject(BuildContext context, {required Manifest m, required FinderSel sel, required String current, required ValueChanged<FinderSel> onChanged}) {
  final st = AppScope.read(context);
  final s = st.s;
  final b = st.feeds.ca;
  _sheet(context, s.t('pk_subject_l'), (c) => [
        if (b != null)
          _SheetRow(
            key: const ValueKey('subj_row_ca'),
            title: s.t('ca_title'),
            icon: Icons.newspaper_rounded,
            meta: s.f('ca_subject_meta', {'a': b.issue.label, 'n': b.cards.length}),
            badge: caIssueIsNew(st, b) ? s.t('ca_new_issue') : null,
            selected: current == caSubjectId,
            onTap: () {
              Navigator.pop(c);
              onChanged(sel.copyWith(sub: caSubjectId, clearChapter: true, clearTopic: true));
            },
          ),
        for (final x in m.subjects)
          _SheetRow(
            key: ValueKey('subj_row_${x.id}'),
            title: x.name(st.lang),
            meta: [
              if (x.chapters.isNotEmpty) s.f('pk_n_topics', {'n': x.topics.length}),
              if (x.q > 0) s.f('n_q', {'n': x.q}),
            ].join(' · '),
            selected: x.id == current,
            onTap: () {
              Navigator.pop(c);
              onChanged(sel.copyWith(sub: x.id, clearChapter: true, clearTopic: true));
            },
          ),
      ]);
}

/// टॉपिक ▾ की शीट: 🎯 सिर्फ़ ज़रूरी · क्रम-संख्या वाली पंक्तियाँ (✓ / 🔴 / 🔥) · "पूरा भाग" · पहचान-सूची
Future<void> showTopicSheet(BuildContext context,
    {required String exam, required Manifest m, required FinderSel sel, required StudyPick pick, required ValueChanged<FinderSel> onPick}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121722),
    builder: (c) => _TopicSheet(exam: exam, m: m, sel: sel, pick: pick, onPick: (v) {
      Navigator.pop(c);
      onPick(v);
    }),
  );
}

class _TopicSheet extends StatefulWidget {
  const _TopicSheet({required this.exam, required this.m, required this.sel, required this.pick, required this.onPick});
  final String exam;
  final Manifest m;
  final FinderSel sel;
  final StudyPick pick;
  final ValueChanged<FinderSel> onPick;
  @override
  State<_TopicSheet> createState() => _TopicSheetState();
}

class _TopicSheetState extends State<_TopicSheet> {
  late FinderSel sel = widget.sel;
  String q = '';

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pick = sel.resolve(widget.m);
    final sub = pick.subject;
    final topics = topicsFor(sub, pick.chapter, recOnly: pick.recOnly);
    final open = st.progress.openMistakes(widget.exam);
    final shown = q.isEmpty ? topics : topics.where((t) => t.name(st.lang).toLowerCase().contains(q.toLowerCase())).toList();
    final title = pick.allPartsView ? s.t('pk_all_parts') : (pick.chapter?.name(st.lang) ?? sub.name(st.lang));
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text(s.f('pk_pick_topic_t', {'p': title}), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(18, w: FontWeight.w800, c: C.gold)),
        ),
        if (recAvailable(sub))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Container(
              decoration: BoxDecoration(color: C.tint(C.physical, .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.physical.withValues(alpha: .5))),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SwitchRow(
                key: const ValueKey('rec_switch'),
                icon: Icons.track_changes_rounded,
                color: C.physical,
                title: s.t('pk_rec_only'),
                sub: s.t(sub.recBasis == 'chapter' ? 'pk_rec_only_ch' : 'pk_rec_only_s'),
                value: pick.recOnly,
                onChanged: (v) => setState(() => sel = sel.copyWith(mode: v ? 'rec' : 'full', clearTopic: true, clearChapter: !v && sel.chapter == allParts)),
              ),
            ),
          ),
        if (topics.length > 14)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              decoration: InputDecoration(hintText: s.t('pk_search'), prefixIcon: const Icon(Icons.search_rounded, color: C.muted)),
              onChanged: (v) => setState(() => q = v.trim()),
            ),
          ),
        Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 4, 8, 8), children: [
            for (final t in shown)
              _TopicRow(
                n: (pick.chapter?.topics ?? topics).indexOf(t) + 1,
                t: t,
                marks: marksFor(st.progress, widget.exam, t, open: open),
                selected: pick.scope == PickScope.topic && pick.topic == t,
                showPart: pick.allPartsView,
                onTap: () => widget.onPick(sel.copyWith(sub: sub.id, chapter: pick.allPartsView ? allParts : pick.chapter?.id, topic: t.id)),
              ),
            if (topics.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(s.t('pk_rec_none'), style: small)),
            if (pick.chapter != null)
              _SheetRow(
                key: const ValueKey('whole_part_row'),
                icon: Icons.layers_rounded,
                title: s.t('pk_whole_part'),
                meta: s.t('pk_whole_part_s'),
                selected: pick.scope == PickScope.chapter,
                onTap: () => widget.onPick(sel.copyWith(sub: sub.id, chapter: pick.chapter!.id, topic: wholePart)),
              ),
          ]),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(spacing: 14, runSpacing: 4, children: [
              _legend(const Icon(Icons.check_circle_rounded, size: 14, color: C.easy), s.t('pk_lg_read')),
              _legend(const StatusDot(C.hard, size: 8), s.t('pk_lg_mistakes')),
              _legend(const Icon(Icons.local_fire_department_rounded, size: 14, color: C.physical), s.t('pk_lg_pyq')),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _legend(Widget icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 4), Text(text, style: ts(12, c: C.muted))]);
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.n, required this.t, required this.marks, required this.selected, required this.onTap, this.showPart = false});
  final int n;
  final Topic t;
  final TopicMarks marks;
  final bool selected, showPart;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? C.tint(C.gold, .14) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                SizedBox(width: 26, child: Text('$n', textAlign: TextAlign.center, style: numStyle(13, color: selected ? C.gold : C.muted))),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(t.name(st.lang), style: ts(15.5, w: FontWeight.w700, c: selected ? C.gold : C.text, h: 1.25))),
                      if (marks.mistakes > 0) const Padding(padding: EdgeInsets.only(left: 6), child: StatusDot(C.hard, size: 8)),
                    ]),
                    if (marks.pyq > 0 || showPart)
                      Text.rich(
                        TextSpan(children: [
                          if (marks.pyq > 0) ...[
                            const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.local_fire_department_rounded, size: 13, color: C.physical)),
                            TextSpan(text: ' ${s.f('pyq_times', {'n': marks.pyq})}', style: ts(12, w: FontWeight.w700, c: C.physical)),
                          ],
                          if (showPart) TextSpan(text: '${marks.pyq > 0 ? '  ·  ' : ''}${t.chapter.name(st.lang)}', style: ts(12, c: C.muted)),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ]),
                ),
                if (marks.read) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.check_circle_rounded, color: C.easy, size: 20)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({super.key, required this.title, required this.onTap, this.meta, this.selected = false, this.n, this.icon, this.hot = false, this.badge});
  final String title;
  final String? badge;
  final String? meta;
  final bool selected, hot;
  final int? n;
  final IconData? icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: selected ? C.tint(C.gold, .14) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                if (n != null) SizedBox(width: 26, child: Text('$n', textAlign: TextAlign.center, style: numStyle(13, color: selected ? C.gold : C.muted))),
                if (icon != null) SizedBox(width: 26, child: Icon(icon, size: 20, color: C.gold)),
                if (n != null || icon != null) const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ts(15.5, w: FontWeight.w700, c: selected ? C.gold : C.text, h: 1.25)),
                    if (meta != null && meta!.isNotEmpty) Text(meta!, style: ts(12, c: C.muted)),
                  ]),
                ),
                if (badge != null) NewBadge(badge!),
                if (hot) const Icon(Icons.local_fire_department_rounded, color: C.physical, size: 18),
                if (selected) const Icon(Icons.check_rounded, color: C.gold, size: 20),
              ]),
            ),
          ),
        ),
      );
}

void _sheet(BuildContext context, String title, List<Widget> Function(BuildContext) rows) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121722),
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(title, style: ts(18, w: FontWeight.w800, c: C.gold))),
          Flexible(child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 12), children: rows(c))),
        ]),
      ),
    ),
  );
}

int studyOlCount(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.ol,
      PickScope.chapter => p.chapter!.topics.fold(0, (a, t) => a + t.ol),
      PickScope.subject => p.subject.ol,
    };

int studyQCount(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.q,
      PickScope.chapter => p.chapter!.q,
      PickScope.subject => p.subject.q,
    };

TypeCounts _qtc(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.qtc,
      PickScope.chapter => p.chapter!.qtc,
      PickScope.subject => p.subject.qtc,
    };

/// MCQ-खेल के लिए अधिकतम कितने प्रश्न एक बार में लाएँ (गिनती-चुनाव की ऊपरी सीमा)
const maxPracticeSet = 100;

/// चुने स्तर पर उपलब्ध प्रश्न (अधिकतम [maxPracticeSet])
int availableFor(StudyPick p, int? lvl, [Set<String> types = const {}]) => countFor(_qtc(p), types: types, level: lvl).clamp(0, maxPracticeSet);

/// v0.3.8 (निदेशक): MCQ दबाने पर सीधे एक ही खिड़की (खेल का "MCQ टेस्ट" पन्ना): कठिनाई · कितने प्रश्न · शुरू ·
/// "रिकॉर्ड करके खेलें"। सारे स्तरों के प्रश्न (अधिकतम 100) लाते हैं — स्तर वहीं चुना जाता है (पहले से: पिछला चुना)।
Future<void> showMcqStartSheet(BuildContext context, String exam, StudyPick pick) {
  final st = AppScope.read(context);
  final lvl = FinderSel.fromJson(st.studyFinder[exam]).lvl ?? pick.lvl;
  final p = StudyPick(subject: pick.subject, chapter: pick.chapter, topic: pick.topic, scope: pick.scope, tab: 2, lvl: null);
  return startTest(context, () => mcqSpec(st, exam, p, pool: availableFor(p, null), level: lvl), tag: 'study_mcq');
}

/// "और विकल्प": प्रश्न किस तरह के (पुरानी शीट) — सिर्फ़ माँगने पर
void _moreOptions(BuildContext context, String exam, StudyPick p) {
  final st = AppScope.read(context);
  startFiltered(context,
      exam: exam,
      counts: Future.value(_qtc(p)),
      initial: QFilter(level: p.lvl, types: st.qFilterFor(exam).types),
      kind: p.scope == PickScope.topic ? 'topic' : 'subject',
      title: _title(st, p),
      topics: p.scope == PickScope.topic ? [p.topic!.id] : null,
      chapter: p.scope == PickScope.chapter ? p.chapter!.id : null,
      subject: p.scope == PickScope.subject ? p.subject.id : null,
      ref: p.topic?.id);
}

/// चुने टॉपिक/भाग/विषय का MCQ-सेट: [pool] प्रश्न लाएँ (गिनती-चुनाव की सीमा), [count] पहले से चुने
Future<TestSpec?> mcqSpec(AppState st, String exam, StudyPick p, {required int pool, int? count, int? level}) async {
  final topic = p.scope == PickScope.topic;
  final f = QFilter(level: p.lvl, types: st.qFilterFor(exam).types);
  final avail = availableFor(p, f.level, f.types);
  if (avail > 0 && avail < pool) pool = avail;
  final spec = await Launch.filtered(st, exam,
      kind: topic ? 'topic' : 'subject',
      title: _title(st, p),
      filter: f,
      topics: topic ? [p.topic!.id] : null,
      chapter: p.scope == PickScope.chapter ? p.chapter!.id : null,
      subject: p.scope == PickScope.subject ? p.subject.id : null,
      ref: p.topic?.id,
      n: pool < 1 ? (topic ? 10 : 25) : pool);
  final sub = [p.subject.name(st.lang), if (p.scope == PickScope.topic && p.chapter != null && p.subject.chapters.length > 1) p.chapter!.name(st.lang)].join(' · ');
  return spec?.withCount(count ?? startCount(spec.questions.length)).withStart(subtitle: sub, level: level ?? p.lvl);
}

String _title(AppState st, StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.name(st.lang),
      PickScope.chapter => p.chapter!.name(st.lang),
      PickScope.subject => p.subject.name(st.lang),
    };

/// चुनी चीज़ खोलें: 0 नोट्स · 1 वन-लाइनर · 2 MCQ (स्तर सीधे, शीट नहीं)
Future<void> openPick(BuildContext context, String exam, StudyPick p, int tab, {bool replace = false}) async {
  final st = AppScope.read(context);
  st.progress.setLastTopic(exam, p.topic?.id ?? p.chapter?.topics.first.id ?? '');
  Future<void> push(Widget w) async {
    if (replace) {
      await Navigator.pushReplacement(context, page(w));
    } else {
      await Navigator.push(context, page(w));
    }
  }

  switch (tab) {
    case 0:
      if (p.topic != null) await push(NotesScreen(exam: exam, topic: p.topic!));
    case 1:
      await push(OneLinersScreen(exam: exam, subject: p.subject, topic: p.scope == PickScope.topic ? p.topic : null, chapter: p.scope == PickScope.chapter ? p.chapter : null));
    default:
      // पढ़ते समय MCQ टैब / स्टडी रूम: सीधे खेल (गिनती खेल के शुरू-पन्ने पर, पहले से 10)
      final all = StudyPick(subject: p.subject, chapter: p.chapter, topic: p.topic, scope: p.scope, tab: 2);
      await startTest(context, () => mcqSpec(st, exam, all, pool: availableFor(all, null), level: p.lvl));
  }
}

/// v0.3.7 (निदेशक, साइड-मेनू "पढ़ाई का सामान"): स्टडी नोट्स / वन-लाइनर / MCQ अभ्यास — पढ़ाई टैब खुलता है और
/// वहाँ चुने टॉपिक पर वही तरीक़ा (MCQ = कठिनाई और गिनती वाली शीट)। उस टॉपिक में वह सामग्री न हो तो कारण बताकर
/// पढ़ाई टैब पर ही रुकता है (वहाँ दूसरा टॉपिक चुन सकते हैं)।
Future<void> openStudyKind(BuildContext context, int kind) async {
  final st = AppScope.read(context);
  final exam = st.exam;
  HomeShell.goTab(context, 1);
  if (!st.examAvailable(exam)) return;
  final m = await st.repo.manifest(exam);
  final ctx = HomeShellState.current?.context ?? navigatorKey.currentContext;
  if (ctx == null || !ctx.mounted) return;
  final key = const ['notes', 'ol', 'mcq'][kind];
  final sel = FinderSel.fromJson(st.studyFinder[exam]).copyWith(kind: key);
  st.setStudyFinder(exam, sel.toJson());
  if (sel.isCa) {
    await openCa(ctx, kind);
    return;
  }
  final pick = sel.resolve(m);
  final fb = fallbackTabs(pick);
  if (!enabledTabs(pick).contains(kind) && !fb.containsKey(kind)) {
    toast(ctx, st.s.t(disabledReasonKey(pick, kind)));
    return;
  }
  if (!enabledTabs(pick).contains(kind)) {
    final f = fb[kind]!;
    if (f.nearTopic != null) {
      await Navigator.push(ctx, page(NotesScreen(exam: exam, topic: f.nearTopic!)));
    } else {
      await showMcqStartSheet(ctx, exam, StudyPick(subject: pick.subject, chapter: pick.topic!.chapter, scope: PickScope.chapter, tab: 2, lvl: pick.lvl));
    }
    return;
  }
  if (kind == 2) {
    await showMcqStartSheet(ctx, exam, pick);
  } else {
    await openPick(ctx, exam, pick, kind);
  }
}

/// पढ़ते समय ऊपर टिकी पट्टी: 📍 विषय › भाग › टॉपिक बदलें ⌄ + 3 टैब (टैब बदलें, टॉपिक वही)।
/// काँच (blur) — एक स्क्रीन पर दो में से एक blur यही है।
class TopicReaderHeader extends StatelessWidget {
  const TopicReaderHeader({super.key, required this.exam, required this.topic, required this.tab});
  final String exam;
  final Topic topic;
  final int tab;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = topic.chapter;
    final path = [c.subject.name(st.lang), if (c.subject.chapters.length > 1) c.name(st.lang), topic.name(st.lang)].join(' › ');
    final p = StudyPick(subject: c.subject, chapter: c, topic: topic, scope: PickScope.topic, tab: tab);
    final open = enabledTabs(p);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      TopicBar(path, key: const ValueKey('topic_bar'), changeLabel: s.t('pk_change'), onTap: () => _change(context)),
      Container(
        color: const Color(0xF2101520),
        child: TopicTabs(
          index: tab,
          labels: [s.t('pk_tab_notes'), s.t('pk_tab_ol'), s.t('pk_tab_mcq')],
          counts: ['', topic.ol > 0 ? '${topic.ol}' : '', topic.q > 0 ? '${topic.q}' : ''],
          disabled: {for (var i = 0; i < 3; i++) if (!open.contains(i)) i},
          onTap: (i) {
            if (i == tab) return;
            if (!open.contains(i)) {
              toast(context, s.t(disabledReasonKey(p, i)));
              return;
            }
            _remember(st, p, i);
            openPick(context, exam, StudyPick(subject: c.subject, chapter: c, topic: topic, scope: PickScope.topic, tab: i, lvl: _lvl(st)), i, replace: true);
          },
        ),
      ),
    ]);
  }

  int? _lvl(AppState st) => FinderSel.fromJson(st.studyFinder[exam]).lvl;

  void _remember(AppState st, StudyPick p, int tab) {
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    st.setStudyFinder(exam, sel.copyWith(sub: p.subject.id, chapter: p.chapter?.id, topic: p.topic?.id, kind: const ['notes', 'ol', 'mcq'][tab]).toJson());
  }

  void _change(BuildContext context) {
    final st = AppScope.read(context);
    final m = st.repo.manifestIfLoaded(exam);
    if (m == null) return;
    final base = FinderSel.fromJson(st.studyFinder[exam]).copyWith(sub: topic.chapter.subject.id, chapter: topic.chapter.id, topic: topic.id, kind: const ['notes', 'ol', 'mcq'][tab]);
    showTopicSheet(context, exam: exam, m: m, sel: base, pick: base.resolve(m), onPick: (v) {
      st.setStudyFinder(exam, v.toJson());
      final p = v.resolve(m);
      final open = enabledTabs(p);
      final t = open.contains(tab) ? tab : (open.isEmpty ? tab : open.first);
      openPick(context, exam, StudyPick(subject: p.subject, chapter: p.chapter, topic: p.topic, scope: p.scope, tab: t, lvl: p.lvl), t, replace: true);
    });
  }
}

/// "🔥 पिछले पेपरों में 23 बार"
class PyqBadge extends StatelessWidget {
  const PyqBadge({super.key, required this.n});
  final int n;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.local_fire_department_rounded, size: 13, color: C.physical),
        const SizedBox(width: 3),
        Flexible(child: Text(AppScope.of(context).s.f('pyq_times', {'n': n}), overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w700, c: C.physical))),
      ]);
}


// ------------------------------------------------------------------ करंट अफ़ेयर्स — एक "विषय" (v0.3.2)

/// FinderSel.sub का ख़ास मान: करंट अफ़ेयर्स (पैक का विषय नहीं — PRAHAR साप्ताहिक feed)
const caSubjectId = '_ca';

/// अंक पिछले 8 दिनों में ख़त्म हुआ = "नया अंक"
bool caIssueIsNew(AppState st, CaBundle b) => st.now.difference(b.issue.to).inDays <= 8;

/// चुने विषय (tag) के हिसाब से तीनों गिनती: तथ्य-कार्ड · वन-लाइनर · MCQ
({int cards, int ol, int mcq}) caCounts(CaBundle b, String? tag) => (
      cards: b.cards.where((c) => caTagOk(tag, c.tag, b)).length,
      ol: caOneLiners(b, tag).length,
      mcq: caQuestions(b, tag: tag).length,
    );

/// करंट अफ़ेयर्स स्क्रीन खोलें — [tab] 0 = तथ्य-कार्ड, 1 = वन-लाइनर, 2 = MCQ (अभ्यास-खेल)
Future<void> openCa(BuildContext context, int tab) => Navigator.push(context, page(CurrentAffairsScreen(initialTab: tab)));

/// पढ़ाई टैब / स्टडी रूम में "करंट अफ़ेयर्स" चुना हो: 1. विषय ▾ 2. कौन-से हफ़्ते का अंक? ▾ 3. किस विषय के करंट अफ़ेयर्स? ▾
/// + तीन खाने (तथ्य-कार्ड = नोट्स · वन-लाइनर · MCQ) + मुख्य बटन। [compact] = स्टडी रूम (बटन रूम का अपना)।
class CaFinder extends StatelessWidget {
  const CaFinder({super.key, required this.m, required this.sel, required this.onChanged, this.compact = false});
  final Manifest m;
  final FinderSel sel;
  final ValueChanged<FinderSel> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final b = st.feeds.ca;
    final subject = DropField(
      key: const ValueKey('finder_subject'),
      label: '1. ${s.t('pk_subject_l')}',
      value: s.t('ca_title'),
      icon: Icons.newspaper_rounded,
      accent: C.ca,
      onTap: () => pickStudySubject(context, m: m, sel: sel, current: caSubjectId, onChanged: onChanged),
    );
    if (b == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [subject, const SizedBox(height: 10), EmptyNote(s.t('ca_none'))]);
    }
    final tags = caTags(b);
    final tag = tags.any((t) => t.$1 == st.caTag) ? st.caTag : null;
    final n = caCounts(b, tag);
    final tab = const {'notes': 0, 'ol': 1, 'mcq': 2}[sel.kind] ?? 0;
    final counts = [n.cards, n.ol, n.mcq];
    final isNew = caIssueIsNew(st, b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // करंट अफ़ेयर्स: तीनों पूरी चौड़ाई में (अंक का नाम लंबा होता है)
      subject,
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: DropField(
            key: const ValueKey('finder_part'),
            label: '2. ${s.t('pk_ca_issue_l')}',
            value: b.issue.label,
            accent: C.ca,
            onTap: () => _sheet(context, s.t('pk_ca_issue_l'), (c) => [
                  _SheetRow(
                    key: const ValueKey('ca_issue_row'),
                    title: 'PRAHAR · ${b.issue.label}',
                    meta: s.f('ca_issue_meta', {'n': b.cards.length}),
                    badge: isNew ? s.t('ca_new_issue') : null,
                    selected: true,
                    onTap: () => Navigator.pop(c),
                  ),
                  Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 4), child: Text(s.t('ca_one_issue_note'), style: small)),
                ]),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      DropField(
        key: const ValueKey('finder_topic'),
        label: '3. ${s.t('pk_ca_tag_l')}',
        value: tag == null ? s.f('ca_all_subjects', {'n': b.cards.length}) : '$tag (${n.cards})',
        accent: C.ca,
        onTap: () => _sheet(context, s.t('pk_ca_tag_l'), (c) => [
              _SheetRow(
                key: const ValueKey('ca_tag_all'),
                title: s.f('ca_all_subjects', {'n': b.cards.length}),
                selected: tag == null,
                onTap: () {
                  Navigator.pop(c);
                  st.setCaTag(null);
                },
              ),
              for (final (t, k) in tags)
                _SheetRow(
                  key: ValueKey('ca_tag_$t'),
                  title: '$t ($k)',
                  selected: tag == t,
                  onTap: () {
                    Navigator.pop(c);
                    st.setCaTag(t);
                  },
                ),
            ]),
      ),
      const SizedBox(height: 12),
      if (!compact) ...[
        // v0.3.7: पढ़ाई टैब — उसी डिब्बे में तीन सीधे बटन (चुना तरीक़ा भरा हुआ)
        SubStrip(tag == null ? s.f('ca_card_title', {'a': b.issue.label}) : s.f('ca_card_title_tag', {'a': b.issue.label, 't': tag}), icon: Icons.newspaper_rounded),
        const SizedBox(height: 10),
        IntrinsicHeight(
          key: const ValueKey('ca_tabs'),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _ActionTile(
                  key: ValueKey('ca_go_$i'),
                  icon: TopicTabs.icons[i],
                  color: i == 0 ? C.ca : TopicTabs.colors[i],
                  label: s.t(const ['t7_ca_cards', 't7_go_ol', 't7_go_mcq'][i]),
                  sub: s.f(const ['t7_n_cards', 't7_n_ol', 't7_n_q'][i], {'n': counts[i]}),
                  main: i == tab,
                  enabled: counts[i] > 0,
                  onTap: () {
                    if (counts[i] == 0) return;
                    onChanged(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i]));
                    openCa(context, i);
                  },
                ),
              ),
            ],
          ]),
        ),
      ] else
      Glass(
        key: const ValueKey('ca_card'),
        accent: C.ca,
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Row(children: [
              Expanded(child: Text(tag == null ? s.f('ca_card_title', {'a': b.issue.label}) : s.f('ca_card_title_tag', {'a': b.issue.label, 't': tag}), style: ts(17, w: FontWeight.w800, h: 1.25))),
              if (isNew) NewBadge(s.t('ca_new_issue')),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8), child: Text(s.t('pk_choose_kind'), style: ts(14.5, w: FontWeight.w800, c: C.text, h: 1.3))),
          TopicTabs(
            key: const ValueKey('ca_tabs'),
            index: tab,
            labels: [s.t('ca_k_cards'), s.t('pk_tab_ol'), s.t('pk_tab_mcq')],
            counts: ['${counts[0]}', '${counts[1]}', '${counts[2]}'],
            subs: [s.t('ca_k_cards_s'), s.t('pk_tab_ol_s'), s.t('ca_k_mcq_s')],
            disabled: {for (var i = 0; i < 3; i++) if (counts[i] == 0) i},
            onTap: (i) => onChanged(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i])),
          ),
          if (!compact) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: PrimaryBtn(
                s.t(const ['ca_go_cards', 'ca_go_ol', 'ca_go_mcq'][tab]),
                key: const ValueKey('ca_go'),
                icon: Icons.play_arrow_rounded,
                color: C.ca,
                onPressed: counts[tab] == 0 ? null : () => openCa(context, tab),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}

/// पढ़ाई टैब के ऊपर: "इस हफ़्ते के करंट अफ़ेयर्स" छोटा कार्ड (नया अंक हो तो चमकीला बिल्ला)
class CaShortcutCard extends StatelessWidget {
  const CaShortcutCard({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final b = st.feeds.ca;
    if (b == null) return const SizedBox.shrink();
    final isNew = caIssueIsNew(st, b);
    return Glass(
      key: const ValueKey('ca_shortcut'),
      accent: C.ca,
      onTap: () => openCa(context, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(children: [
        const HexIcon(Icons.newspaper_rounded, color: C.ca, size: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(s.t('ca_short_t'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15.5, w: FontWeight.w800, h: 1.2))),
              if (isNew) ...[const SizedBox(width: 6), NewBadge(s.t('ca_new_issue'))],
            ]),
            Text(s.f('ca_subject_meta', {'a': b.issue.label, 'n': b.cards.length}), maxLines: 2, overflow: TextOverflow.ellipsis, style: small),
          ]),
        ),
        const SizedBox(width: 6),
        Text(s.t('ca_short_go'), style: ts(14, w: FontWeight.w800, c: C.ca)),
        const Icon(Icons.chevron_right_rounded, color: C.ca),
      ]),
    );
  }
}

/// छोटा "नया" बिल्ला
class NewBadge extends StatelessWidget {
  const NewBadge(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: C.ca, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: ts(11.5, w: FontWeight.w800, c: C.bg, h: 1.2)),
      );
}
