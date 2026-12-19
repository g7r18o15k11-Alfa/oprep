import 'package:material_ui/material_ui.dart';

import '../core/premium.dart';
import '../widgets/premium_gate.dart';
import '../content/models.dart';
import '../core/app_state.dart';
import '../core/flavor.dart';
import '../screens/test_runner.dart';
import '../widgets/common.dart';
import '../widgets/markdown.dart';
import 'master_models.dart';
import 'master_repo.dart';
import '../core/l10n.dart';

/// मास्टर बैंक: परीक्षा → विषय › अध्याय/भाग › टॉपिक › उप-टॉपिक (वन-लाइनर, MCQ, 🔥 PYQ-आवृत्ति, दो तरह के नोट्स)।
/// डेटा: lib/master/master_repo.dart (APK का starter + Firebase से डाउनलोड + फ़ोन में सहेजना)।

S _ms(BuildContext context) => AppScope.of(context).s;

String _fmt(int n) {
  final s = '$n';
  if (n < 1000) return s;
  // भारतीय अंक-समूह: 12,34,567
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// PYQ-आवृत्ति (🔥 N बार) — आग का चिह्न Icon से (हर फ़ोन पर एक जैसा)
Widget _fire(S m, int n) =>
    Tag(m.f('mb_fire', {'n': _fmt(n)}), color: const Color(0xFFFFB36B), bg: const Color(0x33FF7A1A), icon: Icons.local_fire_department_rounded);

class _Unavailable extends StatelessWidget {
  const _Unavailable();
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(20), child: EmptyNote(_ms(context).t('mb_unavailable'), icon: Icons.cloud_off_rounded));
}

