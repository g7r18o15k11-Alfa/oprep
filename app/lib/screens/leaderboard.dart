// v0.3.7 लीडरबोर्ड — अपना टैब। 20 दिसं 2026 (निदेशक, दूसरा फ़ीडबैक भाग 2 "लीडर बोर्ड पन्ना"):
// शीर्षक/🔊/घंटी शेल (PlayerBar → PageTitle → PageToolsRow) में; यहाँ सबसे ऊपर "नया हफ़्ता: 1 दिन 12 घंटे" + बीते हफ़्ते की
// रंग-बदलती पट्टी · "इस हफ़्ते | अब तक | मेरा ज़िला" पतली तिरछी पट्टियाँ (चुनी सुनहरी, बाक़ी डिम) · हर खिलाड़ी की पतली
// पट्टी साझा PlayerBadge(small) से (षट्कोण-अवतार, "LV N", रैंक-नाम) + दाएँ उस बोर्ड के सिक्के · टॉप 3: 3D झुकाव,
// सोना/चाँदी/काँसा किनार + चमक-लकीर (एक ही लूप-controller) · पुराने 2D बिल्ले नहीं · पन्ना खुलते ही एक बार
// उपलब्धि की धुन (Sfx.fanfare, कोड से बनी; आवाज़ बंद/फ़ोन silent पर चुप)। सब हलचल GfxScope.still में रुकी।
import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue, Sfx;

import '../cloud/cloud_service.dart';
import '../cloud/sync_logic.dart' show CloudBudget;
import '../core/app_state.dart';
import '../engine/schedule.dart';
import '../widgets/shot_share.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show G, SlantBorder, ChamferShape, GoldCoin;
import '../widgets/player/player.dart';
import '../widgets/rewards.dart' show EmptyState;
import 'arcade.dart' show arcadeSoundFor;
import 'cloud_ui.dart' show AccountCard, StudyingNowChip, boardGapMinutes;
import 'person_sheet.dart' show openBoardPerson;

/// पट्टी के रंग: #1 सोना, #2 चाँदी, #3 काँसा — [हल्का, मुख्य, गहरा]
const _podium = [
  [Duo(0xFFFFE27A, 0xFFFFE27A, 0xFF157A3C), Duo(0xFFF5B700, 0xFFF5B700, 0xFF157A3C), Duo(0xFFB7791F, 0xFFB7791F, 0xFF157A3C)],
  [Duo(0xFFF4F7FB, 0xFFF4F7FB, 0xFFFFFFFF), Duo(0xFFB8C2D0, 0xFFB8C2D0, 0xFFD5DCE6), Duo(0xFF6E7A8C, 0xFF6E7A8C, 0xFFB9C4D3)],
  [Duo(0xFFF3B27A, 0xFFF3B27A, 0xFF1457B8), Duo(0xFFCD7F32, 0xFFCD7F32, 0xFF1457B8), Duo(0xFF7A4318, 0xFF7A4318, 0xFF1457B8)],
];

/// रैंक का धातु-रंग (#1–#3), बाक़ी null — प्रोफ़ाइल पन्ना भी यही इस्तेमाल करता है
List<Color>? podiumColors(int? rank) => rank != null && rank >= 1 && rank <= 3 ? _podium[rank - 1] : null;

class LeaderboardTab extends StatefulWidget {
  const LeaderboardTab({super.key, this.initial});

  /// टेस्ट/golden: सर्वर की जगह तय बोर्ड
  final BoardView? initial;

  /// टेस्ट: पन्ना खुलने पर कितनी बार उपलब्धि-धुन माँगी गई (आवाज़ बंद हो तो नहीं गिनती)
  static int debugCheers = 0;
  @override
  State<LeaderboardTab> createState() => LeaderboardTabState();
}

class LeaderboardTabState extends State<LeaderboardTab> with SingleTickerProviderStateMixin {
  /// 0 इस हफ़्ते · 1 अब तक · 2 मेरा ज़िला · 3 मेरा ग्रुप
  int tab = 0;
  bool get weekly => tab != 1;
  Future<BoardView?>? _f;
  late final AnimationController fx = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _shown = false;

