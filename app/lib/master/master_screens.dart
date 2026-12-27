import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/premium_gate.dart';
import '../content/label_en.dart';
import '../content/models.dart';
import '../core/app_state.dart';
import '../core/exam_shelf.dart';
import '../core/flavor.dart';
import '../screens/master_note_reader.dart';
import '../screens/test_runner.dart';
import '../widgets/common.dart';
import '../widgets/question_body.dart';
import '../screens/oneliners.dart' show OlEnglishSoon;
import 'master_models.dart';
import 'master_repo.dart';
import 'master_ui.dart';
import '../core/l10n.dart';
import '../widgets/gfx/game.dart';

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
Widget _fire(S m, int n) => mbFire(m.f('mb_fire', {'n': _fmt(n)}));

/// निदेशक-फ़ीडबैक 19 दिसं: ख़राब नेट पर "यह भाग अभी नहीं खुल सका" के साथ अब "दोबारा कोशिश" — पहले पन्ना
/// बंद करके फिर खोलना ही रास्ता था (future एक बार बनकर अटका रहता था)।
class _Unavailable extends StatelessWidget {
  const _Unavailable({this.onRetry});
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => MbOffline(onRetry: onRetry);
}

/// Study-टैब/साइड-मेनू में मास्टर बैंक का दरवाज़ा
class MasterEntryCard extends StatelessWidget {
  const MasterEntryCard({super.key});
  @override
  Widget build(BuildContext context) {
    final m = _ms(context);
    return MbStrip(
      key: const ValueKey('master_entry'),
      color: G.gold2,
      lead: const MbIndex('', color: G.gold3, icon: Icons.account_tree_rounded),
      title: m.t('mb_entry_title'),
      stats: [FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(m.t('mb_entry_short'), maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: G.muted, height: 1.2)))],
      onTap: () => Navigator.push(context, page(const MasterHomeScreen())),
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
  Future<ExamProfile>? _prof;
  String? _profExam;

  Future<ExamProfile> _profile(MasterRepo r, String exam) {
    if (_prof == null || _profExam != exam) {
      _profExam = exam;
      _prof = r.profile(exam);
    }
    return _prof!;
  }