/// Study-टैब/साइड-मेनू में मास्टर बैंक का दरवाज़ा
class MasterEntryCard extends StatelessWidget {
  const MasterEntryCard({super.key});
  @override
  Widget build(BuildContext context) {
    final m = _ms(context);
    return Box(
      key: const ValueKey('master_entry'),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      onTap: () => Navigator.push(context, page(const MasterHomeScreen())),
      child: Row(children: [
        const Icon(Icons.account_tree_rounded, color: C.gold, size: 24),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.t('mb_entry_title'), style: ts(15, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(m.t('mb_entry_short'), style: small, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }
}

// ======================================================================= होम
class MasterHomeScreen extends StatefulWidget {
  const MasterHomeScreen({super.key});
  @override
  State<MasterHomeScreen> createState() => _MasterHomeScreenState();
}

class _MasterHomeScreenState extends State<MasterHomeScreen> {
  late Future<(MasterRegistry, MasterTree)> _base;

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    _base = _load(st.master);
    // नया संस्करण पृष्ठभूमि में देखें (इंटरनेट न हो तो कुछ नहीं)
    st.master.refreshCatalog().then((changed) {
      if (changed && mounted) setState(() => _base = _load(st.master));
    });
  }

  static Future<(MasterRegistry, MasterTree)> _load(MasterRepo r) async => (await r.registry(), await r.tree());

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    return Scaffold(
      appBar: AppBar(title: Text(m.t('mb_home_title'))),
      body: FutureBuilder<(MasterRegistry, MasterTree)>(
        future: _base,
        builder: (context, snap) {
          if (snap.hasError) return const _Unavailable();
          if (!snap.hasData) return const Loading();
          final (reg, tree) = snap.data!;
          final exam = reg.exam(st.masterExam) ?? reg.exams.first;
          return FutureBuilder<ExamProfile>(
            key: ValueKey(exam.id),
            future: st.master.profile(exam.id),
            builder: (context, ps) {
              if (ps.hasError) return const _Unavailable();
              if (!ps.hasData) return const Loading();
              return _HomeBody(exam: exam, profile: ps.data!, tree: tree, onPick: () async {
                await Navigator.push(context, page(const MasterExamPicker()));
                if (mounted) setState(() {});
              });
            },
          );
        },
      ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({required this.exam, required this.profile, required this.tree, required this.onPick});
  final MasterExam exam;
  final ExamProfile profile;
  final MasterTree tree;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final subjects = [for (final c in profile.subjects) ?tree.subject(c)];
    final cat = st.master.catalog;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
      Box(
        key: const ValueKey('master_exam_card'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(exam.name(st.lang), style: ts(20, w: FontWeight.w800, c: C.gold)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Tag(m.f('mb_n_q', {'n': _fmt(exam.count('q'))})),
            if (exam.count('own') > 0) Tag(m.f('mb_n_own', {'n': _fmt(exam.count('own'))}), color: C.gold, bg: C.tint(C.gold, .16)),
            Tag(m.f('mb_n_facts', {'n': _fmt(exam.count('f'))})),
            if (exam.hindiOnly) Tag(m.t('mb_hindi_only'), color: C.notes, bg: C.tint(C.notes, .16)),
          ]),
          const SizedBox(height: 8),
          Text(
              m.f('mb_lang_cov', {
                'hi': _fmt(profile.lang['hi'] ?? 0),
                'en': _fmt((profile.lang['en_only'] ?? 0) + (profile.lang['both'] ?? 0)),
                'both': _fmt(profile.lang['both'] ?? 0),
              }),
              style: small),
          if (exam.id == 'agniveer') ...[const SizedBox(height: 6), Text(m.t('mb_pick_note_agni'), style: small)],
          if (exam.syllabus != null) ...[
            const SizedBox(height: 10),
            Text(m.t('mb_syllabus'), style: ts(14, w: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('${exam.syllabus![st.lang == 'en' ? 'en' : 'hi']}', style: ts(14, h: 1.4)),
            for (final u in (exam.syllabus!['sources'] as List? ?? const []))
              InkWell(onTap: () => openLink(context, '$u'), child: Text('${m.t('mb_source')}: $u', style: tiny)),
          ],
          if (!Flavor.isConstable) ...[
            const SizedBox(height: 12),
            TonalBtn(m.t('mb_change_exam'), key: const ValueKey('master_change_exam'), color: C.gold, icon: Icons.swap_horiz_rounded, onPressed: onPick),
          ],
        ]),
      ),
      if (profile.papers > 0) ...[
        const SizedBox(height: 12),
        Box(
          key: const ValueKey('master_papers'),
          onTap: () async {
            if (Premium.instance.enabled && !await ensurePremium(context)) return;
            if (context.mounted) Navigator.push(context, page(MasterPapersScreen(exam: exam)));
          },
          child: Row(children: [
            const Icon(Icons.description_rounded, color: C.mock),
            const SizedBox(width: 12),
            Expanded(child: Text(m.t('mb_papers'), style: ts(15, w: FontWeight.w800))),
            const SizedBox(width: 8),
            Tag(m.f('mb_n_papers', {'n': profile.papers})),
          ]),
        ),
      ],
      const SizedBox(height: 16),
      Text(m.t('mb_subjects'), style: h2),
      const SizedBox(height: 8),
      for (final s in subjects) ...[
        _SubjectTile(subject: s, exam: exam, profile: profile),
        const SizedBox(height: 8),
      ],
      if (cat != null) ...[
        const SizedBox(height: 8),
        Text(m.f('mb_data_version', {'v': cat.version, 'b': cat.bank}), style: tiny, textAlign: TextAlign.center),
      ],
    ]);
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.subject, required this.exam, required this.profile});
  final MSubject subject;
  final MasterExam exam;
  final ExamProfile profile;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final n = profile.forSubject(subject);
    return Box(
      key: ValueKey('master_subject_${subject.code}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => Navigator.push(context, page(MasterSubjectScreen(exam: exam, profile: profile, subject: subject))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(subject.name(st.lang), style: ts(16, w: FontWeight.w800)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, children: [
              Tag(m.f('mb_n_q', {'n': _fmt(n.q)})),
              if (n.own > 0) Tag(m.f('mb_n_own', {'n': _fmt(n.own)}), color: C.gold, bg: C.tint(C.gold, .16)),
              if (n.facts > 0) Tag(m.f('mb_n_facts', {'n': _fmt(n.facts)})),
              if (n.freq > 0) _fire(m, n.freq),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }
}

// ======================================================================= परीक्षा चुनें
class MasterExamPicker extends StatelessWidget {
  const MasterExamPicker({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    return Scaffold(
      appBar: AppBar(title: Text(m.t('mb_pick_title'))),
      body: FutureBuilder<MasterRegistry>(
        future: st.master.registry(),
        builder: (context, snap) {
          if (snap.hasError) return const _Unavailable();
          if (!snap.hasData) return const Loading();
          final reg = snap.data!;
          final current = st.masterExam;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Text(m.t('mb_pick_sub'), style: small),
            for (final g in reg.groups) ...[
              const SizedBox(height: 14),
              Text(g.name(st.lang), style: ts(15, w: FontWeight.w800, c: C.gold)),
              const SizedBox(height: 6),
              for (final e in reg.exams.where((e) => e.group == g.id))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RadioRow(
                    key: ValueKey('master_pick_${e.id}'),
                    title: e.name(st.lang),
                    sub: [
                      m.f('mb_n_q', {'n': _fmt(e.count('q'))}),
                      if (e.count('own') > 0) m.f('mb_n_own', {'n': _fmt(e.count('own'))}),
                      if (e.count('papers') > 0) m.f('mb_n_papers', {'n': e.count('papers')}),
                      if (e.hindiOnly) m.t('mb_hindi_only'),
                    ].join(' · '),
                    selected: e.id == current,
                    color: C.gold,
                    onTap: Flavor.isConstable
                        ? null
                        : () {
                            st.setMasterExam(e.id);
                            Navigator.pop(context);
                          },
                  ),
                ),
            ],
          ]);
        },
      ),
    );
  }
}

// ======================================================================= विषय › अध्याय › टॉपिक
class MasterSubjectScreen extends StatefulWidget {
  const MasterSubjectScreen({super.key, required this.exam, required this.profile, required this.subject});
  final MasterExam exam;
  final ExamProfile profile;
  final MSubject subject;
  @override
  State<MasterSubjectScreen> createState() => _MasterSubjectScreenState();
}

class _MasterSubjectScreenState extends State<MasterSubjectScreen> {
  (int, int)? _progress;
  String? _msg;

