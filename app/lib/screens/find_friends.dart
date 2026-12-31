// "दोस्त खोजें" (निदेशक, 28 दिसं 2026): नाम, यूज़रनेम, ज़िला और परीक्षा से; छूते ही छोटी प्रोफ़ाइल; किसी को भी अनुरोध।
// पुरुष को केवल पुरुष, महिला को केवल महिला (सर्वर के नियम भी यही रोकते हैं)। पहली बार लिंग एक ही बार पूछा जाता है और
// वहीं लिखा है कि दूसरों को क्या दिखेगा; उस हाँ के बिना कोई न खोज सकता, न दिखता।
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';

import '../cloud/cloud_service.dart';
import '../cloud/doc_store.dart' show CloudError, cloudErrorKey;
import '../cloud/find_service.dart';
import '../core/app_state.dart';
import '../core/exam_shelf.dart';
import '../engine/name_key.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/ds.dart' show DropField;
import '../widgets/gfx/game.dart';
import 'report_block.dart' show showBlockOrReport;

/// यूज़रनेम लिखकर अनुरोध (18 से कम और "अन्य": इनके लिए नाम/ज़िले की सूची नहीं)
Future<bool> requestByUsername(BuildContext context) async {
  final st = AppScope.read(context);
  final s = st.s;
  final r = await showCommInput(context, title: s.t('cx_fr_add'), icon: Icons.person_add_alt_1_rounded, fields: [CommField(s.t('un_label'), prefix: '@ ')], button: s.t('fr_send'), buttonIcon: Icons.send_rounded);
  final name = r?.first.trim() ?? '';
  if (name.isEmpty) return false;
  final e = await st.cloud.requestFriend(name);
  if (context.mounted) toast(context, s.t(e ?? 'fr_sent'));
  return e == null;
}

class FindFriendsScreen extends StatefulWidget {
  const FindFriendsScreen({super.key, this.phase});

  /// screenshot: पीछे के दृश्य का स्थिर फ़्रेम
  final double? phase;
  @override
  State<FindFriendsScreen> createState() => FindFriendsScreenState();
}

class FindFriendsScreenState extends State<FindFriendsScreen> {
  late final FindService _fs = FindService.of(AppScope.read(context).cloud);
  final _text = TextEditingController();
  Timer? _wait;

  /// 'load' → 'ask' / 'ready' / 'other'; विफल = l10n key [_err]
  String _step = 'load';
  String? _err, _pick;
  bool _busy = false;

  String _district = '';
  String? _exam;
  List<FoundPerson> _rows = const [];
  String? _next;
  bool _searched = false;
  int _seq = 0;
  Map<String, FriendRow> _rel = const {};

  @visibleForTesting
  int get shown => _rows.length;
  AppState get _st => AppScope.read(context);

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _setStep() => _step = _fs.gender == null ? 'ask' : (_fs.canList ? 'ready' : 'other');

  Future<void> _open() async {
    String? e;
    try {
      await _fs.load();
      await _loadRel();
    } on CloudError catch (x) {
      e = cloudErrorKey(x);
    }
    if (!mounted) return;
    setState(() {
      _err = e;
      if (e == null) _setStep();
    });
  }

  Future<void> _loadRel() async {
    final l = await _fs.cloud.friends();
    _rel = {for (final f in l) f.uid: f};
  }