  void _retry() {
    final st = AppScope.read(context);
    setState(() {
      _base = _load(st.master);
      _prof = null;
    });
    st.master.refreshCatalog();
  }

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
      appBar: AppBar(title: BarTitle(m.t('mb_home_title'))),
      body: FutureBuilder<(MasterRegistry, MasterTree)>(
        future: _base,
        builder: (context, snap) {
          if (snap.hasError) return _Unavailable(onRetry: _retry);
          if (!snap.hasData) return const MbLoading();
          final (reg, tree) = snap.data!;
          final exam = reg.exam(st.masterExam) ?? reg.exams.firstWhere((e) => examShown(e.id));
          return FutureBuilder<ExamProfile>(
            key: ValueKey(exam.id),
            future: _profile(st.master, exam.id),
            builder: (context, ps) {
              if (ps.hasError) return _Unavailable(onRetry: _retry);
              if (!ps.hasData) return const MbLoading();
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
    return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
      OpCard(
        key: const ValueKey('master_exam_card'),
        edge: G.gold2,
        glow: true,
        pad: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const MbIndex('', color: G.gold3, icon: Icons.military_tech_rounded),
            const SizedBox(width: 9),
            Expanded(
                child: Text(exam.name(st.lang),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18, color: Plain.title(G.gold1), height: 1.2))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 5, runSpacing: 5, children: [
            mbStat(m.f('mb_n_q', {'n': _fmt(exam.count('q'))}), fg: G.text),
            if (exam.count('own') > 0) mbStat(m.f('mb_n_own', {'n': _fmt(exam.count('own'))}), fg: G.gold1),
            mbStat(m.f('mb_n_facts', {'n': _fmt(exam.count('f'))}), fg: G.text),
            if (exam.hindiOnly) mbStat(m.t('mb_hindi_only'), fg: const Duo(0xFF6EE7A0, 0xFF126D38, 0xFF0F7036)),
          ]),
          if (exam.id == 'agniveer') ...[const SizedBox(height: 6), Text(m.t('mb_pick_note_agni'), style: small)],
          if (exam.syllabus != null) ...[
            const SizedBox(height: 10),
            Text(m.t('mb_syllabus'), style: ts(14, w: FontWeight.w800, c: G.gold1)),
            const SizedBox(height: 2),
            Text('${exam.syllabus![st.lang == 'en' ? 'en' : 'hi']}', style: ts(14, h: 1.4)),
            for (final u in (exam.syllabus!['sources'] as List? ?? const []))
              InkWell(onTap: () => openLink(context, '$u'), child: Text('${m.t('mb_source')}: $u', style: tiny)),
          ],
          if (!Flavor.isConstable) ...[
            const SizedBox(height: 8),
            OpBtn(
                key: const ValueKey('master_change_exam'),
                label: m.t('mb_change_exam'),
                kind: OpBtnKind.dark,
                color: G.gold3,
                icon: Icons.swap_horiz_rounded,
                height: Plain.h(40),
                fontSize: 14,
                onTap: onPick),
          ],
        ]),
      ),
      if (profile.papers > 0) ...[
        const SizedBox(height: 12),
        MbPapersBand(
          key: const ValueKey('master_papers'),
          title: m.t('mb_papers'),
          count: m.f('mb_n_papers', {'n': profile.papers}),
          onTap: () async {
            if (!await ensurePremium(context, what: (_) => m.t('mb_papers'))) return; // खंड H: ProAccess (स्विच/flavor सहित)
            if (context.mounted) Navigator.push(context, page(MasterPapersScreen(exam: exam)));
          },
        ),
      ],
      MbSecHead(m.t('mb_subjects'), top: 16, trailing: Text('${subjects.length}', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 16, color: G.muted.pg))),
      for (var i = 0; i < subjects.length; i++) ...[
        _SubjectTile(subject: subjects[i], exam: exam, profile: profile, index: i),
        const SizedBox(height: 7),
      ],
      // सामग्री-संस्करण की तकनीकी पंक्ति छात्रों से हटाई — अब "ALFA Academy के बारे में" में
    ]);
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.subject, required this.exam, required this.profile, required this.index});
  final MSubject subject;
  final MasterExam exam;
  final ExamProfile profile;
  final int index;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    final n = profile.forSubject(subject);
    final k = G.strip(index);
    return MbStrip(
      key: ValueKey('master_subject_${subject.code}'),
      color: k,
      lead: MbIndex('${index + 1}', color: k),
      title: subject.name(st.lang),
      titleSize: 15.5,
      stats: [
        mbStat(m.f('mb_n_q', {'n': _fmt(n.q)}), fg: G.text),
        // पतली पट्टी: एक ही पंक्ति — "इसी परीक्षा के" और वन-लाइनर गिनती विषय के अंदर
        if (n.own > 0) mbStat(m.f('mbd_n_pyq', {'n': _fmt(n.own)}), fg: G.gold1),
        if (n.freq > 0) _fire(m, n.freq),
      ],
      onTap: () => Navigator.push(context, page(MasterSubjectScreen(exam: exam, profile: profile, subject: subject))),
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
      appBar: AppBar(title: BarTitle(m.t('mb_pick_title'))),
      body: StatefulBuilder(builder: (context, again) => FutureBuilder<MasterRegistry>(
        future: st.master.registry(),
        builder: (context, snap) {
          if (snap.hasError) return _Unavailable(onRetry: () => again(() {}));
          if (!snap.hasData) return const MbLoading();
          final reg = snap.data!;
          final current = st.masterExam;
          return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
            Text(m.t('mb_pick_sub'), style: small.pg),
            for (final g in reg.groups.where((g) => reg.exams.any((e) => e.group == g.id && examShown(e.id)))) ...[
              MbSecHead(g.name(st.lang)),
              for (final e in reg.exams.where((e) => e.group == g.id && examShown(e.id)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: MbStrip(
                    key: ValueKey('master_pick_${e.id}'),
                    color: e.id == current ? G.gold2 : G.blue,
                    lead: e.id == current ? const MbIndex('', color: G.gold3, icon: Icons.check_rounded) : null,
                    title: e.name(st.lang),
                    stats: [
                      mbStat(m.f('mb_n_q', {'n': _fmt(e.count('q'))}), fg: G.text),
                      if (e.count('own') > 0) mbStat(m.f('mb_n_own', {'n': _fmt(e.count('own'))}), fg: G.gold1),
                      if (e.count('papers') > 0) mbStat(m.f('mb_n_papers', {'n': e.count('papers')}), fg: const Duo(0xFFFF8A8A, 0xFFBD0505, 0xFF1457B8)),
                      if (e.hindiOnly) mbStat(m.t('mb_hindi_only'), fg: const Duo(0xFF6EE7A0, 0xFF126D38, 0xFF0F7036)),
                    ],
                    trailing: e.id == current ? const SizedBox.shrink() : null,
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
      )),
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
      appBar: AppBar(title: BarTitle(widget.subject.name(st.lang))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 28), children: [
        // समीक्षा 09: English में भी अध्याय/टॉपिक हिंदी में — वही "Hindi only" टैग
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(widget.exam.name(st.lang), style: small.pg),
          const HindiOnlyTag(),
        ]),
        const SizedBox(height: 6),
        if (bytes > 0)
          OpBtn(
            key: const ValueKey('master_download'),
            label: _progress != null ? m.f('mb_downloading', {'d': _progress!.$1, 't': _progress!.$2}) : m.f('mb_download_subject', {'mb': (bytes / 1e6).toStringAsFixed(1)}),
            kind: OpBtnKind.dark,
            color: G.notes,
            icon: Icons.download_rounded,
            height: Plain.h(40),
            fontSize: 14,
            onTap: _progress != null ? null : _download,
          ),
        if (_msg != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_msg!, style: small)),
        for (var ci = 0; ci < chapters.length; ci++) ...[
          MbSecHead(chapters[ci].name(st.lang), top: 12, trailing: p.forChapter(chapters[ci]).freq > 0 ? _fire(m, p.forChapter(chapters[ci]).freq) : null),
          for (final (i, t) in [for (final t in chapters[ci].topics) if (p.forTopic(t).q + p.forTopic(t).facts > 0) t].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: MbStrip(
                key: ValueKey('master_topic_${t.code}'),
                color: G.strip(ci),
                lead: MbIndex('${i + 1}', color: G.strip(ci)),
                title: t.name(st.lang),
                titleSize: 14.5,
                stats: [
                  mbStat(m.f('mb_n_sub', {'n': t.subs.where((s) => p.has(s.code)).length})),
                  mbStat(m.f('mb_n_q', {'n': _fmt(p.forTopic(t).q)}), fg: G.text),
                  if (p.forTopic(t).freq > 0) _fire(m, p.forTopic(t).freq),
                ],
                // खंड H: बंद टॉपिक सूची में दिखे (🔒 PRO), छिपे नहीं
                trailing: ProAccess.masterTopicOpen(widget.subject.topicRank(t)) ? _FileBadge(path: t.file) : const ProLockTag(),
                onTap: () async {
                  if (!ProAccess.masterTopicOpen(widget.subject.topicRank(t)) && !await ensurePremium(context, what: (l) => t.name(l))) return;
                  if (context.mounted) Navigator.push(context, page(MasterTopicScreen(exam: widget.exam, profile: p, topic: t)));
                },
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
        if (!s.hasData) return const SizedBox(width: 20);
        final local = s.data != FileState.remote;
        return Tooltip(
          message: local ? m.t('mb_offline_ok') : m.t('mb_needs_net'),
          child: Icon(local ? Icons.offline_pin_rounded : Icons.cloud_download_outlined, color: local ? const Duo(0xFF6EE7A0, 0xFF126D38, 0xFF0F7036) : G.faint, size: 19),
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
      appBar: AppBar(title: BarTitle(topic.name(st.lang))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
        _Crumb('${topic.chapter.subject.name(st.lang)} › ${topic.chapter.name(st.lang)}'),
        const SizedBox(height: 2),
        GameTitle(topic.name(st.lang), size: 19),
        const SizedBox(height: 10),
        for (final (i, s) in subs.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: MbStrip(
              key: ValueKey('master_sub_${s.code}'),
              color: G.cyan,
              lead: MbIndex('${i + 1}', color: const Duo(0xFF1C8FB5, 0xFF1C8FB5, 0xFF1457B8)),
              title: s.name(st.lang),
              titleSize: 14.5,
              stats: [
                if (profile.nodes[s.code]!.q > 0) mbStat(m.f('mb_n_q', {'n': _fmt(profile.nodes[s.code]!.q)}), fg: G.text),
                if (profile.nodes[s.code]!.facts > 0) mbStat(m.f('mb_n_facts', {'n': _fmt(profile.nodes[s.code]!.facts)})),
                if (profile.nodes[s.code]!.freq > 0) _fire(m, profile.nodes[s.code]!.freq),
                // नोट्स = छोटा हरा चिह्न (पट्टी एक ही पंक्ति में रहे)
                if ([...s.notes, ...topic.notes].isNotEmpty)
                  Semantics(label: m.t('mb_notes_alfa'), child: const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.chrome_reader_mode_rounded, size: 17, color: Duo(0xFF6EE7A0, 0xFF126D38, 0xFF0F7036)))),
              ],
              onTap: () => Navigator.push(context, page(MasterSubtopicScreen(exam: exam, profile: profile, sub: s))),
            ),
          ),
      ]),
    );
  }
}

/// ऊपर की छोटी पथ-पंक्ति (विषय › अध्याय)
class _Crumb extends StatelessWidget {
  const _Crumb(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text,
      maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: G.muted.pg, height: 1.25));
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
  late Future<TopicPack> _pack = AppScope.read(context).master.topic(widget.sub.topic);

  void _retry() => setState(() => _pack = AppScope.read(context).master.topic(widget.sub.topic));
  int _factsShown = 15, _qShown = 10;

  /// फ़ोन-जाँच 20 दिसं (#11): पहला MCQ अपने-आप खुला — यहाँ वे MCQ जिनकी खुली/बंद हालत छात्र ने बदली (पहले का उलटा)
  final Set<String> _toggled = {};
  bool _isOpen(int i, String id) => (i == 0) != _toggled.contains(id);

  /// फ़ोन-जाँच 20 दिसं (#15): वन-लाइनर की सूची बंद रहती है, "वन-लाइनर" बटन (या शीर्षक) से खुलती है
  bool _factsOpen = false;
  final _factsKey = GlobalKey();

  void _toggleFacts() {
    setState(() => _factsOpen = !_factsOpen);
    if (!_factsOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _factsKey.currentContext;
      if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    });
  }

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
        subtitle: '${widget.sub.topic.chapter.subject.name(st.lang)} · ${widget.sub.topic.name(st.lang)}',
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
    final notes = <NoteRef>[];
    for (final x in [...s.notes, ...s.topic.notes]) {
      if (!notes.any((y) => y.id == x.id)) notes.add(x);
    }
    List<NoteRef> notesOf(String k) => notes.where((x) => x.kind == k).toList();
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.name(st.lang))),
      body: FutureBuilder<TopicPack>(
        future: _pack,
        builder: (context, snap) {
          if (snap.hasError) return _Unavailable(onRetry: _retry);
          if (!snap.hasData) return const MbLoading();
          final pack = snap.data!;
          final qs = pack.questionsFor(s.code, widget.profile);
          final own = [for (final q in qs) if (q.ownIn(widget.exam.id)) q];
          final facts = pack.factsFor(s.code, widget.profile);
          return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
            _Crumb('${s.topic.chapter.subject.name(st.lang)} › ${s.topic.chapter.name(st.lang)} › ${s.topic.name(st.lang)}'),
            const SizedBox(height: 2),
            GameTitle(s.name(st.lang), size: 19),
            const SizedBox(height: 6),
            Wrap(spacing: 5, runSpacing: 5, children: [
              if (n.freq > 0) mbFire(m.f('mb_fire_long', {'n': n.freq})) else mbStat(m.t('mb_never_asked')),
              if (n.freq5 > 0) mbStat(m.f('mb_fire5', {'n': n.freq5}), fg: G.text),
              if (n.lastYear > 0) mbStat(m.f('mb_last_year', {'y': n.lastYear}), fg: G.text),
            ]),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _NoteSlot(kind: 'alfa', title: m.t('mb_notes_alfa'), notes: notesOf('alfa'))),
                const SizedBox(width: 7),
                Expanded(child: _NoteSlot(kind: 'ncert', title: m.t('mb_notes_ncert'), notes: notesOf('ncert'))),
              ]),
            ),
            const SizedBox(height: 8),
            // फ़ोन-जाँच 20 दिसं (#15): सुनहरे "MCQ अभ्यास" के बग़ल में "वन-लाइनर" — छात्र चुने: नोट्स, वन-लाइनर या MCQ
            if (qs.isNotEmpty || facts.isNotEmpty)
              Row(children: [
                if (qs.isNotEmpty)
                  Expanded(
                    // गिनती नीचे "MCQ" शीर्षक पर है — 320 पर दोनों बटन पूरे पढ़े जाएँ
                    child: OpBtn(label: m.t('mbE_mcq_btn'), key: const ValueKey('master_practice'), icon: Icons.play_arrow_rounded, height: 44, fontSize: 14.5, onTap: () => _practice(qs, s.name(st.lang))),
                  ),
                if (qs.isNotEmpty && facts.isNotEmpty) const SizedBox(width: 8),
                if (facts.isNotEmpty)
                  Expanded(
                    child: OpBtn(
                      key: const ValueKey('master_ol_btn'),
                      label: m.t('mbE_ol_btn'),
                      kind: OpBtnKind.dark,
                      color: _factsOpen ? G.gold2 : C.ol,
                      height: Plain.h(44),
                      fontSize: 14.5,
                      trailing: DropArrow(open: _factsOpen, color: _factsOpen ? G.gold1 : C.ol, size: 20),
                      onTap: _toggleFacts,
                    ),
                  ),
              ]),
            if (qs.isNotEmpty) ...[
              if (own.isNotEmpty)
                OpBtn(
                    label: m.f('mb_practice_own', {'n': own.length}),
                    key: const ValueKey('master_practice_own'),
                    kind: OpBtnKind.dark,
                    color: G.gold3,
                    icon: Icons.history_edu_rounded,
                    height: Plain.h(40),
                    fontSize: 14,
                    onTap: () => _practice(own, s.name(st.lang))),
            ] else
              EmptyNote(m.t('mb_no_lang')),
            // वन-लाइनर: बंद (केवल ऊपर का बटन); खुलने पर शीर्षक (छूकर फिर बंद) + सूची
            if (facts.isNotEmpty && _factsOpen) ...[
              OpGesture(
                key: _factsKey,
                behavior: HitTestBehavior.opaque,
                onTap: _toggleFacts,
                child: MbSecHead(m.t('mb_oneliners'),
                    top: 12,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${facts.length}', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 15, color: G.muted.pg)),
                      const SizedBox(width: 2),
                      DropArrow(open: true, color: G.gold1.pg, size: 22),
                    ])),
              ),
              const Padding(padding: EdgeInsets.only(bottom: 6), child: OlEnglishSoon(textKey: 'mbE_facts_en_soon')),
              for (final f in facts.take(_factsShown)) _FactTile(fact: f, exam: widget.exam.id),
              if (facts.length > _factsShown)
                OpBtn(label: m.f('mb_show_more', {'n': facts.length - _factsShown}), kind: OpBtnKind.dark, height: 38, fontSize: 13.5, icon: Icons.expand_more_rounded, onTap: () => setState(() => _factsShown += 30)),
            ],
            if (qs.isNotEmpty) ...[
              MbSecHead(m.t('mb_mcq'), top: 12, trailing: Text('${qs.length}', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 15, color: G.muted.pg))),
              // #11: ऊपर निर्देश, और पहला MCQ पहले से खुला (उदाहरण)
              Padding(
                key: const ValueKey('master_q_hint'),
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.touch_app_rounded, size: 17, color: G.cyan.pg)),
                  const SizedBox(width: 5),
                  Expanded(child: Text(m.t('mbE_q_hint'), style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13, color: G.text.pg, height: 1.3))),
                ]),
              ),
              for (final (i, q) in qs.take(_qShown).indexed)
                _QTile(q: q, exam: widget.exam.id, open: _isOpen(i, q.id), onTap: () {
                  setState(() => _toggled.contains(q.id) ? _toggled.remove(q.id) : _toggled.add(q.id));
                }),
              if (qs.length > _qShown)
                OpBtn(label: m.f('mb_show_more', {'n': qs.length - _qShown}), kind: OpBtnKind.dark, height: 38, fontSize: 13.5, icon: Icons.expand_more_rounded, onTap: () => setState(() => _qShown += 20)),
            ],
          ]);
        },
      ),
    );
  }
}