  void _load({bool refresh = false}) {
    if (widget.initial != null) {
      _f = Future.value(widget.initial);
      return;
    }
    final st = AppScope.read(context);
    if (!st.cloud.signedIn) {
      _f = Future.value();
      return;
    }
    _f = st.cloud.board(exam: st.exam, weekly: weekly, top: 50, ttl: refresh ? const Duration(minutes: 1) : CloudBudget.commBoardTtl);
  }

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    if (st.cloud.signedIn && st.cloud.groups.isEmpty && widget.initial == null) st.cloud.loadGroups();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    // पन्ना दिखते ही (हर बार खुलने पर) एक बार उपलब्धि की ऊँची-ऊर्जा धुन — आवाज़ की सेटिंग/फ़ोन silent माने
    if (visible && !_shown) _cheer();
    _shown = visible;
    // चलती चमक: सिर्फ़ दिखते टैब में और पूरे इफ़ेक्ट में
    final run = !GfxScope.still(context) && visible;
    if (run && !fx.isAnimating) {
      fx.repeat();
    } else if (!run) {
      fx.stop();
    }
  }

  void _cheer() {
    final st = AppScope.read(context);
    if (!st.soundOn) return;
    LeaderboardTab.debugCheers++;
    unawaited(arcadeSoundFor(st).play(Sfx.fanfare));
  }

  @override
  void dispose() {
    fx.dispose();
    super.dispose();
  }

  /// पिछली बार दिखी रैंकें (इसी फ़ोन में) → ▲▼
  Map<String, int> _prevRanks(AppState st, String id, List<BoardRow> rows) {
    final key = 'oprep_lb_prev.$id.$tab';
    final old = {for (final e in ((st.store.read(key)?['r'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()};
    final now = {for (final r in rows.take(20)) r.uid: r.rank};
    if (now.toString() != old.toString()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => st.store.write(key, {'r': now}));
    }
    return old;
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (_f == null) _load();
    final district = st.profile.district ?? '';
    final groupUids = {for (final g in st.cloud.groups) ...g.members};
    final tabs = [
      (0, s.t('lb_week')),
      (1, s.t('lb_all')),
      if (district.isNotEmpty) (2, s.t('lb_district')),
      if (groupUids.isNotEmpty) (3, s.t('lb_group')),
    ];
    const tabIcons = {0: Icons.date_range_rounded, 1: Icons.all_inclusive_rounded, 2: Icons.location_on_rounded, 3: Icons.groups_rounded};
    final left = Schedule.nextLeaderboardRefresh(st.now).difference(st.now);
    return FutureBuilder<BoardView?>(
      future: _f,
      builder: (context, snap) {
        final b = snap.data;
        final loading = snap.connectionState != ConnectionState.done;
        var rows = b?.rows ?? const <BoardRow>[];
        if (tab == 2) rows = rows.where((r) => r.district == district).toList();
        if (tab == 3) rows = rows.where((r) => groupUids.contains(r.uid)).toList();
        if (tab >= 2) {
          rows = [
            for (final (i, r) in rows.indexed)
              BoardRow(uid: r.uid, username: r.username, district: r.district, level: r.level, equipped: r.equipped, coins: r.coins, studyMin: r.studyMin, rank: i + 1),
          ];
        }
        final prev = b == null ? const <String, int>{} : _prevRanks(st, b.boardId, rows);
        final me = st.cloud.uid;
        final top = rows.take(10).toList();
        final myRow = rows.where((r) => r.uid == me).firstOrNull;
        return ShotFrame(
          title: '${s.t('plb_t_rank')} · ${st.examName(st.exam)}',
          fileTag: 'rank',
          child: Column(children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => setState(() => _load(refresh: true)),
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 12), children: [
                // F2.5: उलटी-गिनती के दाएँ "स्क्रीनशॉट लेकर शेयर करें"
                Row(children: [Expanded(child: WeekCountdown(left: left)), const SizedBox(width: 6), const ShotShareButton(shrinkNarrow: true)]),
                const SizedBox(height: 2),
                if (!st.cloud.signedIn) ...[const AccountCard(), const SizedBox(height: 8)],
                SegmentBar(
                  key: const ValueKey('lb_seg'),
                  labels: [for (final t in tabs) t.$2],
                  icons: [for (final t in tabs) tabIcons[t.$1]!],
                  index: tabs.indexWhere((t) => t.$1 == tab).clamp(0, tabs.length - 1),
                  onTap: (i) => setState(() {
                    final was = weekly;
                    tab = tabs[i].$1;
                    if (weekly != was) _load();
                  }),
                ),
                const StudyingNowChip(),
                const SizedBox(height: 6),
                if (loading) const Loading(),
                if (!loading && st.cloud.signedIn && b == null) EmptyState(illo: 'locked', text: s.t(st.cloud.lastError ?? 'cl_offline')),
                if (!loading && b != null && rows.isEmpty) EmptyState(illo: 'friends', text: s.t('lb_empty')),
                for (final r in top)
                  RankStrip(r: r, me: r.uid == me, fx: fx, prev: prev[r.uid], onTap: r.uid == me ? null : () => openBoardPerson(context, r)),
                if (top.length >= 10) _ZoneLine(text: s.t('s7_lb_zone')),
                if (rows.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(s.t('lb_fair'), key: const ValueKey('lb_fair'), style: tiny.pg, textAlign: TextAlign.center),
                ],
              ]),
            ),
          ),
          if (b != null) _MyBar(b: b, rows: rows, myRow: myRow, fx: fx),
        ]),
        );
      },
    );
  }
}