  Future<void> _download() async {
    final st = AppScope.read(context);
    final m = st.s;
    setState(() => _progress = (0, 1));
    final r = await st.master.downloadPack('subject:${widget.subject.code}', onProgress: (d, t) {
      if (mounted) setState(() => _progress = (d, t));
    });
    if (!mounted) return;
    setState(() {
      _progress = null;
      _msg = r.failed == 0 ? m.t('mb_downloaded') : m.f('mb_download_failed', {'n': r.failed});
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final p = widget.profile;
    final cat = st.master.catalog;
    final bytes = cat?.packBytes('subject:${widget.subject.code}') ?? 0;
    final chapters = [for (final c in widget.subject.chapters) if (p.forChapter(c).q + p.forChapter(c).facts > 0) c];
    return Scaffold(
      appBar: AppBar(title: Text(widget.subject.name(st.lang))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        Text(widget.exam.name(st.lang), style: small),
        const SizedBox(height: 10),
        if (bytes > 0)
          TonalBtn(
            _progress != null ? m.f('mb_downloading', {'d': _progress!.$1, 't': _progress!.$2}) : m.f('mb_download_subject', {'mb': (bytes / 1e6).toStringAsFixed(1)}),
            key: const ValueKey('master_download'),
            color: C.notes,
            icon: Icons.download_rounded,
            onPressed: _progress != null ? null : _download,
          ),
        if (_msg != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_msg!, style: small)),
        for (final c in chapters) ...[
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text(c.hi, style: ts(17, w: FontWeight.w800, c: C.gold))),
            if (p.forChapter(c).freq > 0) _fire(m, p.forChapter(c).freq),
          ]),
          const SizedBox(height: 6),
          for (final t in c.topics)
            if (p.forTopic(t).q + p.forTopic(t).facts > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Box(
                  key: ValueKey('master_topic_${t.code}'),
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  onTap: () async {
                    if (Premium.instance.topicLocked(widget.subject.topicRank(t)) && !await ensurePremium(context)) return;
                    if (context.mounted) Navigator.push(context, page(MasterTopicScreen(exam: widget.exam, profile: p, topic: t)));
                  },
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.hi, style: ts(15, w: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, runSpacing: 4, children: [
                          Tag(m.f('mb_n_sub', {'n': t.subs.where((s) => p.has(s.code)).length})),
                          Tag(m.f('mb_n_q', {'n': _fmt(p.forTopic(t).q)})),
                          if (p.forTopic(t).freq > 0) _fire(m, p.forTopic(t).freq),
                        ]),
                      ]),
                    ),
                    _FileBadge(path: t.file),
                  ]),
                ),
              ),
        ],
      ]),
    );
  }
}

/// टॉपिक-फ़ाइल फ़ोन में है (बिना इंटरनेट) या इंटरनेट से आएगी
class _FileBadge extends StatelessWidget {
  const _FileBadge({required this.path});
  final String? path;
  @override
  Widget build(BuildContext context) {
    if (path == null) return const SizedBox.shrink();
    final st = AppScope.of(context);
    final m = st.s;
    return FutureBuilder<FileState>(
      future: st.master.state(path!),
      builder: (context, s) {
        if (!s.hasData) return const SizedBox(width: 24);
        final local = s.data != FileState.remote;
        return Tooltip(
          message: local ? m.t('mb_offline_ok') : m.t('mb_needs_net'),
          child: Icon(local ? Icons.offline_pin_rounded : Icons.cloud_download_outlined, color: local ? C.greenText : C.muted, size: 22),
        );
      },
    );
  }
}

