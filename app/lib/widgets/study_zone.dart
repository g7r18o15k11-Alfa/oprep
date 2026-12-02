import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'share_card.dart';

import 'package:oprep_avatar/oprep_avatar.dart';

import '../core/coins.dart';
import '../core/room.dart';
import 'common.dart';

/// इस widget के अंदर की स्क्रीन "पढ़ाई" मानी जाती है (नोट्स, वन-लाइनर, क्विज़, टेस्ट)।
/// स्टडी रूम सत्र चालू हो तो ऊपर पतली पट्टी: स्थिति 🟢/🟡 + सत्र का समय।
class StudyZone extends StatefulWidget {
  const StudyZone({super.key, required this.kind, required this.child, this.topic});
  final String kind;
  final Widget child;

  /// 'exam|topicId' — स्टडी रूम का टाइमर चालू हो तो सार में यह टॉपिक गिना जाए
  final String? topic;

  @override
  State<StudyZone> createState() => _StudyZoneState();
}

class _StudyZoneState extends State<StudyZone> {
  late final _tracker = AppScope.read(context).tracker;

  @override
  void initState() {
    super.initState();
    _tracker.enter(widget.kind);
    if (widget.topic != null) AppScope.read(context).room.noteTopic(widget.topic!);
  }

  @override
  void dispose() {
    _tracker.exit(widget.kind);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (!st.room.active) return widget.child;
    return Column(children: [
      const _RoomBanner(),
      Expanded(child: widget.child),
    ]);
  }
}

class _RoomBanner extends StatefulWidget {
  const _RoomBanner();
  @override
  State<_RoomBanner> createState() => _RoomBannerState();
}

class _RoomBannerState extends State<_RoomBanner> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final r = st.room;
    final color = switch (r.status) { RoomStatus.green => C.green, RoomStatus.yellow => C.yellow, RoomStatus.red => C.red };
    return Container(
      width: double.infinity,
      color: C.tint(C.ol, .22),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(children: [
        StatusDot(color, size: 10),
        const SizedBox(width: 8),
        Expanded(child: Text(st.s.t('room_banner'), style: const TextStyle(fontSize: 13, color: C.ol, fontWeight: FontWeight.w700))),
        Text('${fmtClock(r.studiedSec)} / ${fmtClock(r.goalSec)}', style: numStyle(13, color: C.ol)),
      ]),
    );
  }
}

/// ऐप की जड़: हर टच पढ़ाई-घड़ी को बताता है (idle stop के लिए) + सिक्के मिलने पर पॉप-अप
/// (+ हर मिनट सिक्के; हर 5वें मिनट हल्का vibration)।
class AppOverlay extends StatefulWidget {
  const AppOverlay({super.key, required this.child});
  final Widget child;
  @override
  State<AppOverlay> createState() => _AppOverlayState();
}

class _AppOverlayState extends State<AppOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  CoinEntry? _shown;
  ValueNotifier<CoinEntry?>? _src;
  CoinLedger? _ledger;
  int _lastRank = 0;
  int _studyMinutes = 0;
  bool _levelUpShowing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ledger = AppScope.read(context).coins;
    if (_ledger != ledger) {
      _src?.removeListener(_onEarn);
      _ledger?.removeListener(_onLedger);
      _ledger = ledger..addListener(_onLedger);
      _lastRank = ledger.rankEarned;
      _src = ledger.lastEarn..addListener(_onEarn);
    }
  }

  /// हर 1 मिनट की पढ़ाई: oprep_avatar का CoinBurst (सिक्के ऊपर के काउंटर में उड़ते हैं)।
  /// हल्का vibration हर 5वें मिनट पर ही — हर मिनट काँपना परेशान करता और बैटरी खाता।
  /// बाकी कारणों पर छोटा "+N" पॉप-अप।
  void _onEarn() {
    final e = _src?.value;
    if (e == null || !mounted) return;
    final nav = navigatorKey.currentState;
    if ((e.reason == 'study' || e.reason == 'study5') && nav != null) {
      final target = coinChipKey.currentContext?.mounted == true ? coinChipKey : null;
      _studyMinutes++;
      CoinBurst.show(nav.overlay!.context, targetKey: target, amount: e.amount, haptic: _studyMinutes % 5 == 0);
      return;
    }
    setState(() => _shown = e);
    _anim.forward(from: 0);
  }

  /// लेवल बदला → showLevelUp (कुल कमाए, 2x बोनस छोड़कर)
  void _onLedger() {
    final l = _ledger!;
    final before = _lastRank;
    _lastRank = l.rankEarned;
    if (_levelUpShowing || !LevelSystem.didLevelUp(before, l.rankEarned)) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    _levelUpShowing = true;
    showLevelUp(ctx,
            level: LevelSystem.levelFor(l.rankEarned),
            from: LevelSystem.levelFor(before),
            equipped: l.equippedSet,
            lang: AppScope.read(context).lang,
            legendStars: LevelSystem.legendStars(l.rankEarned))
        .whenComplete(() {
      _levelUpShowing = false;
      // v0.3.3: "लेवल-अप शेयर करें" (शेयर-कार्ड)
      final c2 = navigatorKey.currentContext;
      if (c2 == null || !mounted || !c2.mounted) return;
      final st = AppScope.read(context);
      final name = LevelSystem.info(LevelSystem.levelFor(l.rankEarned)).name(st.lang);
      ScaffoldMessenger.maybeOf(c2)?.showSnackBar(SnackBar(
        key: const ValueKey('levelup_share'),
        duration: const Duration(seconds: 6),
        content: Text(st.s.f('sc_levelup_snack', {'l': name})),
        action: SnackBarAction(label: st.s.t('sc_share'), onPressed: () => shareAchievement(navigatorKey.currentContext ?? c2, ShareAch.levelUp(level: name))),
      ));
    });
  }

  @override
  void dispose() {
    _src?.removeListener(_onEarn);
    _ledger?.removeListener(_onLedger);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.read(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => st.tracker.touch(),
      onPointerMove: (_) => st.tracker.touch(),
      child: Stack(children: [
        widget.child,
        if (_shown != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  final t = _anim.value;
                  final opacity = t < .15 ? t / .15 : (t > .8 ? (1 - t) / .2 : 1.0);
                  return Opacity(
                    opacity: opacity.clamp(0, 1).toDouble(),
                    child: Transform.translate(offset: Offset(0, -12 * t), child: Transform.scale(scale: .9 + .1 * (t < .15 ? t / .15 : 1), child: child)),
                  );
                },
                child: Center(child: _CoinPop(entry: _shown!)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _CoinPop extends StatelessWidget {
  const _CoinPop({required this.entry});
  final CoinEntry entry;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.read(context).s;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2210),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: C.gold, width: 1.5),
          boxShadow: [BoxShadow(color: C.gold.withValues(alpha: .35), blurRadius: 18)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.toll_rounded, color: C.gold, size: 22),
          const SizedBox(width: 6),
          Text('+${entry.amount}', style: numStyle(18, color: C.gold)),
          const SizedBox(width: 8),
          Text(s.t('coin_r_${entry.reason}'), style: const TextStyle(color: C.text, fontWeight: FontWeight.w700, fontSize: 14)),
        ]),
      ),
    );
  }
}