class _NoteSlot extends StatelessWidget {
  const _NoteSlot({required this.kind, required this.title, required this.notes});
  final String kind, title;
  final List<NoteRef> notes;

  void _open(BuildContext context) {
    if (notes.length == 1) {
      Navigator.push(context, page(MasterNoteScreen(ref: notes.first)));
      return;
    }
    // एक टॉपिक पर कई नोट्स (जैसे सिपाही के दो अध्याय): छोटी सूची से चुनें
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Duo(0xFF111630, 0xFFFFFDF6, 0xFFFFFFFF),
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), children: [
          Text(title, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi)),
          const SizedBox(height: 8),
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OpCard(
                key: ValueKey('master_note_pick_${n.id}'),
                edge: G.green.withValues(alpha: .8),
                cut: 8,
                pad: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, page(MasterNoteScreen(ref: n)));
                },
                child: Text(n.name(AppScope.read(context).lang), style: ts(14.5, w: FontWeight.w700, h: 1.3)),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = _ms(context);
    final has = notes.isNotEmpty;
    final k = has ? G.green : G.line;
    return OpCard(
      key: ValueKey('master_note_$kind'),
      edge: has ? G.green.withValues(alpha: .8) : G.line,
      fill: OpLinear(colors: [G.deep(k, has ? .45 : .2), const Duo(0xFF111630, 0xFFFFFDF6, 0xFFFFFFFF)]),
      pad: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      onTap: has ? () => _open(context) : null,
      child: Row(children: [
        Icon(kind == 'alfa' ? Icons.chrome_reader_mode_rounded : Icons.menu_book_rounded, color: has ? const Duo(0xFF6EE7A0, 0xFF126D38, 0xFF0F7036) : G.faint, size: 22),
        const SizedBox(width: 7),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: has ? C.hi : G.muted, height: 1.15)),
            Text(has ? (notes.length == 1 ? notes.first.name(AppScope.read(context).lang) : m.f('mb_notes_n', {'n': notes.length})) : m.t('mb_notes_soon'),
                style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: G.muted, height: 1.2), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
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
      padding: const EdgeInsets.only(bottom: 6),
      child: OpCard(
        edge: here > 0 ? G.gold2.withValues(alpha: .6) : G.line,
        cut: 8,
        pad: const EdgeInsets.fromLTRB(11, 7, 11, 7),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fact.text, style: ts(14.5, h: 1.4)),
          if (here > 0 || fact.asked > 0 || fact.timeSensitive) ...[
            const SizedBox(height: 4),
            Wrap(spacing: 5, runSpacing: 4, children: [
              if (here > 0) mbStat(m.f('mb_asked_here', {'n': here}), fg: G.gold1),
              // फ़ोन-जाँच 20 दिसं (#13): "कुल N बार पूछा" = बारंबारता → नारंगी डिब्बा (किनार, हल्की भराई, नारंगी पाठ), धूसर नहीं
              if (fact.asked > 0) _AskedBox(m.f('mb_asked_n', {'n': fact.asked})),
              if (fact.timeSensitive) mbStat(m.t('mb_changeable'), fg: G.amber),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// "कुल N बार पूछा" — नारंगी (बारंबारता) तिरछा डिब्बा; गहरे कार्ड पर पढ़ने लायक़ (नारंगी पाठ ≈ 8:1)
class _AskedBox extends StatelessWidget {
  const _AskedBox(this.text);
  final String text;
  static const fg = Duo(0xFFFFB25C, 0xFF904E04, 0xFF1457B8);
  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('master_asked_n'),
        padding: const EdgeInsets.fromLTRB(7, 2, 9, 2),
        decoration: const ShapeDecoration(
          color: Duo(0x40FF8A1A, 0x40954B04, 0x401457B8),
          shape: SlantBorder(slant: 5, side: BorderSide(color: Duo(0xFFFF9F1A, 0xFF864F03, 0xFF1457B8), width: 1.3)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.repeat_rounded, size: 13, color: fg),
          const SizedBox(width: 3),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Mukta', fontFamilyFallback: ['SpaceGrotesk', 'OPrepSymbols'], fontSize: 12, fontWeight: FontWeight.w800, color: fg, height: 1.25)),
          ),
        ]),
      );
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
    // फ़ोन-जाँच 20 दिसं (#12): पहले सादा Text — सुमेलन की दोनों सूचियाँ एक के नीचे एक बहती थीं। अब वही साझा QuestionBody
    // जो टेस्ट में है: सुमेलन = आमने-सामने दो स्तंभ (MatchTable), कथन = अलग पंक्तियाँ; कूट-विकल्प बराबर खानों में।
    final codes = open ? codeOptions(qq, lang) : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OpCard(
        key: ValueKey('master_q_${q.id}'),
        edge: open ? G.blue : G.line,
        cut: 8,
        pad: const EdgeInsets.fromLTRB(11, 7, 11, 8),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          mbStat(qq.pyqLabel != null ? '${m.t('mb_pyq')} · ${lang == 'en' ? pyqLabelEn(qq.pyqLabel!) : qq.pyqLabel}' : m.t('mb_alfa_q'), fg: q.ownIn(exam) ? G.gold1 : G.muted),
          const SizedBox(height: 4),
          // सूची में प्रश्न थोड़ा छोटा (टेस्ट का 17.5 → ≈15), बनावट वही
          MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(MediaQuery.textScalerOf(context).scale(1) * .86)),
            child: QuestionBody(key: ValueKey('master_qbody_${q.id}'), q: qq, lang: lang),
          ),
          if (open) ...[
            const SizedBox(height: 6),
            for (var i = 0; i < opts.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('(${String.fromCharCode(97 + i)}) ',
                      style: ts(14, w: i == qq.answer ? FontWeight.w800 : FontWeight.w500, c: i == qq.answer ? C.greenText : C.text, h: 1.4)),
                  Expanded(
                    child: codes?[i] != null
                        ? Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: CodeOptionView(code: codes![i]!, size: 14.5, color: i == qq.answer ? C.greenText : C.text, arrows: qq.qt == 'sequence'),
                          )
                        : Text(opts[i], style: ts(14, w: i == qq.answer ? FontWeight.w800 : FontWeight.w500, c: i == qq.answer ? C.greenText : C.text, h: 1.4)),
                  ),
                ]),
              ),
            // सुमेलन: सही जोड़ियाँ आमने-सामने
            if (MatchAnswerTable.canShow(qq, lang)) ...[const SizedBox(height: 4), MatchAnswerTable(q: qq, lang: lang, dense: true)],
            if (qq.explanation(lang) != null) ...[const SizedBox(height: 6), Text(qq.explanation(lang)!, style: small)],
          ],
        ]),
      ),
    );
  }
}

