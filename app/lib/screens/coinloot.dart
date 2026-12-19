import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/coach_marks.dart';

import '../cloud/cloud_service.dart';
import '../cloud/coinloot_logic.dart';
import '../cloud/coinloot_service.dart';
import '../content/models.dart';
import '../widgets/common.dart';
import '../widgets/question_body.dart';
import '../widgets/social_ui.dart';
import '../widgets/voice_button.dart';
import '../widgets/top_banner.dart' show errorToast;
import 'challenges.dart' show ChallengeBadge, openChallenges;
import 'test_runner.dart' show QuestionView;

/// Coin Loot — पढ़ाई से कमाए सिक्कों का ज्ञान-चैलेंज (2 या 4 खिलाड़ी, मित्र/ग्रुप/कोड से; अनजान से मिलान नहीं)।
/// शब्द: "चैलेंज", "entry सिक्के", "पॉट"। सिक्के कभी पैसे से नहीं ख़रीदे जाते, कभी पैसे/इनाम में नहीं बदलते।
CoinLootService lootOf(BuildContext context) => CoinLootService.of(AppScope.read(context).cloud);

const _teamColor = {'A': C.notes, 'B': C.physical, 'H': C.ol};
const _teamBg = {'A': C.notesBg, 'B': C.orangeBg, 'H': C.kitBg};

String _sign(int n) => n > 0 ? '+$n' : '$n';

class CoinLootScreen extends StatefulWidget {
  const CoinLootScreen({super.key, this.joinCode});

  /// v0.3.6: न्योते के popup से — खुलते ही इसी कोड से जुड़ने का पूछें (entry सिक्के दिखाकर, छात्र की हाँ से)
  final String? joinCode;
  @override
  State<CoinLootScreen> createState() => CoinLootScreenState();
}

class CoinLootScreenState extends State<CoinLootScreen> {
  Future<List<LootInvite>>? _inv;

  @override
  void initState() {
    super.initState();
    maybeShowTour(context, 'loot'); // v0.3.3 पहली बार का मार्गदर्शन
    final svc = lootOf(context);
    _inv = svc.invites();
    unawaited(svc.sweep().then((_) {
      if (mounted) setState(() {});
    }));
    final jc = widget.joinCode;
    if (jc != null) WidgetsBinding.instance.addPostFrameCallback((_) => _join(jc));
  }

