import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show WarriorAvatar;

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../math/skill.dart';
import '../ui/common.dart';
import '../ui/env.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';
import 'fun_frame.dart';
import 'monster_painter.dart';

enum _Phase { intro, asking, beam, attack, defeat, over }

const _symbols = {MonsterKind.alas: 'zz', MonsterKind.neend: 'Z', MonsterKind.mobile: '!', MonsterKind.dar: '?'};

/// योद्धा बनाम राक्षस / Warrior vs Monsters — turn-based cartoon battle against study enemies.
class MonsterBattleScreen extends StatefulWidget {
  const MonsterBattleScreen({super.key, required this.env, this.debugStage, this.debugPhase, this.debugQuestion, this.debugPicked});
  final ArcadeEnv env;
  final int? debugStage;
  final String? debugPhase;
  final ArcadeQuestion? debugQuestion;
  final int? debugPicked;
  @override
  State<MonsterBattleScreen> createState() => _MonsterBattleScreenState();
}

class _MonsterBattleScreenState extends State<MonsterBattleScreen> with TickerProviderStateMixin {
  ArcadeEnv get env => widget.env;
  final _shell = GlobalKey<GameShellState>();
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final AnimationController _fx = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  late final AnimationController _timer = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  late final MathQuestionPicker _picker = MathQuestionPicker(skill: MathSkill.fromProgress(env.progress), rnd: env.rnd);

  int _stage = 0;
  int _fight = 0; // 0 monster, 1 boss
  int _hp = 3;
  int _energy = 100;
  _Phase _phase = _Phase.intro;
  ArcadeQuestion? _q;
  int? _picked;
  bool _paused = false;
  bool _win = false;
  final List<ArcadeQuestion> _queue = [];
  bool _fetching = false;
  bool _sourceDry = false;
  Timer? _t;
  int _defeated = 0;
  double _dizzy = 0;
  double _poof = 0;

  MonsterKind get _kind => MonsterKind.values[_stage];
  bool get _boss => _fight == 1;
  int get _maxHp => _boss ? 5 : 3;
  int get _attack => _boss ? 25 : 20;
  double get _limit => _boss ? 12 : 15;

