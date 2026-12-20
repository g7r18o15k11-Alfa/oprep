import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/coach_marks.dart';

import '../cloud/cloud_service.dart';
import '../cloud/coinloot_logic.dart';
import '../cloud/coinloot_service.dart';
import '../content/models.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/question_body.dart';
import '../widgets/photo_avatar.dart' show FriendPhotoOr;
import '../widgets/top_banner.dart' show errorToast;
import 'challenges.dart' show ChallengeBadge, openChallenges;
import 'test_runner.dart' show QuestionView;

/// Coin Loot — पढ़ाई से कमाए सिक्कों का ज्ञान-चैलेंज (2 या 4 खिलाड़ी, मित्र/ग्रुप/कोड से; अनजान से मिलान नहीं)।
/// शब्द: "चैलेंज", "entry सिक्के", "पॉट"। सिक्के कभी पैसे से नहीं ख़रीदे जाते, कभी पैसे/इनाम में नहीं बदलते।
CoinLootService lootOf(BuildContext context) => CoinLootService.of(AppScope.read(context).cloud);

const _teamColor = {'A': C.notes, 'B': C.physical, 'H': C.ol};

String _sign(int n) => n > 0 ? '+$n' : '$n';

class CoinLootScreen extends StatefulWidget {
  const CoinLootScreen({super.key, this.joinCode, this.phase});

