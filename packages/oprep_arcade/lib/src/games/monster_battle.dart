import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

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
import '../ui/sprite_actor.dart';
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

  final SpriteStore _sprites = SpriteStore();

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
    _sprites.addListener(_spriteReady);
    _sprites.load(const [Sprites.warrior, Sprites.fearMonster]);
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

  void _spriteReady() {
    if (mounted) setState(() {});
  }

  /// 3D figures are used for the monsters already modelled; the rest keep the 2D art.
  bool get _is3d => _kind == MonsterKind.dar && _sprites[Sprites.warrior] != null && _sprites[Sprites.fearMonster] != null;

  @override
  void dispose() {
    _t?.cancel();
    _sprites
      ..removeListener(_spriteReady)
      ..dispose();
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
    _fx.duration = Duration(milliseconds: _is3d ? 1000 : 750);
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
    _fx.duration = Duration(milliseconds: _is3d ? 1050 : 750);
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
        backgroundColor: AC.bg,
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
                Text(s.t('g.monster_battle'), maxLines: 1, overflow: TextOverflow.ellipsis, style: h3),
                Text(s.f('battle.stage', {'n': _stage + 1}), style: tiny.copyWith(color: AC.purple)),
              ],
            ),
          ),
          Text('${env.score}', style: numStyle(20, color: AC.lime)),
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
            if (_is3d)
              Positioned.fill(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_idle, _fx]),
                    builder: (_, _) => CustomPaint(
                      painter: _Battle3dPainter(
                        warrior: _sprites[Sprites.warrior]!,
                        monster: _sprites[Sprites.fearMonster]!,
                        phase: _phase,
                        idle: _idle.value,
                        t: _fx.value,
                        dizzy: _dizzy,
                        poof: _poof,
                        boss: _boss,
                        won: _win,
                      ),
                    ),
                  ),
                ),
              ),
            // warrior
            if (!_is3d) Positioned(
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
            if (!_is3d) Positioned(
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
            if (!_is3d) Positioned.fill(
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
            if (!_is3d) Positioned(left: orb.dx - 16, top: orb.dy - 16, width: 32, height: 32, child: const _BookOrb()),
            if (_phase == _Phase.beam)
              Positioned(
                left: w * 0.30,
                top: h * 0.12,
                child: Text(
                  s.t('battle.beam'),
                  style: h2.copyWith(
                    color: AC.lime,
                    shadows: const [Shadow(color: Color(0xFF3B5200), blurRadius: 10)],
                  ),
                ),
              ),
            // monster name + HP
            Positioned(
              right: 8,
              top: 6,
              child: Container(
                constraints: BoxConstraints(maxWidth: w * 0.62),
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: kMonsterLooks[_kind]!.body.withValues(alpha: 0.7))), color: const Color(0xCC0B0E14)),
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
                            decoration: BoxDecoration(color: i < _hp ? kMonsterLooks[_kind]!.accent : AC.line, borderRadius: BorderRadius.circular(3)),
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
                top: _is3d ? 58 : monsterCenter.dy + mSize * 0.42,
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
                      const Icon(Icons.bolt_rounded, color: AC.lime, size: 16),
                      Text(
                        '${s.t('battle.energy')} $_energy',
                        style: tiny.copyWith(color: AC.text, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Meter(value: _energy / 100, color: _energy > 40 ? AC.lime : AC.orange, height: 10, bg: const Color(0xFF263040)),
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
          ? const SizedBox(height: 150, width: double.infinity)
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
      boxShadow: const [BoxShadow(color: Color(0x88C9F24D), blurRadius: 14, spreadRadius: 2)],
      border: Border.all(color: AC.lime, width: 2),
    ),
    child: const Icon(Icons.menu_book_rounded, color: AC.lime, size: 18),
  );
}

class _ArenaPainter extends CustomPainter {
  _ArenaPainter({required this.stage});
  final int stage;
  static const _skies = [
    [Color(0xFF1C2A2A), Color(0xFF101818)],
    [Color(0xFF16204A), Color(0xFF0B1028)],
    [Color(0xFF0E2A33), Color(0xFF081418)],
    [Color(0xFF2A1A3C), Color(0xFF120B1C)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _skies[stage]).createShader(r));
    final rnd = math.Random(stage + 11);
    switch (stage) {
      case 1: // night: moon + stars
        canvas.drawCircle(Offset(size.width * 0.5, size.height * 0.18), 18, Paint()..color = const Color(0xFFFFF1B8));
        canvas.drawCircle(Offset(size.width * 0.5 + 8, size.height * 0.18 - 5), 16, Paint()..color = _skies[1][0]);
        for (var i = 0; i < 30; i++) {
          canvas.drawCircle(
            Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.6),
            rnd.nextDouble() * 1.4 + 0.4,
            Paint()..color = const Color(0x99FFFFFF),
          );
        }
      case 2: // screen-glow grid
        final p = Paint()
          ..color = const Color(0x225EEAD4)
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
            Paint()..color = const Color(0x33B394FF),
          );
        }
      default: // sleepy room: window + clock
        // window with a sunny sky the lazy monster ignores
        final win = Rect.fromLTWH(size.width * 0.06, size.height * 0.30, 54, 40);
        canvas.drawRRect(RRect.fromRectAndRadius(win, const Radius.circular(6)), Paint()..color = const Color(0x33F5D06B));
        canvas.drawLine(
          win.topCenter,
          win.bottomCenter,
          Paint()
            ..color = const Color(0x55101818)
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
        ..color = const Color(0x22FFFFFF)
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
            ..color = (a == 1.0 ? Colors.white : AC.lime).withValues(alpha: a * fade)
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
            ..color = const Color(0xFF141821)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: symbol,
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF141821)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
      } else {
        // soft "bonk" puff on the warrior — no injury, just a cartoon puff
        canvas.drawCircle(warrior, 22, Paint()..color = Colors.white.withValues(alpha: 0.25));
      }
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => old.t != t || old.phase != phase;
}

