import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../audio/sfx_synth.dart';
import '../core/catalog.dart';
import '../kenken/kenken.dart';
import '../ui/common.dart';
import '../ui/confetti.dart';
import '../ui/env.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';
import 'fun_frame.dart';

const _gColor = AC.teal;

/// गणित-सुडोकू / Math Grid — KenKen-style puzzle with + and × cages (unique solution).
class MathGridScreen extends StatefulWidget {
  const MathGridScreen({super.key, required this.env, this.debugSize, this.debugFill = 0, this.debugNotes = false});
  final ArcadeEnv env;
  final int? debugSize;

  /// Goldens: number of solution cells pre-filled (plus one wrong entry for conflict colours).
  final int debugFill;
  final bool debugNotes;
  @override
  State<MathGridScreen> createState() => _MathGridScreenState();
}

class _MathGridScreenState extends State<MathGridScreen> {
  ArcadeEnv get env => widget.env;
  final _shell = GlobalKey<GameShellState>();
  int? _n;
  late KenKenPuzzle _p;
  late List<int> _v;
  late List<int> _notes;
  int _sel = 0;
  bool _notesMode = false;
  bool _solved = false;
  bool _paused = false;
  int _mistakes = 0;
  int _confetti = 0;
  int _startSec = 0;
  Timer? _tick;
  int? _graceFrom;

