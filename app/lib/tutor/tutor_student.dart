// छात्र की ओर: जुड़ने से पहले साफ़ "शिक्षक को क्या दिखेगा", फिर दिया काम और अपना नतीजा
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/pro_access.dart';
import '../screens/test_runner.dart' show startTest;
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/premium_gate.dart' show ensurePremium;
import 'tutor_chat.dart';
import 'tutor_service.dart';
import 'tutor_text.dart';
import 'tutor_ui.dart';

class JoinSheet extends StatefulWidget {
  const JoinSheet({super.key, required this.b});
  final Batch b;
  @override
  State<JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<JoinSheet> {
  late final AppState st = AppScope.read(context);
  late final _name = TextEditingController(text: st.profile.name);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (!await ensurePremium(context) || !mounted) return;
    setState(() => _busy = true);
    final e = await TutorService.of(st.cloud).join(widget.b, _name.text);
    if (!mounted) return;
    setState(() => _busy = false);
    e == null ? Navigator.pop(context, true) : toast(context, TutorText.of(st).t(e));
  }

  @override
  Widget build(BuildContext context) {
    final t = TutorText.of(st), b = widget.b;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle(b.name, icon: Icons.co_present_rounded),
          Text('${t.t('by', {'t': b.tname})} · ${st.examName(b.exam)}', textAlign: TextAlign.center, style: tuText(14, color: tuSoft)),
          CommSection(t.t('j_sees'), color: G.orange),
          for (final k in const ['j_1', 'j_2', 'j_3'])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.visibility_rounded, size: 17, color: G.orange),
                const SizedBox(width: 8),
                Expanded(child: Text(t.t(k), style: tuText(14, w: FontWeight.w600, h: 1.3))),
              ]),
            ),
          TuNote(t.t('j_no'), card: true),
          if (!ProAccess.unlocked) TuNote(t.t('j_pro'), card: true),
          TextField(key: const ValueKey('tu_myname'), controller: _name, maxLength: 40, style: tuText(16), decoration: commInputDeco(t.t('j_name'), counter: '')),
          const SizedBox(height: 10),
          GameBtn(key: const ValueKey('tu_yes'), label: t.t('j_yes'), icon: Icons.check_rounded, onTap: _busy ? null : _go),
        ]),
      ),
    );
  }
}

class MyBatchScreen extends StatefulWidget {
  const MyBatchScreen({super.key, required this.b, this.phase});
  final Batch b;
  final double? phase;
  @override
  State<MyBatchScreen> createState() => _MyBatchScreenState();
}

class _MyBatchScreenState extends State<MyBatchScreen> {
  late final AppState st = AppScope.read(context);
  late final TutorService sv = TutorService.of(st.cloud);
  late Future<(List<TutorTask>, Kid)?> _f = sv.myWork(widget.b);

  @override
  void initState() {
    super.initState();
    sv.addListener(_again); // नतीजा जमा होते ही पन्ना ताज़ा
  }

  @override
  void dispose() {
    sv.removeListener(_again);
    super.dispose();
  }

  void _again() {
    if (mounted) setState(() => (_f = sv.myWork(widget.b)).ignore());
  }

  Future<void> _start(TutorTask w) async {
    if (!await ensurePremium(context)) return;
    final spec = await sv.spec(widget.b, w);
    if (!mounted) return;
    if (spec == null) return toast(context, TutorText.of(st).t('s_old'));
    await startTest(context, () async => spec, tag: w.id);
  }

  Future<void> _leave() async {
    final t = TutorText.of(st);
    if (!await confirm(context, t.t('s_leave_q'), t.t('s_leave_b'), t.t('s_leave')) || !mounted) return;
    final e = await sv.leave(widget.b);
    if (!mounted) return;
    e == null ? Navigator.pop(context) : toast(context, t.t(e));
  }

  Future<void> _report() async {
    final t = TutorText.of(st);
    final ok = await st.cloud.report(kind: 'tutor', target: widget.b.owner, gid: widget.b.id, text: '${widget.b.name} / ${widget.b.tname}');
    if (mounted) toast(context, t.t(ok ? 's_report_ok' : 'e_offline'));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final t = TutorText.of(st), b = widget.b;
    return FutureBuilder<(List<TutorTask>, Kid)?>(
      future: _f,
      builder: (context, snap) {
        final d = snap.data;
        final todo = [for (final w in d?.$1 ?? const <TutorTask>[]) if (!d!.$2.r.containsKey(w.id)) w];
        final done = [for (final w in d?.$1 ?? const <TutorTask>[]) if (d!.$2.r.containsKey(w.id)) w];
        return CommPage(
          title: b.name,
          icon: Icons.co_present_rounded,
          phase: widget.phase,
          children: [
            Text('${t.t('by', {'t': b.tname})} · ${st.examName(b.exam)}', textAlign: TextAlign.center, style: tuText(14, color: tuSoft.pg)),
            if (snap.connectionState != ConnectionState.done && d == null)
              const SizedBox(height: 160, child: Loading())
            else if (d == null) ...[
              TuNote(t.t('e_${sv.error ?? 'offline'}'), center: true),
              Center(child: TuLink(t.t('retry'), icon: Icons.refresh_rounded, onTap: _again)),
            ] else ...[
              TutorChatStrip(b: b, myName: d.$2.name),
              if (d.$1.isEmpty) TuNote(t.t('s_none'), center: true),
              if (todo.isNotEmpty) CommSection(t.t('s_todo'), color: G.orange.pg, count: todo.length),
              for (final (i, w) in todo.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: CommCard(
                    color: G.orange,
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(w.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: tuText(15, w: FontWeight.w800)),
                          Text('${t.t('s_nq', {'n': w.n})} · ${w.due.isBefore(st.now) ? t.t('over') : t.t('due', {'d': tuDay(st, w.due)})}', style: tuText(12.5, color: w.due.isBefore(st.now) ? G.readable(G.danger1) : tuSoft)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(width: 118, child: GameBtn(key: ValueKey('tu_start_${w.id}'), label: t.t('s_start'), kind: i == 0 ? GameBtnKind.gold : GameBtnKind.dark, color: G.orange, onTap: () => _start(w))),
                    ]),
                  ),
                ),
              if (done.isNotEmpty) CommSection(t.t('s_done'), color: G.green.pg, count: done.length),
              for (final w in done) TuBar(name: w.title, pct: d.$2.r[w.id]!.pct, note: '${d.$2.r[w.id]!.s}/${d.$2.r[w.id]!.n}'),
              if (sv.waiting(b.id)) TuNote(t.t('s_wait')),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                TuLink(t.t('s_report'), key: const ValueKey('tu_report'), icon: Icons.flag_outlined, onTap: _report),
                TuLink(t.t('s_leave'), key: const ValueKey('tu_leave'), icon: Icons.logout_rounded, color: G.danger1, onTap: _leave),
              ]),
            ],
          ],
        );
      },
    );
  }
}