  Future<void> _join([String? code]) async {
    final st = AppScope.read(context);
    final s = st.s;
    final svc = lootOf(context);
    var c = code;
    if (c == null) {
      final ctl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(s.t('lt_join')),
          content: TextField(
            key: const ValueKey('lt_code_field'),
            controller: ctl,
            maxLength: 6,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: s.t('lt_code'), helperText: s.t('lt_code_h')),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(s.t('lt_join_go'))),
          ],
        ),
      );
      if (ok != true) return;
      c = ctl.text;
    }
    final r = await svc.peek(c);
    if (!mounted) return;
    if (r == null) {
      toast(context, s.t(svc.peekError ?? 'lt_code_bad'));
      return;
    }
    if (!r.players.contains(svc.me)) {
      final go = await confirm(
        context,
        s.t('lt_join_q'),
        s.f('lt_join_b', {'e': r.entry, 'm': s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa'), 'n': r.nq, 'sub': r.sname}),
        s.f('lt_pay_join', {'e': r.entry}),
      );
      if (!go || !mounted) return;
    }
    final e = await svc.joinRoom(r);
    if (!mounted) return;
    if (e != null) {
      toast(context, s.f(e, {'e': r.entry}));
      return;
    }
    await Navigator.push(context, page(LootRoomScreen(rid: r.id)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final svc = lootOf(context);
    final rooms = st.store.read(CoinLootService.localKey)?['rooms'] as Map? ?? const {};
    final live = [
      for (final e in rooms.entries)
        if ((e.value as Map)['credited'] != true && st.now.difference(DateTime.fromMillisecondsSinceEpoch(((e.value as Map)['at'] as num? ?? 0).toInt())) < LootRules.roomLife)
          (id: '${e.key}', code: '${(e.value as Map)['code'] ?? ''}'),
    ];
    final hist = svc.history();
    return Scaffold(
      appBar: AppBar(title: Text(s.t('lt_name')), actions: [
        const VoiceReplayButton('loot', intro: true),
        // v0.3.6: दोस्तों के साथ लाइव मैच (सिक्के दाँव पर नहीं) — अलग पन्ना
        if (st.cloud.signedIn)
          ChallengeBadge(
            child: IconButton(
              key: const ValueKey('lt_play_friends'),
              tooltip: s.t('ch_new'),
              icon: const Icon(Icons.sports_kabaddi_rounded, color: C.mock),
              onPressed: () => openChallenges(context),
            ),
          ),
        Padding(padding: const EdgeInsets.only(right: 14), child: Center(child: CoinChip(st.coins.balance))),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Glass(
          chamfer: true,
          accent: C.gold,
          fill: C.goldBg.withValues(alpha: .7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const HexIcon(Icons.bolt_rounded, color: C.gold, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GoldText(s.t('lt_title'), size: 19),
                const SizedBox(height: 4),
                Text(s.t('lt_intro'), style: const TextStyle(fontSize: 14.5, color: C.muted, height: 1.45)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: PrimaryButton(
              key: const ValueKey('lt_create'),
              label: s.t('lt_create_btn'),
              icon: Icons.add_rounded,
              compact: true,
              onPressed: () async {
                await Navigator.push(context, page(const CreateLootScreen()));
                if (mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: PrimaryButton(label: s.t('lt_join_btn'), icon: Icons.vpn_key_rounded, compact: true, outline: true, onPressed: () => _join())),
        ]),
        if (live.isNotEmpty) ...[
          SectionTitle(s.t('lt_active')),
          for (final r in live)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Box(
                onTap: () async {
                  await svc.open(r.id);
                  if (!context.mounted) return;
                  await Navigator.push(context, page(LootRoomScreen(rid: r.id)));
                  if (mounted) setState(() {});
                },
                child: Row(children: [
                  const Icon(Icons.play_circle_fill_rounded, color: C.ol),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.f('lt_active_line', {'c': r.code}), style: h3)),
                  const Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ),
        ],
        FutureBuilder<List<LootInvite>>(
          future: _inv,
          builder: (context, snap) {
            final l = snap.data ?? const [];
            if (l.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionTitle(s.t('lt_invites')),
              for (final i in l)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Box(
                    child: Row(children: [
                      const Icon(Icons.mail_rounded, color: C.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(s.f('lt_invite_line', {'u': i.name, 'e': i.entry, 'm': s.t(i.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa')}),
                            style: const TextStyle(fontSize: 14.5, height: 1.35)),
                      ),
                      TextButton(onPressed: () => _join(i.code), child: Text(s.t('lt_join_go'))),
                      IconButton(
                        tooltip: s.t('lt_decline'),
                        icon: const Icon(Icons.close_rounded, color: C.muted),
                        onPressed: () async {
                          await svc.dropInvite(i.rid);
                          setState(() => _inv = svc.invites());
                        },
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
        SectionTitle(s.t('lt_how')),
        Box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final k in ['lt_rule_1', 'lt_rule_2', 'lt_rule_3', 'lt_rule_4', 'lt_rule_5', 'lt_rule_6'])
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.check_circle_rounded, size: 15, color: C.ol)),
                  const SizedBox(width: 7),
                  Expanded(child: Text(s.t(k), style: const TextStyle(fontSize: 14, height: 1.35))),
                ]),
              ),
            Text(s.t('lt_never_money'), style: const TextStyle(fontSize: 13, color: C.greenText, height: 1.4, fontWeight: FontWeight.w700)),
          ]),
        ),
        if (hist.isNotEmpty) ...[
          SectionTitle(s.t('lt_past')),
          for (final h in hist)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Box(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  Icon(h['mode'] == 'fff' ? Icons.flash_on_rounded : Icons.forum_rounded, color: C.muted, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.f('lt_past_line', {'m': s.t(h['mode'] == 'fff' ? 'lt_mode_fff' : 'lt_mode_qa'), 'e': h['entry']}), style: small)),
                  Text(h['why'] == 'cancel' ? s.t('lt_refunded') : s.f('lt_net', {'n': _sign((h['net'] as num).toInt())}),
                      style: numStyle(14, color: (h['net'] as num) > 0 ? C.green : ((h['net'] as num) < 0 ? C.redText : C.muted))),
                ]),
              ),
            ),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------ चैलेंज बनाना

class CreateLootScreen extends StatefulWidget {
  const CreateLootScreen({super.key, this.inviteFriend});

  /// v0.3.2: मित्र-पत्रक से "Coin Loot चैलेंज भेजें" — कमरा बनते ही इस मित्र को न्योता
  final FriendRow? inviteFriend;
  @override
  State<CreateLootScreen> createState() => CreateLootScreenState();
}

class CreateLootScreenState extends State<CreateLootScreen> {
  LootMode mode = LootMode.qa;
  int size = 2, entry = 20, nq = 10;
  String subj = 'mix';
  bool busy = false;

  Future<void> _go() async {
    final st = AppScope.read(context);
    final s = st.s;
    final man = st.repo.manifestIfLoaded(st.exam);
    final sname = subj == 'mix' ? s.t('lt_mix') : (man?.subject(subj)?.name(st.lang) ?? subj);
    setState(() => busy = true);
    final svc = lootOf(context);
    final e = await svc.create(mode: mode, size: size, entry: entry, nq: nq, subj: subj, sname: sname);
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      errorToast(context, s.f(e, {'e': entry}), detail: svc.lastErrorDetail);
      return;
    }
    final f = widget.inviteFriend;
    if (f != null) {
      final ie = await svc.invite(f.uid, name: f.username);
      if (mounted) toast(context, ie == null ? s.f('lt_invited_u', {'u': f.username}) : s.t(ie));
    }
    if (!mounted) return;
    await Navigator.pushReplacement(context, page(LootRoomScreen(rid: svc.rid!)));
  }

  /// v0.3.7 (निदेशक): एक नज़र का पन्ना — दो गेम-कार्ड (मोड), खिलाड़ी/विषय dropdown, entry/प्रश्न − + (सिर्फ़ मान्य मान),
  /// पॉट की एक पंक्ति, और "चैलेंज बनाएँ" नीचे हमेशा दिखता (360×800 पर बिना scroll)।
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final man = st.repo.manifestIfLoaded(st.exam);
    final counts = mode == LootMode.fff ? LootRules.fffCounts : LootRules.qaCounts;
    if (!counts.contains(nq)) nq = counts.first;
    final pot = entry * size;
    final share = lootShare(pot, nq);
    final subjects = [for (final x in man?.subjects ?? const <Subject>[]) if (x.q > 0) x];
    final canPay = st.coins.balance >= entry;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('lt_create')), actions: [
        Padding(padding: const EdgeInsets.only(right: 14), child: Center(child: CoinChip(st.coins.balance))),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 16), children: [
        if (widget.inviteFriend != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Tag(s.f('lt_will_invite', {'u': widget.inviteFriend!.username}), key: const ValueKey('lt_will_invite'), color: C.gold, bg: C.tint(C.gold, .14), icon: Icons.person_add_rounded),
          ),
        SectionBox(
          title: s.t('lt_pick_mode'),
          icon: Icons.sports_esports_rounded,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: GameModeCard(
                key: const ValueKey('lt_mode_qa'),
                title: s.t('lt_mode_qa'),
                sub: s.t('s7_lt_mode_qa_s'),
                icon: Icons.forum_rounded,
                color: C.notes,
                selected: mode == LootMode.qa,
                onTap: () => setState(() => mode = LootMode.qa),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GameModeCard(
                key: const ValueKey('lt_mode_fff'),
                title: s.t('lt_mode_fff'),
                sub: s.t('s7_lt_mode_fff_s'),
                icon: Icons.flash_on_rounded,
                color: C.physical,
                selected: mode == LootMode.fff,
                onTap: () => setState(() => mode = LootMode.fff),
              ),
            ),
          ]),
        ),
        SectionBox(
          title: s.t('s7_lt_settings'),
          icon: Icons.tune_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(builder: (context, box) {
              final p = DropChoice<int>(
                key: const ValueKey('lt_size'),
                label: s.t('lt_pick_size'),
                value: size,
                icon: Icons.groups_rounded,
                items: [for (final v in LootRules.sizes) (v, s.t(v == 2 ? 'lt_1v1' : 'lt_2v2'))],
                onChanged: (v) => setState(() => size = v),
              );
              final sub = DropChoice<String>(
                key: const ValueKey('lt_subj'),
                label: s.t('lt_pick_subj'),
                value: subj,
                icon: Icons.menu_book_rounded,
                items: [('mix', s.t('lt_mix')), for (final x in subjects) (x.id, x.name(st.lang))],
                onChanged: (v) => setState(() => subj = v),
              );
              // पूरा नाम दिखे: तंग जगह पर एक के नीचे एक
              if (box.maxWidth < 380) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [p, const SizedBox(height: 8), sub]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: p), const SizedBox(width: 10), Expanded(child: sub)]);
            }),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, box) {
              final e = ValueStepper(
                key: const ValueKey('lt_entry'),
                label: s.t('lt_pick_entry'),
                values: LootRules.entries,
                value: entry,
                icon: Icons.toll_rounded,
                enabled: (v) => st.coins.balance >= v,
                onChanged: (v) => setState(() => entry = v),
              );
              final q = ValueStepper(
                key: const ValueKey('lt_nq'),
                label: s.t('lt_pick_nq'),
                values: counts,
                value: nq,
                icon: Icons.help_outline_rounded,
                onChanged: (v) => setState(() => nq = v),
              );
              // 320 dp: एक के नीचे एक (− [मान] + को पूरी जगह)
              if (box.maxWidth < 320) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [e, const SizedBox(height: 8), q]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: e), const SizedBox(width: 10), Expanded(child: q)]);
            }),
          ]),
        ),
        const SizedBox(height: 10),
        InfoBox(
          tone: C.gold,
          child: Row(children: [
            const Icon(Icons.savings_rounded, color: C.gold),
            const SizedBox(width: 8),
            Expanded(child: Text(s.f('s7_lt_pot_line', {'p': pot, 's': share}), style: ts(14, w: FontWeight.w700, h: 1.3))),
          ]),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // समीक्षा 08: बटन बंद हो तो उसके ठीक ऊपर छोटा कारण (नीचे तक खिसकाए बिना दिखे)
            if (!canPay)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(s.f('lt_need_short', {'e': entry, 'b': st.coins.balance}),
                    key: const ValueKey('lt_create_why'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w700, c: C.muted, h: 1.25)),
              ),
            PrimaryBtn(
              s.f('lt_create_go', {'e': entry}),
              key: const ValueKey('lt_create_go'),
              icon: Icons.bolt_rounded,
              onPressed: busy || !canPay ? null : _go,
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ कमरा: लॉबी → खेल → नतीजा

class LootRoomScreen extends StatefulWidget {
  const LootRoomScreen({super.key, required this.rid});
  final String rid;
  @override
  State<LootRoomScreen> createState() => LootRoomScreenState();
}

class LootRoomScreenState extends State<LootRoomScreen> {
  late final CoinLootService svc = lootOf(context);
  Timer? _clock;

  /// इस फ़ोन की सामग्री में वही प्रश्न (व्याख्या के लिए) — qid → प्रश्न
  final Map<String, Question?> _local = {};

  @override
  void initState() {
    super.initState();
    if (svc.rid != widget.rid) unawaited(svc.open(widget.rid));
    svc.addListener(_changed);
    _clock = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted && svc.room?.state == 'live') setState(() {});
    });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    svc.removeListener(_changed);
    if (svc.rid == widget.rid) unawaited(svc.close());
    super.dispose();
  }

  Future<bool> _confirmExit() async {
    final s = AppScope.read(context).s;
    final r = svc.room;
    if (r == null || r.state != 'live') return true;
    return confirm(context, s.t('lt_exit_q'), s.t('lt_exit_b'), s.t('lt_exit'));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final r = svc.room;
    return PopScope(
      canPop: r?.state != 'live',
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        if (await _confirmExit() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(r == null ? s.t('lt_name') : s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa')),
          actions: [if (r != null) Padding(padding: const EdgeInsets.only(right: 14), child: Center(child: _PotChip(pot: r.state == 'live' ? svc.tally.pot : r.pot)))],
        ),
        body: r == null
            ? const Loading()
            : switch (r.state) {
                'lobby' => _lobby(r),
                'done' => _result(r),
                _ => _game(r),
              },
        // v0.3.7: लॉबी के नीचे एक पंक्ति में दो आधे बटन — छोड़ें (लाल) · चालू करें (हरा), दोनों खिलाड़ियों के लिए
        bottomNavigationBar: r != null && r.state == 'lobby' ? _lobbyBar(r) : null,
      ),
    );
  }

  // ---------------------------------------------------------- लॉबी
  /// v0.3.7 (निदेशक): कोड बड़ा सुनहरी पट्टी पर · "दोस्त को बुलाएँ" सबसे चमकीला मुख्य बटन · "ग्रुप में कोड भेजें" दूसरा ·
  /// बुलाया दोस्त अभी नहीं आया तो "दोस्त को फिर याद दिलाएँ" · आते ही सब तैयार (अलग "मैं तैयार हूँ" नहीं)।
  Widget _lobby(LootRoom r) {
    final st = AppScope.of(context);
    final s = st.s;
    final host = svc.isHost;
    final me = svc.mine;
    final waiting = host ? svc.waitingFor : const <String, String>{};
    final block = svc.startBlock;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 16), children: [
      Container(
        key: const ValueKey('lt_code_box'),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [C.goldLight, C.gold, C.goldDeep]),
          borderRadius: BorderRadius.circular(16),
          boxShadow: GfxScope.lite(context) ? null : [BoxShadow(color: C.gold.withValues(alpha: .35), blurRadius: 16, spreadRadius: -4)],
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('lt_room_code'), style: ts(13, w: FontWeight.w800, c: C.onGold)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(r.code, key: const ValueKey('lt_code_big'), style: numStyle(40, color: C.onGold).copyWith(letterSpacing: 6)),
              ),
            ]),
          ),
          IconButton(
            tooltip: s.t('lt_copy'),
            iconSize: 28,
            icon: const Icon(Icons.copy_rounded, color: C.onGold),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: r.code));
              toast(context, s.t('lt_copied'));
            },
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        Tag(s.f('lt_coins', {'n': r.entry}), color: C.gold, bg: const Color(0xFF2A2210), icon: Icons.toll_rounded),
        Tag(s.f('lt_nq', {'n': r.nq}), color: C.text, bg: C.card2),
        Tag(r.sname, color: C.text, bg: C.card2),
        Tag(s.t(r.size == 2 ? 'lt_1v1' : 'lt_2v2'), color: C.text, bg: C.card2),
      ]),
      const SizedBox(height: 10),
      if (host)
        PrimaryBtn(s.t('lt_invite_friend'), key: const ValueKey('lt_invite_friend'), icon: Icons.person_add_alt_1_rounded, color: C.lime, onPressed: _inviteFriend),
      const SizedBox(height: 4),
      TonalBtn(s.t('lt_send_group'), key: const ValueKey('lt_send_group'), color: C.gold, icon: Icons.groups_rounded, onPressed: _sendGroup),
      for (final e in waiting.entries)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: TonalBtn(
            s.f('s7_lt_remind', {'u': e.value}),
            key: ValueKey('lt_remind_${e.key}'),
            color: C.ol,
            icon: Icons.notifications_active_rounded,
            onPressed: () async {
              final err = await svc.remind(e.key, e.value);
              if (mounted) toast(context, s.t(err ?? 's7_lt_reminded'));
            },
          ),
        ),
      SectionBox(
        title: s.f('lt_players', {'n': r.players.length, 'm': r.size}),
        icon: Icons.groups_2_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < r.size; i++) _seat(r, i),
          if (r.size == 4 && me != null) ...[
            Row(children: [
              for (final t in ['A', 'B']) ...[
                Expanded(
                  child: Choice(label: s.f('lt_join_team', {'t': t}), selected: me.team == t, pill: true, onTap: me.team == t ? null : () => svc.setTeam(t)),
                ),
                if (t == 'A') const SizedBox(width: 8),
              ],
            ]),
          ],
        ]),
      ),
      const SizedBox(height: 10),
      InfoBox(
        key: const ValueKey('lt_start_state'),
        tone: block == null ? C.green : C.yellow,
        child: Row(children: [
          Icon(block == null ? Icons.check_circle_rounded : Icons.hourglass_top_rounded, color: block == null ? C.green : C.yellowText),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('s7_lt_start_${block ?? 'ok'}'), style: ts(14, w: FontWeight.w700, h: 1.3))),
        ]),
      ),
      const SizedBox(height: 8),
      Text(s.t('lt_gone_rule'), style: tiny, textAlign: TextAlign.center),
    ]);
  }

  Widget _lobbyBar(LootRoom r) {
    final s = AppScope.of(context).s;
    final host = svc.isHost;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: const BoxDecoration(color: Color(0xF50C1018), border: Border(top: BorderSide(color: C.line))),
        child: Row(children: [
          Expanded(
            child: ActionBtn(
              s.t('s7_lt_exit'),
              key: const ValueKey('lt_exit'),
              color: C.red,
              icon: Icons.logout_rounded,
              onPressed: () async {
                final ok = await confirm(context, s.t(host ? 'lt_cancel_q' : 'lt_leave_q'), s.f('lt_refund_b', {'e': r.entry}), s.t(host ? 'lt_cancel' : 'lt_leave'));
                if (!ok) return;
                final e = host ? await svc.cancel() : await svc.leave();
                if (!mounted) return;
                if (e != null) {
                  toast(context, s.t(e));
                } else if (!host) {
                  Navigator.pop(context);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ActionBtn(
              s.t('lt_start'),
              key: const ValueKey('lt_start'),
              color: C.green,
              icon: Icons.play_arrow_rounded,
              onPressed: svc.canStart
                  ? () async {
                      final e = await svc.start();
                      if (e != null && mounted) errorToast(context, s.t(e), detail: svc.lastErrorDetail);
                    }
                  : null,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _seat(LootRoom r, int i) {
    final s = AppScope.of(context).s;
    final uid = i < r.players.length ? r.players[i] : null;
    final p = uid == null ? null : svc.players[uid];
    if (p == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Box(
          color: C.card2,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            const Icon(Icons.person_outline_rounded, color: C.faint),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('lt_empty_seat'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.faint))),
          ]),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Box(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: p.uid == svc.me ? C.ol : C.line,
        child: Row(children: [
          _TeamDot(team: p.team),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('@${p.name}', style: h3, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text([if (p.uid == r.host) s.t('lt_host'), if (r.size == 4) s.f('lt_team', {'t': p.team})].join(' · '), style: tiny),
            ]),
          ),
          Flexible(
            child: Align(alignment: Alignment.centerRight, child: Tag(s.t(p.ready ? 'lt_is_ready' : 'lt_waiting'), color: p.ready ? C.greenText : C.muted, bg: p.ready ? C.greenBg : C.card2,
                icon: p.ready ? Icons.check_rounded : Icons.hourglass_empty_rounded)),
          ),
        ]),
      ),
    );
  }

  Future<void> _inviteFriend() async {
    final st = AppScope.read(context);
    final s = st.s;
    final fr = (await st.cloud.friends()).where((f) => f.status == 'ok').toList();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
          Text(s.t('lt_invite_friend'), style: h2),
          const SizedBox(height: 8),
          if (fr.isEmpty) Text(s.t('lt_no_friends'), style: small),
          for (final f in fr)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_rounded, color: C.notes),
              title: Text('@${f.username}'),
              trailing: TextButton(
                onPressed: () async {
                  final e = await svc.invite(f.uid, name: f.username);
                  if (c.mounted) Navigator.pop(c);
                  if (mounted) toast(context, s.t(e ?? 'lt_invited'));
                },
                child: Text(s.t('lt_invite')),
              ),
            ),
        ]),
      ),
    );
  }

  Future<void> _sendGroup() async {
    final st = AppScope.read(context);
    final s = st.s;
    final r = svc.room!;
    final gs = await st.cloud.loadGroups();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
          Text(s.t('lt_send_group'), style: h2),
          const SizedBox(height: 8),
          if (gs.isEmpty) Text(s.t('gr_none'), style: small),
          for (final g in gs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.groups_rounded, color: C.ol),
              title: Text(g.name),
              onTap: () async {
                final e = await st.cloud.send(g, s.f('lt_group_msg', {'c': r.code, 'e': r.entry, 'm': s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa')}));
                if (c.mounted) Navigator.pop(c);
                if (mounted) toast(context, e == null ? s.t('lt_sent') : s.f(e, {'s': st.cloud.secondsToNextMessage()}));
              },
            ),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------- खेल
  Question _question(LootQ q, {bool withKey = false}) {
    final st = AppScope.read(context);
    final id = '${q.payload['id']}';
    final perm = [for (final x in (q.ref['p'] as List? ?? const [])) (x as num).toInt()];
    if (withKey && q.k != null) {
      if (!_local.containsKey(id)) {
        _local[id] = null;
        _lookup(st.repo.manifestIfLoaded('${q.ref['e'] ?? svc.room?.exam}'), '${q.ref['e'] ?? svc.room?.exam}', id, '${q.payload['s']}');
      }
      final loc = _local[id];
      if (loc != null) {
        final p = perm.isEmpty ? loc : loc.permuted(perm);
        if (p.answer == q.k && p.options(st.lang).length == Question.fromJson({...q.payload, 'a': q.k}).options(st.lang).length) return p;
      }
    }
    // कुंजी न हो तो उत्तर -1 (कोई विकल्प "सही" नहीं दिखेगा) — पहले 0 = हमेशा "A"
    return Question.fromJson({...q.payload, 'id': id, 's': '${q.payload['s'] ?? ''}', 'a': withKey ? (q.k ?? -1) : -1});
  }

  void _lookup(Manifest? man, String exam, String id, String subject) {
    final st = AppScope.read(context);
    Future<void>(() async {
      final m = man ?? await st.repo.manifest(exam);
      final sub = m.subject(subject);
      if (sub == null) return;
      final all = await st.repo.subjectQuestions(exam, sub);
      final hit = all.where((x) => x.id == id);
      if (hit.isNotEmpty && mounted) setState(() => _local[id] = hit.first);
    }).catchError((Object _) {});
  }

  String _name(String uid) => svc.players[uid]?.name ?? '—';

  Widget _game(LootRoom r) {
    final st = AppScope.of(context);
    final s = st.s;
    final v = svc.view;
    final t = svc.tally;
    final q = v.current;
    final gone = svc.gone;
    final lang = st.mcqLangFor(r.exam);
    Widget body;
    switch (v.phase) {
      case LootPhase.myTurnAsk:
        body = _cards();
      case LootPhase.waitAsk:
        body = _waiting(r.mode == LootMode.fff ? 'lt_wait_first' : 'lt_wait_ask', icon: Icons.hourglass_top_rounded);
      case LootPhase.answer:
        final wait = r.mode == LootMode.fff ? svc.fffWait(q!.i) : Duration.zero;
        if (wait > Duration.zero) {
          final qq = _question(q!);
          body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            QuestionBody(q: qq, lang: qq.showLang(lang)),
            const SizedBox(height: 24),
            Center(child: Text('${(wait.inMilliseconds + 999) ~/ 1000}', style: numStyle(64, color: C.gold))),
            Center(child: Text(s.t('lt_get_ready'), style: small)),
          ]);
        } else {
          body = QuestionView(
            key: ValueKey('lq${q!.i}'),
            q: _question(q),
            lang: lang,
            onSelect: (c) async {
              final e = await svc.answer(q.i, c);
              if (e != null && mounted) toast(context, s.t(e));
            },
          );
        }
      case LootPhase.waitAnswer:
        final mine = svc.as.where((a) => a.i == q!.i && a.uid == svc.me).firstOrNull;
        final asked = r.mode == LootMode.qa && q!.team == svc.myTeam;
        body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _note(asked ? 'lt_wait_their_answer' : 'lt_wait_reveal', Icons.hourglass_top_rounded),
          const SizedBox(height: 12),
          QuestionView(key: ValueKey('lw${q!.i}'), q: _question(q), lang: lang, selected: mine?.c),
        ]);
      case LootPhase.revealed:
      case LootPhase.settling:
        final step = t.steps.where((x) => x.i == q?.i).firstOrNull;
        body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (step != null) _stepLine(step),
          if (v.phase == LootPhase.settling) _note('lt_settling', Icons.calculate_rounded),
          if (v.phase == LootPhase.revealed && r.mode == LootMode.qa && v.askTeam == svc.myTeam) _note('lt_your_turn_next', Icons.touch_app_rounded),
          const SizedBox(height: 12),
          if (q != null)
            QuestionView(
              key: ValueKey('lr${q.i}'),
              q: _question(q, withKey: true),
              lang: lang,
              reveal: true,
              selected: step?.choice ?? -1,
            ),
        ]);
      case LootPhase.lobby:
      case LootPhase.done:
        body = const Loading();
    }
    final idx = q == null ? 0 : (q.revealed ? q.i + 1 : q.i + 1);
    final left = q != null && !q.revealed ? svc.timeLeft(q) : (v.phase == LootPhase.myTurnAsk ? svc.pickLeft : null);
    return Column(children: [
      Container(
        color: C.card2,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(children: [
          Row(children: [
            Text(s.f('lt_q_of', {'i': idx.clamp(1, r.nq), 'n': r.nq}), style: h3),
            const Spacer(),
            if (left != null) ...[
              Icon(Icons.timer_rounded, size: 18, color: left.inSeconds <= 5 ? C.red : C.muted),
              const SizedBox(width: 4),
              Text('${left.inSeconds}s', style: numStyle(15, color: left.inSeconds <= 5 ? C.red : C.text)),
            ],
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (final side in ['A', 'B']) ...[
              Expanded(child: _sideScore(r, side, t.wallet[side] ?? 0, gone)),
              if (side == 'A') const SizedBox(width: 8),
            ],
          ]),
        ]),
      ),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 28), children: [body])),
    ]);
  }

  Widget _sideScore(LootRoom r, String side, int coins, Set<String> gone) {
    final s = AppScope.of(context).s;
    final mem = [for (final u in r.players) if (svc.players[u]?.team == side) u];
    final mine = svc.myTeam == side;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _teamBg[side],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mine ? _teamColor[side]! : C.line),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final u in mem)
              Row(children: [
                StatusDot(gone.contains(u) ? C.red : C.green, size: 7),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(u == svc.me ? s.t('lt_you') : '@${_name(u)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _teamColor[side])),
                ),
              ]),
          ]),
        ),
        Text('$coins', style: numStyle(18, color: C.gold)),
      ]),
    );
  }

  Widget _note(String k, IconData icon) {
    final s = AppScope.of(context).s;
    return Box(
      color: C.card2,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Icon(icon, color: C.gold, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(s.t(k), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.35))),
      ]),
    );
  }

  Widget _waiting(String k, {required IconData icon}) => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Column(children: [
          const SizedBox(width: 36, height: 36, child: CircularProgressIndicator(color: C.gold, strokeWidth: 3)),
          const SizedBox(height: 16),
          Text(AppScope.of(context).s.t(k), style: const TextStyle(fontSize: 16, color: C.muted), textAlign: TextAlign.center),
        ]),
      );

  Widget _stepLine(LootStep st) {
    final s = AppScope.of(context).s;
    final who = st.uid == null ? '' : (st.uid == svc.me ? s.t('lt_you') : '@${_name(st.uid!)}');
    final (txt, color, bg, icon) = switch (st.event) {
      LootEvent.none => (s.t('lt_step_none'), C.muted, C.card2, Icons.timer_off_rounded),
      LootEvent.correct => (s.f('lt_step_ok', {'u': who, 'n': st.moved, 't': st.toSide!}), C.greenText, C.greenBg, Icons.check_circle_rounded),
      LootEvent.wrong => (
          st.toSide != null ? s.f('lt_step_wrong_fff', {'u': who, 'n': st.moved, 't': st.toSide!}) : s.f(st.moved == 0 ? 'lt_step_wrong_qa0' : 'lt_step_wrong_qa', {'u': who, 'n': st.moved}),
          C.redText,
          C.redBg,
          Icons.cancel_rounded
        ),
    };
    return Box(
      color: bg,
      border: color.withValues(alpha: .4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(txt, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: color, height: 1.35))),
      ]),
    );
  }

  Widget _cards() {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.mcqLangFor(svc.room!.exam);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _note('lt_your_turn', Icons.touch_app_rounded),
      const SizedBox(height: 4),
      Text(s.t('lt_your_turn_h'), style: tiny),
      const SizedBox(height: 10),
      if (svc.cards.isEmpty) const Loading(),
      for (final (i, c) in svc.cards.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Box(
            key: ValueKey('lt_card_$i'),
            onTap: () async {
              final e = await svc.sendCard(c);
              if (e != null && mounted) toast(context, s.t(e));
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Tag(s.f('lt_card_n', {'n': i + 1}), color: C.mcq, bg: C.mcqBg),
                const Spacer(),
                const Icon(Icons.send_rounded, color: C.mcq, size: 20),
              ]),
              const SizedBox(height: 8),
              DefaultTextStyle.merge(style: const TextStyle(fontSize: 15), child: QuestionBody(q: c.q, lang: c.q.showLang(lang))),
              const SizedBox(height: 8),
              Text(
                s.f('lt_card_ans', {'a': String.fromCharCode(65 + c.q.answer), 't': c.q.options(c.q.showLang(lang))[c.q.answer]}),
                style: const TextStyle(fontSize: 13.5, color: C.greenText, fontWeight: FontWeight.w700),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
        ),
    ]);
  }

  // ---------------------------------------------------------- नतीजा
  Widget _result(LootRoom r) {
    final st = AppScope.of(context);
    final s = st.s;
    final res = svc.result;
    if (res == null) return const Loading();
    final lang = st.mcqLangFor(r.exam);
    final cancel = res.why == 'cancel';
    final net = res.net;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
      Box(
        color: net > 0 ? C.greenBg : (net < 0 ? C.redBg : C.card),
        border: net > 0 ? const Color(0xFF1F3A28) : (net < 0 ? const Color(0xFF3A1F22) : C.line),
        child: Column(children: [
          Icon(cancel ? Icons.undo_rounded : (net >= 0 ? Icons.emoji_events_rounded : Icons.trending_down_rounded), color: net > 0 ? C.gold : C.muted, size: 40),
          const SizedBox(height: 6),
          Text(s.t(cancel ? 'lt_res_cancel' : (res.why == 'left' ? 'lt_res_left' : 'lt_res_end')), style: h2, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(cancel ? s.f('lt_res_refund', {'e': res.paid}) : s.f('lt_res_net', {'n': _sign(net)}),
              style: numStyle(26, color: net > 0 ? C.green : (net < 0 ? C.redText : C.text))),
          const SizedBox(height: 4),
          Text(s.f('lt_res_line', {'p': res.paid, 'g': res.mine}), style: small),
        ]),
      ),
      if (res.why == 'left') Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('lt_res_left_b'), style: small)),
      if (res.mismatch)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Box(
            color: C.yellowBg,
            border: const Color(0xFF4A3F12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('lt_mismatch'), style: const TextStyle(color: C.yellowText, fontWeight: FontWeight.w700, height: 1.4)),
              TextButton(
                onPressed: () async {
                  final ok = await st.cloud.report(kind: 'loot', target: r.host, gid: r.id, text: 'pay ${res.pay}');
                  if (mounted) toast(context, s.t(ok ? 'ch_reported' : (st.cloud.lastError ?? 'cl_offline')));
                },
                child: Text(s.t('ch_report')),
              ),
            ]),
          ),
        ),
      SectionTitle(s.t('lt_res_players')),
      for (final u in r.players)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Box(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: u == svc.me ? C.ol : C.line,
            child: Row(children: [
              _TeamDot(team: svc.players[u]?.team ?? 'A'),
              const SizedBox(width: 10),
              Expanded(child: Text(u == svc.me ? s.t('lt_you') : '@${_name(u)}', style: h3, maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text(s.f('lt_got', {'g': res.pay[u] ?? 0}), style: small),
              const SizedBox(width: 10),
              SizedBox(
                width: 54,
                child: Text(_sign((res.pay[u] ?? 0) - r.entry),
                    textAlign: TextAlign.right,
                    style: numStyle(16, color: (res.pay[u] ?? 0) > r.entry ? C.green : ((res.pay[u] ?? 0) < r.entry ? C.redText : C.muted))),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 6),
      Text(s.t('lt_res_note'), style: tiny),
      if (res.steps.isNotEmpty) ...[
        SectionTitle(s.t('lt_res_answers')),
        for (final stp in res.steps)
          if (svc.qs.where((q) => q.i == stp.i).firstOrNull case final q?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Box(
                padding: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: ValueKey('lt_res_q${stp.i}'),
                    initiallyExpanded: stp.i == res.steps.first.i,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    title: Text(s.f('lt_res_q', {'i': stp.i + 1}), style: h3),
                    subtitle: Text(
                      switch (stp.event) {
                        LootEvent.none => s.t('lt_step_none'),
                        LootEvent.correct => s.f('lt_step_ok', {'u': stp.uid == svc.me ? s.t('lt_you') : '@${_name(stp.uid!)}', 'n': stp.moved, 't': stp.toSide!}),
                        LootEvent.wrong => stp.toSide != null
                            ? s.f('lt_step_wrong_fff', {'u': stp.uid == svc.me ? s.t('lt_you') : '@${_name(stp.uid!)}', 'n': stp.moved, 't': stp.toSide!})
                            : s.f(stp.moved == 0 ? 'lt_step_wrong_qa0' : 'lt_step_wrong_qa', {'u': stp.uid == svc.me ? s.t('lt_you') : '@${_name(stp.uid!)}', 'n': stp.moved}),
                      },
                      style: small,
                    ),
                    // उत्तर-कुंजी अभी नहीं खुली (खेल बीच में ख़त्म) — सही उत्तर न दिखाएँ (पहले यहाँ हर ऐसे प्रश्न पर "A" सही दिखता था)
                    children: [QuestionView(q: _question(q, withKey: true), lang: lang, reveal: q.revealed, selected: stp.choice ?? -1)],
                  ),
                ),
              ),
            ),
      ],
      const SizedBox(height: 12),
      PrimaryButton(label: s.t('lt_close'), onPressed: () => Navigator.pop(context)),
    ]);
  }
}

