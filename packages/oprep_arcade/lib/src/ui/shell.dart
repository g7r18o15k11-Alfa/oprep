import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/hooks.dart' show ArcadeCalls;
import 'common.dart';
import 'env.dart';
import 'icons.dart';
import 'theme.dart';

/// Root of every game route: runs the active-time clock (paused in the background), shows
/// the 3-step how-to on first open, watches the mission rule, and reports the result to the
/// host when the route is left.
class GameShell extends StatefulWidget {
  const GameShell({super.key, required this.env, required this.child, this.onPause, this.onResume, this.showHowTo = true, this.reportOnPop = true});
  final ArcadeEnv env;
  final Widget child;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final bool showHowTo;

  /// Learning games report once on leave. Fun games report per play themselves; on leave
  /// the shell reports an unfinished play.
  final bool reportOnPop;

  @override
  State<GameShell> createState() => GameShellState();
}

class GameShellState extends State<GameShell> with WidgetsBindingObserver {
  late bool _howTo = widget.showHowTo && !widget.env.progress.howToSeen.contains(widget.env.gameId);
  Timer? _tick;
  StreamSubscription<void>? _mission;

  bool get howToVisible => _howTo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ArcadeCalls.on.addListener(_onCall);
    final env = widget.env;
    env.progress.beginSession(env.now);
    if (!_howTo) env.clock.start();
    _tick = Timer.periodic(const Duration(seconds: 10), (_) {
      env.checkMission();
      if (env.info.isLearning) env.tickMinutes();
    });
    _mission = env.missionEvents.listen((_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: AC.limeDark,
          content: Row(
            children: [
              const Icon(Icons.verified_rounded, color: AC.lime),
              const SizedBox(width: 8),
              Expanded(
                child: Text(env.s.t('mission.done'), style: body.copyWith(color: AC.lime)),
              ),
            ],
          ),
        ),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final env = widget.env;
    if (state == AppLifecycleState.resumed) {
      if (!_howTo) env.clock.start();
      widget.onResume?.call();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      env.clock.pause();
      widget.onPause?.call();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ArcadeCalls.on.removeListener(_onCall);
    _tick?.cancel();
    _mission?.cancel();
    super.dispose();
  }

  /// फ़ोन आया या कॉल ख़त्म: वही जो ऐप पीछे जाने और लौटने पर
  void _onCall() {
    if (mounted) didChangeAppLifecycleState(ArcadeCalls.on.value ? AppLifecycleState.paused : AppLifecycleState.resumed);
  }

  void _closeHowTo() {
    final env = widget.env;
    env.progress.howToSeen.add(env.gameId);
    env.commit();
    env.clock.start();
    setState(() => _howTo = false);
    widget.onResume?.call();
  }

  /// Re-open the how-to card (from a pause menu).
  void showHowTo() {
    widget.env.clock.pause();
    setState(() => _howTo = true);
  }

  @override
  Widget build(BuildContext context) {
    final env = widget.env;
    final s = env.s;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) return;
        env.clock.pause();
        env.checkMission();
        if (widget.reportOnPop) env.report();
      },
      child: Stack(
        children: [
          Positioned.fill(child: widget.child),
          if (_howTo)
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: HowToCard(
                  title: s.t('how.title'),
                  gameTitle: s.t('g.${env.gameId}'),
                  steps: [for (var i = 1; i <= 3; i++) s.t('how.${env.gameId}.$i')],
                  button: s.t('btn.gotIt'),
                  icon: GameIcon(env.gameId, size: 48),
                  onDone: _closeHowTo,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
