// "ऑनलाइन पढ़ाइए": शिक्षक और छात्र का एक ही दरवाज़ा (कम्युनिटी टैब की पट्टी)। शिक्षक ग्रुप बनाता है, छात्र कोड से जुड़ता है।
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/flavor.dart';
import '../screens/cloud_ui.dart' show googleLogin;
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/premium_gate.dart' show PremiumScreen;
import 'tutor_group.dart';
import 'tutor_service.dart';
import 'tutor_student.dart';
import 'tutor_text.dart';
import 'tutor_ui.dart';

/// ऐप में कहीं से भी शिक्षक मोड खोलने का एक ही रास्ता
Future<void> openTutor(BuildContext context) async {
  final st = AppScope.read(context);
  if (!st.cloud.signedIn) return googleLogin(context);
  if (st.cloud.isMinor) return toast(context, TutorText.of(st).t('e_minor'));
  await Navigator.push(context, page(const TutorHome()));
}

/// कम्युनिटी टैब की पट्टी; स्विच बंद हो तो कुछ नहीं
class TutorDoor extends StatelessWidget {
  const TutorDoor({super.key, this.on = tutorOn});
  final bool on;
  @override
  Widget build(BuildContext context) {
    if (!on) return const SizedBox.shrink();
    final t = TutorText.of(AppScope.of(context));
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: GameStrip(
        key: const ValueKey('cm_tutor'),
        color: G.orange,
        height: 46,
        lead: const Icon(Icons.co_present_rounded, size: 22, color: G.orange),
        title: t.t('door'),
        sub: t.t('door_s'),
        trailing: const StripGo(color: G.orange),
        onTap: () => openTutor(context),
      ),
    );
  }
}

class TutorHome extends StatefulWidget {
  const TutorHome({super.key, this.phase});
  final double? phase;
  @override
  State<TutorHome> createState() => _TutorHomeState();
}

class _TutorHomeState extends State<TutorHome> {
  late final TutorService sv = TutorService.of(AppScope.read(context).cloud);

  @override
  void initState() {
    super.initState();
    sv.load();
  }

  Future<void> _new() async {
    final b = await showCommSheet<Batch>(context, builder: (c) => const NewBatchSheet());
    if (b != null && mounted) await Navigator.push(context, page(InviteScreen(b: b)));
  }

  Future<void> _join() async {
    final st = AppScope.read(context), t = TutorText.of(st);
    final r = await showCommInput(context, title: t.t('j_t'), icon: Icons.vpn_key_rounded, fields: [CommField(t.t('j_code'), maxLength: 6, caps: true)], button: t.t('j_next'), buttonIcon: Icons.arrow_forward_rounded);
    if (r == null || r.first.trim().isEmpty || !mounted) return;
    final b = await sv.peek(r.first);
    if (!mounted) return;
    if (b == null) return toast(context, t.t(sv.error == null ? 'e_code' : 'e_${sv.error}'));
    final ok = await showCommSheet<bool>(context, builder: (c) => JoinSheet(b: b));
    if (ok != true || !mounted) return;
    toast(context, t.t('j_ok'));
    final j = sv.joined.where((x) => x.id == b.id).firstOrNull;
    if (j != null) await Navigator.push(context, page(MyBatchScreen(b: j)));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), t = TutorText.of(st);
    return ListenableBuilder(
      listenable: sv,
      builder: (context, _) {
        final p = sv.plan;
        final teach = sv.canTeach || sv.mine.isNotEmpty;
        final n = GameBtn(key: const ValueKey('tu_new'), label: t.t('new'), icon: Icons.add_rounded, onTap: _new);
        final j = GameBtn(key: const ValueKey('tu_join'), label: t.t('join'), icon: Icons.vpn_key_rounded, kind: sv.canTeach ? GameBtnKind.dark : GameBtnKind.gold, color: G.orange, onTap: _join);
        return CommPage(
          title: t.t('door'),
          icon: Icons.co_present_rounded,
          phase: widget.phase,
          bottom: !sv.loaded ? null : (sv.canTeach ? Row(children: [Expanded(child: j), const SizedBox(width: 8), Expanded(child: n)]) : j),
          children: [
            if (!sv.loaded && sv.error == null) const SizedBox(height: 160, child: Loading())
            else if (!sv.loaded) ...[
              TuNote(t.t('e_${sv.error}'), center: true),
              Center(child: TuLink(t.t('retry'), icon: Icons.refresh_rounded, onTap: sv.load)),
            ] else ...[
              if (p != null) CommHint(_planLine(st, t, p), key: const ValueKey('tu_plan'), icon: p.activeAt(st.now) ? Icons.event_available_rounded : Icons.event_busy_rounded, color: p.activeAt(st.now) ? G.green : G.danger1),
              if (teach) ...[
                CommSection(t.t('mine'), color: G.orange.pg, count: sv.mine.length),
                if (sv.mine.isEmpty) TuNote(t.t('h_teach')),
                for (final b in sv.mine) _strip(st, b, st.examName(b.exam), () => Navigator.push(context, page(BatchScreen(b: b))).then((_) => sv.load())),
              ],
              CommSection(t.t('joined'), color: G.green.pg, count: sv.joined.isEmpty ? null : sv.joined.length),
              if (sv.joined.isEmpty) TuNote(t.t('h_learn')),
              for (final b in sv.joined) _strip(st, b, t.t('by', {'t': b.tname}), () => Navigator.push(context, page(MyBatchScreen(b: b))).then((_) => sv.load()), color: G.green),
              if (!sv.canTeach) ...[
                const SizedBox(height: 10),
                if (p == null) TuNote(t.t('plan_none')),
                // दाम और भुगतान केवल सीधे APK में (Play की शर्त)
                if (Flavor.isDirect) TuLink(t.t('plan_ask'), key: const ValueKey('tu_ask'), icon: Icons.info_outline_rounded, color: G.orange, onTap: () => Navigator.push(context, page(const PremiumScreen()))),
              ],
            ],
          ],
        );
      },
    );
  }

  String _planLine(AppState st, TutorText t, TutorPlan p) {
    if (!p.activeAt(st.now)) return t.t('plan_end');
    final d = p.daysLeft(st.now);
    return t.t(d <= 1 ? 'plan_last' : 'plan_ok', {'d': d, 'u': p.used, 'c': p.cap});
  }

  Widget _strip(AppState st, Batch b, String sub, VoidCallback open, {Color color = G.orange}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: GameStrip(key: ValueKey('tu_b_${b.id}'), color: color, height: 46, lead: Icon(Icons.groups_rounded, size: 22, color: color), title: b.name, sub: sub, trailing: StripGo(color: color), onTap: open),
      );
}