/// "नया हफ़्ता: 1 दिन 12 घंटे" + हफ़्ते का कितना हिस्सा बीता (रंग-बदलती पट्टी: लाल → पीला → हरा → आसमानी)।
/// डेटा: Schedule.nextLeaderboardRefresh (सोमवार शाम 6 बजे) — कुछ गढ़ा नहीं।
class WeekCountdown extends StatelessWidget {
  const WeekCountdown({super.key, required this.left});
  final Duration left;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const week = Duration(days: 7);
    final frac = (1 - left.inMinutes / week.inMinutes).clamp(0.0, 1.0);
    return Container(
      key: const ValueKey('lb_countdown'),
      height: 32,
      padding: const EdgeInsets.fromLTRB(10, 0, 16, 0),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 8, side: BorderSide(color: G.cyan.withValues(alpha: .65), width: 1.2)),
        gradient: const OpLinear(colors: [Duo(0xFF0E2A33, 0xFFE3F2F7, 0xFFE6EEFA), Duo(0xFF101626, 0xFFFFFDF6, 0xFFFFFFFF)]),
      ),
      child: Row(children: [
        const Icon(Icons.timer_rounded, size: 16, color: G.cyan),
        const SizedBox(width: 5),
        // पूरा समय दिखे ("5…" जैसा कटा नहीं); हफ़्ते की पट्टी बची जगह में
        Flexible(
          flex: 6,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(s.f('mrk_new_week', {'d': left.inDays, 'h': left.inHours % 24}),
                key: const ValueKey('lb_countdown_text'), maxLines: 1, style: ts(13.5, w: FontWeight.w800, c: G.text, h: 1.1)),
          ),
        ),
        const SizedBox(width: 6),
        // हफ़्ते का बीता हिस्सा
        Expanded(
          child: Container(
            key: const ValueKey('lb_week_bar'),
            height: 6,
            color: C.hi.withValues(alpha: .10),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: frac,
              heightFactor: 1,
              child: DecoratedBox(decoration: BoxDecoration(gradient: OpLinear(colors: ProgressHue.gradient(frac)))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// खंड-पट्टी: बराबर तिरछी पट्टियाँ। F1 (निदेशक, फ़ोन-जाँच 3: "इस हफ़्ते / अब तक / मेरा ज़िला" सुंदर): GameStrip शैली —
/// बाएँ रंगीन मोटी किनार, गहरा ढाल, हल्का 3D होंठ, आइकन + नाम; चुनी = सुनहरा भराव व चमक, बाक़ी डिम। 40 dp।
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.labels, required this.index, required this.onTap, this.icons = const []});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;

  /// हर खंड का आइकन (कम हों तो बिना आइकन)
  final List<IconData> icons;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: Plain.h(40),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                label: labels[i],
                excludeSemantics: true,
                child: OpGesture(
                  key: ValueKey('seg_$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: Center(child: _SegStrip(label: labels[i], icon: i < icons.length ? icons[i] : null, on: i == index)),
                ),
              ),
            ),
          ],
        ]),
      );
}

