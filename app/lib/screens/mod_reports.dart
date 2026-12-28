// संचालक का पन्ना (निदेशक, 28 दिसं 2026): कौन-सी रिपोर्ट, किस पर, सबूत, और तीन फ़ैसले: हटाओ · रोक दो · कुछ नहीं।
// केवल निदेशक के खाते में दिखता है; सर्वर भी हर पढ़ाई और हर फ़ैसले पर वही जाँचता है (firestore.rules: isMod)।
import 'package:material_ui/material_ui.dart';

import '../cloud/doc_store.dart' show CloudError, cloudErrorKey;
import '../cloud/inbox_service.dart';
import '../cloud/mod_service.dart';
import '../cloud/notify_service.dart' show modWhy;
import '../cloud/qa_logic.dart' show qaAgo;
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';

/// कम्युनिटी टैब की पट्टी (केवल संचालक को)
class ModStrip extends StatelessWidget {
  const ModStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (!ModService.allowed(st.cloud)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 4),
      child: ListenableBuilder(
        listenable: InboxService.of(st),
        builder: (context, _) => CommStrip(
        key: const ValueKey('cm_mod'),
        color: G.orange,
        height: 36,
        lead: const CommHexIcon(Icons.flag_rounded, color: G.orange, size: 25),
        title: st.s.t('md_strip'),
        trailing: commGo(G.orange, badge: InboxService.of(st).items.where((i) => i.kind == InboxKind.report && !i.read).length),
        onTap: () => Navigator.push(context, page(const ModReportsScreen())),
      )),
    );
  }
}

class ModReportsScreen extends StatefulWidget {
  const ModReportsScreen({super.key, this.phase});
  final double? phase;
  @override
  State<ModReportsScreen> createState() => _ModReportsScreenState();
}

class _ModReportsScreenState extends State<ModReportsScreen> {
  late final mod = ModService(AppScope.read(context).cloud);
  int tab = 0;
  List<ModReport>? _reports;
  List<BanRow> _bans = const [];
  final Map<String, Future<ModProof>> _proof = {};
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await mod.reports();
      final b = await mod.bans();
      if (!mounted) return;
      InboxService.of(AppScope.read(context)).markWhere((i) => i.kind == InboxKind.report); // पन्ना खुला = देख लीं
      setState(() {
        _reports = r;
        _bans = b;
        _err = null;
        _proof.clear();
      });
    } on CloudError catch (e) {
      if (mounted) setState(() => _err = cloudErrorKey(e));
    }
  }

  Future<void> _decide(ModReport r, ModProof p, {bool remove = false, DateTime? until, bool reporter = false, required String ok}) async {
    final s = AppScope.read(context).s;
    final e = await mod.decide(r, p, remove: remove, banUntil: until, banReporter: reporter);
    if (!mounted) return;
    toast(context, s.t(e ?? ok));
    if (e == null) await _load();
  }

  Future<void> _ban(ModReport r, ModProof p) async {
    final now = AppScope.read(context).now;
    final x = await showCommSheet<(int, bool, bool)>(context, builder: (_) => _BanSheet(name: p.author == mod.cloud.uid ? null : p.name, reporter: r.reporter == mod.cloud.uid ? null : p.reporter, canRemove: r.canRemove && p.path != null, fake: _state(r, p) == 'md_diff'));
    if (x == null || !mounted) return;
    await _decide(r, p, remove: x.$2, reporter: x.$3, until: x.$1 == 0 ? ModService.forever : now.add(Duration(days: x.$1)), ok: 'md_ok_ban');
  }

  Future<void> _unban(BanRow b) async {
    final s = AppScope.read(context).s;
    final e = await mod.unban(b.uid);
    if (!mounted) return;
    toast(context, s.t(e ?? 'md_ok_un'));
    if (e == null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final all = _reports;
    final open = [for (final r in all ?? const <ModReport>[]) if (r.done == null) r];
    final done = [for (final r in all ?? const <ModReport>[]) if (r.done != null) r];
    Widget pick(int i, String k, int n) => CommPick(key: ValueKey('md_tab_$i'), label: n > 0 ? '${s.t(k)} $n' : s.t(k), selected: tab == i, color: G.orange, onTap: () => setState(() => tab = i));
    return CommPage(
      title: s.t('md_t'),
      icon: Icons.flag_rounded,
      phase: widget.phase,
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [pick(0, 'md_open', open.length), pick(1, 'md_done', 0), pick(2, 'md_bans', _bans.length)]),
        const SizedBox(height: 8),
        if (_err != null)
          EmptyNote(s.t(_err!), icon: Icons.cloud_off_rounded)
        else if (all == null)
          const Padding(padding: EdgeInsets.only(top: 40), child: Loading())
        else if (tab == 2) ...[
          for (final b in _bans) _BanStrip(b, onUnban: () => _unban(b)),
          if (_bans.isEmpty) EmptyNote(s.t('md_none_ban'), icon: Icons.verified_user_rounded),
        ] else ...[
          for (final r in tab == 0 ? open : done)
            _ReportCard(
              key: ValueKey('md_${r.id}'),
              r: r,
              proof: _proof[r.id] ??= mod.proof(r),
              onRemove: (p) => _decide(r, p, remove: true, ok: 'md_ok_del'),
              onBan: (p) => _ban(r, p),
              onNothing: (p) => _decide(r, p, ok: 'md_ok_none'),
            ),
          if ((tab == 0 ? open : done).isEmpty) EmptyNote(s.t(tab == 0 ? 'md_none' : 'md_none_done'), icon: Icons.verified_user_rounded),
        ],
      ],
    );
  }
}