class _TeamDot extends StatelessWidget {
  const _TeamDot({required this.team});
  final String team;
  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: _teamBg[team], border: Border.all(color: _teamColor[team]!, width: 1.5)),
        child: Text(team, style: numStyle(14, color: _teamColor[team]!)),
      );
}

class _PotChip extends StatelessWidget {
  const _PotChip({required this.pot});
  final int pot;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(s.t('lt_pot'), style: const TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w700)),
      const SizedBox(width: 6),
      CoinChip(pot),
    ]);
  }
}

/// समुदाय-कार्ड से: login → Coin Loot
void openCoinLoot(BuildContext context) => Navigator.push(context, page(const CoinLootScreen()));

/// v0.3.7 (निदेशक): न्योते का popup/घंटी/सूचना → सीधे कमरे में (कोड अपने-आप, कोई कोड-पन्ना या रुकना नहीं), आते ही तैयार।
/// entry सिक्के popup पर पहले से दिखते हैं ("जुड़ें" = हाँ)।
Future<void> joinLootDirect(BuildContext context, String code) async {
  final st = AppScope.read(context);
  final s = st.s;
  final svc = CoinLootService.of(st.cloud);
  final r = await svc.peek(code);
  if (!context.mounted) return;
  if (r == null) {
    errorToast(context, s.t(svc.peekError ?? 's7_lt_room_gone'));
    return;
  }
  final e = await svc.joinRoom(r);
  if (!context.mounted) return;
  if (e != null) {
    errorToast(context, s.f(e, {'e': r.entry}), detail: svc.lastErrorDetail);
    return;
  }
  await Navigator.push(context, page(LootRoomScreen(rid: r.id)));
}

/// टेस्ट/golden: CloudService से सेवा (बिना context)
CoinLootService lootFor(CloudService c) => CoinLootService.of(c);