class _SegStrip extends StatelessWidget {
  const _SegStrip({required this.label, required this.icon, required this.on});
  final String label;
  final IconData? icon;
  final bool on;
  @override
  Widget build(BuildContext context) {
    final ink = on ? G.onGold : G.muted.withValues(alpha: .9);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: Plain.h(36),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 8, side: BorderSide(color: on ? G.gold1 : const Duo(0xFF3A4366, 0xFFCDBF95, 0xFFD5DCE6), width: on ? 1.3 : 1)),
        gradient: OpLinear(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: on ? G.goldGrad : const [Duo(0xFF232A48, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF121628, 0xFFFFFDF6, 0xFFFFFFFF)],
        ),
        shadows: on
            ? [const OpGlow(color: G.goldLip, offset: Offset(0, 2.5)), OpGlow(color: G.gold2.withValues(alpha: .45), blurRadius: 9)]
            : const [OpGlow(color: Duo(0xFF0A0D1A, 0xFFFFFDF6, 0xFFFFFFFF), offset: Offset(0, 2))],
      ),
      child: Stack(children: [
        // GameStrip जैसी बाईं मोटी किनार (चुनी पर गहरा सुनहरा, बाक़ी पर धुँधला नीला)
        Positioned(left: 6, top: 0, bottom: 0, child: Container(width: 4, color: on ? G.goldLip : const Duo(0xFF3C4A7A, 0xFFCDBF95, 0xFFD5DCE6))),
        // ऊपर की चमक-धार (3D)
        Positioned(left: 10, right: 10, top: 2, child: Container(height: 1.2, color: C.hi.withValues(alpha: on ? .55 : .10))),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 15, color: on ? G.onGold : G.gold2.withValues(alpha: Duo.light ? 1 : .7)), const SizedBox(width: 4)],
                Text(label, maxLines: 1, style: ts(14, w: on ? FontWeight.w900 : FontWeight.w700, c: ink, h: 1.1)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// एक रैंक-पट्टी — पतली (44 dp, टॉप 3 पर 48), एक ठोस गहरा रंग, बाएँ रंगीन किनार; बाएँ कटे कोने का रैंक-अंक,
/// फिर साझा PlayerBadge(small), दाएँ ▲▼ और सिक्कों का तिरछा टैग। #1–#3: धातु-रंग की किनार/चमक, हल्का 3D झुकाव,
/// चलती चमक-लकीर; #1 पर ताज। [dense] (नीचे टिकी अपनी पंक्ति) सपाट रहती है — झुकाव नहीं।
class RankStrip extends StatelessWidget {
  const RankStrip({super.key, required this.r, required this.me, required this.fx, this.prev, this.onTap, this.dense = false});
  final BoardRow r;
  final bool me, dense;
  final Animation<double> fx;
  final int? prev;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = podiumColors(r.rank);
    final top3 = pal != null;
    final still = GfxScope.still(context);
    final h = top3 && !dense && !Plain.on ? 48.0 : 44.0;
    final change = prev == null ? 0 : prev! - r.rank;
    final name = me ? s.f('lb_you_name', {'u': '@${r.username}'}) : r.username;
    final accent = pal?[1] ?? (me ? G.gold2 : const Duo(0xFF4D5B8F, 0xFF4D5B8F, 0xFF1457B8));
    final badge = PlayerBadge(
      data: PlayerBadgeData(name: name, username: r.username, uid: r.uid, level: r.level, equipped: r.equipped.toSet(), isMe: me),
      size: PlayerBadgeSize.small,
      showCoins: false,
    );
    final body = Row(children: [
      _RankBadge(rank: r.rank, pal: pal, fx: fx, me: me),
      const SizedBox(width: 8),
      Expanded(child: Align(alignment: Alignment.centerLeft, child: badge)),
      if (change != 0)
        Padding(
          padding: const EdgeInsets.only(right: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(change > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: change > 0 ? G.green : G.red, size: 22),
            Text('${change.abs()}', style: numStyle(12, color: change > 0 ? G.green : G.red)),
          ]),
        ),
      // सिक्के का तिरछा टैग
      Container(
        padding: const EdgeInsets.fromLTRB(7, 2, 10, 2),
        decoration: ShapeDecoration(
          color: const Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA),
          shape: SlantBorder(slant: 6, both: false, side: BorderSide(color: pal?[1] ?? C.goldDeep)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const GoldCoin(size: 13),
          const SizedBox(width: 3),
          Text(compactCoins(r.coins, st.lang), style: numStyle(13.5, color: G.gold1)),
        ]),
      ),
    ]);
    final shape = SlantBorder(slant: 12, both: false, side: BorderSide(color: top3 ? pal[1] : (me ? G.gold2 : const Duo(0xFF283152, 0xFFCDBF95, 0xFFD5DCE6)), width: top3 ? 1.6 : 1.1));
    Widget card = Container(
      key: ValueKey('rank_${r.rank}'),
      height: h,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: Plain.on ? null : OpLinear(colors: [G.deep(accent, top3 ? .42 : .30), const Duo(0xFF111628, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .7]),
        color: Plain.on ? (me ? Plain.tint : Plain.white) : null,
        shadows: [
          const OpGlow(color: Duo(0xFF05070E, 0xFFF3ECDA, 0xFFF3F6FA), offset: Offset(0, 2.5)),
          if (top3 && !GfxScope.lite(context)) OpGlow(color: pal[1].withValues(alpha: .40), blurRadius: 14, spreadRadius: -3),
        ],
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            child: Stack(fit: StackFit.passthrough, children: [
              if (!Plain.on) Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 4, color: accent)),
              if ((top3 || me) && !still)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: fx,
                      builder: (c, _) => FractionalTranslation(
                        translation: Offset(-1.2 + 2.6 * ((fx.value + r.rank * .17) % 1), 0),
                        child: Transform.rotate(
                          angle: .35,
                          child: Container(
                            width: 48,
                            decoration: BoxDecoration(gradient: OpLinear(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: top3 ? .22 : .10), Colors.white.withValues(alpha: 0)])),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(padding: const EdgeInsets.fromLTRB(9, 0, 14, 0), child: body),
            ]),
          ),
        ),
      ),
    );
    // हल्का 3D झुकाव: दायाँ हिस्सा थोड़ा पीछे (शीर्ष 3 थोड़ा ज़्यादा)
    if (!dense && !Plain.on) {
      card = Transform(alignment: Alignment.centerLeft, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY(top3 ? -.11 : -.07), child: card);
    }
    return Semantics(label: '#${r.rank} $name ${r.coins}', button: onTap != null, excludeSemantics: true, child: Padding(padding: EdgeInsets.only(bottom: dense ? 0 : 5), child: card));
  }
}

