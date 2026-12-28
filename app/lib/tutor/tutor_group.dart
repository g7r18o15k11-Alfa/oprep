// शिक्षक की ओर: ग्रुप, काम देना, काम का नतीजा, एक बच्चे का हाल, और भेजने वाली रिपोर्ट-तस्वीर
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/q_tools.dart' show questionHead;
import '../widgets/share_card.dart' show shareFiles;
import '../widgets/shot_share.dart' show ShotFrame;
import 'tutor_home.dart' show sendInvite;
import 'tutor_service.dart';
import 'tutor_chat.dart';
import 'tutor_text.dart';
import 'tutor_ui.dart';

class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key, required this.b, this.phase, this.kidsTab = false});
  final Batch b;
  final double? phase;
  final bool kidsTab;
  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  late final AppState st = AppScope.read(context);
  late final TutorService sv = TutorService.of(st.cloud);
  late final TutorText t = TutorText.of(st);
  late Batch b = widget.b;
  late Future<BatchView?> _f = sv.view(b);
  late bool _kids = widget.kidsTab;

  void _again() {
    if (mounted) setState(() => (_f = sv.view(b)).ignore());
  }

  Future<void> _give({Topic? topic}) async {
    final ok = await Navigator.push<bool>(context, page(AssignScreen(b: b, topic: topic)));
    if (ok != true || !mounted) return;
    toast(context, t.t('a_sent'));
    setState(() => _kids = false);
    _again();
  }

  Future<void> _set(Future<String?> job) async {
    final e = await job;
    if (!mounted) return;
    if (e != null) return toast(context, t.t(e));
    setState(() => b = sv.mine.firstWhere((x) => x.id == b.id, orElse: () => b));
  }

  Future<void> _open(Widget w) async {
    final r = await Navigator.push<Object?>(context, page(w));
    if (!mounted) return;
    if (r is Topic) return _give(topic: r);
    if (r == true) _again();
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return FutureBuilder<BatchView?>(
      future: _f,
      builder: (context, snap) {
        final v = snap.data;
        return CommPage(
          title: b.name,
          icon: Icons.groups_rounded,
          phase: widget.phase,
          bottom: sv.canTeach ? GameBtn(key: const ValueKey('tu_give'), label: t.t('give'), icon: Icons.assignment_add, onTap: _give) : null,
          children: [
            Row(children: [
              Expanded(child: Text('${st.examName(b.exam)} · ${b.code}', style: tuText(14, color: tuSoft.pg))),
              CommChipBtn(key: const ValueKey('tu_invite'), label: t.t('inv_send'), color: G.orange, icon: Icons.share_rounded, onTap: () => sendInvite(context, b)),
            ]),
            TutorChatStrip(b: b, myName: b.tname),
            Row(children: [
              Expanded(child: _tab(t.t('tab_work'), !_kids, () => setState(() => _kids = false), 'tu_tab_work')),
              const SizedBox(width: 6),
              Expanded(child: _tab(t.t('tab_kids', {'n': v?.kids.length ?? 0}), _kids, () => setState(() => _kids = true), 'tu_tab_kids')),
            ]),
            if (v == null && snap.connectionState != ConnectionState.done)
              const SizedBox(height: 160, child: Loading())
            else if (v == null) ...[
              // पैक ख़त्म: रिपोर्ट रुकी, मिटी नहीं
              TuNote(t.t(sv.canTeach ? 'e_${sv.error ?? 'offline'}' : 'plan_end'), center: true),
              if (sv.canTeach) Center(child: TuLink(t.t('retry'), icon: Icons.refresh_rounded, onTap: _again)),
            ] else if (!_kids) ...[
              if (v.tasks.isEmpty) TuNote(t.t('work_none'), center: true),
              for (final w in v.tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GameStrip(
                    key: ValueKey('tu_t_${w.id}'),
                    color: v.kids.isNotEmpty && v.left(w).isEmpty ? G.green : G.orange,
                    height: 48,
                    titleLines: 2,
                    title: w.title,
                    sub: [t.t('done_of', {'n': v.kids.length, 'd': v.done(w).length}), if (v.avg(w) case final int a) t.t('avg', {'p': a}), w.due.isBefore(st.now) ? t.t('over') : t.t('due', {'d': tuDay(st, w.due)})].join(' · '),
                    trailing: const StripGo(color: G.orange),
                    onTap: () => _open(TaskResultScreen(v: v, w: w)),
                  ),
                ),
            ] else ...[
              _switch('tu_door', b.open, b.open ? Icons.lock_open_rounded : Icons.lock_rounded, t.t(b.open ? 'door_open' : 'door_shut'), (v) => _set(sv.setOpen(b, v))),
              _switch('tu_say', b.say == 'all', b.say == 'all' ? Icons.forum_rounded : Icons.campaign_rounded, t.t(b.say == 'all' ? 'say_all' : 'say_own'), (v) => _set(sv.setSay(b, v))),
              if (v.kids.isEmpty) TuNote(t.t('kids_none'), center: true),
              for (final k in v.kids) TuBar(key: ValueKey('tu_k_${k.uid}'), name: k.name, pct: k.avg(v.tasks), note: k.avg(v.tasks) == null ? t.t('r_left') : null, onTap: () => _open(KidScreen(v: v, k: k))),
            ],
          ],
        );
      },
    );
  }

  Widget _switch(String key, bool on, IconData icon, String label, ValueChanged<bool> set) => Row(children: [
        Icon(icon, size: 18, color: on ? G.green.pg : G.danger1.pg),
        const SizedBox(width: 6),
        Expanded(child: Text(label, style: tuText(13.5, color: C.hi.pg))),
        Switch(key: ValueKey(key), value: on, onChanged: set),
      ]);

  Widget _tab(String label, bool on, VoidCallback tap, String key) => SizedBox(width: double.infinity, child: TuChip(label, key: ValueKey(key), on: on, onTap: tap));
}

