import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show WarriorAvatar;
import 'package:oprep_style/oprep_style.dart' show ChamferShape;

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../math/facts.dart';
import '../math/skill.dart';
import '../ui/common.dart';
import '../ui/env.dart';
import '../ui/shell.dart';
import '../ui/sprite_actor.dart';
import '../ui/theme.dart';
import 'fun_frame.dart';

/// World state of a Math Dash run (pure; advanced by [step]).
class DashWorld extends ChangeNotifier {
  DashWorld(this.rnd) {
    nextHurdle = 30;
  }
  final math.Random rnd;

  static const double startSpeed = 5.0;
  static const double maxSpeed = 12.0;
  static const double accel = 0.035; // m/s per second of running

  double dist = 0;
  double speed = startSpeed;
  double runTime = 0;
  double time = 0;
  late double nextHurdle;
  double? knocked; // position of a knocked-over hurdle
  double jumpT = -1; // 0..1 while jumping
  double stumbleT = -1; // 0..1 while stumbling
  bool asking = false;

  /// Where the current stretch of running began, and the run-cycle phase it began on.
  double runFrom = 0;
  double runPhase = 0;

  /// Difficulty 1..10 rises with distance.
  int get difficulty => (1 + dist ~/ 120).clamp(1, 10);

  void step(double dt) {
    time += dt;
    if (asking) {
      notifyListeners();
      return;
    }
    runTime += dt;
    speed = math.min(maxSpeed, startSpeed + runTime * accel);
    final v = stumbleT >= 0 ? speed * 0.45 : speed;
    dist += v * dt;
    if (jumpT >= 0) {
      jumpT += dt / 0.7;
      if (jumpT >= 1) {
        jumpT = -1;
        runFrom = dist;
        runPhase = 0.135; // lands on the front foot, knee bent
      }
    }
    if (stumbleT >= 0) {
      stumbleT += dt / 0.9;
      if (stumbleT >= 1) {
        stumbleT = -1;
        runFrom = dist;
        runPhase = 0;
      }
    }
    if (jumpT < 0 && stumbleT < 0 && nextHurdle - dist <= 2.4) {
      asking = true;
    }
    if (knocked != null && knocked! < dist - 20) knocked = null;
    notifyListeners();
  }

  void resolve(bool ok) {
    asking = false;
    if (ok) {
      jumpT = 0;
    } else {
      stumbleT = 0;
      knocked = nextHurdle;
    }
    nextHurdle += 28 + rnd.nextDouble() * 18;
    notifyListeners();
  }

  double get jumpHeight => jumpT < 0 ? 0 : math.sin(jumpT * math.pi);
}

/// गणित दौड़ / Math Dash — endless runner; solve at each hurdle to jump.
class MathDashScreen extends StatefulWidget {
  const MathDashScreen({super.key, required this.env, this.debugDistance, this.debugAsking = false, this.debugPicked, this.debugHurdleIn = 14});
  final double debugHurdleIn;
  final ArcadeEnv env;
  final double? debugDistance;
  final bool debugAsking;
  final int? debugPicked;
  @override
  State<MathDashScreen> createState() => _MathDashScreenState();
}

class _MathDashScreenState extends State<MathDashScreen> with SingleTickerProviderStateMixin {
  ArcadeEnv get env => widget.env;
  final _shell = GlobalKey<GameShellState>();
  late final DashWorld _w = DashWorld(env.rnd);
  late final MathQuestionPicker _picker = MathQuestionPicker(skill: MathSkill.fromProgress(env.progress), rnd: env.rnd);
  final SpriteStore _sprites = SpriteStore();
  String? _lastKey;
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  bool _paused = false;
  bool _over = false;
  int _hearts = 3;
  int _streak = 0;
  int _bestStreak = 0;
  int _bonus = 0;
  MathFact? _q;
  int? _picked;
  Timer? _t;
  String? _flash;

  int get _score => _w.dist.round() + _bonus;

  /// Tests: the current question / force the next hurdle question.
  @visibleForTesting
  MathFact? debugQuestion() => _q;
  @visibleForTesting
  void debugAsk() {
    _w.asking = true;
    setState(() {
      _q = _picker.next(_w.difficulty);
      _picked = null;
    });
  }