  @override
  void initState() {
    super.initState();
    if (!(env.reduceMotion)) _idle.repeat();
    _timer.addStatusListener((st) {
      if (st == AnimationStatus.completed && _phase == _Phase.asking && _picked == null) _answer(-1);
    });
    env.beginPlay();
    if (widget.debugStage != null) {
      _stage = widget.debugStage! ~/ 2;
      _fight = widget.debugStage! % 2;
    }
    _hp = _maxHp;
    if (widget.debugQuestion != null) {
      _q = widget.debugQuestion;
      _phase = _Phase.asking;
      _picked = widget.debugPicked;
      _energy = 70;
      _hp = _maxHp - 1;
      if (widget.debugPhase == 'beam') {
        _phase = _Phase.beam;
        _fx.value = 0.55;
      }
      _timer.duration = Duration(milliseconds: (_limit * 1000).round());
      _timer.value = 0.35;
      return;
    }
    // Wait for the first-open how-to card before the first monster appears.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_shell.currentState?.howToVisible ?? false) {
        _waitingStart = true;
      } else {
        _fill().then((_) => _intro());
      }
    });
  }

  bool _waitingStart = false;

  @override
  void dispose() {
    _t?.cancel();
    _idle.dispose();
    _fx.dispose();
    _timer.dispose();
    super.dispose();
  }

  Future<void> _fill() async {
    if (_fetching) return;
    final src = env.questionSource;
    if (src != null && !_sourceDry) {
      _fetching = true;
      try {
        final got = await src.fetch(count: 10, lang: env.lang);
        final ok = got.where((q) => q.isValid).toList();
        if (ok.isEmpty) _sourceDry = true;
        _queue.addAll(ok);
      } catch (_) {
        _sourceDry = true;
      }
      _fetching = false;
    }
  }

  ArcadeQuestion _nextQuestion() {
    if (_queue.length < 3) _fill();
    if (_queue.isNotEmpty) return _queue.removeAt(0);
    return _picker.next(2 + _stage * 2 + _fight).toQuestion(env.lang);
  }

  void _intro() {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.intro;
      _dizzy = 0;
      _poof = 0;
    });
    _t = Timer(const Duration(milliseconds: 1400), _ask);
  }

  void _ask() {
    if (!mounted) return;
    if (env.funTimeOver) {
      env.timeUp = true;
      _end(false);
      return;
    }
    setState(() {
      _q = _nextQuestion();
      _picked = null;
      _phase = _Phase.asking;
    });
    _timer.duration = Duration(milliseconds: (_limit * 1000).round());
    if (!_paused) _timer.forward(from: 0);
  }

  void _answer(int k) {
    if (_phase != _Phase.asking || _picked != null) return;
    _timer.stop();
    final ok = k == _q!.answerIndex;
    setState(() => _picked = k);
    if (ok) {
      env.correct++;
      env.score += 100 + ((1 - _timer.value) * _limit).round() * 5;
      env.good();
      _t = Timer(const Duration(milliseconds: 450), _beam);
    } else {
      env.wrong++;
      env.bad();
      _t = Timer(const Duration(milliseconds: 1500), _monsterHits);
    }
  }

  Future<void> _beam() async {
    if (!mounted) return;
    env.sfx(Sfx.beam);
    setState(() {
      _phase = _Phase.beam;
      _energy = math.min(100, _energy + 10);
    });
    await _fx.forward(from: 0);
    if (!mounted) return;
    setState(() => _hp--);
    if (_hp <= 0) {
      await _defeat();
    } else {
      _ask();
    }
  }

  Future<void> _defeat() async {
    setState(() => _phase = _Phase.defeat);
    for (var i = 0; i <= 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (!mounted) return;
      setState(() => _dizzy = i / 10);
    }
    env.sfx(Sfx.poof);
    for (var i = 0; i <= 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      setState(() => _poof = i / 10);
    }
    env.score += _boss ? 600 : 300;
    _defeated++;
    if (_fight == 0) {
      _fight = 1;
    } else if (_stage < 3) {
      _stage++;
      _fight = 0;
    } else {
      _end(true);
      return;
    }
    _hp = _maxHp;
    if (env.funTimeOver) {
      env.timeUp = true;
      _end(false);
      return;
    }
    _intro();
  }

  Future<void> _monsterHits() async {
    if (!mounted) return;
    env.sfx(Sfx.monsterHit);
    setState(() => _phase = _Phase.attack);
    await _fx.forward(from: 0);
    if (!mounted) return;
    setState(() => _energy = math.max(0, _energy - _attack));
    if (_energy <= 0) {
      _end(false);
    } else {
      _ask();
    }
  }

  void _end(bool win) {
    _timer.stop();
    env.detail
      ..['defeated'] = _defeated
      ..['stageReached'] = _stage + 1
      ..['won'] = win
      ..['completed'] = true;
    if (win) env.sfx(Sfx.win);
    env.report();
    setState(() {
      _win = win;
      _phase = _Phase.over;
    });
  }

  Future<void> _again() async {
    final ok = await env.charge(ArcadePlayMode.play);
    if (!ok || !mounted) return;
    env.beginPlay();
    setState(() {
      _stage = 0;
      _fight = 0;
      _hp = 3;
      _energy = 100;
      _defeated = 0;
      _q = null;
    });
    _intro();
  }

  void _pause() {
    if (_phase == _Phase.over) return;
    setState(() => _paused = true);
    _timer.stop();
    env.clock.pause();
  }

  void _resume() {
    setState(() => _paused = false);
    env.clock.start();
    if (_phase == _Phase.asking && _picked == null) _timer.forward();
  }

  String _monsterName() => env.s.t('${_boss ? 'boss' : 'mon'}.${_kind.name}');

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return GameShell(
      key: _shell,
      env: env,
      onPause: _pause,
      onResume: () {
        if (_waitingStart) {
          _waitingStart = false;
          _fill().then((_) => _intro());
        }
        // otherwise stay paused until the student taps "resume"
      },
      child: Scaffold(
        backgroundColor: AC.page,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _hud(),
                  Expanded(flex: 11, child: _arena()),
                  _questionCard(),
                ],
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
              if (_phase == _Phase.over)
                Positioned.fill(
                  child: FunResultOverlay(
                    env: env,
                    win: _win,
                    headline: _win ? s.t('battle.win') : s.t('battle.tired'),
                    extra: [(s.t('battle.beaten'), '$_defeated/8')],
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
          RoundIcon(icon: Icons.arrow_back_rounded, label: 'back', bg: Colors.transparent, onTap: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('g.monster_battle'), maxLines: 1, overflow: TextOverflow.ellipsis, style: h3.pg),
                Text(s.f('battle.stage', {'n': _stage + 1}), style: tiny.copyWith(color: AC.purple).pg),
              ],
            ),
          ),
          Text('${env.score}', style: numStyle(20, color: AC.lime).pg),
          SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off')),
          RoundIcon(icon: Icons.pause_rounded, label: s.t('paused'), bg: Colors.transparent, onTap: _pause),
        ],
      ),
    );
  }

  Widget _arena() {
    final s = env.s;
    return LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final mSize = math.min(w * 0.5, h * 0.62) * (_boss ? 1.15 : 1);
        final wSize = math.min(w * 0.42, h * 0.72);
        final monsterCenter = Offset(w * 0.72, h * 0.42);
        final orb = Offset(w * 0.30, h * 0.40);
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _ArenaPainter(stage: _stage)),
            ),
            // warrior
            Positioned(
              left: w * 0.04,
              bottom: 0,
              width: wSize,
              height: wSize,
              child: AnimatedBuilder(
                animation: _fx,
                builder: (_, child) {
                  final hitShake = _phase == _Phase.attack && _fx.value > 0.75 ? math.sin(_fx.value * math.pi * 10) * 5 : 0.0;
                  return Transform.translate(offset: Offset(hitShake, 0), child: child);
                },
                child: RepaintBoundary(
                  child: WarriorAvatar(level: env.warriorLevel, equipped: env.equipped, size: wSize, animate: !env.reduceMotion, lang: env.lang),
                ),
              ),
            ),
            // monster
            Positioned(
              left: monsterCenter.dx - mSize / 2,
              top: monsterCenter.dy - mSize / 2,
              width: mSize,
              height: mSize,
              child: AnimatedBuilder(
                animation: Listenable.merge([_idle, _fx]),
                builder: (_, _) => CustomPaint(
                  painter: MonsterPainter(
                    kind: _kind,
                    boss: _boss,
                    t: _idle.value,
                    hit: _phase == _Phase.beam && _fx.value > 0.55 ? (1 - (_fx.value - 0.55) / 0.45) : 0,
                    dizzy: _dizzy,
                    poof: _poof,
                    lunge: _phase == _Phase.attack ? math.sin(_fx.value * math.pi) : 0,
                  ),
                ),
              ),
            ),
            // beam / projectile
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _fx,
                  builder: (_, _) => CustomPaint(
                    painter: _FxPainter(
                      phase: _phase,
                      t: _fx.value,
                      from: orb,
                      to: monsterCenter,
                      warrior: Offset(w * 0.22, h * 0.6),
                      symbol: _symbols[_kind]!,
                      color: kMonsterLooks[_kind]!.body,
                    ),
                  ),
                ),
              ),
            ),
            // knowledge orb (always held, glows during the beam)
            Positioned(left: orb.dx - 16, top: orb.dy - 16, width: 32, height: 32, child: const _BookOrb()),
            if (_phase == _Phase.beam)
              Positioned(
                left: w * 0.30,
                top: h * 0.12,
                child: Text(
                  s.t('battle.beam'),
                  style: h2.copyWith(
                    color: AC.lime,
                    shadows: const [OpTextGlow(color: Duo(0xFF3B5200, 0xFFF3FBE0, 0xFFE6EEFA), blurRadius: 10)],
                  ).pg,
                ),
              ),
            // monster name + HP
            Positioned(
              right: 8,
              top: 6,
              child: Container(
                constraints: BoxConstraints(maxWidth: w * 0.62),
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: kMonsterLooks[_kind]!.body.withValues(alpha: 0.7))), color: const Duo(0xCC0B0E14, 0xFFFFFDF6, 0xCCFFFFFF)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _monsterName(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _maxHp; i++)
                          Container(
                            width: 14,
                            height: 8,
                            margin: const EdgeInsets.only(left: 3),
                            decoration: BoxDecoration(color: i < _hp ? Plain.on ? Plain.blue : kMonsterLooks[_kind]!.accent : AC.line, borderRadius: opRadius(3)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // taunt bubble
            if (_phase == _Phase.intro || _phase == _Phase.attack)
              Positioned(
                right: 12,
                top: monsterCenter.dy + mSize * 0.42,
                child: Container(
                  constraints: BoxConstraints(maxWidth: w * 0.55),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: ShapeDecoration(shape: ChamferShape(cut: 10), color: AC.text),
                  child: Text(
                    _phase == _Phase.attack ? s.f('battle.hit', {'n': _attack}) : s.t('taunt.${_kind.name}'),
                    style: small.copyWith(color: AC.bg, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            // energy bar
            Positioned(
              left: 8,
              top: 8,
              width: w * 0.36,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bolt_rounded, color: AC.lime.pg, size: 16),
                      Text(
                        '${s.t('battle.energy')} $_energy',
                        style: tiny.copyWith(color: AC.text, fontWeight: FontWeight.w800).pg,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Meter(value: _energy / 100, color: _energy > 40 ? AC.lime : AC.orange, height: 10, bg: const Duo(0xFF263040, 0xFFF4EBD3, 0xFFF3F6FA)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _questionCard() {
    final s = env.s;
    final q = _q;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        color: AC.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
        border: Border(top: BorderSide(color: AC.purple, width: 2)),
      ),
      child: q == null
          ? const SizedBox(height: 150)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedBuilder(
                  animation: _timer,
                  builder: (_, _) => Meter(value: 1 - _timer.value, color: _timer.value < 0.65 ? AC.purple : AC.orange, height: 7),
                ),
                const SizedBox(height: 8),
                if (env.questionSource != null && !_sourceDry && q.id?.startsWith('gym:') != true)
                  Text(
                    s.t('battle.source'),
                    textAlign: TextAlign.center,
                    style: tiny.copyWith(color: AC.purple),
                  ),
                Text(
                  q.text,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: q.text.length > 40 ? h3 : numStyle(26).copyWith(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk']),
                ),
                const SizedBox(height: 8),
                _options(q),
                if (_picked != null && _picked != q.answerIndex)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${_picked == -1 ? '${s.t('q.timeout')} · ' : ''}${s.f('q.correctWas', {'a': q.answer})}${q.explanation != null ? ' · ${q.explanation}' : ''}',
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

  Widget _options(ArcadeQuestion q) {
    OptionState st(int k) {
      if (_picked == null) return OptionState.idle;
      if (k == q.answerIndex) return OptionState.correct;
      if (k == _picked) return OptionState.wrong;
      return OptionState.dim;
    }

    final short = q.options.every((o) => o.length <= 12) && q.options.length == 4;
    Widget o(int k) =>
        OptionTile(text: q.options[k], state: st(k), numeric: short, onTap: _phase == _Phase.asking && _picked == null ? () => _answer(k) : null);
    if (short) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: o(0)),
              const SizedBox(width: 8),
              Expanded(child: o(1)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: o(2)),
              const SizedBox(width: 8),
              Expanded(child: o(3)),
            ],
          ),
        ],
      );
    }
    return Column(
      children: [for (var k = 0; k < q.options.length; k++) Padding(padding: const EdgeInsets.only(bottom: 6), child: o(k))],
    );
  }
}

class _BookOrb extends StatelessWidget {
  const _BookOrb();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle, // oval-ok: खेल का गोला (orb), बटन नहीं
      color: AC.lime.withValues(alpha: 0.25),
      boxShadow: const [OpGlow(color: Duo(0x88C9F24D, 0x88C9F24D, 0x881457B8), blurRadius: 14, spreadRadius: 2)],
      border: Border.all(color: AC.lime, width: 2),
    ),
    child: const Icon(Icons.menu_book_rounded, color: AC.lime, size: 18),
  );
}

