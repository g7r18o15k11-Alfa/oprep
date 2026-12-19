import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show WarriorLevel, LevelSystem, WarriorAvatar, CoinIcon;

import '../audio/arcade_sound.dart';
import '../core/catalog.dart';
import '../core/hooks.dart';
import '../core/mission.dart';
import '../core/models.dart';
import '../core/progress.dart';
import '../core/rules.dart';
import '../strings.dart';
import 'common.dart';
import 'icons.dart';
import 'launcher.dart';
import 'theme.dart';

enum _Filter { all, math, english, hindi, reasoning, learning, fun }

/// OP Arcade hub. Everything is driven by props: after a callback, rebuild with new values.
class ArcadeHome extends StatefulWidget {
  const ArcadeHome({
    super.key,
    required this.lang,
    required this.level,
    required this.spendableCoins,
    required this.unlocked,
    required this.playMinutesToday,
    required this.onUnlock,
    required this.onStartPlay,
    required this.onPlayEnded,
    this.funCapMinutes,
    this.bonusMinutesEarned = 0,
    this.progress,
    this.onProgress,
    this.questionSource,
    this.equipped = const {},
    this.avatarLevel,
    this.isPro = false,
    this.trialAllFree = false,
    this.showProOffer = false,
    this.onNeedMore,
    this.onEarnCoins,
    this.onOpenPro,
    this.missionTask,
    this.missionDoneToday = false,
    this.sound,
    this.now,
    this.seed,
    this.haptics = true,
    this.hooks = const ArcadeStudyHooks(),
    this.showHeader = true,
  });

  /// false = host already shows its own app bar (title, back, coins) — skip the hub's header row
  /// (otherwise two back arrows / two titles stack up).
  final bool showHeader;

  /// Speech, mistake diary, mastery, host decks, exam pace, power-ups (see INTEGRATION_v2.md).
  final ArcadeStudyHooks hooks;

  final String lang;

  /// Student level (from total EARNED coins) — decides unlocks.
  final WarriorLevel level;
  final int spendableCoins;
  final Set<String> unlocked;

  /// Fun-game minutes already played today (learning games are not counted here).
  final int playMinutesToday;

  /// Base fun cap: default 10 (free) / 60 (Pro). Free students add [bonusMinutesEarned] up to 30.
  final int? funCapMinutes;
  final int bonusMinutesEarned;

  /// One-time unlock: deduct [price] (0 for Pro / trial), add to [unlocked], rebuild.
  final void Function(String gameId, int price) onUnlock;

  /// Spend energy. Return false to cancel. Called for every fun-game play and for each
  /// learning mode that costs coins.
  final Future<bool> Function(String gameId, int energyCost) onStartPlay;

  /// Fun games: once per play. Learning games: once per session (countsAsStudy = true).
  final void Function(String gameId, ArcadeResult result) onPlayEnded;

  /// Levels, stars, review queues, bests. Persist what [onProgress] gives you.
  final ArcadeProgress? progress;
  final void Function(ArcadeProgress progress)? onProgress;
  final ArcadeQuestionSource? questionSource;
  final Set<String> equipped;
  final WarriorLevel? avatarLevel;
  final bool isPro;
  final bool trialAllFree;
  final bool showProOffer;

  /// The student can't play (coins short, fun time over, level too low). The host shows its
  /// "study to earn more" popup. Without it, a small fallback message is shown.
  final void Function(ArcadeNeed need)? onNeedMore;
  final VoidCallback? onEarnCoins;
  final VoidCallback? onOpenPro;

  /// Show today's mission card (free learning session) when non-null.
  final ArcadeMissionTask? missionTask;
  final bool missionDoneToday;
  final ArcadeSound? sound;
  final DateTime? now;
  final int? seed;
  final bool haptics;

  @override
  State<ArcadeHome> createState() => _ArcadeHomeState();
}

class _ArcadeHomeState extends State<ArcadeHome> {
  _Filter _filter = _Filter.all;
  late ArcadeProgress _progress = widget.progress?.copy() ?? ArcadeProgress();
  ArcadeSound? _ownSound;