class MasterTopicScreen extends StatelessWidget {
  const MasterTopicScreen({super.key, required this.exam, required this.profile, required this.topic});
  final MasterExam exam;
  final ExamProfile profile;
  final MTopic topic;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final subs = [for (final s in topic.subs) if (profile.has(s.code)) s];
    return Scaffold(
      appBar: AppBar(title: Text(topic.hi, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        Text('${topic.chapter.subject.name(st.lang)} › ${topic.chapter.hi}', style: small),
        const SizedBox(height: 4),
        Text(topic.hi, style: h1),
        const SizedBox(height: 12),
        for (final s in subs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Box(
              key: ValueKey('master_sub_${s.code}'),
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              onTap: () => Navigator.push(context, page(MasterSubtopicScreen(exam: exam, profile: profile, sub: s))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.hi, style: ts(15, w: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (profile.nodes[s.code]!.q > 0) Tag(m.f('mb_n_q', {'n': _fmt(profile.nodes[s.code]!.q)})),
                      if (profile.nodes[s.code]!.facts > 0) Tag(m.f('mb_n_facts', {'n': _fmt(profile.nodes[s.code]!.facts)})),
                      if (profile.nodes[s.code]!.freq > 0) _fire(m, profile.nodes[s.code]!.freq),
                      if ([...s.notes, ...topic.notes].isNotEmpty) Tag(m.t('mb_notes_alfa'), color: C.notes, bg: C.tint(C.notes, .16)),
                    ]),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ======================================================================= उप-टॉपिक
class MasterSubtopicScreen extends StatefulWidget {
  const MasterSubtopicScreen({super.key, required this.exam, required this.profile, required this.sub});
  final MasterExam exam;
  final ExamProfile profile;
  final MSub sub;
  @override
  State<MasterSubtopicScreen> createState() => _MasterSubtopicScreenState();
}

class _MasterSubtopicScreenState extends State<MasterSubtopicScreen> {
  late final Future<TopicPack> _pack = AppScope.read(context).master.topic(widget.sub.topic);
  int _factsShown = 15, _qShown = 10;
  final Set<String> _open = {};

  List<Question> _questions(List<MQuestion> qs, S m) =>
      [for (final q in qs) q.toQuestion(widget.exam.id, shiftWord: m.t('mb_shift'), otherExam: m.t('mb_other_exam'))];

  void _practice(List<MQuestion> qs, String title) {
    final st = AppScope.read(context);
    final m = st.s;
    startTest(
      context,
      () async => TestSpec(
        kind: 'master_practice',
        exam: st.exam,
        title: title,
        subtitle: '${widget.sub.topic.chapter.subject.name(st.lang)} · ${widget.sub.topic.hi}',
        questions: _questions(qs, m),
        track: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final s = widget.sub;
    final n = widget.profile.nodes[s.code] ?? NodeCount.zero;
    final notes = [...s.notes, ...s.topic.notes];
    NoteRef? noteOf(String k) => notes.where((x) => x.kind == k).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(s.hi, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: FutureBuilder<TopicPack>(
        future: _pack,
        builder: (context, snap) {
          if (snap.hasError) return const _Unavailable();
          if (!snap.hasData) return const Loading();
          final pack = snap.data!;
          final qs = pack.questionsFor(s.code, widget.profile);
          final own = [for (final q in qs) if (q.ownIn(widget.exam.id)) q];
          final facts = pack.factsFor(s.code, widget.profile);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Text('${s.topic.chapter.subject.name(st.lang)} › ${s.topic.chapter.hi} › ${s.topic.hi}', style: small),
            const SizedBox(height: 4),
            Text(s.hi, style: h1),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (n.freq > 0)
                Tag(m.f('mb_fire_long', {'n': n.freq}), color: const Color(0xFFFFB36B), bg: const Color(0x33FF7A1A), icon: Icons.local_fire_department_rounded)
              else Tag(m.t('mb_never_asked')),
              if (n.freq5 > 0) Tag(m.f('mb_fire5', {'n': n.freq5})),
              if (n.lastYear > 0) Tag(m.f('mb_last_year', {'y': n.lastYear})),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _NoteSlot(kind: 'alfa', title: m.t('mb_notes_alfa'), note: noteOf('alfa'))),
              const SizedBox(width: 8),
              Expanded(child: _NoteSlot(kind: 'ncert', title: m.t('mb_notes_ncert'), note: noteOf('ncert'))),
            ]),
            const SizedBox(height: 14),
            if (qs.isNotEmpty) ...[
              PrimaryButton(label: m.f('mb_practice_all', {'n': qs.length}), key: const ValueKey('master_practice'), icon: Icons.play_arrow_rounded, onPressed: () => _practice(qs, s.hi)),
              if (own.isNotEmpty) ...[
                const SizedBox(height: 8),
                TonalBtn(m.f('mb_practice_own', {'n': own.length}),
                    key: const ValueKey('master_practice_own'), color: C.gold, icon: Icons.history_edu_rounded, onPressed: () => _practice(own, s.hi)),
              ],
            ] else
              EmptyNote(m.t('mb_no_lang')),
            const SizedBox(height: 18),
            Text(m.t('mb_oneliners'), style: h2),
            const SizedBox(height: 8),
            if (facts.isEmpty) EmptyNote(m.t('mb_oneliners_none')),
            for (final f in facts.take(_factsShown)) _FactTile(fact: f, exam: widget.exam.id),
            if (facts.length > _factsShown)
              TextButton(onPressed: () => setState(() => _factsShown += 30), child: Text(m.f('mb_show_more', {'n': facts.length - _factsShown}))),
            if (qs.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(m.t('mb_mcq'), style: h2),
              const SizedBox(height: 8),
              for (final q in qs.take(_qShown)) _QTile(q: q, exam: widget.exam.id, open: _open.contains(q.id), onTap: () {
                setState(() => _open.contains(q.id) ? _open.remove(q.id) : _open.add(q.id));
              }),
              if (qs.length > _qShown)
                TextButton(onPressed: () => setState(() => _qShown += 20), child: Text(m.f('mb_show_more', {'n': qs.length - _qShown}))),
            ],
          ]);
        },
      ),
    );
  }
}

class _NoteSlot extends StatelessWidget {
  const _NoteSlot({required this.kind, required this.title, required this.note});
  final String kind, title;
  final NoteRef? note;
  @override
  Widget build(BuildContext context) {
    final m = _ms(context);
    final has = note != null;
    return Box(
      key: ValueKey('master_note_$kind'),
      padding: const EdgeInsets.all(12),
      onTap: has ? () => Navigator.push(context, page(MasterNoteScreen(ref: note!))) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(kind == 'alfa' ? Icons.chrome_reader_mode_rounded : Icons.menu_book_rounded, color: has ? C.notes : C.muted),
        const SizedBox(height: 6),
        Text(title, style: ts(14, w: FontWeight.w800, c: has ? C.text : C.muted)),
        const SizedBox(height: 2),
        Text(has ? note!.title : m.t('mb_notes_soon'), style: small, maxLines: 2, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact, required this.exam});
  final MFact fact;
  final String exam;
  @override
  Widget build(BuildContext context) {
    final m = _ms(context);
    final here = fact.askedIn(exam);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Box(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fact.text, style: ts(15, h: 1.45)),
          if (here > 0 || fact.asked > 0 || fact.timeSensitive) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (here > 0) Tag(m.f('mb_asked_here', {'n': here}), color: C.gold, bg: C.tint(C.gold, .16)),
              if (fact.asked > 0) Tag(m.f('mb_asked_n', {'n': fact.asked})),
              if (fact.timeSensitive) Tag(m.t('mb_changeable'), color: C.yellowText, bg: C.yellowBg),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _QTile extends StatelessWidget {
  const _QTile({required this.q, required this.exam, required this.open, required this.onTap});
  final MQuestion q;
  final String exam;
  final bool open;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final qq = q.toQuestion(exam, shiftWord: m.t('mb_shift'), otherExam: m.t('mb_other_exam'));
    final lang = qq.showLang(st.lang);
    final opts = qq.options(lang);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Box(
        key: ValueKey('master_q_${q.id}'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tag(qq.pyqLabel != null ? '${m.t('mb_pyq')} · ${qq.pyqLabel}' : m.t('mb_alfa_q'),
              color: q.ownIn(exam) ? C.gold : C.muted, bg: q.ownIn(exam) ? C.tint(C.gold, .16) : C.line),
          const SizedBox(height: 6),
          Text(qq.text(lang), style: ts(15, h: 1.45)),
          if (open) ...[
            const SizedBox(height: 6),
            for (var i = 0; i < opts.length; i++)
              Text('(${String.fromCharCode(97 + i)}) ${opts[i]}',
                  style: ts(14, w: i == qq.answer ? FontWeight.w800 : FontWeight.w500, c: i == qq.answer ? C.greenText : C.text, h: 1.4)),
            if (qq.explanation(lang) != null) ...[const SizedBox(height: 6), Text(qq.explanation(lang)!, style: small)],
          ],
        ]),
      ),
    );
  }
}

// ======================================================================= नोट्स
class MasterNoteScreen extends StatefulWidget {
  const MasterNoteScreen({super.key, required this.ref});
  final NoteRef ref;
  @override
  State<MasterNoteScreen> createState() => _MasterNoteScreenState();
}

class _MasterNoteScreenState extends State<MasterNoteScreen> {
  bool? _en; // null = ऐप की भाषा के हिसाब से

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final ref = widget.ref;
    return Scaffold(
      appBar: AppBar(title: Text(ref.kind == 'ncert' ? m.t('mb_notes_ncert') : m.t('mb_notes_alfa'))),
      body: FutureBuilder<MasterNote>(
        future: st.master.note(ref),
        builder: (context, snap) {
          if (snap.hasError) return const _Unavailable();
          if (!snap.hasData) return const Loading();
          final n = snap.data!;
          final hasEn = n.mdEn != null;
          final en = hasEn && (_en ?? st.lang == 'en');
          final blocks = parseMarkdown(en ? n.mdEn! : n.md);
          return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
            if (hasEn)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(spacing: 8, children: [
                  ChoiceChip(key: const ValueKey('note_hi'), label: const Text('हिंदी'), selected: !en, onSelected: (_) => setState(() => _en = false)),
                  ChoiceChip(key: const ValueKey('note_en'), label: const Text('English'), selected: en, onSelected: (_) => setState(() => _en = true)),
                ]),
              )
            else if (st.lang == 'en')
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(m.t('mb_notes_hindi'), style: small)),
            for (final b in blocks) MdBlockView(b),
          ]);
        },
      ),
    );
  }
}