// ------------------------------------------------------------ काम देना

class AssignScreen extends StatefulWidget {
  const AssignScreen({super.key, required this.b, this.topic, this.phase});
  final Batch b;

  /// कमज़ोर टॉपिक से आए हों तो पहले से चुना
  final Topic? topic;
  final double? phase;
  @override
  State<AssignScreen> createState() => _AssignScreenState();
}

class _AssignScreenState extends State<AssignScreen> {
  late final AppState st = AppScope.read(context);
  late final TutorService sv = TutorService.of(st.cloud);
  late final TutorText t = TutorText.of(st);
  Manifest? _m;
  List<MockMeta> _mocks = const [];
  bool _mock = false, _busy = false, _failed = false;
  Subject? _sub;
  Topic? _topic;
  MockMeta? _paper;

  /// चुने टॉपिक में इस फ़ोन पर सच में कितने प्रश्न हैं
  int _have = 0, _n = 20, _days = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final m = await st.repo.manifest(widget.b.exam);
      final k = [for (final x in await st.repo.mocks(widget.b.exam)) if (x.n >= 1 && x.n <= 200) x];
      if (!mounted) return;
      setState(() {
        _m = m;
        _mocks = k;
        _sub = widget.topic?.chapter.subject ?? _subjects(m).firstOrNull;
      });
      if (widget.topic != null) await _pick(widget.topic!);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  List<Subject> _subjects(Manifest m) => [for (final s in m.subjects) if (s.topics.any((x) => x.q >= 5)) s];

  Future<void> _pick(Topic x) async {
    final n = (await st.repo.topicQuestions(widget.b.exam, x)).length;
    if (!mounted) return;
    setState(() {
      _topic = x;
      _sub = x.chapter.subject;
      _have = n;
      if (!_counts.contains(_n)) _n = _counts.last;
    });
  }

  List<int> get _counts {
    final l = [for (final c in const [10, 20, 30, 50]) if (c <= _have) c];
    return l.isEmpty ? [math.max(1, _have)] : l;
  }

  Future<void> _sheet<T>(String title, List<(String?, T)> items, String Function(T) name, String Function(T) sub, ValueChanged<T> pick) async {
    final r = await tuPick<T>(context, title, items, name, sub: sub);
    if (r != null && mounted) pick(r);
  }

