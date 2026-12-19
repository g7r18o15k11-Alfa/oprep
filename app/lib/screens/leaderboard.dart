// v0.3.7 लीडरबोर्ड — अपना टैब (निदेशक): ऊपर खंड-पट्टी (इस हफ़्ते · अब तक · मेरा ज़िला · मेरा ग्रुप, बीच में सुनहरी खड़ी
// रेखाएँ) · टॉप 10 आड़ी पट्टियों में · #1 सोना / #2 चाँदी-लाल / #3 काँसा — चमक, चलती चमक-लकीर, ताज, कण · रैंक बदली तो ▲▼ ·
// "टॉप 10 ज़ोन" रेखा (खेलों की promotion-line जैसी) · "#N से X सिक्के पीछे" पट्टी · नया हफ़्ता कब · अपनी पंक्ति हमेशा नीचे।
// सब हलचल "हल्के इफ़ेक्ट"/कम-एनिमेशन में रुकी (GfxScope.still)। सार्वजनिक जगह — सिर्फ़ username + कार्टून-अवतार (फ़ोटो नहीं)।
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../cloud/cloud_service.dart';
import '../cloud/sync_logic.dart' show CloudBudget;
import '../core/app_state.dart';
import '../engine/schedule.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show G, SlantBorder, ChamferShape;
import '../widgets/rewards.dart' show EmptyState;
import 'cloud_ui.dart' show AccountCard, StudyingNowChip, boardGapMinutes;
import 'person_sheet.dart' show openBoardPerson;
import 'shell.dart';

/// पट्टी के रंग: #1 सोना, #2 चाँदी + लाल, #3 काँसा
const _podium = [
  [Color(0xFFFFE27A), Color(0xFFF5B700), Color(0xFFB7791F)],
  [Color(0xFFE9EEF5), Color(0xFFB8C2D0), Color(0xFFD7263D)],
  [Color(0xFFF3B27A), Color(0xFFCD7F32), Color(0xFF7A4318)],
];

class LeaderboardTab extends StatefulWidget {
  const LeaderboardTab({super.key, this.initial});

  /// टेस्ट/golden: सर्वर की जगह तय बोर्ड
  final BoardView? initial;
  @override
  State<LeaderboardTab> createState() => LeaderboardTabState();
}

class LeaderboardTabState extends State<LeaderboardTab> with SingleTickerProviderStateMixin {
  /// 0 इस हफ़्ते · 1 अब तक · 2 मेरा ज़िला · 3 मेरा ग्रुप
  int tab = 0;
  bool get weekly => tab != 1;
  Future<BoardView?>? _f;
  late final AnimationController fx = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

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
    // चलती चमक: सिर्फ़ दिखते टैब में और पूरे इफ़ेक्ट में
    final run = !GfxScope.still(context) && TickerMode.valuesOf(context).enabled;
    if (run && !fx.isAnimating) {
      fx.repeat();
    } else if (!run) {
      fx.stop();
    }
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
        return Column(children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => setState(() => _load(refresh: true)),
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 16), children: [
                TabHeader(
                  title: s.t('leaderboard'),
                  voiceId: 'leaderboard',
                  below: _CountdownChip(text: s.f('lb_new_week_in', {'d': left.inDays, 'h': left.inHours % 24})),
                ),
                const SizedBox(height: 8),
                if (!st.cloud.signedIn) ...[const AccountCard(), const SizedBox(height: 12)],
                SegmentBar(
                  key: const ValueKey('lb_seg'),
                  labels: [for (final t in tabs) t.$2],
                  index: tabs.indexWhere((t) => t.$1 == tab).clamp(0, tabs.length - 1),
                  onTap: (i) => setState(() {
                    final was = weekly;
                    tab = tabs[i].$1;
                    if (weekly != was) _load();
                  }),
                ),
                const SizedBox(height: 6),
                Text(weekly ? s.t('lb_week_note2') : s.t('lb_all_note'), style: tiny),
                const StudyingNowChip(),
                if (loading) const Loading(),
                if (!loading && st.cloud.signedIn && b == null) EmptyState(illo: 'locked', text: s.t(st.cloud.lastError ?? 'cl_offline')),
                if (!loading && b != null && rows.isEmpty) EmptyState(illo: 'friends', text: s.t('lb_empty')),
                const SizedBox(height: 4),
                for (final r in top)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: RankStrip(r: r, me: r.uid == me, fx: fx, prev: prev[r.uid], onTap: r.uid == me ? null : () => openBoardPerson(context, r)),
                  ),
                if (top.length >= 10) _ZoneLine(text: s.t('s7_lb_zone')),
                if (rows.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(s.t('lb_fair'), key: const ValueKey('lb_fair'), style: tiny, textAlign: TextAlign.center),
                ],
              ]),
            ),
          ),
          if (b != null) _MyBar(b: b, rows: rows, myRow: myRow, fx: fx),
        ]);
      },
    );
  }
}