  ArcadeStrings get s => ArcadeStrings(widget.lang);
  ArcadeSound get _sound => widget.sound ?? (_ownSound ??= SynthArcadeSound());

  @override
  void didUpdateWidget(ArcadeHome old) {
    super.didUpdateWidget(old);
    if (widget.progress != null && !identical(widget.progress, old.progress)) _progress = widget.progress!.copy();
  }

  @override
  void dispose() {
    _ownSound?.dispose();
    super.dispose();
  }

  int get _cap => ArcadeRules.funCapMinutes(isPro: widget.isPro, baseMinutes: widget.funCapMinutes, bonusMinutes: widget.bonusMinutesEarned);
  int get _base => widget.funCapMinutes ?? (widget.isPro ? ArcadeTimeRules.proMinutes : ArcadeTimeRules.freeBaseMinutes);

  ArcadeConfig _config() => ArcadeConfig(
    lang: widget.lang,
    level: widget.level,
    spendableCoins: widget.spendableCoins,
    progress: _progress,
    onProgress: (p) {
      _progress = p.copy();
      widget.onProgress?.call(p);
    },
    onStartPlay: widget.onStartPlay,
    onResult: (id, r) => widget.onPlayEnded(id, r),
    onNeedMore: _need,
    questionSource: widget.questionSource,
    equipped: widget.equipped,
    avatarLevel: widget.avatarLevel ?? widget.level,
    isPro: widget.isPro,
    trialAllFree: widget.trialAllFree,
    funSecondsLeft: ((_cap - widget.playMinutesToday) * 60).clamp(0, 1 << 30),
    sound: _sound,
    now: widget.now,
    seed: widget.seed,
    haptics: widget.haptics,
    hooks: widget.hooks,
  );

  void _need(ArcadeNeed need) {
    if (widget.onNeedMore != null) {
      widget.onNeedMore!(need);
      return;
    }
    showArcadeNeedFallback(
      context,
      need,
      lang: widget.lang,
      showProOffer: widget.showProOffer,
      capMinutes: _cap,
      onEarnCoins: widget.onEarnCoins,
      onOpenPro: widget.onOpenPro,
    );
  }

  GameGate _gate(ArcadeGameInfo g) => ArcadeRules.gate(
    g,
    level: widget.level,
    spendable: widget.spendableCoins,
    unlocked: widget.unlocked,
    funMinutesUsed: widget.playMinutesToday,
    funCapMinutes: _cap,
    isPro: widget.isPro,
    trialAllFree: widget.trialAllFree,
  );