class _ArenaPainter extends CustomPainter {
  _ArenaPainter({required this.stage});
  final int stage;
  static const _skies = [
    [Duo(0xFF1C2A2A, 0xFF1C2A2A, 0xFFE6EEFA), Duo(0xFF101818, 0xFF101818, 0xFFE6EEFA)],
    [Duo(0xFF16204A, 0xFF16204A, 0xFFF3F6FA), Duo(0xFF0B1028, 0xFF0B1028, 0xFFFFFFFF)],
    [Duo(0xFF0E2A33, 0xFF0E2A33, 0xFFE6EEFA), Duo(0xFF081418, 0xFF081418, 0xFFE6EEFA)],
    [Duo(0xFF2A1A3C, 0xFF2A1A3C, 0xFFE6EEFA), Duo(0xFF120B1C, 0xFF120B1C, 0xFFE6EEFA)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..shader = OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _skies[stage]).createShader(r));
    final rnd = math.Random(stage + 11);
    switch (stage) {
      case 1: // night: moon + stars
        canvas.drawCircle(Offset(size.width * 0.5, size.height * 0.18), 18, Paint()..color = const Duo(0xFFFFF1B8, 0xFFFFF1B8, 0xFF1457B8));
        canvas.drawCircle(Offset(size.width * 0.5 + 8, size.height * 0.18 - 5), 16, Paint()..color = _skies[1][0]);
        for (var i = 0; i < 30; i++) {
          canvas.drawCircle(
            Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.6),
            rnd.nextDouble() * 1.4 + 0.4,
            Paint()..color = const Duo(0x99FFFFFF, 0x99FFFFFF, 0x9917212F),
          );
        }
      case 2: // screen-glow grid
        final p = Paint()
          ..color = const Duo(0x225EEAD4, 0x225EEAD4, 0x221457B8)
          ..strokeWidth = 1;
        for (var x = 0.0; x < size.width; x += 24) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
        }
        for (var y = 0.0; y < size.height; y += 24) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
      case 3: // storm clouds
        for (var i = 0; i < 5; i++) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(size.width * (0.1 + i * 0.22), size.height * 0.1), width: 110, height: 40),
            Paint()..color = const Duo(0x33B394FF, 0x33B394FF, 0x3356657A),
          );
        }
      default: // sleepy room: window + clock
        // window with a sunny sky the lazy monster ignores
        final win = Rect.fromLTWH(size.width * 0.06, size.height * 0.30, 54, 40);
        canvas.drawRRect(RRect.fromRectAndRadius(win, const Radius.circular(6)), Paint()..color = const Duo(0x33F5D06B, 0x33F5D06B, 0x331457B8));
        canvas.drawLine(
          win.topCenter,
          win.bottomCenter,
          Paint()
            ..color = const Duo(0x55101818, 0x55101818, 0x55E6EEFA)
            ..strokeWidth = 3,
        );
    }
    // floor
    final floor = Rect.fromLTWH(0, size.height * 0.8, size.width, size.height * 0.2);
    canvas.drawRect(floor, Paint()..color = const Color(0x33000000));
    canvas.drawLine(
      Offset(0, size.height * 0.8),
      Offset(size.width, size.height * 0.8),
      Paint()
        ..color = const Duo(0x22FFFFFF, 0x22FFFFFF, 0x2217212F)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ArenaPainter old) => old.stage != stage;
}