class _CountdownChip extends StatelessWidget {
  const _CountdownChip({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('lb_countdown'),
          padding: const EdgeInsets.fromLTRB(9, 3, 12, 3),
          decoration: ShapeDecoration(color: C.tint(C.ol, .14), shape: SlantBorder(slant: 6, both: false, side: BorderSide(color: C.ol.withValues(alpha: .7)))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.timer_rounded, size: 14, color: C.ol),
            const SizedBox(width: 4),
            Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w800, c: C.ol, h: 1.1))),
          ]),
        ),
      );
}

/// खंड-पट्टी: बराबर खाने, बीच में सुनहरी खड़ी रेखाएँ, चुना = रंगीन ढाल
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.labels, required this.index, required this.onTap});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => Container(
        height: 42,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1A1424), Color(0xFF121826)]),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: C.goldDeep, width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) Container(width: 1.6, margin: const EdgeInsets.symmetric(vertical: 8), color: C.gold.withValues(alpha: .8)),
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                label: labels[i],
                excludeSemantics: true,
                child: InkWell(
                  key: ValueKey('seg_$i'),
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: i == index ? const BoxDecoration(gradient: LinearGradient(colors: [C.mock, C.physical])) : null,
                    child: Text(labels[i],
                        maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w800, c: i == index ? C.bg : C.text, h: 1.1)),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
}

/// एक रैंक-पट्टी — गेम-स्टाइल 3D कार्ड: दायाँ किनारा तिरछा कटा, पूरा कार्ड हल्का पीछे झुका (perspective),
/// नीचे गहरा "होंठ", बाएँ कटे कोने का रैंक-बिल्ला। #1–#3: सोना/चाँदी/काँसा ढाल + चलती लकीर; #1 पर ताज।
/// [dense] (नीचे टिकी अपनी पंक्ति) सपाट रहती है — झुकाव नहीं।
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
    final top3 = r.rank <= 3;
    final pal = top3 ? _podium[r.rank - 1] : null;
    final still = GfxScope.still(context);
    final h = dense ? 48.0 : (top3 ? 54.0 : 46.0);
    final change = prev == null ? 0 : prev! - r.rank;
    final fg = top3 ? const Color(0xFF1A1205) : G.text;
    final name = me ? s.f('lb_you_name', {'u': '@${r.username}'}) : '@${r.username}';
    final up = top3 ? const Color(0xFF0B6B2E) : G.green;
    final avSize = dense ? 28.0 : (top3 ? 32.0 : 30.0);
    final body = Row(children: [
      _RankBadge(rank: r.rank, pal: pal, fx: fx, me: me),
      const SizedBox(width: 9),
      Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: top3 ? Colors.white : (me ? G.gold2 : G.line), width: 2)),
          child: ClipOval(child: Integrations.avatar(level: r.level, size: avSize, equipped: r.equipped.toSet(), animate: false)),
        ),
        if (r.rank == 1)
          Positioned(
            top: -11,
            left: 4,
            child: AnimatedBuilder(
              animation: fx,
              builder: (c, child) => Transform.scale(scale: still ? 1 : 1 + .08 * math.sin(fx.value * 2 * math.pi), child: child),
              child: const Icon(Icons.workspace_premium_rounded, key: ValueKey('lb_crown'), color: Color(0xFFFFE27A), size: 18, shadows: [Shadow(color: Color(0xFFFFC400), blurRadius: 10)]),
            ),
          ),
      ]),
      const SizedBox(width: 9),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w900, c: fg, h: 1.1)),
          if ((r.district ?? '').isNotEmpty) Text(r.district!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11.5, c: top3 ? const Color(0xCC1A1205) : G.muted, h: 1.1)),
        ]),
      ),
      if (change != 0)
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(change > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: change > 0 ? up : G.red, size: 24),
            Text('${change.abs()}', style: numStyle(12.5, color: change > 0 ? up : G.red)),
          ]),
        ),
      // सिक्के का तिरछा टैग
      Container(
        padding: const EdgeInsets.fromLTRB(8, 2, 11, 2),
        decoration: ShapeDecoration(
          color: top3 ? const Color(0x331A1205) : const Color(0xFF2A2210),
          shape: SlantBorder(slant: 6, both: false, side: BorderSide(color: top3 ? const Color(0x661A1205) : C.goldDeep)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.toll_rounded, size: 15, color: top3 ? fg : C.gold),
          const SizedBox(width: 3),
          Text(compactCoins(r.coins, st.lang), style: numStyle(13.5, color: top3 ? fg : C.gold)),
        ]),
      ),
    ]);
    final edge = pal != null ? pal[2] : (me ? G.gold2 : G.line);
    final shape = SlantBorder(slant: 12, both: false, side: BorderSide(color: edge, width: pal != null ? 1.8 : 1.3));
    final lip = pal != null ? Color.lerp(pal[2], Colors.black, .35)! : (me ? G.goldLip : const Color(0xFF070A14));
    Widget card = Container(
      key: ValueKey('rank_${r.rank}'),
      height: h,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: pal != null
            ? LinearGradient(colors: [pal[0], pal[1], Color.lerp(pal[1], pal[2], .5)!])
            : LinearGradient(colors: me ? [G.deep(G.gold2, .45), const Color(0xFF141A30)] : [const Color(0xFF1B2342), const Color(0xFF111628)]),
        shadows: [
          BoxShadow(color: lip, offset: const Offset(0, 3)),
          if (pal != null && !GfxScope.lite(context)) BoxShadow(color: pal[1].withValues(alpha: .45), blurRadius: 16, spreadRadius: -4),
        ],
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            child: Stack(children: [
              // ऊपर की आधी चमक (काँच-सा 3D भाव)
              Positioned(left: 0, right: 0, top: 0, height: h * .45, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: top3 ? .30 : .07), Colors.white.withValues(alpha: 0)]))))),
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
                            width: 54,
                            decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: top3 ? .45 : .14), Colors.white.withValues(alpha: 0)])),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(padding: const EdgeInsets.fromLTRB(9, 0, 16, 3), child: body),
            ]),
          ),
        ),
      ),
    );
    // हल्का 3D झुकाव: दायाँ हिस्सा थोड़ा पीछे (शीर्ष 3 थोड़ा ज़्यादा)
    if (!dense) {
      card = Transform(alignment: Alignment.centerLeft, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY(top3 ? -.12 : -.09), child: card);
    }
    return Semantics(label: '#${r.rank} $name ${r.coins}', button: onTap != null, excludeSemantics: true, child: Padding(padding: const EdgeInsets.only(bottom: 3), child: card));
  }
}