// ======================================================================= नोट्स
/// बिंदु 14 (निदेशक, 20 दिसं): मास्टर-बैंक के ALFA/NCERT नोट्स भी वही साझा e-book रीडर (screens/master_note_reader.dart)
class MasterNoteScreen extends StatelessWidget {
  const MasterNoteScreen({super.key, required this.ref});
  final NoteRef ref;
  @override
  Widget build(BuildContext context) => MasterBookReader(ref: ref);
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
        title: p.title(st.lang),
        questions: [for (final q in qs) q.toQuestion(exam.id, shiftWord: m.t('mb_shift'), otherExam: m.t('mb_other_exam'))],
        examMode: true,
        durationSec: p.durationMin == null ? null : p.durationMin! * 60,
        perCorrect: (mk?['correct'] as num?)?.toDouble() ?? 1,
        perWrong: (mk?['wrong'] as num?)?.toDouble().abs() ?? 0,
        markingNote: p.markingNote(st.lang),
        track: false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = st.s;
    return Scaffold(
      appBar: AppBar(title: BarTitle(m.t('mb_papers'))),
      body: StatefulBuilder(builder: (context, again) => FutureBuilder<List<MasterPaperMeta>>(
        future: st.master.papers(exam.id),
        builder: (context, snap) {
          if (snap.hasError) return _Unavailable(onRetry: () => again(() {}));
          if (!snap.hasData) return const MbLoading();
          final ps = snap.data!;
          if (ps.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: EmptyNote(m.t('mb_papers_none')));
          return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 28), children: [
            Text(exam.name(st.lang), style: small.pg),
            const SizedBox(height: 6),
            for (final (i, p) in ps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: MbStrip(
                  key: ValueKey('master_paper_${p.id}'),
                  color: Plain.id(G.red),
                  lead: MbIndex('${i + 1}', color: Plain.id(G.danger2)),
                  title: p.title(st.lang),
                  titleSize: 14.5,
                  stats: [
                    mbStat(m.f('mb_paper_n', {'n': p.n, 't': p.totalQ}), fg: G.text),
                    if (!p.ordered) mbStat(m.t('mb_paper_order_unknown')),
                    if (p.durationMin == null) mbStat(m.t('mb_paper_no_timer')),
                  ],
                  onTap: () => _open(context, p),
                ),
              ),
          ]);
        },
      )),
    );
  }
}

/// परीक्षा का नाम (पुरानी सूची के बाहर की परीक्षा के लिए भी) — registry से, न मिले तो ID
String masterExamName(AppState st, String id) => st.master.registryIfLoaded?.exam(id)?.name(st.lang) ?? id;