// ------------------------------------------------------------ नया ग्रुप

class NewBatchSheet extends StatefulWidget {
  const NewBatchSheet({super.key});
  @override
  State<NewBatchSheet> createState() => _NewBatchSheetState();
}

class _NewBatchSheetState extends State<NewBatchSheet> {
  late final AppState st = AppScope.read(context);
  final _name = TextEditingController();
  late final _tname = TextEditingController(text: st.profile.name);
  late String _exam = st.exam;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _tname.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    setState(() => _busy = true);
    final sv = TutorService.of(st.cloud);
    final e = await sv.create(_name.text, _tname.text, _exam);
    if (!mounted) return;
    setState(() => _busy = false);
    e == null ? Navigator.pop(context, sv.mine.first) : toast(context, TutorText.of(st).t(e));
  }

  @override
  Widget build(BuildContext context) {
    final t = TutorText.of(st);
    final exams = [for (final e in st.exams) if (st.examAvailable(e.id)) e.id];
    exams.sort((a, b) => (st.profile.exams.contains(b) ? 1 : 0) - (st.profile.exams.contains(a) ? 1 : 0));
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle(t.t('new'), icon: Icons.group_add_rounded),
          TextField(key: const ValueKey('tu_name'), controller: _name, maxLength: 40, style: tuText(16), decoration: commInputDeco(t.t('g_name'), counter: '')),
          const SizedBox(height: 8),
          TuNote(t.t('g_tname'), card: true),
          TextField(key: const ValueKey('tu_tname'), controller: _tname, maxLength: 40, style: tuText(16), decoration: commInputDeco(t.t('g_tname'), counter: '')),
          const SizedBox(height: 6),
          TuNote(t.t('g_exam'), card: true),
          GameStrip(
            key: const ValueKey('tu_exam'),
            color: G.orange,
            height: 40,
            titleLines: 2,
            title: st.examName(_exam),
            trailing: const StripGo(color: G.orange),
            onTap: () async {
              final v = await tuPick<String>(context, t.t('g_exam'), [for (final e in exams) (null, e)], st.examName);
              if (v != null && mounted) setState(() => _exam = v);
            },
          ),
          const SizedBox(height: 12),
          GameBtn(key: const ValueKey('tu_make'), label: t.t('g_make'), icon: Icons.check_rounded, onTap: _busy ? null : _make),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ न्योता

Future<void> sendInvite(BuildContext context, Batch b) async {
  final st = AppScope.read(context);
  try {
    await SharePlus.instance.share(ShareParams(text: TutorText.of(st).t('inv_msg', {'t': b.tname, 'g': b.name, 'c': b.code})));
  } catch (_) {
    if (context.mounted) toast(context, st.s.t('cx_invite_fail'));
  }
}

class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key, required this.b, this.phase});
  final Batch b;
  final double? phase;
  @override
  Widget build(BuildContext context) {
    final t = TutorText.of(AppScope.of(context));
    return CommPage(
      title: t.t('inv_t'),
      icon: Icons.group_add_rounded,
      phase: phase,
      bottom: GameBtn(key: const ValueKey('tu_send'), label: t.t('inv_send'), icon: Icons.share_rounded, onTap: () => sendInvite(context, b)),
      children: [
        CommCard(
          color: G.orange,
          child: Column(children: [
            Text(b.name, textAlign: TextAlign.center, style: tuText(17, w: FontWeight.w800)),
            const SizedBox(height: 4),
            SelectableText(b.code, key: const ValueKey('tu_code'), style: numStyle(34, color: G.gold2)),
          ]),
        ),
        TuNote(t.t('inv_h'), color: C.hi),
        TuNote(t.t('inv_18')),
      ],
    );
  }
}