  @override
  void initState() {
    super.initState();
    env.beginPlay();
    _w.addListener(_onWorld);
    _sprites.addListener(_spriteReady);
    _sprites.load(const [Sprites.runner]);
    if (widget.debugDistance != null) {
      _w.dist = widget.debugDistance!;
      _w.runTime = widget.debugDistance! / 7;
      _w.speed = math.min(DashWorld.maxSpeed, DashWorld.startSpeed + _w.runTime * DashWorld.accel);
      _w.nextHurdle = _w.dist + (widget.debugAsking ? 2.4 : widget.debugHurdleIn);
      _w.time = 0.37;
      _streak = 4;
      _bonus = 60;
      _hearts = 2;
      if (widget.debugAsking) {
        _w.asking = true;
        _q = _picker.next(_w.difficulty);
        _picked = widget.debugPicked;
      }
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _startTicker());
  }

  /// A new question, never the same one twice in a row.
  MathFact _nextFact() {
    var f = _picker.next(_w.difficulty);
    for (var i = 0; i < 6 && f.key == _lastKey; i++) {
      f = _picker.next(_w.difficulty);
    }
    _lastKey = f.key;
    return f;
  }

  void _spriteReady() {
    if (mounted) setState(() {});
  }

  void _startTicker() {
    if (!mounted || _paused || _over || _shell.currentState?.howToVisible == true) return;
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _tick(Duration d) {
    final dt = _last == Duration.zero ? 0.0 : ((d - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = d;
    _w.step(dt);
  }

  void _onWorld() {
    if (_w.asking && _q == null && !_over) {
      env.sfx(Sfx.tick);
      setState(() {
        _q = _nextFact();
        _picked = null;
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _ticker.dispose();
    _w.removeListener(_onWorld);
    _w.dispose();
    _sprites
      ..removeListener(_spriteReady)
      ..dispose();
    super.dispose();
  }

  void _answer(int k) {
    final q = _q;
    if (q == null || _picked != null) return;
    final ok = k == q.answerIndex;
    setState(() => _picked = k);
    if (ok) {
      env.correct++;
      _streak++;
      _bestStreak = math.max(_bestStreak, _streak);
      _bonus += math.min(50, 5 * _streak);
      env.good();
    } else {
      env.wrong++;
      _streak = 0;
      env.bad();
    }
    _t = Timer(Duration(milliseconds: ok ? 380 : 1400), () {
      if (!mounted) return;
      _w.resolve(ok);
      env.sfx(ok ? Sfx.jump : Sfx.stumble);
      setState(() {
        _q = null;
        _flash = env.s.t(ok ? 'dash.jump' : 'dash.oops');
        if (!ok) _hearts--;
      });
      Timer(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _flash = null);
      });
      if (_hearts <= 0) {
        _end();
      } else if (env.funTimeOver) {
        env.timeUp = true;
        _end();
      }
    });
  }

  void _end() {
    _ticker.stop();
    env.score = _score;
    env.detail
      ..['distance'] = _w.dist.round()
      ..['maxStreak'] = _bestStreak
      ..['completed'] = true;
    env.report();
    setState(() => _over = true);
  }

  Future<void> _again() async {
    final ok = await env.charge(ArcadePlayMode.play);
    if (!ok || !mounted) return;
    env.beginPlay();
    setState(() {
      _w
        ..dist = 0
        ..speed = DashWorld.startSpeed
        ..runTime = 0
        ..runFrom = 0
        ..runPhase = 0
        ..nextHurdle = 30
        ..knocked = null
        ..jumpT = -1
        ..stumbleT = -1
        ..asking = false;
      _hearts = 3;
      _streak = 0;
      _bestStreak = 0;
      _bonus = 0;
      _q = null;
      _over = false;
    });
    _startTicker();
  }

  void _pause() {
    if (_over) return;
    _ticker.stop();
    env.clock.pause();
    setState(() => _paused = true);
  }

  void _resume() {
    env.clock.start();
    setState(() => _paused = false);
    _startTicker();
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return GameShell(
      key: _shell,
      env: env,
      onPause: _pause,
      onResume: () {
        if (!_paused) _startTicker();
      },
      child: Scaffold(
        backgroundColor: AC.bg,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: _scene()),
              Positioned(left: 0, right: 0, top: 0, child: _hud()),
              if (_flash != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 90,
                  child: Center(
                    child: Text(
                      _flash!,
                      style: h1.copyWith(
                        color: _flash == s.t('dash.jump') ? AC.lime : AC.orange,
                        shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
                      ),
                    ),
                  ),
                ),
              if (_q != null) Positioned(left: 0, right: 0, bottom: 0, child: _questionPanel(_q!)),
              // पहली बाधा से पहले नीचे का ख़ाली हिस्सा: छोटी याद-पट्टी (समीक्षा 06: नीचे आधा पर्दा ख़ाली)
              if (_q == null && !_over && _bestStreak == 0 && _hearts == 3 && _w.dist < 40)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 24,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      decoration: ShapeDecoration(color: const Color(0xCC161B26), shape: ChamferShape(cut: 10, side: BorderSide(color: AC.orange.withValues(alpha: .6)))),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var i = 1; i <= 3; i++)
                          Padding(
                            padding: EdgeInsets.only(bottom: i < 3 ? 6 : 0),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('$i.', style: body.copyWith(color: AC.orange, fontWeight: FontWeight.w800)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(s.t('how.math_dash.$i'), style: body.copyWith(fontSize: 15, height: 1.3))),
                            ]),
                          ),
                      ]),
                    ),
                  ),
                ),
              if (_paused)
                Positioned.fill(
                  child: PauseOverlay(
                    env: env,
                    onResume: _resume,
                    onHowTo: () => _shell.currentState?.showHowTo(),
                    onExit: () => Navigator.of(context).maybePop(),
                  ),
                ),
              if (_over)
                Positioned.fill(
                  child: FunResultOverlay(
                    env: env,
                    win: env.lastResult?.isBest ?? false,
                    headline: (env.lastResult?.isBest ?? false) ? s.t('res.best') : s.t('res.over'),
                    extra: [
                      (s.t('dash.distance'), s.f('dash.dist', {'n': _w.dist.round()})),
                    ],
                    onAgain: _again,
                    onExit: () => Navigator.of(context).maybePop(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hud() {
    final s = env.s;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          RoundIcon(icon: Icons.arrow_back_rounded, label: 'back', bg: const Color(0x660B0E14), onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 6),
          Hearts(_hearts),
          const Spacer(),
          AnimatedBuilder(
            animation: _w,
            builder: (_, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(s.f('dash.dist', {'n': _w.dist.round()}), style: numStyle(22, color: AC.text)),
                if (_streak >= 2)
                  Text(
                    s.f('dash.streak', {'n': _streak}),
                    style: tiny.copyWith(color: AC.lime, fontWeight: FontWeight.w800),
                  ),
              ],
            ),
          ),
          SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off')),
          RoundIcon(icon: Icons.pause_rounded, label: s.t('paused'), bg: const Color(0x660B0E14), onTap: _pause),
        ],
      ),
    );
  }

  Widget _scene() => LayoutBuilder(
    builder: (_, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final groundY = h * (_q != null ? 0.50 : 0.74);
      final size = math.min(140.0, h * 0.24);
      return Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: DashPainter(_w, groundFrac: groundY / h)),
            ),
          ),
          if (_sprites[Sprites.runner] case final img?)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RunnerPainter(_w, img, groundY: groundY, x: w * 0.16 + 52, height: size * 1.32),
                ),
              ),
            )
          else
            AnimatedBuilder(
              animation: _w,
              builder: (_, child) {
                final bob = _w.asking ? 0.0 : math.sin(_w.time * 14) * 3;
                final y = groundY - size * 0.93 - _w.jumpHeight * size * 0.9 + bob;
                final tilt = _w.stumbleT >= 0 ? math.sin(_w.stumbleT * math.pi) * 0.5 : (_w.jumpT >= 0 ? -0.12 : 0.06);
                return Positioned(
                  left: w * 0.16,
                  top: y,
                  width: size,
                  height: size,
                  child: Transform.rotate(angle: tilt, alignment: Alignment.bottomCenter, child: child),
                );
              },
              child: RepaintBoundary(
                child: WarriorAvatar(level: env.warriorLevel, equipped: env.equipped, size: size, animate: false, lang: env.lang),
              ),
            ),
        ],
      );
    },
  );

  Widget _questionPanel(MathFact q) {
    final s = env.s;
    OptionState st(int k) {
      if (_picked == null) return OptionState.idle;
      if (k == q.answerIndex) return OptionState.correct;
      if (k == _picked) return OptionState.wrong;
      return OptionState.dim;
    }

    Widget o(int k) => OptionTile(text: q.options[k].show(env.lang), numeric: true, big: true, state: st(k), onTap: _picked == null ? () => _answer(k) : null);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: const BoxDecoration(
        color: AC.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AC.orange, width: 2.5)),
        boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 20)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.flag_rounded, color: AC.orange, size: 18),
              const SizedBox(width: 6),
              Text(
                s.t('dash.ask'),
                style: small.copyWith(color: AC.orange, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              q.question(env.lang),
              style: numStyle(38).copyWith(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta']),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: o(0)),
              const SizedBox(width: 10),
              Expanded(child: o(1)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: o(2)),
              const SizedBox(width: 10),
              Expanded(child: o(3)),
            ],
          ),
          if (_picked != null && _picked != q.answerIndex)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${s.f('q.correctWas', {'a': q.answer.show(env.lang)})} · ${q.hint(env.lang)}',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: small.copyWith(color: AC.redText, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

/// Parallax night-study landscape: stars, moon, hills, book-stack towers, a lime track and
/// "?" hurdles. Only simple shapes, so it stays smooth on budget phones.
class DashPainter extends CustomPainter {
  DashPainter(this.w, {this.groundFrac = 0.74}) : super(repaint: w);
  final DashWorld w;
  final double groundFrac;
  static const ppm = 52.0; // pixels per metre

  static final _starPts = () {
    final r = math.Random(4);
    return [for (var i = 0; i < 40; i++) (r.nextDouble(), r.nextDouble() * 0.55, r.nextDouble())];
  }();
  static final _books = () {
    final r = math.Random(8);
    return [for (var i = 0; i < 14; i++) (r.nextDouble() * 70 + 40, r.nextInt(4) + 3, r.nextInt(5))];
  }();
  static const _bookColors = [Color(0xFF243B6B), Color(0xFF3A2F6B), Color(0xFF1F4D57), Color(0xFF4A3358), Color(0xFF2E3F57)];

  @override
  void paint(Canvas canvas, Size size) {
    final W = size.width, H = size.height;
    final gy = H * groundFrac;
    final sky = Rect.fromLTWH(0, 0, W, gy);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0D1330), Color(0xFF2A1F4A), Color(0xFF3B2A4F)],
        ).createShader(sky),
    );
    for (final (x, y, b) in _starPts) {
      final tw = 0.6 + 0.4 * math.sin(w.time * 0.8 + b * 6); // slow, gentle twinkle (< 0.2 Hz)
      canvas.drawCircle(Offset(x * W, y * gy), 1 + b, Paint()..color = Colors.white.withValues(alpha: 0.35 * tw + 0.1));
    }
    final moon = Offset(W * 0.62, gy * 0.3);
    canvas.drawCircle(moon, 34, Paint()..color = const Color(0x22FFF1C4));
    canvas.drawCircle(moon, 20, Paint()..color = const Color(0xFFFFF1C4));
    canvas.drawCircle(moon + const Offset(7, -5), 17, Paint()..color = const Color(0xFF221B42));

    // far hills
    final off1 = (w.dist * ppm * 0.08) % W;
    final hills = Path()..moveTo(0, gy);
    for (var x = 0.0; x <= W + 6; x += 6) {
      final u = x + off1;
      hills.lineTo(x, gy - 40 - 22 * math.sin(u / 70) - 12 * math.sin(u / 23));
    }
    hills
      ..lineTo(W, gy)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF1E2A44));

    // mid layer: book-stack towers
    final off2 = w.dist * ppm * 0.3;
    const spacing = 86.0;
    final first = (off2 / spacing).floor();
    for (var k = first; k < first + (W / spacing).ceil() + 2; k++) {
      final (bw, n, ci) = _books[k % _books.length];
      final x = k * spacing - off2;
      var y = gy;
      for (var j = 0; j < n; j++) {
        final hh = 12.0 + (j * 7 + k) % 6;
        final ww = bw - (j * 9 % 20);
        final r = Rect.fromLTWH(x + (bw - ww) / 2, y - hh, ww, hh);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = _bookColors[(ci + j) % _bookColors.length]);
        canvas.drawLine(
          Offset(r.left + 5, r.top + 3),
          Offset(r.left + 5, r.bottom - 3),
          Paint()
            ..color = const Color(0x33FFFFFF)
            ..strokeWidth = 2,
        );
        y -= hh;
      }
    }

    // ground + track
    final ground = Rect.fromLTWH(0, gy, W, H - gy);
    canvas.drawRect(ground, Paint()..color = const Color(0xFF141A12));
    canvas.drawRect(Rect.fromLTWH(0, gy, W, 6), Paint()..color = AC.lime);
    final off3 = (w.dist * ppm) % 60;
    final stripe = Paint()..color = const Color(0x55C9F24D);
    for (var x = -off3; x < W; x += 60) {
      canvas.drawRect(Rect.fromLTWH(x, gy + 22, 30, 4), stripe);
    }

    // hurdles (player stands at 0.16W + ~0.4 * size)
    final px = W * 0.16 + 60;
    void hurdle(double at, {bool down = false}) {
      final x = px + (at - w.dist) * ppm;
      if (x < -60 || x > W + 60) return;
      final c = Paint()..color = AC.text;
      final post = Paint()..color = AC.orange;
      if (down) {
        canvas.save();
        canvas.translate(x, gy);
        canvas.rotate(1.2);
        canvas.drawRect(const Rect.fromLTWH(-3, -40, 6, 40), post);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -44, 40, 8), const Radius.circular(3)), c);
        canvas.restore();
        return;
      }
      canvas.drawRect(Rect.fromLTWH(x - 18, gy - 42, 6, 42), post);
      canvas.drawRect(Rect.fromLTWH(x + 14, gy - 42, 6, 42), post);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 22, gy - 48, 46, 10), const Radius.circular(3)), c);
      // "?" sign
      final sign = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x + 1, gy - 70), width: 26, height: 26), const Radius.circular(7));
      canvas.drawRRect(sign, Paint()..color = AC.lime);
      final tp = TextPainter(
        text: const TextSpan(
          text: '?',
          style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 18, fontWeight: FontWeight.w800, color: AC.bg),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 1 - tp.width / 2, gy - 70 - tp.height / 2));
    }

    if (w.knocked != null) hurdle(w.knocked!, down: true);
    hurdle(w.nextHurdle);

    // dust puffs behind the runner
    if (!w.asking && w.jumpT < 0) {
      for (var i = 0; i < 3; i++) {
        final ph = (w.time * 3 + i / 3) % 1;
        canvas.drawCircle(Offset(W * 0.16 + 30 - ph * 40, gy - 4 - ph * 6), 4 + ph * 5, Paint()..color = Colors.white.withValues(alpha: 0.18 * (1 - ph)));
      }
    }
    // speed lines at high speed
    if (w.speed > 8 && !w.asking) {
      final a = ((w.speed - 8) / 4).clamp(0.0, 1.0) * 0.35;
      final p = Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..strokeWidth = 2;
      for (var i = 0; i < 4; i++) {
        final y = gy - 30 - i * 26.0;
        final x = (W - ((w.dist * ppm * 1.5 + i * 140) % (W + 80)));
        canvas.drawLine(Offset(x, y), Offset(x + 40, y), p);
      }
    }
  }

  @override
  bool shouldRepaint(DashPainter old) => true;
}