/// रैंक का बिल्ला: कटे कोनों वाली ढाल (top 3 धातु-चमक, #1 पर ताज; बाकी गहरी)
class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank, required this.pal, required this.fx, this.me = false});
  final int rank;
  final List<Color>? pal;
  final Animation<double> fx;
  final bool me;
  @override
  Widget build(BuildContext context) {
    final p = pal;
    if (p == null) {
      return Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: ShapeDecoration(color: const Duo(0xFF0B0F1E, 0xFFFFFDF6, 0xFFFFFFFF), shape: ChamferShape(cut: 8, side: BorderSide(color: G.gold2.withValues(alpha: me ? 1 : .55), width: 1.2))),
        child: Text('$rank', style: numStyle(rank > 99 ? 11.5 : 14, color: G.gold1)),
      );
    }
    final still = GfxScope.still(context);
    final medal = Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: const ChamferShape(cut: 8, side: BorderSide(color: C.hi, width: 1.6)),
        gradient: OpRadial(colors: [Colors.white, p[1], p[2]], stops: const [0, .55, 1]),
      ),
      child: Text('$rank', style: numStyle(16, color: Plain.on ? G.onFill(p[1]) : const Duo(0xFF1A1205, 0xFF1A1205, 0xFF17212F))),
    );
    return SizedBox(
      width: 32,
      height: Plain.h(40),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        medal,
        if (rank == 1)
          Positioned(
            top: -6,
            child: AnimatedBuilder(
              animation: fx,
              builder: (c, child) => Transform.scale(scale: still ? 1 : 1 + .08 * math.sin(fx.value * 2 * math.pi), child: child),
              child: Icon(Icons.workspace_premium_rounded, key: ValueKey('lb_crown'), color: Duo(0xFFFFE27A, 0xFFB26A00, 0xFF157A3C).pg, size: 16, shadows: [OpTextGlow(color: Duo(0xFFFFC400, 0xFFFFC400, 0xFF1457B8), blurRadius: 8)]),
            ),
          ),
      ]),
    );
  }
}