String _norm(String t) => t.replaceAll(RegExp(r'\s+'), ' ').trim();

/// "[why]" सवाल-जवाब की रिपोर्ट का अंदरूनी निशान है
String _said(ModReport r) => r.text.replaceFirst(RegExp(r'^\[\w+\] '), '');

/// सबूत का हाल: md_same (मिला) | md_diff (नहीं मिला) | md_gone | md_claim (केवल छात्र का चित्र) | null
String? _state(ModReport r, ModProof p) {
  if (!r.canRemove) return r.img == null ? null : 'md_claim';
  if (p.path == null) return 'md_gone';
  final t = p.text;
  return t == null ? null : (_norm(_said(r)).contains(_norm(t)) ? 'md_same' : 'md_diff');
}

const _body = TextStyle(fontFamily: 'Mukta', fontSize: 14.5, color: C.hi, height: 1.35);
const _small = TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: C.muted, height: 1.3);

class _ReportCard extends StatelessWidget {
  const _ReportCard({super.key, required this.r, required this.proof, required this.onRemove, required this.onBan, required this.onNothing});
  final ModReport r;
  final Future<ModProof> proof;
  final void Function(ModProof) onRemove, onBan, onNothing;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final (ak, an) = qaAgo(r.at ?? st.now, st.now);
    final ago = s.f(ak == 'qa_ago_day' && an == 1 ? 'qa_ago_day1' : ak, {'n': an});
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4),
      child: CommCard(
        color: G.orange,
        child: FutureBuilder<ModProof>(
          future: proof,
          builder: (context, snap) {
            final p = snap.data;
            final who = p?.name;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Wrap(spacing: 5, runSpacing: 4, children: [CommTag(s.t('md_k_${r.kind}'), color: G.cyan), if (modWhy(s, r) != s.t('md_k_${r.kind}')) CommTag(modWhy(s, r), color: G.red)])),
                Text(ago, style: _small),
              ]),
              const SizedBox(height: 4),
              if (p != null && r.onPerson) Text(who == null ? s.t('md_gone_user') : s.f('md_on', {'u': who}), style: _body.copyWith(fontWeight: FontWeight.w800, fontSize: 16)),
              ..._evidence(context, p, snap.hasError),
              if (p?.reporter != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(s.f('md_by', {'u': p!.reporter!}), style: _small)),
              const SizedBox(height: 6),
              if (r.done != null)
                Align(alignment: Alignment.centerLeft, child: CommTag(s.t('md_r_${r.done}'), color: r.done == 'none' ? G.muted : G.green, icon: Icons.check_rounded))
              else if (p != null)
                Row(children: [
                  if (r.canRemove && p.path != null) ...[
                    Expanded(child: GameBtn(key: ValueKey('md_del_${r.id}'), label: s.t('md_del'), icon: Icons.delete_rounded, kind: GameBtnKind.danger, height: 34, onTap: () => onRemove(p))),
                    const SizedBox(width: 6),
                  ],
                  // अपने ऊपर रोक नहीं (सर्वर भी मना करता है); मिटे खाते पर रोक का मतलब नहीं
                  if (r.onPerson && ((who != null && p.author != st.cloud.uid) || p.reporter != null)) ...[
                    Expanded(child: GameBtn(key: ValueKey('md_ban_${r.id}'), label: s.t('md_ban'), icon: Icons.block_rounded, kind: GameBtnKind.gold, height: 34, onTap: () => onBan(p))),
                    const SizedBox(width: 6),
                  ],
                  Expanded(child: GameBtn(key: ValueKey('md_none_${r.id}'), label: s.t(r.onPerson ? 'md_nothing' : 'md_seen'), icon: Icons.check_rounded, kind: GameBtnKind.dark, color: G.muted, height: 34, onTap: () => onNothing(p))),
                ]),
            ]);
          },
        ),
      ),
    );
  }

  List<Widget> _evidence(BuildContext context, ModProof? p, bool failed) {
    final s = AppScope.of(context).s;
    if (failed) return [Text(s.t('cl_offline'), style: _small)];
    if (p == null) return const [Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator(minHeight: 2))];
    final real = p.text;
    final state = r.done != null ? null : _state(r, p);
    // रिपोर्ट के पाठ में “संदेश”, @नाम और छात्र की बात होती है। नाम ऊपर लिखा है; संदेश मिल गया तो वह भी दोबारा नहीं
    var said = _said(r);
    if (state == 'md_same') said = said.replaceFirst('“$real”', '').replaceFirst(real!, '');
    said = said.split('\n').where((l) => l.trim().isNotEmpty && !RegExp(r'^@\w+$').hasMatch(l.trim())).join('\n');
    Widget quote(String label, String t, Color k) => Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.fromLTRB(9, 3, 6, 5),
          decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: k, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: _small), Text(t, style: _body)]),
        );
    final (icon, color) = switch (state) {
      'md_same' => (Icons.verified_rounded, G.green),
      'md_diff' => (Icons.warning_rounded, G.red),
      'md_gone' => (Icons.help_rounded, G.muted),
      _ => (Icons.info_rounded, G.cyan),
    };
    return [
      if (real != null && p.path != null) quote(s.t('md_real'), [?p.q, real].join('\n'), G.green),
      if (said.isNotEmpty && p.photo == null) quote(s.t('md_said'), said, G.orange),
      if (state != null) CommHint(s.t(state), key: ValueKey('${state}_${r.id}'), icon: icon, color: color),
      if (p.photo ?? r.img case final b?)
        Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            label: s.t('md_shot'),
            child: GestureDetector(
              key: ValueKey('md_img_${r.id}'),
              onTap: () => showDialog<void>(context: context, builder: (c) => GestureDetector(onTap: () => Navigator.pop(c), child: InteractiveViewer(child: Image.memory(b, fit: BoxFit.contain)))),
              child: Padding(padding: const EdgeInsets.only(top: 5), child: SizedBox(width: 84, height: 110, child: Image.memory(b, fit: BoxFit.cover, gaplessPlayback: true))),
            ),
          ),
        ),
    ];
  }
}