// ======================================================================= पेपर
class MasterPapersScreen extends StatelessWidget {
  const MasterPapersScreen({super.key, required this.exam});
  final MasterExam exam;

  void _open(BuildContext context, MasterPaperMeta p) {
    final st = AppScope.read(context);
    final m = st.s;
    startTest(context, () async {
      final qs = await st.master.paper(exam.id, p.id);
      final mk = p.marking;
      return TestSpec(
        kind: 'master_paper',
        exam: st.exam,
        title: p.title,
        questions: [for (final q in qs) q.toQuestion(exam.id, shiftWord: m.t('mb_shift'), otherExam: m.t('mb_other_exam'))],
        examMode: true,
        durationSec: p.durationMin == null ? null : p.durationMin! * 60,
        perCorrect: (mk?['correct'] as num?)?.toDouble() ?? 1,
        perWrong: (mk?['wrong'] as num?)?.toDouble().abs() ?? 0,
        markingNote: mk?['note'] as String?,
        track: false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    return Scaffold(
      appBar: AppBar(title: Text(m.t('mb_papers'), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: FutureBuilder<List<MasterPaperMeta>>(
        future: st.master.papers(exam.id),
        builder: (context, snap) {
          if (snap.hasError) return const _Unavailable();
          if (!snap.hasData) return const Loading();
          final ps = snap.data!;
          if (ps.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: EmptyNote(m.t('mb_papers_none')));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            Text(exam.name(st.lang), style: small),
            const SizedBox(height: 8),
            for (final p in ps)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Box(
                  key: ValueKey('master_paper_${p.id}'),
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  onTap: () => _open(context, p),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.title, style: ts(15, w: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, runSpacing: 4, children: [
                          Tag(m.f('mb_paper_n', {'n': p.n, 't': p.totalQ})),
                          if (!p.ordered) Tag(m.t('mb_paper_order_unknown')),
                          if (p.durationMin == null) Tag(m.t('mb_paper_no_timer')),
                        ]),
                      ]),
                    ),
                    const Icon(Icons.play_arrow_rounded, color: C.mock),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// परीक्षा का नाम (पुरानी सूची के बाहर की परीक्षा के लिए भी) — registry से, न मिले तो ID
String masterExamName(AppState st, String id) => st.master.registryIfLoaded?.exam(id)?.name(st.lang) ?? id;