class _FxPainter extends CustomPainter {
  _FxPainter({required this.phase, required this.t, required this.from, required this.to, required this.warrior, required this.symbol, required this.color});
  final _Phase phase;
  final double t;
  final Offset from;
  final Offset to;
  final Offset warrior;
  final String symbol;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (phase == _Phase.beam) {
      final grow = (t / 0.55).clamp(0.0, 1.0);
      final fade = t < 0.75 ? 1.0 : (1 - (t - 0.75) / 0.25);
      final end = Offset.lerp(from, to, grow)!;
      for (final (w, a) in const [(18.0, 0.18), (10.0, 0.35), (4.0, 1.0)]) {
        canvas.drawLine(
          from,
          end,
          Paint()
            ..color = (a == 1.0 ? G.hi : AC.lime).withValues(alpha: a * fade)
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round,
        );
      }
      final rnd = math.Random(5);
      for (var i = 0; i < 10; i++) {
        final k = rnd.nextDouble() * grow;
        final p = Offset.lerp(from, to, k)! + Offset(0, (rnd.nextDouble() - 0.5) * 18);
        canvas.drawCircle(p, 2 + rnd.nextDouble() * 2, Paint()..color = AC.yellow.withValues(alpha: fade));
      }
      if (grow >= 1) canvas.drawCircle(to, 26 * fade, Paint()..color = AC.lime.withValues(alpha: 0.25 * fade));
    } else if (phase == _Phase.attack) {
      final p = Offset.lerp(to, warrior, Curves.easeIn.transform(t))! + Offset(0, -math.sin(t * math.pi) * 30);
      if (t < 0.95) {
        canvas.drawCircle(p, 16, Paint()..color = color.withValues(alpha: 0.85));
        canvas.drawCircle(
          p,
          16,
          Paint()
            ..color = const Duo(0xFF141821, 0xFFFFFDF6, 0xFFFFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: symbol,
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w800, color: Duo(0xFF141821, 0xFFFFFDF6, 0xFFFFFFFF)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
      } else {
        // soft "bonk" puff on the warrior — no injury, just a cartoon puff
        canvas.drawCircle(warrior, 22, Paint()..color = G.hi.withValues(alpha: 0.25));
      }
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => old.t != t || old.phase != phase;
}