  void _topics() {
    Chapter? last;
    _sheet<Topic>(_sub!.name(st.lang), [
      for (final x in _sub!.topics)
        if (x.q >= 5) (identical(x.chapter, last) ? null : (last = x.chapter).name(st.lang), x),
    ], (x) => x.name(st.lang), (x) => t.t('s_nq', {'n': x.q}), _pick);
  }

  void _papers() => _sheet<MockMeta>(t.t('a_mock'), [for (final x in _mocks) (null, x)], (x) => x.title(st.lang), (x) => t.t('s_nq', {'n': x.n}), (x) => setState(() => _paper = x));

  bool get _ready => _mock ? _paper != null : _topic != null && _have > 0;

  Future<void> _send() async {
    setState(() => _busy = true);
    // शीर्षक शिक्षक की चुनी भाषा में जाता है, सब बच्चों को वही दिखता है
    final e = _mock
        ? await sv.assign(widget.b, kind: 'mock', title: _paper!.title(st.lang), ref: _paper!.id, n: _paper!.n, due: sv.dueFor(_days))
        : await sv.assign(widget.b, kind: 'mcq', title: '${_topic!.chapter.subject.name(st.lang)} · ${_topic!.name(st.lang)}', ref: _topic!.id, n: _n, due: sv.dueFor(_days));
    if (!mounted) return;
    setState(() => _busy = false);
    e == null ? Navigator.pop(context, true) : toast(context, t.t(e));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final m = _m, subs = m == null ? const <Subject>[] : _subjects(m);
    final left = sv.plan == null ? 7 : sv.plan!.until.difference(st.now).inDays;
    return CommPage(
      title: t.t('give'),
      icon: Icons.assignment_add,
      phase: widget.phase,
      bottom: GameBtn(key: const ValueKey('tu_assign'), label: t.t('a_send'), icon: Icons.send_rounded, onTap: _ready && !_busy ? _send : null),
      children: [
        if (_failed) TuNote(st.s.t('aaj_content_missing'), center: true) else if (m == null) const SizedBox(height: 160, child: Loading()) else ...[
          CommSection(t.t('a_what'), color: G.orange.pg),
          Row(children: [
            Expanded(child: TuChip(t.t('a_mcq'), key: const ValueKey('tu_mcq'), on: !_mock, onTap: () => setState(() => _mock = false))),
            if (_mocks.isNotEmpty) ...[const SizedBox(width: 6), Expanded(child: TuChip(t.t('a_mock'), key: const ValueKey('tu_mock'), on: _mock, onTap: () => setState(() => _mock = true)))],
          ]),
          if (_mock) ...[
            const SizedBox(height: 6),
            GameStrip(key: const ValueKey('tu_paper'), color: _paper == null ? G.orange : G.green, height: 44, titleLines: 2, title: _paper?.title(st.lang) ?? t.t('a_pick_mock'), sub: _paper == null ? null : t.t('s_nq', {'n': _paper!.n}), trailing: const StripGo(color: G.orange), onTap: _papers),
          ] else ...[
            CommSection(t.t('a_sub'), color: G.orange.pg),
            TuChips<Subject>(
                items: subs,
                value: _sub,
                label: (x) => x.name(st.lang),
                onPick: (x) => setState(() {
                      _sub = x;
                      _topic = null;
                    })),
            CommSection(t.t('a_topic'), color: G.orange.pg),
            GameStrip(key: const ValueKey('tu_topic'), color: _topic == null ? G.orange : G.green, height: 44, titleLines: 2, title: _topic?.name(st.lang) ?? t.t('a_pick'), sub: _topic?.chapter.name(st.lang), trailing: const StripGo(color: G.orange), onTap: _sub == null ? null : _topics),
            if (_topic != null) ...[
              CommSection(t.t('a_n'), color: G.orange.pg),
              TuChips<int>(items: _counts, value: _n, label: (x) => '$x', onPick: (x) => setState(() => _n = x)),
            ],
          ],
          CommSection(t.t('a_due'), color: G.orange.pg),
          TuChips<int>(items: [for (final d in const [0, 1, 3, 7]) if (d <= left || d == 0) d], value: _days <= left ? _days : 0, label: (d) => t.t('d$d'), onPick: (d) => setState(() => _days = d)),
          if (_ready) TuNote(t.t('a_same', {'n': _mock ? _paper!.n : _n})),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ एक काम का नतीजा

class TaskResultScreen extends StatefulWidget {
  const TaskResultScreen({super.key, required this.v, required this.w, this.phase});
  final BatchView v;
  final TutorTask w;
  final double? phase;
  @override
  State<TaskResultScreen> createState() => _TaskResultScreenState();
}

class _TaskResultScreenState extends State<TaskResultScreen> {
  late final AppState st = AppScope.read(context);
  late final TutorService sv = TutorService.of(st.cloud);
  late final TutorText t = TutorText.of(st);
  late final Future<Map<String, Question>> _qs = sv.questionsOf(widget.w);

  Future<void> _remind(List<Kid> left) async {
    final w = widget.w;
    final msg = t.t('r_msg', {'g': widget.v.b.name, 'w': w.title, 'd': tuDay(st, w.due), 'k': left.map((k) => k.name).join(', ')});
    try {
      await SharePlus.instance.share(ShareParams(text: msg));
    } catch (_) {
      if (mounted) toast(context, st.s.t('cx_invite_fail'));
    }
  }

  Future<void> _drop() async {
    if (!await confirm(context, t.t('del'), t.t('del_b'), t.t('yes_del')) || !mounted) return;
    final e = await sv.dropTask(widget.v.b, widget.w);
    if (!mounted) return;
    e == null ? Navigator.pop(context, true) : toast(context, t.t(e));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final v = widget.v, w = widget.w, done = v.done(w)..sort((a, b) => b.r[w.id]!.pct.compareTo(a.r[w.id]!.pct)), left = v.left(w);
    final sec = done.isEmpty ? 0 : done.map((k) => k.r[w.id]!.sec).reduce((a, b) => a + b) ~/ done.length;
    final worst = v.worst(w);
    return CommPage(
      title: t.t('r_t'),
      icon: Icons.fact_check_rounded,
      phase: widget.phase,
      bottom: left.isNotEmpty
          ? GameBtn(key: const ValueKey('tu_remind'), label: t.t('r_remind', {'n': left.length}), icon: Icons.campaign_rounded, onTap: () => _remind(left))
          : done.isEmpty ? null : GameBtn(key: const ValueKey('tu_share'), label: t.t('share_g'), icon: Icons.share_rounded, onTap: () => _share(done, left)),
      children: [
        Text(w.title, textAlign: TextAlign.center, style: tuText(16, color: C.hi.pg, w: FontWeight.w800)),
        const SizedBox(height: 6),
        TuStats([
          ('${done.length}/${v.kids.length}', t.t('r_done'), left.isEmpty ? G.green : G.orange),
          (v.avg(w) == null ? '-' : '${v.avg(w)}%', t.t('r_avg'), v.avg(w) == null ? tuSoft : tuMark(v.avg(w)!)),
          (done.isEmpty ? '-' : t.t('min', {'n': math.max(1, (sec / 60).round())}), t.t('r_time'), G.cyan),
        ]),
        if (worst.isNotEmpty) ...[
          CommSection(t.t('r_worst'), color: G.danger1.pg),
          FutureBuilder<Map<String, Question>>(
            future: _qs,
            builder: (context, snap) => Column(children: [
              for (final (id, n) in worst) _question(snap.data?[id], n, wait: !snap.hasData),
            ]),
          ),
        ],
        if (done.isNotEmpty) CommSection(t.t('r_kids'), color: G.green.pg, count: done.length),
        for (final k in done) TuBar(name: k.name, pct: k.r[w.id]!.pct, note: k.r[w.id]!.at?.isAfter(w.due) == true ? t.t('late') : null, onTap: () => _kid(k)),
        if (left.isNotEmpty) CommSection(t.t('r_left'), color: G.danger1.pg, count: left.length),
        for (final k in left) TuBar(name: k.name, note: '-', onTap: () => _kid(k)),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          if (done.isNotEmpty && left.isNotEmpty) TuLink(t.t('share_g'), key: const ValueKey('tu_share'), icon: Icons.share_rounded, color: G.orange, onTap: () => _share(done, left)) else const SizedBox.shrink(),
          TuLink(t.t('del'), key: const ValueKey('tu_del'), icon: Icons.delete_outline_rounded, color: G.danger1, onTap: _drop),
        ]),
      ],
    );
  }

  Future<void> _kid(Kid k) async {
    final r = await Navigator.push<Object?>(context, page(KidScreen(v: widget.v, k: k)));
    if (r != null && mounted) Navigator.pop(context, r);
  }

  void _share(List<Kid> done, List<Kid> left) => Navigator.push(
        context,
        page(ReportScreen(b: widget.v.b, title: widget.w.title, rows: [for (final k in done) (k.name, k.r[widget.w.id]!.pct, null), for (final k in left) (k.name, null, t.t('r_left'))])),
      );

  Widget _question(Question? q, int n, {required bool wait}) {
    final opts = q?.options(q.showLang(st.lang));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: CommCard(
        color: G.danger1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(wait ? '…' : q == null ? t.t('r_q_gone') : questionHead(q, st.lang), maxLines: 4, overflow: TextOverflow.ellipsis, style: tuText(14, w: FontWeight.w700, h: 1.3)),
          const SizedBox(height: 3),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(opts == null ? '' : t.t('r_ans', {'a': opts.elementAtOrNull(q!.answer) ?? ''}), style: tuText(13, color: G.readable(G.green), w: FontWeight.w700))),
            Text(t.t('r_wrong', {'n': n}), style: tuText(12.5, color: G.readable(G.danger1))),
          ]),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ एक बच्चा

class KidScreen extends StatefulWidget {
  const KidScreen({super.key, required this.v, required this.k, this.phase});
  final BatchView v;
  final Kid k;
  final double? phase;
  @override
  State<KidScreen> createState() => _KidScreenState();
}

class _KidScreenState extends State<KidScreen> {
  late final AppState st = AppScope.read(context);
  late final TutorService sv = TutorService.of(st.cloud);
  late final TutorText t = TutorText.of(st);
  late final List<TutorTask> _done = [for (final w in widget.v.tasks) if (widget.k.r.containsKey(w.id)) w];
  late final Future<List<(Topic, int)>> _weak = _find();

  /// ग़लत और छूटे प्रश्न टॉपिक-वार, ज़्यादा पहले
  Future<List<(Topic, int)>> _find() async {
    final c = <String, int>{};
    for (final w in _done.take(10)) {
      final qs = await sv.questionsOf(w);
      for (final id in widget.k.r[w.id]!.w) {
        final x = qs[id]?.topic;
        if (x != null) c[x] = (c[x] ?? 0) + 1;
      }
    }
    if (c.isEmpty) return const [];
    final m = await st.repo.manifest(widget.v.b.exam);
    return ([for (final e in c.entries) if (m.topicById[e.key] case final Topic x) (x, e.value)]..sort((a, b) => b.$2.compareTo(a.$2))).take(3).toList();
  }

  Future<void> _out() async {
    final k = widget.k;
    if (!await confirm(context, t.t('k_out_q', {'n': k.name}), t.t('k_out_b'), t.t('yes_del')) || !mounted) return;
    final e = await sv.removeKid(widget.v.b, k.uid);
    if (!mounted) return;
    e == null ? Navigator.pop(context, true) : toast(context, t.t(e));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final k = widget.k, avg = k.avg(_done);
    return FutureBuilder<List<(Topic, int)>>(
      future: _weak,
      builder: (context, snap) {
        final weak = snap.data ?? const <(Topic, int)>[];
        return CommPage(
          title: k.name,
          icon: Icons.person_rounded,
          phase: widget.phase,
          bottom: weak.isNotEmpty && sv.canTeach ? GameBtn(key: const ValueKey('tu_weak'), label: t.t('k_give'), icon: Icons.assignment_add, onTap: () => Navigator.pop(context, weak.first.$1)) : null,
          children: [
            TuStats([
              ('${_done.length}/${widget.v.tasks.length}', t.t('tab_work'), G.orange),
              (avg == null ? '-' : '$avg%', t.t('r_avg'), avg == null ? tuSoft : tuMark(avg)),
            ]),
            if (_done.isEmpty) TuNote(t.t('k_none'), center: true),
            if (_done.isNotEmpty) CommSection(t.t('k_last'), color: G.green.pg),
            for (final w in _done.take(8)) TuBar(name: w.title, pct: k.r[w.id]!.pct),
            if (weak.isNotEmpty) CommSection(t.t('k_weak'), color: G.danger1.pg),
            for (final (x, n) in weak) TuBar(name: x.name(st.lang), note: t.t('k_weak_n', {'n': n})),
            TuNote(t.t('k_priv')),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              if (_done.isNotEmpty) TuLink(t.t('share_g'), key: const ValueKey('tu_share'), icon: Icons.share_rounded, color: G.orange, onTap: () => Navigator.push(context, page(ReportScreen(b: widget.v.b, title: k.name, rows: [for (final w in _done.take(10)) (w.title, k.r[w.id]!.pct, null)], foot: weak.isEmpty ? null : '${t.t('k_weak')}: ${weak.map((x) => x.$1.name(st.lang)).join(', ')}')))) else const SizedBox.shrink(),
              TuLink(t.t('k_out'), key: const ValueKey('tu_out'), icon: Icons.person_remove_rounded, color: G.danger1, onTap: _out),
            ]),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ भेजने वाली तस्वीर

/// जो दिख रहा है वही तस्वीर बनती है (लंबी सूची भी पूरी); "ALFA ACADEMY" वॉटरमार्क हटता नहीं
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.b, required this.title, required this.rows, this.foot, this.phase});
  final Batch b;
  final String title;
  final String? foot;
  final List<(String, int?, String?)> rows;
  final double? phase;
  @override
  State<ReportScreen> createState() => ReportScreenState();
}

class ReportScreenState extends State<ReportScreen> {
  final _key = GlobalKey();
  bool _busy = false;

  /// टेस्ट: बनी फ़ाइल
  String? lastPath;

  Future<void> share() async {
    if (_busy) return;
    final st = AppScope.read(context);
    setState(() => _busy = true);
    try {
      final box = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await box.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final f = File('${(await ShotFrame.tempDir()).path}/oprep_group_report.png');
      await f.writeAsBytes(png!.buffer.asUint8List(), flush: true);
      lastPath = f.path;
      await shareFiles([XFile(f.path, mimeType: 'image/png')], '${widget.b.name} · ${widget.title}');
    } catch (_) {
      if (mounted) toast(context, st.s.t('sc_fail'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), t = TutorText.of(st), b = widget.b;
    return CommPage(
      title: t.t('share_g'),
      icon: Icons.share_rounded,
      phase: widget.phase,
      bottom: GameBtn(key: const ValueKey('tu_share_go'), label: t.t('share_g'), icon: Icons.share_rounded, onTap: _busy ? null : share),
      children: [
        SingleChildScrollView(
          primary: false,
          child: RepaintBoundary(
            key: _key,
            child: Container(
              color: const Duo(0xFF0B1030, 0xFFFFFDF6, 0xFFFFFFFF),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Stack(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(widget.title, textAlign: TextAlign.center, style: tuText(18, w: FontWeight.w800)),
                  Text('${b.name} · ${t.t('by', {'t': b.tname})} · ${st.now.day} ${st.s.t('mo_${st.now.month}')}', textAlign: TextAlign.center, style: tuText(13, color: tuSoft)),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1, color: G.gold2)),
                  for (final (n, p, x) in widget.rows) TuBar(name: n, pct: p, note: x),
                  if (widget.foot != null) TuNote(widget.foot!, color: G.readable(G.danger1), card: true),
                  const SizedBox(height: 6),
                  Text('ALFA ACADEMY · OPrep', textAlign: TextAlign.center, style: tuText(13, color: G.gold2, w: FontWeight.w800)),
                ]),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(child: Transform.rotate(angle: -.45, child: FittedBox(child: Text('ALFA ACADEMY', style: tuText(40, color: C.hi.withValues(alpha: .08), w: FontWeight.w800))))),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}