  Future<void> _start() async {
    final g = _pick;
    if (g == null || _busy) return;
    setState(() => _busy = true);
    final e = await _fs.start(g);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (e == null) _setStep();
    });
    if (e != null) toast(context, _st.s.t(e));
  }

  FindQuery get _q => FindQuery(text: _text.text, district: _district, exam: _exam);

  void _changed() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 450), () => unawaited(_go()));
  }

  Future<void> _go({bool more = false}) async {
    _wait?.cancel();
    final q = _q;
    final id = ++_seq;
    if (!q.ready) {
      setState(() {
        _rows = const [];
        _next = null;
        _searched = _busy = false;
        _err = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    FindPage? p;
    String? e;
    try {
      p = await _fs.search(q, after: more ? _next : null);
    } on CloudError catch (x) {
      e = cloudErrorKey(x);
    }
    if (!mounted || id != _seq) return;
    setState(() {
      _busy = false;
      _err = e;
      if (p == null) return;
      _searched = true;
      final had = {for (final r in _rows) r.uid};
      _rows = more ? [..._rows, for (final r in p.rows) if (!had.contains(r.uid)) r] : p.rows;
      _next = p.next;
    });
  }

  Future<void> _ask(FoundPerson p) async {
    final st = _st;
    final f = _rel[p.uid];
    final e = f?.status == 'in' ? (await st.cloud.acceptFriend(f!) ? null : (st.cloud.lastError ?? 'cl_offline')) : await st.cloud.requestFriend(p.username);
    if (e == null) await _loadRel();
    if (!mounted) return;
    toast(context, st.s.t(e ?? (f?.status == 'in' ? 'ff_now_friends' : 'fr_sent')));
    setState(() {});
  }

  Future<void> _openSmall(FoundPerson p) async {
    final r = await showCommSheet<String>(context, builder: (c) => FoundPersonSheet(p: p, status: _rel[p.uid]?.status));
    if (!mounted || r == null) return;
    if (r == 'ask') return _ask(p);
    final done = await showBlockOrReport(context, uid: p.uid, username: p.username, friend: _rel[p.uid]);
    if (!done || !mounted) return;
    await _loadRel();
    if (mounted) setState(() => _rows = [for (final x in _rows) if (x.uid != p.uid) x]);
  }

  Future<void> _pickDistrict() async {
    final r = await showCommSheet<String>(context, builder: (c) => DistrictSheet(mine: _st.profile.district ?? '', now: _district));
    if (r == null || !mounted) return;
    _district = r;
    unawaited(_go());
  }

  Future<void> _pickExam() async {
    final st = _st;
    final ids = [for (final e in examShelf.keys) if (examShown(e)) e]..sort((a, b) => (st.profile.exams.contains(b) ? 1 : 0) - (st.profile.exams.contains(a) ? 1 : 0));
    final r = await showCommSheet<String>(
      context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CommSheetTitle(AppScope.of(c).s.t('ff_exam'), icon: Icons.shield_rounded),
            Wrap(spacing: 6, runSpacing: 8, children: [
              CommPick(key: const ValueKey('ff_ex_all'), label: AppScope.of(c).s.t('ff_all_ex'), selected: _exam == null, onTap: () => Navigator.pop(c, '')),
              for (final e in ids) CommPick(key: ValueKey('ff_ex_$e'), label: AppScope.of(c).examName(e), selected: _exam == e, maxWidth: MediaQuery.sizeOf(c).width - 80, onTap: () => Navigator.pop(c, e)),
            ]),
          ]),
        ),
      ),
    );
    if (r == null || !mounted) return;
    _exam = r.isEmpty ? null : r;
    unawaited(_go());
  }

  Future<void> _wrongGender() async {
    final s = _st.s;
    if (!await confirm(context, s.t('ff_wrong_t'), s.t('ff_wrong_b'), s.t('ff_wrong_ok')) || !mounted) return;
    final ok = await _fs.askGenderFix();
    if (mounted) toast(context, s.t(ok ? 'ff_wrong_sent' : (_st.cloud.lastError ?? 'cl_offline')));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return CommPage(
      title: s.t('ff_title'),
      icon: Icons.person_search_rounded,
      phase: widget.phase,
      children: switch (_step) {
        'ask' => _askView(context),
        'other' => _otherView(context),
        'ready' => _findView(context),
        _ => [
            if (_err == null)
              const SizedBox(height: 180, child: Loading())
            else ...[
              CommHint(s.t(_err!), icon: Icons.cloud_off_rounded, color: G.red),
              GameBtn(key: const ValueKey('ff_retry'), label: s.t('ff_retry'), icon: Icons.refresh_rounded, height: 42, onTap: () {
                setState(() => _err = null);
                unawaited(_open());
              }),
            ],
          ],
      },
    );
  }

  // ------------------------------------------------------------ पहली बार

  List<Widget> _askView(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final name = publicName(st.profile.name);
    final d = publicName(st.profile.district ?? '');
    return [
      CommSection(s.t('ff_ask'), color: G.gold2),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final g in const ['M', 'F', 'T']) CommPick(key: ValueKey('ff_g_$g'), label: s.t('g_$g'), selected: _pick == g, onTap: () => setState(() => _pick = g)),
      ]),
      const SizedBox(height: 10),
      CommHint(s.t('ff_ask_h1'), icon: Icons.verified_user_rounded, color: G.green),
      CommHint(s.t('ff_ask_h2'), icon: Icons.lock_rounded, color: G.orange),
      CommSection(s.t('ff_seen'), color: G.cyan),
      CommCard(
        key: const ValueKey('ff_seen_card'),
        color: G.cyan,
        child: FoundLine(p: FoundPerson(uid: '', username: st.cloud.username ?? '', name: name, district: d, exams: st.profile.exams, level: st.coins.levelIndex, equipped: st.coins.equippedSet.toList()), withExam: true),
      ),
      const SizedBox(height: 6),
      CommHint(s.t('ff_seen_h'), icon: Icons.lock_rounded, color: G.cyan),
      CommHint(s.t('ff_seen_h2'), icon: Icons.visibility_off_rounded, color: G.cyan),
      const SizedBox(height: 6),
      GameBtn(key: const ValueKey('ff_start'), label: s.t('ff_start'), icon: Icons.person_search_rounded, height: 42, loop: _pick != null, onTap: _pick == null || _busy ? null : _start),
      if (_pick == null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('ff_pick_first'), textAlign: TextAlign.center, style: ts(12.5, c: C.muted.pg, w: FontWeight.w700))),
    ];
  }

  List<Widget> _otherView(BuildContext context) {
    final s = AppScope.of(context).s;
    return [
      CommHint(s.t(_fs.cloud.isMinor ? 'ff_minor' : 'ff_other'), key: const ValueKey('ff_other'), icon: Icons.info_rounded),
      GameBtn(key: const ValueKey('ff_by_name'), label: s.t('ff_by_user'), icon: Icons.alternate_email_rounded, height: 42, onTap: () => requestByUsername(context)),
      if (_fs.gender != null && !_fs.cloud.isMinor) _wrongLink(s.t('ff_wrong')),
    ];
  }

  // ------------------------------------------------------------ खोज

  List<Widget> _findView(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    OutlineInputBorder line(double a, [double w = 1]) => OutlineInputBorder(borderSide: BorderSide(color: pal.accent.withValues(alpha: a), width: w));
    return [
      TextField(
        key: const ValueKey('ff_text'),
        controller: _text,
        maxLength: 40,
        textInputAction: TextInputAction.search,
        onChanged: (_) => _changed(),
        onSubmitted: (_) => unawaited(_go()),
        style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 16, color: C.hi),
        decoration: InputDecoration(
          hintText: s.t('ff_hint'),
          hintStyle: const TextStyle(fontWeight: FontWeight.w600, color: Duo(0xFF8E98BC, 0xFF6A7390, 0xFF66758A)),
          counterText: '',
          prefixIcon: Icon(Icons.search_rounded, color: pal.accent),
          suffixIcon: _text.text.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey('ff_clear'),
                  tooltip: s.t('ff_clear'),
                  icon: const Icon(Icons.close_rounded, size: 20, color: C.muted),
                  onPressed: () {
                    _text.clear();
                    unawaited(_go());
                  }),
          isDense: true,
          filled: true,
          fillColor: const Duo(0xFF111633, 0xFFFFFDF6, 0xFFF3F6FA),
          border: line(.35),
          enabledBorder: line(.35),
          focusedBorder: line(1, 1.5),
        ),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(child: DropField(key: const ValueKey('ff_district'), label: s.t('ff_dist'), value: _district.isEmpty ? s.t('ff_all_d') : districtLabel(_district, st.lang), placeholder: _district.isEmpty, accent: G.cyan, icon: Icons.place_rounded, onTap: _pickDistrict)),
        const SizedBox(width: 8),
        Expanded(child: DropField(key: const ValueKey('ff_exam'), label: s.t('ff_exam'), value: _exam == null ? s.t('ff_all_ex') : st.examName(_exam!), placeholder: _exam == null, accent: G.violet, icon: Icons.shield_rounded, onTap: _pickExam)),
      ]),
      const SizedBox(height: 8),
      if (_err != null) CommHint(s.t(_err!), icon: Icons.cloud_off_rounded, color: G.red),
      if (_busy && _rows.isEmpty) const SizedBox(height: 120, child: Loading()),
      if (!_busy && !_searched && _err == null) CommHint(s.t(_exam != null && _district.isEmpty && _text.text.trim().isEmpty ? 'ff_exam_only' : (_text.text.trim().isNotEmpty ? 'ff_short' : 'ff_how')), key: const ValueKey('ff_how'), icon: Icons.lightbulb_rounded),
      if (!_busy && !_searched && _err == null && _text.text.trim().isEmpty && _exam == null) CommHint(s.t('ff_how2'), icon: Icons.place_rounded, color: G.cyan),
      if (!_busy && _searched && _rows.isEmpty) ...[
        CommHint(s.t('ff_none'), key: const ValueKey('ff_none'), icon: Icons.search_off_rounded, color: G.orange),
        CommHint(s.t('ff_none_h'), icon: Icons.record_voice_over_rounded, color: G.cyan),
      ],
      for (final p in _rows) FoundTile(key: ValueKey('ff_row_${p.uid}'), p: p, status: _rel[p.uid]?.status, onAsk: () => _ask(p), onTap: () => _openSmall(p)),
      if (_next != null) Padding(padding: const EdgeInsets.only(top: 4), child: GameBtn(key: const ValueKey('ff_more'), label: s.t('ff_more'), kind: GameBtnKind.dark, color: G.gold2, icon: Icons.expand_more_rounded, height: 40, onTap: _busy ? null : () => _go(more: true))),
      const SizedBox(height: 10),
      CommCard(
        color: G.cyan,
        pad: const EdgeInsets.fromLTRB(10, 2, 6, 2),
        child: SwitchRow(
          key: const ValueKey('ff_visible'),
          icon: Icons.visibility_rounded,
          title: s.t('ff_show_me'),
          sub: s.t(_fs.visible ? 'ff_show_on' : 'ff_show_off'),
          value: _fs.visible,
          onChanged: (v) async {
            final e = await _fs.setVisible(v);
            if (!context.mounted) return;
            setState(() {});
            if (e != null) toast(context, s.t(e));
          },
        ),
      ),
      _wrongLink(s.t('ff_wrong')),
    ];
  }

  Widget _wrongLink(String t) => Center(
        child: OpGesture(
          key: const ValueKey('ff_wrong'),
          behavior: HitTestBehavior.opaque,
          onTap: _wrongGender,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10), child: Text(t, textAlign: TextAlign.center, style: ts(12.5, c: C.muted.pg, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline))),
        ),
      );
}