  @override
  void initState() {
    super.initState();
    if (widget.debugSize != null) {
      _start(widget.debugSize!, charge: false);
      final order = List.generate(_n! * _n!, (i) => i);
      for (final i in order.take(widget.debugFill)) {
        _v[i] = _p.solution[i];
      }
      if (widget.debugFill > 0) {
        final i = order[widget.debugFill];
        _v[i] = _p.solution[i] % _n! + 1; // one wrong entry → conflict highlight
        _sel = i;
        final j = order[widget.debugFill + 1];
        _notes[j] = (1 << 1) | (1 << 3);
        _notesMode = widget.debugNotes;
      }
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _start(int n, {bool charge = true}) async {
    if (charge && env.reported) {
      final ok = await env.charge(ArcadePlayMode.play);
      if (!ok || !mounted) return;
    }
    env.beginPlay();
    _p = KenKen.generate(n, env.rnd);
    setState(() {
      _n = n;
      _v = List.filled(n * n, 0);
      _notes = List.filled(n * n, 0);
      _sel = 0;
      _solved = false;
      _mistakes = 0;
      _startSec = env.clock.seconds;
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _solved) return;
      setState(() {});
      // Out of fun time: let the student finish this puzzle (up to 2 more minutes), then stop.
      if (env.funTimeOver) {
        _graceFrom ??= env.clock.seconds;
        if (env.clock.seconds - _graceFrom! >= 120) {
          env.timeUp = true;
          _finish(solved: false);
        }
      }
    });
  }

  int get _secs => env.clock.seconds - _startSec;

  void _input(int d) {
    if (_solved || _n == null) return;
    env.sfx(Sfx.tap);
    setState(() {
      if (_notesMode) {
        _notes[_sel] ^= 1 << d;
        return;
      }
      _v[_sel] = _v[_sel] == d ? 0 : d;
      _notes[_sel] = 0;
      if (_v[_sel] != 0 && _p.conflicts(_v).contains(_sel)) {
        _mistakes++;
        env.wrong++;
        env.bad();
      }
    });
    if (_p.isSolved(_v)) {
      if (_graceFrom != null) env.timeUp = true;
      _finish(solved: true);
    }
  }

  void _erase() => setState(() {
    _v[_sel] = 0;
    _notes[_sel] = 0;
  });

  void _finish({required bool solved}) {
    _tick?.cancel();
    final n = _n!;
    final base = n == 4 ? math.max(100, 600 - 3 * _secs) : math.max(300, 1500 - 2 * _secs);
    env.score = solved ? math.max(50, base - 10 * _mistakes) : 0;
    if (solved) {
      env.correct = 1;
      env.sfx(Sfx.clap);
      env.good();
      _confetti++;
    }
    env.detail
      ..['size'] = n
      ..['seconds'] = _secs
      ..['mistakes'] = _mistakes
      ..['solved'] = solved
      ..['completed'] = true;
    env.progress.recordBest('math_grid.$n', env.score);
    env.report();
    setState(() => _solved = true);
  }

  void _pause() {
    if (_solved || _n == null) return;
    env.clock.pause();
    setState(() => _paused = true);
  }

  void _resume() {
    env.clock.start();
    setState(() => _paused = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    return GameShell(
      key: _shell,
      env: env,
      onPause: _pause,
      child: Scaffold(
        backgroundColor: AC.page,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                    child: Row(
                      children: [
                        RoundIcon(icon: Icons.arrow_back_rounded, label: 'back', bg: Colors.transparent, onTap: () => Navigator.of(context).maybePop()),
                        Expanded(
                          child: Text(s.t('g.math_grid'), maxLines: 1, overflow: TextOverflow.ellipsis, style: h2.pg),
                        ),
                        if (_n != null) ...[
                          Icon(Icons.timer_outlined, color: AC.muted.pg, size: 18),
                          const SizedBox(width: 3),
                          Text('${_secs ~/ 60}:${(_secs % 60).toString().padLeft(2, '0')}', style: numStyle(17).pg),
                        ],
                        SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off')),
                        if (_n != null) RoundIcon(icon: Icons.pause_rounded, label: s.t('paused'), bg: Colors.transparent, onTap: _pause),
                      ],
                    ),
                  ),
                  if (Plain.on) const SizedBox(width: double.infinity, height: 2, child: ColoredBox(color: Plain.green)),
                  Expanded(child: _n == null ? _picker() : _board()),
                ],
              ),
              Positioned.fill(child: ConfettiBurst(trigger: _confetti)),
              if (_paused)
                Positioned.fill(
                  child: PauseOverlay(
                    env: env,
                    onResume: _resume,
                    onHowTo: () => _shell.currentState?.showHowTo(),
                    onExit: () => Navigator.of(context).maybePop(),
                  ),
                ),
              if (_solved)
                Positioned.fill(
                  child: FunResultOverlay(
                    env: env,
                    win: env.correct > 0,
                    headline: env.correct > 0 ? s.t('grid.solved') : null,
                    extra: [(s.t('res.time'), '${_secs ~/ 60}:${(_secs % 60).toString().padLeft(2, '0')}')],
                    onAgain: () => _start(_n!),
                    onExit: () => Navigator.of(context).maybePop(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _picker() {
    final s = env.s;
    final mul = env.progress.peek('gym.mul');
    final suggest6 = (mul?.unlocked ?? 0) >= 3;
    Widget card(int n, String label, Color c) => Expanded(
      child: Material(
        color: AC.card,
        shape: const ChamferShape(cut: 10),
        child: InkWell(
          customBorder: const ChamferShape(cut: 10),
          onTap: () => _start(n),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: c, width: 1.6)), ),
            child: Column(
              children: [
                AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _MiniGrid(n, c))),
                const SizedBox(height: 10),
                Text(label, style: h3),
                if ((env.progress.best['math_grid.$n'] ?? 0) > 0) Text(s.f('card.best', {'n': env.progress.best['math_grid.$n']}), style: tiny),
              ],
            ),
          ),
        ),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('grid.pickSize'), style: h2.pg),
          const SizedBox(height: 12),
          Row(children: [card(4, s.t('grid.size4'), _gColor), const SizedBox(width: 12), card(6, s.t('grid.size6'), AC.purple)]),
          if (suggest6)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Chip2(s.t('grid.suggest6'), color: AC.lime, icon: Icons.trending_up_rounded),
            ),
          const SizedBox(height: 16),
          // नियम अपने डिब्बे में, पढ़ने लायक अक्षर (समीक्षा 06: बहुत छोटे अक्षर, आधा पन्ना ख़ाली)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            decoration: ShapeDecoration(color: AC.card, shape: ChamferShape(cut: 10, side: BorderSide(color: _gColor.withValues(alpha: .5)))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.lightbulb_rounded, size: 18, color: Plain.title(_gColor)),
                const SizedBox(width: 6),
                Text(s.t('how.title'), style: h3.copyWith(color: Plain.title(_gColor))),
              ]),
              const SizedBox(height: 8),
              for (var i = 1; i <= 3; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(color: _gColor.withValues(alpha: .18), shape: const ChamferShape(cut: 5)),
                      child: Text('$i', style: small.copyWith(color: _gColor, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.t('how.math_grid.$i'), style: body.copyWith(fontSize: 15.5, height: 1.35))),
                  ]),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _board() {
    final s = env.s;
    final n = _n!;
    final conflicts = _p.conflicts(_v);
    return LayoutBuilder(
      builder: (_, c) {
        final padH = 260.0 - (n == 6 ? 0 : 20);
        final side = math.min(c.maxWidth - 24, c.maxHeight - padH).clamp(200.0, 520.0);
        final cell = side / n;
        return Column(
          children: [
            if (_graceFrom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                child: Chip2(s.t('grid.lastPuzzle'), color: AC.orange, icon: Icons.timer_rounded),
              ),
            const SizedBox(height: 6),
            Center(
              child: SizedBox(
                width: side,
                height: side,
                child: Stack(
                  children: [
                    GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n),
                      itemCount: n * n,
                      itemBuilder: (_, i) {
                        final sel = i == _sel;
                        final same = _v[_sel] != 0 && _v[i] == _v[_sel];
                        final bad = conflicts.contains(i);
                        final cage = _p.cageOf(i);
                        return GestureDetector(
                          onTap: () => setState(() => _sel = i),
                          child: Container(
                            color: bad
                                ? AC.redBg
                                : sel
                                ? _gColor.withValues(alpha: 0.28)
                                : (i ~/ n == _sel ~/ n || i % n == _sel % n)
                                ? const Duo(0xFF18202B, 0xFFF4EBD3, 0xFFF3F6FA)
                                : (same ? const Duo(0xFF16302C, 0xFFE7F4F2, 0xFFE6EEFA) : AC.card),
                            child: Stack(
                              children: [
                                if (_p.isLabelCell(i))
                                  Positioned(
                                    left: 3,
                                    top: 1,
                                    child: Text(
                                      cage.label,
                                      style: numStyle(cell * 0.2, color: bad && cage.cells.every((x) => _v[x] != 0) ? AC.redText : _gColor),
                                    ),
                                  ),
                                if (_v[i] != 0)
                                  Center(
                                    child: Padding(
                                      padding: EdgeInsets.only(top: cell * 0.12),
                                      child: Text('${_v[i]}', style: numStyle(cell * 0.46, color: bad ? AC.redText : AC.text)),
                                    ),
                                  )
                                else if (_notes[i] != 0)
                                  Padding(
                                    // pencil marks sit in fixed slots (1 2 3 / 4 5 6) so "1 3" never reads as 13
                                    padding: EdgeInsets.fromLTRB(cell * 0.1, cell * 0.3, cell * 0.1, cell * 0.06),
                                    child: Column(
                                      children: [
                                        for (var r = 0; r < (n == 6 ? 2 : 2); r++)
                                          Expanded(
                                            child: Row(
                                              children: [
                                                for (var k = 0; k < (n == 6 ? 3 : 2); k++)
                                                  Expanded(
                                                    child: Center(
                                                      child: () {
                                                        final d = r * (n == 6 ? 3 : 2) + k + 1;
                                                        return Text(
                                                          _notes[i] & (1 << d) != 0 ? '$d' : '',
                                                          style: numStyle(cell * 0.2, color: AC.yellow, weight: FontWeight.w600),
                                                        );
                                                      }(),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    IgnorePointer(
                      child: CustomPaint(size: Size(side, side), painter: _CagePainter(_p)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (var d = 1; d <= n; d++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Material(
                          color: _notesMode ? AC.yellowBg : AC.card,
                          shape: const ChamferShape(cut: 10),
                          child: InkWell(
                            customBorder: const ChamferShape(cut: 10),
                            onTap: () => _input(d),
                            child: Container(
                              height: 54,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: opRadius(14),
                                border: Border(
                                  top: BorderSide(color: _notesMode ? AC.yellow : _gColor.withValues(alpha: 0.55)),
                                  left: BorderSide(color: _notesMode ? AC.yellow : _gColor.withValues(alpha: 0.55)),
                                  right: BorderSide(color: _notesMode ? AC.yellow : _gColor.withValues(alpha: 0.55)),
                                  bottom: BorderSide(color: _notesMode ? AC.yellow : _gColor.withValues(alpha: 0.55), width: 4),
                                ),
                              ),
                              child: Text('$d', style: numStyle(24, color: _notesMode ? AC.yellow : AC.text)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: PillButton(
                      label: s.t('grid.notes'),
                      icon: Icons.edit_note_rounded,
                      dense: true,
                      color: _notesMode ? AC.yellow : AC.card,
                      fg: _notesMode ? AC.bg : AC.text,
                      onTap: () => setState(() => _notesMode = !_notesMode),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GhostButton(label: s.t('grid.erase'), icon: Icons.backspace_outlined, onTap: _erase),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CagePainter extends CustomPainter {
  _CagePainter(this.p);
  final KenKenPuzzle p;
  @override
  void paint(Canvas canvas, Size size) {
    final n = p.n;
    final c = size.width / n;
    final thin = Paint()
      ..color = AC.line
      ..strokeWidth = 1;
    final thick = Paint()
      ..color = _gColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * c, 0), Offset(i * c, size.height), thin);
      canvas.drawLine(Offset(0, i * c), Offset(size.width, i * c), thin);
    }
    for (var r = 0; r < n; r++) {
      for (var k = 0; k < n; k++) {
        final i = r * n + k;
        if (k < n - 1 && p.cageIndexOf(i) != p.cageIndexOf(i + 1)) canvas.drawLine(Offset((k + 1) * c, r * c), Offset((k + 1) * c, (r + 1) * c), thick);
        if (r < n - 1 && p.cageIndexOf(i) != p.cageIndexOf(i + n)) canvas.drawLine(Offset(k * c, (r + 1) * c), Offset((k + 1) * c, (r + 1) * c), thick);
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = _gColor,
    );
  }

  @override
  bool shouldRepaint(_CagePainter old) => old.p != p;
}

class _MiniGrid extends CustomPainter {
  _MiniGrid(this.n, this.c);
  final int n;
  final Color c;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / n;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, opCorner(8)), Paint()..color = AC.card2);
    final thin = Paint()
      ..color = AC.line
      ..strokeWidth = 1;
    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * s, 0), Offset(i * s, size.height), thin);
      canvas.drawLine(Offset(0, i * s), Offset(size.width, i * s), thin);
    }
    final thick = Paint()
      ..color = c
      ..strokeWidth = 3;
    canvas.drawLine(Offset(s, 0), Offset(s, s * 2), thick);
    canvas.drawLine(Offset(0, s * 2), Offset(s * 2, s * 2), thick);
    canvas.drawLine(Offset(s * 2, s), Offset(size.width, s), thick);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, opCorner(8)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = c,
    );
  }

  @override
  bool shouldRepaint(_MiniGrid old) => false;
}
