import 'package:oprep_style/plain.dart';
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
import '../widgets/photo_avatar.dart' show FriendPhotoOr, PersonPhotoOr;
import '../widgets/top_banner.dart' show errorToast;
import 'package:share_plus/share_plus.dart';
import '../core/flavor.dart';
import '../core/recorder.dart' show RecordingController;
import '../engine/mission.dart' show lootMatch, weekLootSteps;
import 'challenges.dart' show ChallengeBadge, openChallenges;
import 'record_flow.dart' show RecordSession;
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
      // v0.6: न्योते का संदेश/कोड कॉपी किया हो (या इंस्टॉल-पन्ने ने कॉपी किया) तो खाना पहले से भरा — टाइप नहीं करना
      final clip = await lootCodeFromClipboard();
      if (!mounted) return;
      final r = await showCommInput(context, title: s.t('lt_join'), icon: Icons.vpn_key_rounded, fields: [CommField(s.t('lt_code'), maxLength: 6, caps: true, initial: clip)], button: s.t('lt_join_go'), buttonIcon: Icons.login_rounded);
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
              height: Plain.h(42),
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
              padding: const EdgeInsets.only(bottom: 4),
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
                      HexAvatar(size: 38, ring: gold, child: PersonPhotoOr(uid: i.from, size: 60, fallback: LetterFace(i.name, color: commColorFor(i.name)))),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('@${i.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: C.hi, height: 1.1)),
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
                padding: const EdgeInsets.only(bottom: 4),
                child: CommStrip(
                  color: k,
                  height: Plain.h(42),
                  lead: CommHexIcon(h['mode'] == 'fff' ? Icons.flash_on_rounded : Icons.forum_rounded, color: k, size: 26),
                  title: s.f('lt_past_line', {'m': mname(h['mode']), 'e': h['entry']}),
                  trailing: Text(cancel ? s.t('lt_refunded') : s.f('lt_net', {'n': _sign(net)}), style: numStyle(14, color: G.lift(k, .25))),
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
  bool _restored = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored) return;
    _restored = true;
    final l = lootOf(context).lastSetup;
    if (l.isEmpty) return;
    mode = l['m'] == 'fff' ? LootMode.fff : LootMode.qa;
    final sz = (l['size'] as num?)?.toInt(), en = (l['entry'] as num?)?.toInt(), q = (l['nq'] as num?)?.toInt();
    if (sz != null && LootRules.sizes.contains(sz)) size = sz;
    if (en != null && LootRules.entries.contains(en)) entry = en;
    if (q != null) nq = q;
    if (l['subj'] is String) subj = l['subj'] as String;
  }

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
    svc.saveSetup({'m': mode == LootMode.fff ? 'fff' : 'qa', 'size': size, 'entry': entry, 'nq': nq, 'subj': subj});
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
    // पिछली बार का विषय इस परीक्षा में न हो तो "मिला-जुला"
    if (man != null && subj != 'mix' && !subjects.any((x) => x.id == subj)) subj = 'mix';
    final canPay = st.coins.balance >= entry;
    Widget modeStrip(LootMode m, String key, String title, String sub, IconData ic, Color k) {
      final on = mode == m;
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: CommStrip(
          key: ValueKey(key),
          color: on ? k : G.muted,
          hot: on,
          height: Plain.h(48),
          lead: CommHexIcon(ic, color: on ? k : G.muted, size: 30),
          title: title,
          sub: sub,
          trailing: Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? G.lift(k, .3) : G.faint, size: 22),
          onTap: () => setState(() => mode = m),
        ),
      );
    }

    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 9, bottom: 5, left: 2),
          child: Text(t, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Plain.title(G.liftPg(pal.accent, .45)), height: 1.1)),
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
                key: const ValueKey('lt_create_why'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: Duo(0xFFFFB4B4, 0xFFBD0505, 0xFFC02020), height: 1.2)),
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
            Expanded(child: Text(s.f('s7_lt_pot_line', {'p': pot, 's': share}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: Duo(0xFFFFE9A8, 0xFF775A03, 0xFF1457B8), height: 1.25))),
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadFriends());
      _syncAuto();
    });
  }

  void _changed() {
    if (!mounted) return;
    _syncAuto();
    setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    _auto?.cancel();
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
            // शीर्षक "Coin Loot" (मोड का नाम "सवाल-जवाब" कम्युनिटी के सवाल-जवाब पन्ने से टकराता था) — मोड नीचे चिप में
            title: s.t('lt_name'),
            icon: Icons.bolt_rounded,
            phase: widget.phase,
            toolsLeft: r!.state == 'lobby' ? _exitChip(r) : _PotChip(pot: r.pot),
            bottom: r.state == 'lobby' ? _lobbyBar(r) : null,
            children: r.state == 'lobby' ? (() { _seatNo = 0; return _lobby(r); })() : _result(r),
          ),
        // खेल: केवल पतला HUD (पढ़ाई-क्षेत्र शांत — पृष्ठभूमि स्थिर)
        _ => Scaffold(
            backgroundColor: G.page,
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
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18, color: C.hi.pg, height: 1.1)),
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
  /// v0.6 (निदेशक, 20 दिसं: "कम पाठ, कम बटन, कम से कम इनपुट"):
  /// एक पंक्ति कमरे की (मोड · प्रश्न · विषय + कोड-टैग, छूते ही कॉपी) → आमने-सामने अखाड़ा (खाली सीट ख़ुद "बुलाएँ";
  /// बुलाया दोस्त उसी सीट पर, छूने से "याद दिलाएँ") → दोस्तों की एक पंक्ति (एक टैप = न्योता) → नीचे एक ही बटन
  /// जिसका नाम ही हाल बताता है; कमरा भरते ही 5 सेकंड की उलटी गिनती और खेल अपने-आप शुरू।
  /// रद्द/छोड़ें = औज़ार-पंक्ति का छोटा ✕; 60 सेकंड वाला नियम सिक्का-लूट के मुख्य पन्ने के नियमों में है।
  static const autoSeconds = 5;
  List<FriendRow>? _friends;
  Timer? _auto;
  int _autoLeft = 0;
  bool _autoDone = false;

  Future<void> _loadFriends() async {
    final fr = (await AppScope.read(context).cloud.friends()).where((f) => f.status == 'ok').toList();
    if (mounted) setState(() => _friends = fr);
  }

  bool get _full {
    final r = svc.room;
    return r != null && r.state == 'lobby' && r.players.length == r.size && svc.canStart;
  }

  /// कमरा भरा + सब तैयार → उलटी गिनती; कोई निकल जाए तो रुककर फिर से
  void _syncAuto() {
    if (!_full) {
      _auto?.cancel();
      _auto = null;
      _autoDone = false;
      return;
    }
    if (_auto != null || _autoDone) return;
    _autoLeft = autoSeconds;
    _auto = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (!mounted) return tm.cancel();
      setState(() => _autoLeft--);
      if (_autoLeft > 0) return;
      tm.cancel();
      _auto = null;
      _autoDone = true;
      // शुरू केवल बनाने वाले के फ़ोन से (दो फ़ोन एक साथ न लिखें); दूसरा चाहे तो बटन दबाकर तुरंत शुरू कर सकता है
      if (svc.isHost && svc.canStart) unawaited(svc.start());
    });
  }

  Future<void> _startNow() async {
    _auto?.cancel();
    _auto = null;
    final e = await svc.start();
    if (e != null && mounted) errorToast(context, AppScope.read(context).s.t(e), detail: svc.lastErrorDetail);
  }

  List<Widget> _lobby(LootRoom r) {
    final s = AppScope.of(context).s;
    final host = svc.isHost;
    final waiting = host ? svc.waitingFor : const <String, String>{};
    final pal = CommPalette.of();
    final modeK = pal.strips[r.mode == LootMode.fff ? 1 : 0];
    // सीट पर दिख रहे बुलाए दोस्त पंक्ति में दोबारा नहीं (सीट छूकर ही "याद दिलाएँ")
    final onSeat = [for (final u in waiting.keys) if (!r.players.contains(u)) u].take(r.size - r.players.length).toSet();
    final invitable = [for (final f in _friends ?? const <FriendRow>[]) if (!r.players.contains(f.uid) && !onSeat.contains(f.uid)) f];
    return [
      // 1 · कमरे की एक पंक्ति
      SizedBox(
        height: Plain.h(40),
        child: Row(children: [
          Expanded(
            child: Container(
              height: Plain.h(40),
              padding: const EdgeInsets.fromLTRB(12, 0, 14, 0),
              decoration: ShapeDecoration(shape: SlantBorder(slant: 10, side: BorderSide(color: modeK.withValues(alpha: .8), width: 1.3)), color: modeK.withValues(alpha: .13)),
              child: Row(children: [
                Icon(r.mode == LootMode.fff ? Icons.flash_on_rounded : Icons.forum_rounded, size: 18, color: G.liftPg(modeK, .35)),
                const SizedBox(width: 7),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      [s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa'), s.f('lt_nq', {'n': r.nq}), r.sname].join('  ·  '),
                      key: const ValueKey('lt_room_line'),
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: C.hi.pg, height: 1.1),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: s.t('lt_copy'),
            child: OpGesture(
              key: const ValueKey('lt_code_box'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: r.code));
                toast(context, s.t('lt_copied'));
              },
              child: Container(
                height: Plain.h(40),
                padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
                decoration: ShapeDecoration(
                  shape: const SlantBorder(slant: 10),
                  gradient: const OpLinear(colors: [G.goldA, G.goldB, G.goldC]),
                  shadows: GfxScope.lite(context) ? null : [OpGlow(color: G.gold2.withValues(alpha: .35), blurRadius: 12, spreadRadius: -4)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(r.code, key: const ValueKey('lt_code_big'), style: numStyle(19, color: G.onGold).copyWith(letterSpacing: 2.5, height: 1)),
                  const SizedBox(width: 6),
                  const Icon(Icons.copy_rounded, size: 16, color: G.onGold),
                ]),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      // 2 · आमने-सामने अखाड़ा
      _arena(r, waiting),
      // 3 · दोस्तों की एक पंक्ति — एक टैप = न्योता (केवल बनाने वाला; कमरा भरा हो तो नहीं)
      if (host && r.players.length < r.size) ...[
        CommSection(s.t('cx_lt_one_tap'), color: pal.accent),
        SizedBox(
          key: const ValueKey('lt_friend_row'),
          height: 86,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(right: 8), children: [
            _friendTile(
              key: const ValueKey('lt_share'),
              face: const Icon(Icons.share_rounded, color: C.hi, size: 22),
              ring: G.gold2,
              name: s.t('cx_lt_share'),
              onTap: _shareSheet,
            ),
            for (final f in invitable)
              _friendTile(
                key: ValueKey('lt_inv_${f.uid}'),
                face: FriendPhotoOr(uid: f.uid, size: 46, fallback: LetterFace(f.username, color: commColorFor(f.username))),
                ring: waiting.containsKey(f.uid) ? G.gold2 : G.green,
                name: f.username,
                badge: waiting.containsKey(f.uid) ? Icons.notifications_active_rounded : null,
                onTap: () => waiting.containsKey(f.uid) ? _remind(f.uid, f.username) : _invite(f.uid, f.username),
              ),
          ]),
        ),
      ],
      if (r.size == 4 && svc.mine != null) ...[
        const SizedBox(height: 4),
        CommHint(s.t('cx_lt_swap'), icon: Icons.swap_horiz_rounded, color: pal.accent),
      ],
    ];
  }

  Future<void> _invite(String uid, String name) async {
    final s = AppScope.read(context).s;
    final e = await svc.invite(uid, name: name);
    if (mounted) toast(context, s.t(e ?? 'lt_invited'));
  }

  Future<void> _remind(String uid, String name) async {
    final s = AppScope.read(context).s;
    final e = await svc.remind(uid, name);
    if (mounted) toast(context, s.t(e ?? 's7_lt_reminded'));
  }

  Widget _friendTile({required Key key, required Widget face, required Color ring, required String name, required VoidCallback onTap, IconData? badge}) => InkWell(
        key: key,
        onTap: onTap,
        child: SizedBox(
          width: 70,
          child: Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              HexAvatar(size: 50, ring: ring, child: Center(child: face)),
              if (badge != null)
                Positioned(right: -2, top: -2, child: Container(padding: const EdgeInsets.all(2), decoration: const ShapeDecoration(shape: ChamferShape(cut: 4), color: G.goldB), child: Icon(badge, size: 13, color: G.onGold))),
            ]),
            const SizedBox(height: 4),
            SizedBox(
              width: 66,
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: C.hi, height: 1.1)),
            ),
          ]),
        ),
      );

  /// आमने-सामने: 1 बनाम 1 = दो बड़ी षट्कोण सीटें और बीच में VS; 2 बनाम 2 = दो-दो छोटी सीटें
  Widget _arena(LootRoom r, Map<String, String> waiting) {
    final pal = CommPalette.of();
    final ps = [for (final u in r.players) svc.players[u]].whereType<LootPlayer>().toList();
    // बुलाए गए पर अभी न आए दोस्त खाली सीटों पर
    final coming = [for (final e in waiting.entries) if (!r.players.contains(e.key)) e];
    Widget side(String team, List<LootPlayer> mine, int seats, double sz) {
      final cells = <Widget>[];
      for (var i = 0; i < seats; i++) {
        if (i < mine.length) {
          cells.add(_seatP(r, mine[i], sz));
        } else if (coming.isNotEmpty) {
          final e = coming.removeAt(0);
          cells.add(_seatComing(e.key, e.value, sz));
        } else {
          cells.add(_seatEmpty(sz));
        }
      }
      return Column(mainAxisSize: MainAxisSize.min, children: [for (final (i, c) in cells.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 8), child: c)]);
    }

    final two = r.size == 2;
    final a = two ? ps.take(1).toList() : ps.where((p) => p.team == 'A').toList();
    final b = two ? ps.skip(1).take(1).toList() : ps.where((p) => p.team == 'B').toList();
    final sz = two ? 92.0 : 56.0;
    return Container(
      key: const ValueKey('lt_arena'),
      padding: const EdgeInsets.fromLTRB(8, 22, 8, 20),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 16, side: BorderSide(color: pal.accent.withValues(alpha: .7), width: 1.4)),
        gradient: OpLinear(colors: [pal.strips[0].withValues(alpha: .16), const Duo(0xCC0A0820, 0xFFFFFDF6, 0xCCFFFFFF), pal.strips[1].withValues(alpha: .16)]),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(child: side('A', a, two ? 1 : 2, sz)),
        // बीच में VS और जीत का पॉट (औज़ार-पंक्ति में दोबारा नहीं)
        Column(key: const ValueKey('lt_pot'), mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: const ShapeDecoration(shape: SlantBorder(slant: 8), gradient: OpLinear(colors: [G.goldA, G.goldC])),
            child: Text('VS', style: numStyle(24, color: G.onGold).copyWith(height: 1, letterSpacing: 1)),
          ),
          const SizedBox(height: 12),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const GoldCoin(size: 20),
            const SizedBox(width: 5),
            Text('${r.pot}', style: numStyle(22, color: const Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8)).copyWith(height: 1)),
          ]),
          const SizedBox(height: 2),
          Text(AppScope.of(context).s.t('lt_pot'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8), height: 1.1)),
        ]),
        Expanded(child: side('B', b, two ? 1 : 2, sz)),
      ]),
    );
  }

  int _seatNo = 0;
  Widget _seatLabel(String name, Widget tag) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 5),
        FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: C.hi, height: 1.1))),
        const SizedBox(height: 4),
        tag,
      ]);

  Widget _seatP(LootRoom r, LootPlayer p, double sz) {
    final s = AppScope.of(context).s;
    final k = r.size == 4 ? (_teamColor[p.team] ?? G.cyan) : (p.uid == svc.me ? CommPalette.of().strips[0] : CommPalette.of().strips[1]);
    final mineSwap = r.size == 4 && p.uid == svc.me;
    final body = Column(mainAxisSize: MainAxisSize.min, children: [
      HexAvatar(size: sz, ring: k, child: PersonPhotoOr(uid: p.uid, size: 60, fallback: LetterFace(p.name, color: commColorFor(p.name)))),
      _seatLabel(p.uid == svc.me ? s.t('cx_lt_you') : '@${p.name}',
          CommTag(s.t(p.ready ? 'lt_is_ready' : 'lt_waiting'), icon: p.ready ? Icons.check_rounded : Icons.hourglass_empty_rounded, color: p.ready ? G.green : G.muted, solid: p.ready)),
    ]);
    return InkWell(
      key: ValueKey('lt_seat_${_seatNo++}'),
      onTap: mineSwap ? () => svc.setTeam(p.team == 'A' ? 'B' : 'A') : null,
      child: body,
    );
  }

  Widget _seatComing(String uid, String name, double sz) {
    final s = AppScope.of(context).s;
    return InkWell(
      key: ValueKey('lt_remind_$uid'),
      onTap: () => _remind(uid, name),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Opacity(opacity: .55, child: HexAvatar(size: sz, ring: G.gold2, glow: false, child: LetterFace(name, color: commColorFor(name)))),
        _seatLabel('@$name', CommTag(s.t('cx_lt_remind_tag'), icon: Icons.notifications_active_rounded, color: G.gold2)),
      ]),
    );
  }

  Widget _seatEmpty(double sz) {
    final s = AppScope.of(context).s;
    return InkWell(
      key: ValueKey('lt_seat_${_seatNo++}'),
      onTap: _shareSheet,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        HexAvatar(size: sz, ring: G.faint, glow: false, child: Center(child: Icon(Icons.person_add_alt_1_rounded, size: sz * .42, color: C.hi70))),
        _seatLabel(s.t('lt_invite'), CommTag(s.t('lt_waiting'), icon: Icons.hourglass_empty_rounded, color: G.muted)),
      ]),
    );
  }

  /// नीचे एक ही बटन — उसका नाम ही हाल: इंतज़ार · टीमें बराबर करें · N सेकंड में शुरू (छूते ही तुरंत) · शुरू करें
  Widget _lobbyBar(LootRoom r) {
    final s = AppScope.of(context).s;
    final block = svc.startBlock;
    final counting = _auto != null && _autoLeft > 0;
    final label = switch (block) {
      'odd' => s.t('cx_lt_odd_btn'),
      'wait' || 'ready' => s.t('cx_lt_wait_btn'),
      _ => counting ? s.f('cx_lt_auto', {'n': _autoLeft}) : s.t('lt_start'),
    };
    return SafeArea(
      top: false,
      child: GameBtn(
        key: const ValueKey('lt_start'),
        label: label,
        kind: GameBtnKind.accent,
        color: G.green,
        icon: block == null ? Icons.play_arrow_rounded : Icons.hourglass_top_rounded,
        height: Plain.h(44),
        loop: svc.canStart,
        onTap: svc.canStart ? _startNow : null,
      ),
    );
  }

  /// औज़ार-पंक्ति का छोटा ✕ — बनाने वाला: रद्द (सबको सिक्के वापस) · दूसरा: छोड़ें
  Widget _exitChip(LootRoom r) {
    final s = AppScope.of(context).s;
    final host = svc.isHost;
    return CommChipBtn(
      key: const ValueKey('lt_exit'),
      label: '',
      tooltip: s.t(host ? 'lt_cancel' : 'lt_leave'),
      icon: Icons.close_rounded,
      color: const Duo(0xFFF87171, 0xFFBE0909, 0xFFC02020),
      filled: false,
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
    );
  }

  /// "कोड भेजें": सबसे ऊपर WhatsApp/दूसरा ऐप (फ़ोन की share-शीट), नीचे अपने स्टडी ग्रुप — एक टैप में भेजो
  Future<void> _shareSheet() async {
    final st = AppScope.read(context);
    final s = st.s;
    final r = svc.room!;
    final gs = await st.cloud.loadGroups();
    if (!mounted) return;
    final k = CommPalette.of().strips[2];
    final m = s.t(r.mode == LootMode.fff ? 'lt_mode_fff' : 'lt_mode_qa');
    await showCommSheet<void>(
      context,
      builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          CommSheetTitle(s.t('cx_lt_share'), icon: Icons.share_rounded, color: G.gold2),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: CommStrip(
              key: const ValueKey('lt_share_app'),
              color: G.green,
              height: Plain.h(46),
              lead: const CommHexIcon(Icons.share_rounded, color: G.green, size: 28),
              title: s.t('cx_lt_share_app'),
              trailing: const Icon(Icons.send_rounded, size: 20, color: C.hi70),
              onTap: () async {
                Navigator.pop(c);
                try {
                  await SharePlus.instance.share(ShareParams(text: s.f('cx_lt_share_msg', {'c': r.code, 'm': m, 'e': r.entry, 'l': lootJoinLink(r.code)})));
                } catch (_) {
                  await Clipboard.setData(ClipboardData(text: r.code));
                  if (mounted) toast(context, s.t('lt_copied'));
                }
              },
            ),
          ),
          for (final g in gs)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: CommStrip(
                key: ValueKey('lt_grp_${g.id}'),
                color: k,
                height: Plain.h(46),
                lead: CommHexIcon(Icons.groups_rounded, color: k, size: 28),
                title: g.name,
                trailing: const Icon(Icons.send_rounded, size: 20, color: C.hi70),
                onTap: () async {
                  final e = await st.cloud.send(g, s.f('lt_group_msg', {'c': r.code, 'e': r.entry, 'm': m}));
                  if (c.mounted) Navigator.pop(c);
                  if (mounted) toast(context, e == null ? s.t('lt_sent') : s.f(e, {'s': st.cloud.secondsToNextMessage()}));
                },
              ),
            ),
        ]),
      );
    },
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
            OnPaper(child: QuestionBody(q: qq, lang: qq.showLang(lang))),
            const SizedBox(height: 24),
            Center(child: Text('${(wait.inMilliseconds + 999) ~/ 1000}', style: numStyle(64, color: C.gold.pg))),
            Center(child: Text(s.t('lt_get_ready'), style: small.pg)),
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
          gradient: const OpLinear(colors: [Duo(0xF0141A3A, 0xF0F4EBD3, 0xF0F3F6FA), Duo(0xF00B1022, 0xF0FFFDF6, 0xF0FFFFFF)]),
        ),
        child: Column(children: [
          Row(children: [
            Text(s.f('lt_q_of', {'i': idx.clamp(1, r.nq), 'n': r.nq}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi, height: 1.1)),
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
        gradient: OpLinear(colors: [G.deep(k, .4), const Duo(0xF00E1226, 0xF0FFFDF6, 0xF0FFFFFF)]),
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
          const SizedBox(width: 120, child: LinearProgressIndicator(minHeight: 3, color: G.gold2, backgroundColor: Duo(0x33FFFFFF, 0x3314192E, 0x3317212F))),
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
          child: OpGesture(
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
                s.f('lt_card_ans', {'a': String.fromCharCode(65 + c.q.answer), 't': optionLine(c.q, c.q.showLang(lang), c.q.answer)}),
                style: const TextStyle(fontSize: 13.5, color: Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036), fontWeight: FontWeight.w700),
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
    // हफ़्ते का काम "दोस्त के साथ Coin Loot": दो या ज़्यादा खिलाड़ियों का पूरा हुआ मैच; रिकॉर्डिंग चल रही हो तो वीडियो में भी है
    if (!cancel && r.players.length > 1) {
      if (RecordingController.instance.recording) RecordSession.instance.lootInVideo = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => st.progress.markWeek('loot', lootMatch, target: weekLootSteps));
    }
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
              Text(s.t(cancel ? 'lt_res_cancel' : (res.why == 'left' ? 'lt_res_left' : 'lt_res_end')), maxLines: 2, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi, height: 1.15)),
              Text(cancel ? s.f('lt_res_refund', {'e': res.paid}) : s.f('lt_res_net', {'n': _sign(net)}), style: numStyle(24, color: G.lift(k, .2))),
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
            Expanded(child: Text(s.t('lt_mismatch'), style: const TextStyle(fontFamily: 'Mukta', color: Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8), fontWeight: FontWeight.w700, fontSize: 13, height: 1.3))),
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
            padding: const EdgeInsets.only(bottom: 4),
            child: CommStrip(
              key: ValueKey('lt_res_p_$u'),
              color: _teamColor[svc.players[u]?.team ?? 'A'] ?? G.cyan,
              hot: u == svc.me,
              height: Plain.h(46),
              lead: HexAvatar(size: 32, ring: _teamColor[svc.players[u]?.team ?? 'A'], child: PersonPhotoOr(uid: u, size: 60, fallback: LetterFace(_name(u), color: commColorFor(_name(u))))),
              title: name,
              sub: s.f('lt_got', {'g': got}),
              trailing: Text(_sign(d), style: numStyle(17, color: G.lift(c, .2))),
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
                  child: OpenBuilder(
                    initial: stp.i == res.steps.first.i,
                    builder: (context, open, setOpen) => ExpansionTile(
                    onExpansionChanged: setOpen,
                    trailing: DropArrow(open: open, color: C.hi70),
                    key: ValueKey('lt_res_q${stp.i}'),
                    initiallyExpanded: stp.i == res.steps.first.i,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    iconColor: C.hi70,
                    collapsedIconColor: C.hi70,
                    title: Text(s.f('lt_res_q', {'i': stp.i + 1}), style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: C.hi, height: 1.1)),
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
      decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: G.gold2.withValues(alpha: .8))), color: const Duo(0xCC2A1E06, 0xFFFBF2E0, 0xCCFFFFFF)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(s.t('lt_pot'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8), fontWeight: FontWeight.w800)),
        const SizedBox(width: 6),
        const GoldCoin(size: 16),
        const SizedBox(width: 4),
        Text('$pot', style: numStyle(15, color: G.gold1)),
      ]),
    );
  }
}