/// अवतार · नाम · @यूज़रनेम · ज़िला
class FoundLine extends StatelessWidget {
  const FoundLine({super.key, required this.p, this.withExam = false});
  final FoundPerson p;
  final bool withExam;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = p.district.isEmpty ? s.t('ff_no_d') : districtLabel(p.district, st.lang);
    final sub = TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, height: 1.2, color: const Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A));
    return Row(children: [
      HexAvatar(size: 38, ring: commColorFor(p.username), glow: false, child: Integrations.avatar(level: p.level, size: 60, equipped: p.equipped.toSet(), animate: false)),
      const SizedBox(width: 9),
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name.isEmpty ? '@${p.username}' : p.name, maxLines: 2, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi, height: 1.15)),
          Wrap(spacing: 8, children: [
            if (p.name.isNotEmpty) Text('@${p.username.replaceAll('_', '_\u200B')}', semanticsLabel: '@${p.username}', style: sub),
            Text.rich(TextSpan(children: [const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.place_rounded, size: 12, color: G.cyan)), TextSpan(text: '\u00A0${d.replaceAll(' ', '\u00A0')}')]), style: sub),
          ]),
          if (withExam && p.exams.isNotEmpty) Text([for (final e in p.exams.take(3)) st.examName(e)].join(' · '), style: sub),
        ]),
      ),
    ]);
  }
}