class _BanStrip extends StatelessWidget {
  const _BanStrip(this.b, {required this.onUnban});
  final BanRow b;
  final VoidCallback onUnban;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final d = b.until.toLocal();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, right: 4),
      child: CommStrip(
        key: ValueKey('ban_${b.uid}'),
        color: G.red,
        height: 48,
        lead: const CommHexIcon(Icons.block_rounded, color: G.red, size: 26),
        title: '@${b.name}',
        sub: ModService.isForever(b.until) ? s.t('md_until_ever') : s.f('md_until', {'d': '${d.day}/${d.month}/${d.year}'}),
        trailing: CommChipBtn(key: ValueKey('unban_${b.uid}'), label: s.t('md_un'), color: G.green, onTap: onUnban),
      ),
    );
  }
}

/// (कितने दिन, 0 = हमेशा; साथ में हटाना भी; रोक रिपोर्ट करने वाले पर)
class _BanSheet extends StatefulWidget {
  const _BanSheet({required this.name, required this.reporter, required this.canRemove, required this.fake});
  final String? name, reporter;
  final bool canRemove;

  /// सर्वर पर कुछ और मिला: पहले से रिपोर्ट करने वाला चुना रहे, ताकि ग़लती से निर्दोष न रुके
  final bool fake;
  @override
  State<_BanSheet> createState() => _BanSheetState();
}

class _BanSheetState extends State<_BanSheet> {
  int days = 7;
  late bool byReporter = widget.reporter != null && (widget.fake || widget.name == null);
  late bool remove = widget.canRemove && !byReporter;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final name = widget.name, rep = widget.reporter;
    Widget who(bool r, String u) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t(r ? 'md_who_rep' : 'md_who'), style: _small),
          CommPick(key: ValueKey(r ? 'ban_rep' : 'ban_who'), label: '@$u', selected: byReporter == r, color: G.orange, onTap: () => setState(() {
          byReporter = r;
          remove = widget.canRemove && !r;
        })),
        ]);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle(s.t('md_ban_t'), icon: Icons.block_rounded, color: G.red),
          Wrap(spacing: 12, runSpacing: 6, children: [
            if (name != null) who(false, name),
            if (rep != null) who(true, rep),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (d, k) in const [(7, 'md_7'), (30, 'md_30'), (0, 'md_ever')]) CommPick(key: ValueKey('ban_d_$d'), label: s.t(k), selected: days == d, color: G.red, onTap: () => setState(() => days = d)),
          ]),
          const SizedBox(height: 8),
          if (widget.canRemove && !byReporter)
            Align(alignment: Alignment.centerLeft, child: CommPick(key: const ValueKey('ban_also'), label: s.t('md_also'), selected: remove, color: G.orange, onTap: () => setState(() => remove = !remove))),
          CommHint(s.t('md_ban_s'), icon: Icons.info_rounded, color: G.cyan),
          const SizedBox(height: 10),
          GameBtn(key: const ValueKey('ban_go'), label: s.t('md_ban_go'), icon: Icons.block_rounded, kind: GameBtnKind.danger, height: 38, onTap: () => Navigator.pop(context, (days, remove, byReporter))),
        ]),
      ),
    );
  }
}