/// रैंक का बिल्ला: कटे कोनों वाली ढाल (top 3 चमकती, बाकी गहरी)
class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank, required this.pal, required this.fx, this.me = false});
  final int rank;
  final List<Color>? pal;
  final Animation<double> fx;
  final bool me;
  @override
  Widget build(BuildContext context) {
    final p = pal;
    final txt = rank > 99 ? 15.0 : 17.0;
    if (p == null) {
      return Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: ShapeDecoration(color: const Color(0xFF0B0F1E), shape: ChamferShape(cut: 8, side: BorderSide(color: (me ? G.gold2 : G.gold2).withValues(alpha: me ? 1 : .55), width: 1.3))),
        child: Text('$rank', style: numStyle(rank > 99 ? 12 : 14.5, color: G.gold1)),
      );
    }
    final still = GfxScope.still(context);
    return AnimatedBuilder(
      animation: fx,
      builder: (c, child) => Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 9, side: const BorderSide(color: Colors.white, width: 2)),
          gradient: RadialGradient(colors: [Colors.white, p[1], Color.lerp(p[1], p[2], .45)!], stops: const [0, .55, 1]),
          shadows: still ? null : [BoxShadow(color: p[1].withValues(alpha: .45 + .35 * math.sin(fx.value * 2 * math.pi).abs()), blurRadius: 10, spreadRadius: 0)],
        ),
        child: child,
      ),
      child: Text('$rank', style: numStyle(txt, color: const Color(0xFF1A1205))),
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
      decoration: BoxDecoration(color: const Color(0xF50C1018), border: Border(top: BorderSide(color: C.ol.withValues(alpha: .6)))),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RankStrip(r: me, me: true, fx: fx, dense: true),
        const SizedBox(height: 6),
        Text(
          me.rank == 1 ? s.t('lb_top_you') : (gap == null ? s.t('lb_keep_going') : s.f('lb_gap', {'r': above!.rank, 'n': gap, 'm': boardGapMinutes(gap)})),
          maxLines: 2,
          style: ts(13, w: FontWeight.w800, c: C.gold, h: 1.25),
        ),
        if (gap != null) ...[
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(key: const ValueKey('lb_gap_bar'), value: frac, minHeight: 8, backgroundColor: C.card2, color: C.ol),
          ),
        ],
      ]),
    );
  }
}