/// The 3D runner: run / wait / jump / stumble frames picked from the world state.
class _RunnerPainter extends CustomPainter {
  _RunnerPainter(this.w, this.image, {required this.groundY, required this.x, required this.height}) : super(repaint: w);
  final DashWorld w;
  final ui.Image image;
  final double groundY, x, height;

  static const double _bodyMetres = 1.85;

  @override
  void paint(Canvas canvas, Size size) {
    final metre = height / _bodyMetres;
    // One cycle per stride of road, so the planted shoe moves with the ground instead of sliding.
    final run = w.runPhase + (w.dist - w.runFrom) * DashPainter.ppm / (Sprites.runner.stride * metre);
    final (anim, t) = switch (w) {
      DashWorld(asking: true) => ('idle', w.time * 1.4),
      DashWorld(jumpT: >= 0) => ('jump', w.jumpT),
      DashWorld(stumbleT: >= 0) => ('stumble', w.stumbleT),
      _ => ('run', run),
    };
    final lift = w.jumpHeight * height * 0.52;
    paintSprite(
      canvas,
      image,
      Sprites.runner,
      anim,
      t,
      foot: Offset(x, groundY + 6 - lift),
      groundY: groundY + 5,
      metre: metre,
      shadow: 1 - w.jumpHeight * 0.6,
    );
  }

  @override
  bool shouldRepaint(_RunnerPainter old) => old.image != image || old.groundY != groundY || old.height != height || old.x != x;
}