  Future<void> _tap(ArcadeGameInfo g) async {
    final gate = _gate(g);
    switch (gate.state) {
      case GateState.lockedLevel:
        _need(ArcadeNeed(reason: ArcadeNeedReason.level, gameId: g.id, levelNeeded: g.unlockLevel.index));
      case GateState.needCoinsToUnlock:
      case GateState.needCoinsToPlay:
        _need(ArcadeNeed(reason: ArcadeNeedReason.coins, gameId: g.id, coinsShort: gate.coinsShort));
      case GateState.timeCap:
        _need(ArcadeNeed(reason: ArcadeNeedReason.timeCap, gameId: g.id));
      case GateState.canUnlock:
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AC.card,
            title: Text(s.f('unlock.title', {'game': s.t('g.${g.id}')}), style: h2),
            content: Text(gate.unlockCost == 0 ? s.t('unlock.bodyFree') : s.f('unlock.body', {'n': gate.unlockCost}), style: body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(s.t('btn.cancel'), style: body.copyWith(color: AC.muted)),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(s.t('btn.unlock'), style: body.copyWith(color: AC.bg)),
              ),
            ],
          ),
        );
        if (ok == true) widget.onUnlock(g.id, gate.unlockCost);
      case GateState.playable:
        if (!mounted) return;
        await ArcadeLauncher.open(context, g.id, _config());
        if (mounted) setState(() {});
    }
  }

  Future<void> _startMission() async {
    final m = widget.missionTask;
    if (m == null) return;
    await ArcadeLauncher.openMission(context, m, _config());
    if (mounted) setState(() {});
  }

  bool _match(ArcadeGameInfo g) => switch (_filter) {
    _Filter.all => true,
    _Filter.math => g.subjects.contains(ArcadeSubject.math),
    _Filter.english => g.subjects.contains(ArcadeSubject.english),
    _Filter.hindi => g.subjects.contains(ArcadeSubject.hindi),
    _Filter.reasoning => g.subjects.contains(ArcadeSubject.reasoning),
    _Filter.learning => g.isLearning,
    _Filter.fun => g.isFun,
  };

  @override
  Widget build(BuildContext context) {
    final games = kArcadeCatalog.where(_match).toList();
    final capReached = widget.playMinutesToday >= _cap;
    return Scaffold(
      backgroundColor: AC.bg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0.9, -1.1), radius: 1.4, colors: [Color(0x26C9F24D), AC.bg]),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              if (widget.showHeader) SliverToBoxAdapter(child: _header(context)) else const SliverToBoxAdapter(child: SizedBox(height: 8)),
              SliverToBoxAdapter(child: _timeStrip(capReached)),
              if (widget.isPro || widget.trialAllFree)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                    child: Chip2(s.t(widget.trialAllFree ? 'hub.trial' : 'hub.pro'), color: AC.gold, icon: Icons.workspace_premium_rounded),
                  ),
                ),
              if (widget.missionTask != null) SliverToBoxAdapter(child: _missionCard()),
              SliverToBoxAdapter(child: _filters()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                sliver: SliverList.separated(
                  itemCount: games.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _GameCard(info: games[i], gate: _gate(games[i]), s: s, progress: _progress, onTap: () => _tap(games[i])),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                  child: Column(
                    children: [
                      Text(s.t('hub.footer1'), textAlign: TextAlign.center, style: tiny),
                      const SizedBox(height: 4),
                      Text(
                        s.t('hub.footer2'),
                        textAlign: TextAlign.center,
                        style: tiny.copyWith(color: AC.green),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final lvl = widget.avatarLevel ?? widget.level;
    final canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      child: Row(
        children: [
          if (canPop)
            RoundIcon(icon: Icons.arrow_back_rounded, label: 'back', bg: Colors.transparent, onTap: () => Navigator.of(context).maybePop())
          else
            const SizedBox(width: 8),
          WarriorAvatar(level: lvl, equipped: widget.equipped, size: 46, animate: false, lang: widget.lang),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('hub.title'), style: h1.copyWith(fontSize: 22)),
                Text(
                  s.t('hub.sub'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tiny.copyWith(color: AC.muted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
            decoration: BoxDecoration(
              color: AC.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AC.gold.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CoinIcon(size: 20),
                const SizedBox(width: 5),
                Text('${widget.spendableCoins}', style: numStyle(16, color: AC.gold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeStrip(bool capReached) {
    final used = widget.playMinutesToday.clamp(0, _cap);
    final bonus = widget.isPro ? 0 : (_cap - _base).clamp(0, 1000);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        color: capReached ? AC.redBg : AC.card,
        border: capReached ? AC.red.withValues(alpha: 0.5) : AC.line,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(capReached ? Icons.timer_off_rounded : Icons.sports_esports_rounded, size: 18, color: capReached ? AC.redText : AC.orange),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    capReached
                        ? s.t('hub.capReached')
                        : (bonus > 0 ? s.f('hub.funTime', {'base': _base, 'bonus': bonus}) : s.f('hub.funTimeBase', {'base': _base})),
                    style: small.copyWith(color: capReached ? AC.redText : AC.text, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Meter(value: _cap == 0 ? 1 : used / _cap, color: capReached ? AC.red : AC.orange, height: 7),
                ),
                const SizedBox(width: 8),
                Text(
                  s.f('hub.funUsed', {'used': used, 'cap': _cap}),
                  style: tiny.copyWith(color: AC.muted, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(s.t('hub.funInfo'), style: tiny),
          ],
        ),
      ),
    );
  }

  Widget _missionCard() {
    final m = widget.missionTask!;
    final done = widget.missionDoneToday;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: done ? null : _startMission,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(colors: [Color(0xFF26330F), Color(0xFF141A0B)]),
              border: Border.all(color: AC.lime.withValues(alpha: 0.7), width: 1.6),
            ),
            child: Row(
              children: [
                GameIcon(m.gameId, size: 48),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.t('mission.badge').toUpperCase(),
                        style: tiny.copyWith(color: AC.lime, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                      ),
                      Text(done ? s.t('mission.done') : s.t('mission.title'), style: h3),
                      Text(m.title(widget.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                      Text(s.t('mission.rule'), style: tiny.copyWith(color: AC.lime)),
                    ],
                  ),
                ),
                if (done)
                  const Icon(Icons.verified_rounded, color: AC.lime, size: 30)
                else
                  const Icon(Icons.play_circle_fill_rounded, color: AC.lime, size: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters() {
    String label(_Filter f) => s.t('f.${f.name}');
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
        children: [
          for (final f in _Filter.values) ...[
            if (f == _Filter.learning) Container(width: 1.5, height: 26, margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 9), color: AC.line),
            Padding(
              key: ValueKey('arcade_filter_${f.name}'),
              padding: const EdgeInsets.only(right: 6),
              child: Material(
                color: _filter == f ? AC.lime : AC.card,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => setState(() => _filter = f),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: _filter == f ? AC.lime : AC.line),
                    ),
                    child: Text(
                      label(f),
                      style: small.copyWith(color: _filter == f ? AC.bg : AC.text, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.info, required this.gate, required this.s, required this.progress, required this.onTap});
  final ArcadeGameInfo info;
  final GameGate gate;
  final ArcadeStrings s;
  final ArcadeProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = gameColor(info.id);
    final locked = !gate.isUnlocked;
    final subj = info.subjects.map((x) => s.t('subj.${x.name}')).join(' · ');
    final best = progress.best[info.id] ?? 0;
    final stars = _stars(info.id);
    final (lo, hi) = info.energyRange;
    final free = (gate.playCost == 0 && lo > 0) || info.alwaysOpen;
    final energyText = info.alwaysOpen
        ? s.t('card.alwaysFree')
        : free
        ? s.t('card.free')
        : info.isFun
        ? s.f('card.energy', {'n': info.energyPlay})
        : s.f('card.energyRange', {'a': lo, 'b': hi});

    final (statusText, statusColor, statusIcon) = switch (gate.state) {
      GateState.lockedLevel => (s.f('card.unlockAt', {'level': LevelSystem.info(info.unlockLevel).name(s.lang)}), AC.muted, Icons.lock_rounded),
      GateState.needCoinsToUnlock => (s.f('card.moreCoins', {'n': gate.coinsShort}), AC.orange, Icons.savings_rounded),
      GateState.canUnlock => (gate.unlockCost == 0 ? s.t('card.unlockFree') : s.f('card.unlockFor', {'n': gate.unlockCost}), AC.gold, Icons.lock_open_rounded),
      GateState.timeCap => (s.t('card.capShort'), AC.redText, Icons.timer_off_rounded),
      GateState.needCoinsToPlay => (s.f('card.moreCoins', {'n': gate.coinsShort}), AC.orange, Icons.savings_rounded),
      GateState.playable => (s.t('card.open'), AC.green, Icons.check_circle_rounded),
    };

    return Semantics(
      button: true,
      label: s.t('g.${info.id}'),
      child: Material(
        color: AC.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: locked ? AC.line : c.withValues(alpha: 0.55), width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GameIcon(info.id, size: 62, locked: gate.state == GateState.lockedLevel),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.t('g.${info.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: h2),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: [
                              Chip2(subj, color: c),
                              Chip2(
                                s.t(info.isLearning ? 'kind.learning' : 'kind.fun'),
                                color: info.isLearning ? AC.green : AC.orange,
                                icon: info.isLearning ? Icons.school_rounded : Icons.sports_esports_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            s.t('gd.${info.id}'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tiny.copyWith(color: AC.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(statusIcon, size: 16, color: statusColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: small.copyWith(color: statusColor, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.bolt_rounded, size: 16, color: AC.gold),
                    Flexible(
                      child: Text(
                        energyText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tiny.copyWith(color: AC.gold, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Spacer(),
                    if (info.isLearning && stars > 0) ...[
                      const Icon(Icons.star_rounded, size: 16, color: AC.gold),
                      Text('$stars', style: numStyle(13, color: AC.gold)),
                    ] else if (best > 0)
                      Text(
                        s.f('card.best', {'n': best}),
                        style: tiny.copyWith(color: AC.text, fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
                if (info.isLearning)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 14, color: AC.green),
                        const SizedBox(width: 4),
                        Text(
                          s.t('card.study'),
                          style: tiny.copyWith(color: AC.green, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _stars(String id) {
    final prefix = switch (id) {
      ArcadeGames.mathGym => 'gym.',
      ArcadeGames.sentenceBuilder => 'sent',
      ArcadeGames.vocabBuilder => 'voc.',
      ArcadeGames.wordRain => 'wr.',
      ArcadeGames.mathRain => 'mr.',
      _ => null,
    };
    if (prefix == null) return 0;
    return progress.tracks.entries.where((e) => e.key.startsWith(prefix)).fold(0, (a, e) => a + e.value.totalStars);
  }
}

/// Fallback when the host passes no `onNeedMore`.
Future<void> showArcadeNeedFallback(
  BuildContext context,
  ArcadeNeed need, {
  required String lang,
  bool showProOffer = false,
  int capMinutes = 10,
  VoidCallback? onEarnCoins,
  VoidCallback? onOpenPro,
}) {
  final s = ArcadeStrings(lang);
  final lines = <String>[
    switch (need.reason) {
      ArcadeNeedReason.coins => s.t('need.coins'),
      ArcadeNeedReason.timeCap => s.f('need.cap', {'n': capMinutes}),
      ArcadeNeedReason.level => s.f('need.level', {'level': LevelSystem.info(WarriorLevel.values[need.levelNeeded ?? 0]).name(lang)}),
    },
    if (need.reason == ArcadeNeedReason.coins && need.coinsShort != null) s.f('need.coinsShort', {'n': need.coinsShort}),
    if (need.reason == ArcadeNeedReason.timeCap) s.t('need.bonus'),
  ];
  final pro = showProOffer && need.reason != ArcadeNeedReason.level ? s.t(need.reason == ArcadeNeedReason.timeCap ? 'need.capPro' : 'need.pro') : null;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AC.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(need.reason == ArcadeNeedReason.timeCap ? Icons.timer_off_rounded : Icons.menu_book_rounded, color: AC.lime, size: 40),
            const SizedBox(height: 8),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  l,
                  textAlign: TextAlign.center,
                  style: l == lines.first ? h3 : body.copyWith(color: AC.muted),
                ),
              ),
            if (pro != null)
              Text(
                pro,
                textAlign: TextAlign.center,
                style: small.copyWith(color: AC.gold, fontWeight: FontWeight.w700),
              ),
            const SizedBox(height: 12),
            PillButton(
              label: s.t('btn.study'),
              icon: Icons.school_rounded,
              onTap: () {
                Navigator.pop(ctx);
                onEarnCoins?.call();
              },
            ),
            if (pro != null && onOpenPro != null) ...[
              const SizedBox(height: 8),
              GhostButton(
                label: s.t('btn.pro'),
                icon: Icons.workspace_premium_rounded,
                color: AC.gold,
                onTap: () {
                  Navigator.pop(ctx);
                  onOpenPro();
                },
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