class FoundTile extends StatelessWidget {
  const FoundTile({super.key, required this.p, this.status, required this.onAsk, required this.onTap});
  final FoundPerson p;
  final String? status;
  final VoidCallback onAsk, onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final edge = commColorFor(p.username);
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.fromLTRB(9, 5, 10, 5),
          decoration: ShapeDecoration(shape: SlantBorder(slant: 8, both: false, side: BorderSide(color: edge.withValues(alpha: .45))), gradient: OpLinear(colors: [G.deep(edge, .34), const Duo(0xE6101428, 0xFFFFFDF6, 0xE6FFFFFF)], stops: const [0, .62])),
          child: Row(children: [
            Expanded(child: FoundLine(p: p)),
            const SizedBox(width: 6),
            switch (status) {
              'ok' => CommTag(s.t('ff_friend'), color: G.green, icon: Icons.check_rounded),
              'out' => CommTag(s.t('ff_sent'), color: G.muted, icon: Icons.hourglass_top_rounded),
              _ => CommChipBtn(key: ValueKey('ff_ask_${p.uid}'), label: s.t(status == 'in' ? 'cx_accept' : 'ff_ask_btn'), color: G.green, icon: status == 'in' ? Icons.check_rounded : Icons.person_add_alt_1_rounded, onTap: onAsk),
            },
          ]),
        ),
      ),
    );
  }
}