/// समुदाय-कार्ड से: login → Coin Loot
/// v0.6 न्योता-लिंक (WhatsApp आदि): ऐप हो तो सीधे कमरे में (MainActivity → open=loot, link=1), न हो तो वेब-पन्ना इंस्टॉल
/// की ओर ले जाता है और कोड कॉपी कर देता है। पन्ना: firebase/hosting/j/index.html (Hosting site oprep-packs)।
String lootJoinLink(String code) => 'https://oprep-packs.web.app/j/?c=$code${Flavor.isDirect ? '&d=1' : ''}';

/// कमरे का कोड पाठ में से: अकेला कोड, "?c=CODE" वाला लिंक, या "कोड: CODE" / "Code: CODE" वाला संदेश
String? lootCodeIn(String? text) {
  final t = (text ?? '').trim();
  if (RegExp(r'^[A-Za-z0-9]{6}$').hasMatch(t)) return t.toUpperCase();
  final m = RegExp(r'(?:[?&]c=|कोड:\s*|Code:\s*)([A-Za-z0-9]{6})\b').firstMatch(t);
  return m?.group(1)?.toUpperCase();
}

Future<String?> lootCodeFromClipboard() async {
  try {
    return lootCodeIn((await Clipboard.getData(Clipboard.kTextPlain))?.text);
  } catch (_) {
    return null;
  }
}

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