/// "टॉप 10 ज़ोन" की रेखा
class _ZoneLine extends StatelessWidget {
  const _ZoneLine({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          const Expanded(child: Divider(color: C.gold, thickness: 1.4)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(text, style: ts(12.5, w: FontWeight.w800, c: C.gold))),
          const Expanded(child: Divider(color: C.gold, thickness: 1.4)),
        ]),
      );
}

/// नीचे टिकी अपनी पंक्ति + "#N से X सिक्के पीछे" की पट्टी
class _MyBar extends StatelessWidget {
  const _MyBar({required this.b, required this.rows, required this.myRow, required this.fx});
  final BoardView b;
  final List<BoardRow> rows;
  final BoardRow? myRow;
  final Animation<double> fx;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (!st.boardVisible) {
      return Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 10), child: InfoBox(child: Text(s.t('lb_hidden_note'), style: small, textAlign: TextAlign.center)));
    }
    final me = myRow ??
        (b.myRank == null
            ? null
            : BoardRow(uid: st.cloud.uid ?? '', username: st.cloud.username ?? '', district: st.profile.district, level: st.coins.levelIndex, equipped: st.coins.equippedSet.toList(), coins: b.myCoins, rank: b.myRank!));
    if (me == null) return const SizedBox.shrink();
    final above = rows.where((r) => r.rank == me.rank - 1).firstOrNull;
    final gap = above == null ? null : math.max(0, above.coins - me.coins);
    final frac = above == null || above.coins <= 0 ? 1.0 : (me.coins / above.coins).clamp(0.0, 1.0);
    return Container(
      key: const ValueKey('lb_me'),
      decoration: BoxDecoration(color: const Duo(0xF50C1018, 0xF5FFFDF6, 0xF5FFFFFF), border: Border(top: BorderSide(color: C.ol.withValues(alpha: .6)))),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RankStrip(r: me, me: true, fx: fx, dense: true),
        const SizedBox(height: 6),
        Text(
          me.rank == 1 ? s.t('lb_top_you') : (gap == null ? s.t('lb_keep_going') : s.f('lb_gap', {'r': above!.rank, 'n': gap, 'm': boardGapMinutes(gap)})),
          maxLines: 2,
          style: ts(12.5, w: FontWeight.w800, c: C.gold, h: 1.2),
        ),
        if (gap != null) ...[
          const SizedBox(height: 4),
          Container(
            key: const ValueKey('lb_gap_bar'),
            height: 6,
            color: C.hi.withValues(alpha: .10),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: frac, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(gradient: OpLinear(colors: ProgressHue.gradient(frac))))),
          ),
        ],
      ]),
    );
  }
}