  /// screenshot-टेस्ट: पृष्ठभूमि की गति रोकें
  final double? phase;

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
      final r = await showCommInput(context, title: s.t('lt_join'), icon: Icons.vpn_key_rounded, fields: [CommField(s.t('lt_code'), maxLength: 6, caps: true)], button: s.t('lt_join_go'), buttonIcon: Icons.login_rounded);
      if (r == null || r.first.trim().isEmpty) return;
      c = r.first;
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
    final gold = G.gold2;
    final rooms = st.store.read(CoinLootService.localKey)?['rooms'] as Map? ?? const {};
    final live = [
      for (final e in rooms.entries)
        if ((e.value as Map)['credited'] != true && st.now.difference(DateTime.fromMillisecondsSinceEpoch(((e.value as Map)['at'] as num? ?? 0).toInt())) < LootRules.roomLife)
          (id: '${e.key}', code: '${(e.value as Map)['code'] ?? ''}'),
    ];
    final hist = svc.history();
    String mname(Object? m) => s.t(m == 'fff' || m == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa');
    return CommPage(
      title: s.t('lt_name'),
      icon: Icons.bolt_rounded,
      voiceId: 'loot',
      voiceIntro: true,
      phase: widget.phase,
      // v0.3.6: दोस्तों के साथ लाइव मैच (सिक्के दाँव पर नहीं) — अलग पन्ना
      toolsLeft: st.cloud.signedIn
          ? ChallengeBadge(child: CommChipBtn(key: const ValueKey('lt_play_friends'), label: s.t('cx_play_short'), icon: Icons.sports_kabaddi_rounded, color: CommPalette.of().strips[1], filled: false, onTap: () => openChallenges(context)))
          : null,
      children: [
        CommHint(s.t('cx_lt_h1'), icon: Icons.savings_rounded, color: gold),
        CommHint(s.t('cx_lt_h2'), icon: Icons.check_circle_rounded, color: G.green),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
            child: GameBtn(
              key: const ValueKey('lt_create'),
              label: s.t('lt_create_btn'),
              icon: Icons.add_rounded,
              height: 42,
              loop: live.isEmpty,
              onTap: () async {
                await Navigator.push(context, page(const CreateLootScreen()));
                if (mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: GameBtn(key: const ValueKey('lt_join_btn'), label: s.t('lt_join_btn'), icon: Icons.vpn_key_rounded, kind: GameBtnKind.dark, color: gold, height: 42, onTap: () => _join())),
        ]),
        if (live.isNotEmpty) ...[
          CommSection(s.t('lt_active'), color: G.green, count: live.length),
          for (final r in live)
            Padding(
              padding: const EdgeInsets.only(bottom: 7, right: 4),
              child: CommStrip(
                key: ValueKey('lt_room_${r.id}'),
                color: G.green,
                hot: true,
                lead: const CommHexIcon(Icons.play_arrow_rounded, color: G.green, size: 30),
                title: s.f('cx_lt_room', {'c': r.code}),
                trailing: const StripGo(color: G.green),
                onTap: () async {
                  await svc.open(r.id);
                  if (!context.mounted) return;
                  await Navigator.push(context, page(LootRoomScreen(rid: r.id)));
                  if (mounted) setState(() {});
                },
              ),
            ),
        ],
        FutureBuilder<List<LootInvite>>(
          future: _inv,
          builder: (context, snap) {
            final l = snap.data ?? const [];
            if (l.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CommSection(s.t('lt_invites'), color: gold, count: l.length),
              for (final i in l)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: CommCard(
                    color: gold,
                    child: Row(children: [
                      HexAvatar(size: 38, ring: gold, child: LetterFace(i.name, color: commColorFor(i.name))),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('@${i.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: Colors.white, height: 1.1)),
                          Text(s.f('cx_lt_inv', {'m': mname(i.mode), 'e': i.entry}), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: G.muted, height: 1.2)),
                        ]),
                      ),
                      CommChipBtn(label: s.t('lt_join_go'), color: G.green, icon: Icons.login_rounded, onTap: () => _join(i.code)),
                      const SizedBox(width: 4),
                      CommChipBtn(
                        label: '',
                        tooltip: s.t('lt_decline'),
                        color: G.muted,
                        icon: Icons.close_rounded,
                        filled: false,
                        onTap: () async {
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
        CommSection(s.t('lt_how'), color: CommPalette.of().accent),
        for (final (n, k) in const ['cx_lt_r1', 'cx_lt_r2', 'cx_lt_r3', 'cx_lt_r4', 'cx_lt_r5', 'cx_lt_r6'].indexed) CommHint(s.t(k), step: '${n + 1}', color: CommPalette.of().strips[n % 5]),
        CommHint(s.t('lt_never_money'), icon: Icons.verified_user_rounded, color: G.green),
        if (hist.isNotEmpty) ...[
          CommSection(s.t('lt_past'), color: G.muted, count: hist.length),
          for (final h in hist)
            Builder(builder: (context) {
              final net = (h['net'] as num).toInt();
              final cancel = h['why'] == 'cancel';
              final k = cancel || net == 0 ? G.muted : (net > 0 ? G.green : G.red);
              return Padding(
                padding: const EdgeInsets.only(bottom: 6, right: 4),
                child: CommStrip(
                  color: k,
                  height: 42,
                  lead: CommHexIcon(h['mode'] == 'fff' ? Icons.flash_on_rounded : Icons.forum_rounded, color: k, size: 26),
                  title: s.f('lt_past_line', {'m': mname(h['mode']), 'e': h['entry']}),
                  trailing: Text(cancel ? s.t('lt_refunded') : s.f('lt_net', {'n': _sign(net)}), style: numStyle(14, color: Color.lerp(k, Colors.white, .25)!)),
                ),
              );
            }),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ चैलेंज बनाना

class CreateLootScreen extends StatefulWidget {
  const CreateLootScreen({super.key, this.inviteFriend, this.phase});

  /// screenshot-टेस्ट: पृष्ठभूमि की गति रोकें
  final double? phase;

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

  /// नियॉन स्क्वॉड (20 दिसं): एक नज़र का पन्ना — दो मोड-पट्टियाँ, फिर खिलाड़ी/विषय/सिक्के/प्रश्न की तिरछी
  /// चुनाव-चिप (कोई dropdown नहीं, सब सामने), पॉट की एक पंक्ति; "चैलेंज बनाएँ" नीचे हमेशा दिखता।
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    final man = st.repo.manifestIfLoaded(st.exam);
    final counts = mode == LootMode.fff ? LootRules.fffCounts : LootRules.qaCounts;
    if (!counts.contains(nq)) nq = counts.first;
    final pot = entry * size;
    final share = lootShare(pot, nq);
    final subjects = [for (final x in man?.subjects ?? const <Subject>[]) if (x.q > 0) x];
    final canPay = st.coins.balance >= entry;
    Widget modeStrip(LootMode m, String key, String title, String sub, IconData ic, Color k) {
      final on = mode == m;
      return Padding(
        padding: const EdgeInsets.only(bottom: 7, right: 4),
        child: CommStrip(
          key: ValueKey(key),
          color: on ? k : G.muted,
          hot: on,
          height: 48,
          lead: CommHexIcon(ic, color: on ? k : G.muted, size: 30),
          title: title,
          sub: sub,
          trailing: Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? Color.lerp(k, Colors.white, .3) : G.faint, size: 22),
          onTap: () => setState(() => mode = m),
        ),
      );
    }

    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 9, bottom: 5, left: 2),
          child: Text(t, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Color.lerp(pal.accent, Colors.white, .45), height: 1.1)),
        );

    return CommPage(
      title: s.t('lt_create'),
      icon: Icons.bolt_rounded,
      phase: widget.phase,
      toolsLeft: widget.inviteFriend != null ? GoldTag(s.f('lt_will_invite', {'u': widget.inviteFriend!.username}), key: const ValueKey('lt_will_invite'), size: 11) : null,
      bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // बटन बंद हो तो उसके ठीक ऊपर छोटा कारण
        if (!canPay)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text(s.f('lt_need_short', {'e': entry, 'b': st.coins.balance}),
                key: const ValueKey('lt_create_why'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFFFFB4B4), height: 1.2)),
          ),
        GameBtn(key: const ValueKey('lt_create_go'), label: s.f('lt_create_go', {'e': entry}), icon: Icons.bolt_rounded, height: 44, loop: canPay, onTap: busy || !canPay ? null : _go),
      ]),
      children: [
        CommSection(s.t('cx_lt_mode'), color: pal.accent),
        modeStrip(LootMode.qa, 'lt_mode_qa', s.t('lt_mode_qa'), s.t('s7_lt_mode_qa_s'), Icons.forum_rounded, pal.strips[0]),
        modeStrip(LootMode.fff, 'lt_mode_fff', s.t('lt_mode_fff'), s.t('s7_lt_mode_fff_s'), Icons.flash_on_rounded, pal.strips[1]),
        CommSection(s.t('s7_lt_settings'), color: pal.accent),
        label(s.t('cx_lt_size')),
        Wrap(key: const ValueKey('lt_size'), spacing: 6, runSpacing: 6, children: [
          for (final v in LootRules.sizes) CommPick(key: ValueKey('lt_size_$v'), label: s.t(v == 2 ? 'cx_lt_1v1' : 'cx_lt_2v2'), icon: v == 2 ? Icons.person_rounded : Icons.groups_rounded, selected: size == v, onTap: () => setState(() => size = v)),
        ]),
        label(s.t('cx_lt_subj')),
        Wrap(key: const ValueKey('lt_subj'), spacing: 6, runSpacing: 6, children: [
          CommPick(key: const ValueKey('lt_subj_mix'), label: s.t('lt_mix'), selected: subj == 'mix', color: pal.strips[2], onTap: () => setState(() => subj = 'mix')),
          for (final x in subjects) CommPick(key: ValueKey('lt_subj_${x.id}'), label: x.name(st.lang), selected: subj == x.id, color: pal.strips[2], onTap: () => setState(() => subj = x.id)),
        ]),
        label(s.t('cx_lt_entry')),
        Wrap(key: const ValueKey('lt_entry'), spacing: 6, runSpacing: 6, children: [
          for (final v in LootRules.entries)
            Opacity(
              opacity: st.coins.balance >= v ? 1 : .4,
              child: CommPick(key: ValueKey('lt_entry_$v'), label: '$v', icon: Icons.toll_rounded, selected: entry == v, color: G.gold2, onTap: st.coins.balance >= v ? () => setState(() => entry = v) : null),
            ),
        ]),
        label(s.t('cx_lt_nq')),
        Wrap(key: const ValueKey('lt_nq'), spacing: 6, runSpacing: 6, children: [
          for (final v in counts) CommPick(key: ValueKey('lt_nq_$v'), label: '$v', selected: nq == v, color: pal.strips[4], onTap: () => setState(() => nq = v)),
        ]),
        const SizedBox(height: 12),
        CommCard(
          color: G.gold2,
          child: Row(children: [
            const GoldCoin(size: 22),
            const SizedBox(width: 9),
            Expanded(child: Text(s.f('s7_lt_pot_line', {'p': pot, 's': share}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFFFFE9A8), height: 1.25))),
          ]),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ कमरा: लॉबी → खेल → नतीजा

class LootRoomScreen extends StatefulWidget {
  const LootRoomScreen({super.key, required this.rid, this.phase});
  final String rid;

  /// screenshot-टेस्ट: पृष्ठभूमि की गति रोकें
  final double? phase;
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
      child: switch (r?.state) {
        null => CommPage(title: s.t('lt_name'), icon: Icons.bolt_rounded, phase: widget.phase, children: const [SizedBox(height: 40), Loading()]),
        // लॉबी/नतीजा = पूरा पन्ना (PlayerBar → शीर्षक → पॉट); v0.3.7: लॉबी के नीचे छोड़ें (लाल) · चालू करें (हरा)
        'lobby' || 'done' => CommPage(
            // शीर्षक "सिक्का लूट" (मोड का नाम "सवाल-जवाब" कम्युनिटी के सवाल-जवाब पन्ने से टकराता था) — मोड नीचे चिप में
            title: s.t('lt_name'),
            icon: Icons.bolt_rounded,
            phase: widget.phase,
            toolsLeft: _PotChip(pot: r!.pot),
            bottom: r.state == 'lobby' ? _lobbyBar(r) : null,
            children: r.state == 'lobby' ? _lobby(r) : _result(r),
          ),
        // खेल: केवल पतला HUD (पढ़ाई-क्षेत्र शांत — पृष्ठभूमि स्थिर)
        _ => Scaffold(
            backgroundColor: G.bg,
            body: CommBackdrop(
              phase: widget.phase ?? .35,
              child: SafeArea(
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                    child: Row(children: [
                      const CommBack(),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('${s.t('lt_name')} · ${s.t(r!.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa')}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18, color: Colors.white, height: 1.1)),
                      ),
                      _PotChip(pot: svc.tally.pot),
                    ]),
                  ),
                  Expanded(child: _game(r)),
                ]),
              ),
            ),
          ),
      },
    );
  }

  // ---------------------------------------------------------- लॉबी
  /// v0.3.7 (निदेशक): कोड बड़ा सुनहरी पट्टी पर · "दोस्त को बुलाएँ" सबसे चमकीला मुख्य बटन · "ग्रुप में कोड भेजें" दूसरा ·
  /// बुलाया दोस्त अभी नहीं आया तो "दोस्त को फिर याद दिलाएँ" · आते ही सब तैयार (अलग "मैं तैयार हूँ" नहीं)।
  List<Widget> _lobby(LootRoom r) {
    final st = AppScope.of(context);
    final s = st.s;
    final host = svc.isHost;
    final me = svc.mine;
    final waiting = host ? svc.waitingFor : const <String, String>{};
    final block = svc.startBlock;
    final pal = CommPalette.of();
    return [
      Container(
        key: const ValueKey('lt_code_box'),
        height: 64,
        padding: const EdgeInsets.fromLTRB(18, 4, 10, 4),
        decoration: ShapeDecoration(
          shape: const SlantBorder(slant: 14),
          gradient: const LinearGradient(colors: [G.gold1, G.gold2, G.gold3]),
          shadows: GfxScope.lite(context) ? null : [BoxShadow(color: G.gold2.withValues(alpha: .4), blurRadius: 16, spreadRadius: -4)],
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('lt_room_code'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.onGold, height: 1)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(r.code, key: const ValueKey('lt_code_big'), style: numStyle(34, color: G.onGold).copyWith(letterSpacing: 6, height: 1.1)),
              ),
            ]),
          ),
          IconButton(
            tooltip: s.t('lt_copy'),
            iconSize: 28,
            icon: const Icon(Icons.copy_rounded, color: G.onGold),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: r.code));
              toast(context, s.t('lt_copied'));
            },
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        CommPick(label: s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa'), icon: r.mode == LootMode.fff ? Icons.flash_on_rounded : Icons.forum_rounded, selected: true, color: pal.strips[r.mode == LootMode.fff ? 1 : 0]),
        CommPick(label: s.f('lt_coins', {'n': r.entry}), icon: Icons.toll_rounded, selected: true, color: G.gold2),
        CommPick(label: s.f('lt_nq', {'n': r.nq}), selected: false, color: pal.accent),
        CommPick(label: r.sname, selected: false, color: pal.accent),
        CommPick(label: s.t(r.size == 2 ? 'cx_lt_1v1' : 'cx_lt_2v2'), selected: false, color: pal.accent),
      ]),
      const SizedBox(height: 10),
      if (host) ...[
        GameBtn(key: const ValueKey('lt_invite_friend'), label: s.t('lt_invite_friend'), icon: Icons.person_add_alt_1_rounded, kind: GameBtnKind.accent, color: G.green, height: 42, loop: waiting.isEmpty && r.players.length < r.size, onTap: _inviteFriend),
        const SizedBox(height: 7),
      ],
      GameBtn(key: const ValueKey('lt_send_group'), label: s.t('lt_send_group'), icon: Icons.groups_rounded, kind: GameBtnKind.dark, color: G.gold2, height: 40, onTap: _sendGroup),
      for (final e in waiting.entries)
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: GameBtn(
            key: ValueKey('lt_remind_${e.key}'),
            label: s.f('s7_lt_remind', {'u': e.value}),
            icon: Icons.notifications_active_rounded,
            kind: GameBtnKind.dark,
            color: pal.accent,
            height: 40,
            onTap: () async {
              final err = await svc.remind(e.key, e.value);
              if (mounted) toast(context, s.t(err ?? 's7_lt_reminded'));
            },
          ),
        ),
      CommSection(s.f('lt_players', {'n': r.players.length, 'm': r.size}), color: pal.accent),
      for (var i = 0; i < r.size; i++) _seat(r, i),
      if (r.size == 4 && me != null)
        Row(children: [
          for (final t in ['A', 'B']) ...[
            Expanded(child: CommPick(label: s.f('lt_join_team', {'t': t}), selected: me.team == t, color: _teamColor[t], onTap: me.team == t ? null : () => svc.setTeam(t))),
            if (t == 'A') const SizedBox(width: 8),
          ],
        ]),
      const SizedBox(height: 6),
      CommHint(s.t('s7_lt_start_${block ?? 'ok'}'), key: const ValueKey('lt_start_state'), icon: block == null ? Icons.check_circle_rounded : Icons.hourglass_top_rounded, color: block == null ? G.green : G.amber),
      CommHint(s.t('cx_lt_gone'), icon: Icons.wifi_off_rounded, color: G.muted),
    ];
  }

  Widget _lobbyBar(LootRoom r) {
    final s = AppScope.of(context).s;
    final host = svc.isHost;
    return SafeArea(
      top: false,
      child: Row(children: [
          Expanded(
            child: GameBtn(
              key: const ValueKey('lt_exit'),
              label: s.t('s7_lt_exit'),
              kind: GameBtnKind.danger,
              icon: Icons.logout_rounded,
              height: 42,
              onTap: () async {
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
            child: GameBtn(
              key: const ValueKey('lt_start'),
              label: s.t('lt_start'),
              kind: GameBtnKind.accent,
              color: G.green,
              icon: Icons.play_arrow_rounded,
              height: 42,
              loop: svc.canStart,
              onTap: svc.canStart
                  ? () async {
                      final e = await svc.start();
                      if (e != null && mounted) errorToast(context, s.t(e), detail: svc.lastErrorDetail);
                    }
                  : null,
            ),
          ),
        ]),
    );
  }

  Widget _seat(LootRoom r, int i) {
    final s = AppScope.of(context).s;
    final uid = i < r.players.length ? r.players[i] : null;
    final p = uid == null ? null : svc.players[uid];
    if (p == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 7, right: 4),
        child: CommStrip(
          key: ValueKey('lt_seat_$i'),
          color: G.faint,
          height: 44,
          lead: const CommHexIcon(Icons.person_outline_rounded, color: G.faint, size: 28),
          title: s.t('lt_empty_seat'),
        ),
      );
    }
    final k = _teamColor[p.team] ?? G.cyan;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7, right: 4),
      child: CommStrip(
        key: ValueKey('lt_seat_$i'),
        color: k,
        height: 48,
        hot: p.uid == svc.me,
        lead: HexAvatar(size: 34, ring: k, child: LetterFace(p.name, color: commColorFor(p.name))),
        title: '@${p.name}',
        sub: [if (p.uid == r.host) s.t('lt_host'), if (r.size == 4) s.f('lt_team', {'t': p.team})].join(' · '),
        trailing: CommPick(label: s.t(p.ready ? 'lt_is_ready' : 'lt_waiting'), icon: p.ready ? Icons.check_rounded : Icons.hourglass_empty_rounded, selected: p.ready, color: p.ready ? G.green : G.muted),
      ),
    );
  }

  Future<void> _inviteFriend() async {
    final st = AppScope.read(context);
    final s = st.s;
    final fr = (await st.cloud.friends()).where((f) => f.status == 'ok').toList();
    if (!mounted) return;
    await showCommSheet<void>(
      context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          CommSheetTitle(s.t('lt_invite_friend'), icon: Icons.person_add_alt_1_rounded, color: G.green),
          if (fr.isEmpty) CommHint(s.t('lt_no_friends'), icon: Icons.info_outline_rounded, color: G.muted),
          for (final f in fr)
            Padding(
              padding: const EdgeInsets.only(bottom: 7, right: 4),
              child: CommStrip(
                key: ValueKey('lt_inv_${f.uid}'),
                color: G.green,
                height: 46,
                lead: HexAvatar(size: 32, ring: G.green, child: FriendPhotoOr(uid: f.uid, size: 32, fallback: LetterFace(f.username, color: commColorFor(f.username)))),
                title: '@${f.username}',
                trailing: CommChipBtn(
                  label: s.t('lt_invite'),
                  color: G.green,
                  icon: Icons.send_rounded,
                  onTap: () async {
                    final e = await svc.invite(f.uid, name: f.username);
                    if (c.mounted) Navigator.pop(c);
                    if (mounted) toast(context, s.t(e ?? 'lt_invited'));
                  },
                ),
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
    final k = CommPalette.of().strips[2];
    await showCommSheet<void>(
      context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          CommSheetTitle(s.t('lt_send_group'), icon: Icons.groups_rounded, color: k),
          if (gs.isEmpty) CommHint(s.t('gr_none'), icon: Icons.info_outline_rounded, color: G.muted),
          for (final g in gs)
            Padding(
              padding: const EdgeInsets.only(bottom: 7, right: 4),
              child: CommStrip(
                key: ValueKey('lt_grp_${g.id}'),
                color: k,
                height: 46,
                lead: CommHexIcon(Icons.groups_rounded, color: k, size: 28),
                title: g.name,
                trailing: const Icon(Icons.send_rounded, size: 20, color: Colors.white70),
                onTap: () async {
                  final e = await st.cloud.send(g, s.f('lt_group_msg', {'c': r.code, 'e': r.entry, 'm': s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa')}));
                  if (c.mounted) Navigator.pop(c);
                  if (mounted) toast(context, e == null ? s.t('lt_sent') : s.f(e, {'s': st.cloud.secondsToNextMessage()}));
                },
              ),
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
        margin: const EdgeInsets.fromLTRB(10, 6, 12, 0),
        padding: const EdgeInsets.fromLTRB(14, 7, 14, 8),
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 10, side: BorderSide(color: CommPalette.of().accent.withValues(alpha: .55))),
          gradient: const LinearGradient(colors: [Color(0xF0141A3A), Color(0xF00B1022)]),
        ),
        child: Column(children: [
          Row(children: [
            Text(s.f('lt_q_of', {'i': idx.clamp(1, r.nq), 'n': r.nq}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, height: 1.1)),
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
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 28), children: [body])),
    ]);
  }

  Widget _sideScore(LootRoom r, String side, int coins, Set<String> gone) {
    final s = AppScope.of(context).s;
    final mem = [for (final u in r.players) if (svc.players[u]?.team == side) u];
    final mine = svc.myTeam == side;
    final k = _teamColor[side]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 7, side: BorderSide(color: mine ? k : G.line, width: mine ? 1.5 : 1)),
        gradient: LinearGradient(colors: [G.deep(k, .4), const Color(0xF00E1226)]),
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
        const GoldCoin(size: 14),
        const SizedBox(width: 4),
        Text('$coins', style: numStyle(18, color: G.gold1)),
      ]),
    );
  }

  Widget _note(String k, IconData icon) => CommHint(AppScope.of(context).s.t(k), icon: icon, color: G.gold2);

  Widget _waiting(String k, {required IconData icon}) => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Column(children: [
          CommHexIcon(icon, color: CommPalette.of().accent, size: 52),
          const SizedBox(height: 12),
          const SizedBox(width: 120, child: LinearProgressIndicator(minHeight: 3, color: G.gold2, backgroundColor: Color(0x33FFFFFF))),
          const SizedBox(height: 12),
          Text(AppScope.of(context).s.t(k), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 15, color: G.muted), textAlign: TextAlign.center),
        ]),
      );

  Widget _stepLine(LootStep st) {
    final s = AppScope.of(context).s;
    final who = st.uid == null ? '' : (st.uid == svc.me ? s.t('lt_you') : '@${_name(st.uid!)}');
    final (txt, color, icon) = switch (st.event) {
      LootEvent.none => (s.t('lt_step_none'), G.muted, Icons.timer_off_rounded),
      LootEvent.correct => (s.f('lt_step_ok', {'u': who, 'n': st.moved, 't': st.toSide!}), G.green, Icons.check_circle_rounded),
      LootEvent.wrong => (
          st.toSide != null ? s.f('lt_step_wrong_fff', {'u': who, 'n': st.moved, 't': st.toSide!}) : s.f(st.moved == 0 ? 'lt_step_wrong_qa0' : 'lt_step_wrong_qa', {'u': who, 'n': st.moved}),
          G.red,
          Icons.cancel_rounded
        ),
    };
    return CommHint(txt, icon: icon, color: color);
  }

  Widget _cards() {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.mcqLangFor(svc.room!.exam);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _note('lt_your_turn', Icons.touch_app_rounded),
      CommHint(s.t('lt_your_turn_h'), icon: Icons.info_outline_rounded, color: G.muted),
      const SizedBox(height: 4),
      if (svc.cards.isEmpty) const Loading(),
      for (final (i, c) in svc.cards.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GestureDetector(
            key: ValueKey('lt_card_$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              final e = await svc.sendCard(c);
              if (e != null && mounted) toast(context, s.t(e));
            },
            child: CommCard(
            color: CommPalette.of().strips[i % 5],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                GoldTag(s.f('lt_card_n', {'n': i + 1}), size: 11),
                const Spacer(),
                CommChipBtn(label: s.t('cx_lt_send_q'), color: CommPalette.of().strips[i % 5], icon: Icons.send_rounded),
              ]),
              const SizedBox(height: 8),
              DefaultTextStyle.merge(style: const TextStyle(fontSize: 15), child: QuestionBody(q: c.q, lang: c.q.showLang(lang))),
              const SizedBox(height: 8),
              Text(
                s.f('lt_card_ans', {'a': String.fromCharCode(65 + c.q.answer), 't': c.q.options(c.q.showLang(lang))[c.q.answer]}),
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF7CF5B0), fontWeight: FontWeight.w700),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
          ),
        ),
    ]);
  }

  // ---------------------------------------------------------- नतीजा
  List<Widget> _result(LootRoom r) {
    final st = AppScope.of(context);
    final s = st.s;
    final res = svc.result;
    if (res == null) return const [SizedBox(height: 40), Loading()];
    final lang = st.mcqLangFor(r.exam);
    final cancel = res.why == 'cancel';
    final net = res.net;
    final k = cancel || net == 0 ? CommPalette.of().accent : (net > 0 ? G.green : G.red);
    return [
      // नतीजा-पट्टी: जीत = हरी चमक + सुनहरी ट्रॉफ़ी, हार = लाल, बराबर/वापसी = आसमानी
      CommCard(
        key: const ValueKey('lt_res_card'),
        color: k,
        pad: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          CommHexIcon(cancel ? Icons.undo_rounded : (net >= 0 ? Icons.emoji_events_rounded : Icons.trending_down_rounded), color: net > 0 ? G.gold2 : k, size: 50),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t(cancel ? 'lt_res_cancel' : (res.why == 'left' ? 'lt_res_left' : 'lt_res_end')), maxLines: 2, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, height: 1.15)),
              Text(cancel ? s.f('lt_res_refund', {'e': res.paid}) : s.f('lt_res_net', {'n': _sign(net)}), style: numStyle(24, color: Color.lerp(k, Colors.white, .2)!)),
              Text(s.f('lt_res_line', {'p': res.paid, 'g': res.mine}), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: G.muted, height: 1.2)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 6),
      if (res.why == 'left') CommHint(s.t('lt_res_left_b'), icon: Icons.wifi_off_rounded, color: G.amber),
      if (res.mismatch)
        CommCard(
          color: G.amber,
          child: Row(children: [
            Expanded(child: Text(s.t('lt_mismatch'), style: const TextStyle(fontFamily: 'Mukta', color: Color(0xFFFFE08A), fontWeight: FontWeight.w700, fontSize: 13, height: 1.3))),
            const SizedBox(width: 6),
            CommChipBtn(
              label: s.t('ch_report'),
              color: G.red,
              icon: Icons.flag_rounded,
              onTap: () async {
                final ok = await st.cloud.report(kind: 'loot', target: r.host, gid: r.id, text: 'pay ${res.pay}');
                if (mounted) toast(context, s.t(ok ? 'ch_reported' : (st.cloud.lastError ?? 'cl_offline')));
              },
            ),
          ]),
        ),
      CommSection(s.t('lt_res_players'), color: CommPalette.of().accent),
      for (final u in r.players)
        Builder(builder: (context) {
          final got = res.pay[u] ?? 0;
          final d = got - r.entry;
          final c = d > 0 ? G.green : (d < 0 ? G.red : G.muted);
          final name = u == svc.me ? s.t('lt_you') : '@${_name(u)}';
          return Padding(
            padding: const EdgeInsets.only(bottom: 7, right: 4),
            child: CommStrip(
              key: ValueKey('lt_res_p_$u'),
              color: _teamColor[svc.players[u]?.team ?? 'A'] ?? G.cyan,
              hot: u == svc.me,
              height: 46,
              lead: HexAvatar(size: 32, ring: _teamColor[svc.players[u]?.team ?? 'A'], child: LetterFace(_name(u), color: commColorFor(_name(u)))),
              title: name,
              sub: s.f('lt_got', {'g': got}),
              trailing: Text(_sign(d), style: numStyle(17, color: Color.lerp(c, Colors.white, .2)!)),
            ),
          );
        }),
      CommHint(s.t('lt_res_note'), icon: Icons.info_outline_rounded, color: G.muted),
      if (res.steps.isNotEmpty) ...[
        CommSection(s.t('lt_res_answers'), color: CommPalette.of().accent),
        for (final stp in res.steps)
          if (svc.qs.where((q) => q.i == stp.i).firstOrNull case final q?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CommCard(
                color: switch (stp.event) { LootEvent.correct => G.green, LootEvent.wrong => G.red, LootEvent.none => G.muted },
                pad: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: ValueKey('lt_res_q${stp.i}'),
                    initiallyExpanded: stp.i == res.steps.first.i,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    iconColor: Colors.white70,
                    collapsedIconColor: Colors.white70,
                    title: Text(s.f('lt_res_q', {'i': stp.i + 1}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: Colors.white, height: 1.1)),
                    subtitle: Text(
                      switch (stp.event) {
                        LootEvent.none => s.t('lt_step_none'),
                        LootEvent.correct => s.f('lt_step_ok', {'u': stp.uid == svc.me ? s.t('lt_you') : '@${_name(stp.uid!)}', 'n': stp.moved, 't': stp.toSide!}),
                        LootEvent.wrong => stp.toSide != null
                            ? s.f('lt_step_wrong_fff', {'u': stp.uid == svc.me ? s.t('lt_you') : '@${_name(stp.uid!)}', 'n': stp.moved, 't': stp.toSide!})
                            : s.f(stp.moved == 0 ? 'lt_step_wrong_qa0' : 'lt_step_wrong_qa', {'u': stp.uid == svc.me ? s.t('lt_you') : '@${_name(stp.uid!)}', 'n': stp.moved}),
                      },
                      style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: G.muted, height: 1.25),
                    ),
                    // उत्तर-कुंजी अभी नहीं खुली (खेल बीच में ख़त्म) — सही उत्तर न दिखाएँ (पहले यहाँ हर ऐसे प्रश्न पर "A" सही दिखता था)
                    children: [QuestionView(q: _question(q, withKey: true), lang: lang, reveal: q.revealed, selected: stp.choice ?? -1)],
                  ),
                ),
              ),
            ),
      ],
      const SizedBox(height: 10),
      GameBtn(key: const ValueKey('lt_close'), label: s.t('lt_close'), icon: Icons.check_rounded, height: 42, onTap: () => Navigator.pop(context)),
    ];
  }
}

class _PotChip extends StatelessWidget {
  const _PotChip({required this.pot});
  final int pot;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Container(
      key: const ValueKey('lt_pot'),
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: G.gold2.withValues(alpha: .8))), color: const Color(0xCC2A1E06)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(s.t('lt_pot'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: Color(0xFFFFE08A), fontWeight: FontWeight.w800)),
        const SizedBox(width: 6),
        const GoldCoin(size: 16),
        const SizedBox(width: 4),
        Text('$pot', style: numStyle(15, color: G.gold1)),
      ]),
    );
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