/// Both 3D fighters on one floor: dash-in, slash, flinch, claw swipe, collapse and poof.
class _Battle3dPainter extends CustomPainter {
  _Battle3dPainter({
    required this.warrior,
    required this.monster,
    required this.phase,
    required this.idle,
    required this.t,
    required this.dizzy,
    required this.poof,
    required this.boss,
    required this.won,
  });
  final ui.Image warrior, monster;
  final _Phase phase;
  final double idle, t, dizzy, poof;
  final bool boss, won;

  /// Dash in, hold for the blow, step back.
  static double _dash(double t) => t < 0.34 ? Curves.easeInOutCubic.transform(t / 0.34) : (t < 0.62 ? 1 : 1 - Curves.easeInOut.transform((t - 0.62) / 0.38));

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final m = math.min(h * 0.29, w * 0.30); // one metre
    final ground = h * 0.90;
    final beam = phase == _Phase.beam, attack = phase == _Phase.attack, defeat = phase == _Phase.defeat;
    const blow = 0.50;
    final hitNow = (beam || attack) && t > blow && t < blow + 0.16;
    final shake = hitNow ? math.sin((t - blow) * 90) * 4 * (1 - (t - blow) / 0.16) : 0.0;
    canvas.save();
    canvas.translate(shake, 0);

    final mm = m * (boss ? 1.16 : 1.0);
    var wx = w * 0.235, mx = w * 0.72;
    if (beam) {
      wx += _dash(t) * w * 0.20;
      if (t > blow) mx += math.sin((t - blow) / (1 - blow) * math.pi) * w * 0.05;
    }
    if (attack) {
      mx -= _dash(t) * w * 0.17;
      if (t > blow) wx -= math.sin((t - blow) / (1 - blow) * math.pi) * w * 0.05;
    }

    void drawMonster() {
      if (poof >= 1) return;
      final (a, k) = beam && t > blow
          ? ('hurt', (t - blow) / (1 - blow))
          : attack
          ? ('attack', t)
          : defeat
          ? ('defeat', dizzy)
          : ('idle', idle);
      paintSprite(canvas, monster, Sprites.fearMonster, a, k, foot: Offset(mx, ground), metre: mm, flip: true, opacity: 1 - poof, shadowWidth: 1.5);
    }

    void drawWarrior() {
      final (a, k) = beam
          ? ('attack', t)
          : attack && t > blow
          ? ('hurt', (t - blow) / (1 - blow))
          : defeat || (phase == _Phase.over && won)
          ? ('win', idle)
          : ('idle', idle);
      paintSprite(canvas, warrior, Sprites.warrior, a, k, foot: Offset(wx, ground + 8), metre: m, shadowWidth: 1.1);
    }