/// छोटी प्रोफ़ाइल: नाम, यूज़रनेम, ज़िला, परीक्षा + अनुरोध + ब्लॉक/रिपोर्ट। 'ask' / 'block' लौटाती है।
class FoundPersonSheet extends StatelessWidget {
  const FoundPersonSheet({super.key, required this.p, this.status});
  final FoundPerson p;
  final String? status;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final wait = status == 'out', ok = status == 'ok';
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('ff_small'),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: HexAvatar(size: 64, ring: commColorFor(p.username), child: Integrations.avatar(level: p.level, size: 90, equipped: p.equipped.toSet(), animate: false))),
          const SizedBox(height: 6),
          Text(p.name.isEmpty ? '@${p.username}' : p.name, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 19, height: 1.2, color: C.hi)),
          if (p.name.isNotEmpty) Text('@${p.username}', textAlign: TextAlign.center, style: ts(13.5, c: C.muted, w: FontWeight.w700)),
          const SizedBox(height: 10),
          _row(Icons.place_rounded, G.cyan, p.district.isEmpty ? s.t('ff_no_d') : districtLabel(p.district, st.lang)),
          if (p.exams.isNotEmpty) _row(Icons.shield_rounded, G.violet, [for (final e in p.exams) st.examName(e)].join(' · ')),
          const SizedBox(height: 8),
          if (ok || wait)
            Center(child: CommTag(s.t(ok ? 'ff_friend' : 'fr_out'), color: ok ? G.green : G.muted, icon: ok ? Icons.check_rounded : Icons.hourglass_top_rounded))
          else
            GameBtn(key: const ValueKey('ff_small_ask'), label: s.t(status == 'in' ? 'fr_accept' : 'fr_send'), kind: GameBtnKind.accent, color: const Duo(0xFF1FA463, 0xFF1FA463, 0xFF157A3C), icon: Icons.person_add_alt_1_rounded, height: 42, onTap: () => Navigator.pop(context, 'ask')),
          const SizedBox(height: 8),
          GameBtn(key: const ValueKey('ff_small_block'), label: s.t('mrk_block'), kind: GameBtnKind.danger, icon: Icons.block_rounded, height: 38, fontSize: 13.5, onTap: () => Navigator.pop(context, 'block')),
        ]),
      ),
    );
  }

  Widget _row(IconData i, Color k, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(children: [Icon(i, size: 18, color: G.readable(k)), const SizedBox(width: 8), Expanded(child: Text(t, style: ts(14.5, w: FontWeight.w700, h: 1.3)))]),
      );
}

/// ज़िला: बिहार के 38 की सूची, लिखते ही छँटती है; बाहर का ज़िला लिखकर। '' = सभी ज़िले
class DistrictSheet extends StatefulWidget {
  const DistrictSheet({super.key, this.mine = '', this.now = ''});
  final String mine, now;
  @override
  State<DistrictSheet> createState() => _DistrictSheetState();
}

class _DistrictSheetState extends State<DistrictSheet> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final q = _c.text.trim();
    final key = soundAll(q);
    final list = [
      for (final (hi, en) in biharDistricts)
        if (q.isEmpty || biharDistrictOf(q) == en || nameMatches('$hi $en', q) || (key.length > 1 && soundAll(en).startsWith(key))) st.lang == 'en' ? en : hi,
    ];
    final mine = widget.mine.trim();
    final now = districtKey(widget.now);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CommSheetTitle(s.t('ff_dist'), icon: Icons.place_rounded),
        TextField(
          key: const ValueKey('ff_d_text'),
          controller: _c,
          maxLength: 40,
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) => districtKey(v).isEmpty ? null : Navigator.pop(context, v.trim()),
          style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 16, color: C.hi),
          decoration: InputDecoration(hintText: s.t('ff_d_hint'), counterText: '', isDense: true, prefixIcon: const Icon(Icons.search_rounded, size: 20), filled: true, fillColor: const Duo(0xFF111633, 0xFFF4EBD3, 0xFFF3F6FA)),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: SingleChildScrollView(
            child: Wrap(spacing: 6, runSpacing: 8, children: [
              if (q.isEmpty) CommPick(key: const ValueKey('ff_d_all'), label: s.t('ff_all_d'), selected: now.isEmpty, onTap: () => Navigator.pop(context, '')),
              if (q.isEmpty && districtKey(mine).isNotEmpty) CommPick(key: const ValueKey('ff_d_mine'), label: s.f('ff_d_mine', {'d': districtLabel(mine, st.lang)}), selected: now == districtKey(mine), color: G.gold2, icon: Icons.home_rounded, maxWidth: 210, onTap: () => Navigator.pop(context, mine)),
              for (final d in list) CommPick(key: ValueKey('ff_d_$d'), label: d, selected: now == districtKey(d), onTap: () => Navigator.pop(context, d)),
              if (key.length > 1 && biharDistrictOf(q) == null) CommPick(key: const ValueKey('ff_d_typed'), label: '"$q"', selected: false, color: G.orange, icon: Icons.search_rounded, onTap: () => Navigator.pop(context, q)),
            ]),
          ),
        ),
      ]),
    );
  }
}