    if (attack) {
      drawWarrior();
      drawMonster();
    } else {
      drawMonster();
      drawWarrior();
    }

    if (beam && t > 0.40 && t < 0.80) _slash(canvas, Offset(mx - mm * 0.25, ground - mm * 0.95), mm, (t - 0.40) / 0.40);
    if (attack && t > 0.44 && t < 0.74) _claws(canvas, Offset(wx + m * 0.1, ground - m * 1.0), m, (t - 0.44) / 0.30);
    if (poof > 0) _sparkles(canvas, Offset(mx, ground - mm * 0.6), mm, poof);
    canvas.restore();
  }

  /// Golden crescent + sparks where the sword lands (a soft fade, never a strobe).
  void _slash(Canvas canvas, Offset c, double m, double k) {
    final fade = (1 - k).clamp(0.0, 1.0), sweep = Curves.easeOutCubic.transform((k * 2.2).clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(c.dx - m * 0.35, c.dy + m * 0.05);
    final r = m * 0.95;
    const start = -1.75;
    final end = start + 2.5 * sweep;
    final p = Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: r), start, end - start);
    p.arcTo(Rect.fromCenter(center: Offset(-m * 0.10, 0), width: r * 1.62, height: r * 1.72), end, start - end, false);
    p.close();
    canvas.drawPath(
      p,
      Paint()
        ..color = AC.yellow.withValues(alpha: 0.55 * fade)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.09),
    );
    canvas.drawPath(p, Paint()..color = const Color(0xFFFFF6C8).withValues(alpha: 0.9 * fade));
    canvas.restore();
    _sparks(canvas, c, m, k, AC.yellow);
  }

  void _claws(Canvas canvas, Offset c, double m, double k) {
    final fade = 1 - k, grow = Curves.easeOut.transform((k * 2.5).clamp(0.0, 1.0));
    for (var i = -1; i <= 1; i++) {
      final a = c + Offset(m * (0.42 + i * 0.16), -m * (0.38 - i * 0.05)), b = a + Offset(-m * 0.62, m * 0.72) * grow;
      final n = Offset(m * 0.035, m * 0.03);
      final mid = Offset.lerp(a, b, 0.5)!;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(mid.dx + n.dx + 6, mid.dy + n.dy, b.dx, b.dy)
        ..quadraticBezierTo(mid.dx - n.dx + 6, mid.dy - n.dy, a.dx, a.dy);
      canvas.drawPath(path, Paint()..color = const Color(0xFFD9A6FF).withValues(alpha: 0.9 * fade));
    }
    _sparks(canvas, c, m, k, const Color(0xFFD9A6FF));
  }

  void _sparks(Canvas canvas, Offset c, double m, double k, Color col) {
    final rnd = math.Random(3);
    for (var i = 0; i < 14; i++) {
      final a = rnd.nextDouble() * math.pi * 2, d = m * (0.15 + 0.75 * rnd.nextDouble() * Curves.easeOutCubic.transform(k));
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        c + dir * d,
        c + dir * (d + m * 0.10 * (1 - k)),
        Paint()
          ..color = col.withValues(alpha: 1 - k)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _sparkles(Canvas canvas, Offset c, double m, double k) {
    final rnd = math.Random(9);
    for (var i = 0; i < 26; i++) {
      final a = rnd.nextDouble() * math.pi * 2, d = m * 0.95 * math.sqrt(rnd.nextDouble()) * (0.5 + 0.7 * k);
      final o = c + Offset(math.cos(a) * d, math.sin(a) * d * 0.8 - m * 0.5 * k);
      final s = m * (0.02 + 0.05 * rnd.nextDouble()) * math.sin(k * math.pi);
      canvas.drawCircle(o, s, Paint()..color = (i.isEven ? AC.yellow : const Color(0xFFD9A6FF)).withValues(alpha: 0.9));
    }
  }

  @override
  bool shouldRepaint(_Battle3dPainter old) =>
      old.t != t || old.idle != idle || old.phase != phase || old.dizzy != dizzy || old.poof != poof || old.boss != boss || old.warrior != warrior || old.monster != monster;
}
