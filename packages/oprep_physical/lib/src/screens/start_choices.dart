// Two choices about who and how: the voice as a friend or as a coach, and a trial run for a friend on this phone.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../models.dart';
import '../pet_engine.dart';
import '../run_settings.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit;

const _white = Color(0xFFFFFFFF);

/// Whose voice coaches first, until they choose: a woman's for a man, a man's for a woman.
PetGender defaultVoice(PetGender runner) => runner == PetGender.male ? PetGender.female : PetGender.male;

class TalkModeScreen extends StatefulWidget {
  const TalkModeScreen({super.key, required this.s, required this.onDone, this.runner = PetGender.male, this.start = TalkMode.friend, this.onHear, this.actions});
  final PStrings s;
  final void Function(TalkMode mode, PetGender voice) onDone;
  final PetGender runner;
  final TalkMode start;

  /// Plays a line in that voice.
  final void Function(TalkMode mode, PetGender voice)? onHear;
  final List<Widget>? actions;
  @override
  State<TalkModeScreen> createState() => _TalkModeScreenState();
}

class _TalkModeScreenState extends State<TalkModeScreen> {
  late TalkMode _on = widget.start;
  late PetGender _voice = defaultVoice(widget.runner);
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('tm_title'), actions: widget.actions),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 22, 16, 8), children: [
                  GoldHead(s.t('tm_ask'), size: 21),
                  const SizedBox(height: 16),
                  for (final m in TalkMode.values) ...[_card(m), const SizedBox(height: 14)],
                  const SizedBox(height: 4),
                  GoldHead(s.t('tm_voice'), size: 18),
                  const SizedBox(height: 10),
                  Row(children: [
                    for (final (i, g) in const [PetGender.female, PetGender.male].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: PlaceBtn(
                            key: ValueKey('tm_v_${g.name}'),
                            icon: g == PetGender.male ? Icons.man_rounded : Icons.woman_rounded,
                            label: s.t('tm_v_${g.name}'),
                            on: _voice == g,
                            height: 50,
                            onTap: () {
                              setState(() => _voice = g);
                              widget.onHear?.call(_on, g);
                            }),
                      ),
                    ],
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: ActionBtn(key: const ValueKey('tm_go'), label: s.t('lv_go'), icon: Icons.arrow_forward_rounded, onTap: () => widget.onDone(_on, _voice)),
              ),
            ]),
          ),
        ),
      ));

  Widget _card(TalkMode m) {
    final on = m == _on, friend = m == TalkMode.friend;
    final shape = SlantBorder(slant: 12, side: BorderSide(color: on ? const Color(0xFFFFD34D) : const Color(0xFF4A5FA8), width: on ? 2.4 : 1.2));
    return Tap(
      key: ValueKey('tm_${m.name}'),
      label: s.t('tm_${m.name}'),
      selected: on,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _on = m);
        widget.onHear?.call(m, _voice);
      },
      child: Container(
        decoration: ShapeDecoration(
          shape: shape,
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: friend ? const [Color(0xFFE8622A), Color(0xFF7A1C0A)] : const [Color(0xFF3563D8), Color(0xFF14245E)]),
          shadows: [OpGlow(color: on ? const Color(0x88FFC21A) : const Color(0x99000000), offset: const Offset(0, 5), blurRadius: on ? 12 : 4)],
        ),
        child: CustomPaint(
          foregroundPainter: Emboss(shape, depth: 4, light: .4, gloss: .08),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(friend ? Icons.sports_mma_rounded : Icons.sports_rounded, size: 40, color: _white, shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 2)]),
                const SizedBox(width: 12),
                Expanded(child: PFit(Text(s.t('tm_${m.name}'), style: wTitle.copyWith(fontSize: 19, color: _white)))),
                const SizedBox(width: 8),
                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, size: 28, color: on ? const Color(0xFFFFE27A) : _white),
              ]),
              const SizedBox(height: 8),
              Text(s.t('tm_${m.name}_how'), style: wRow.copyWith(height: 1.35, color: _white)),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                decoration: const ShapeDecoration(shape: SlantBorder(slant: 8), color: Color(0x73000000)),
                child: Row(children: [
                  const Icon(Icons.volume_up_rounded, size: 22, color: Color(0xFFFFE27A)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.t('tm_${m.name}_line'), style: wRow.copyWith(height: 1.3, color: const Color(0xFFFFF1B8)))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

typedef TrialRun = ({String name, PetExam exam, PetGender gender});

/// Only the exams with a run.
bool _hasRun(PetExam e) => PetEngine.rules(e, PetGender.male).run != null;

/// A friend tries the app on this phone: a name and an exam, nothing else. The run stays out of the owner's records.
class FriendScreen extends StatefulWidget {
  const FriendScreen({super.key, required this.s, required this.exam, required this.onStart, this.name = '', this.exams});
  final PStrings s;
  final PetExam exam;
  final String name;
  final ValueChanged<TrialRun> onStart;

  /// The exams to choose from; null = every one with a run.
  final List<PetExam>? exams;
  @override
  State<FriendScreen> createState() => _FriendScreenState();
}

class _FriendScreenState extends State<FriendScreen> {
  late final _trialExams = [for (final e in widget.exams ?? PetExam.values) if (_hasRun(e)) e];
  late final _name = TextEditingController(text: widget.name);
  late PetExam _exam = widget.exam;
  PetGender _gender = PetGender.male;
  PStrings get s => widget.s;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => themed(Scaffold(
        appBar: pAppBar(context, s.t('fr_title')),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 8), children: [
                  GoldHead(s.t('fr_ask'), size: 21),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('fr_name'),
                    controller: _name,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 24,
                    style: wTitle.copyWith(fontSize: 19),
                    decoration: InputDecoration(hintText: s.t('fr_name'), counterText: ''),
                  ),
                  const SizedBox(height: 20),
                  GoldHead(s.t('fr_exam'), size: 18),
                  const SizedBox(height: 10),
                  for (var i = 0; i < _trialExams.length; i += 2) ...[
                    Row(children: [
                      for (final (j, e) in _trialExams.skip(i).take(2).indexed) ...[
                        if (j > 0) const SizedBox(width: 8),
                        Expanded(child: PlaceBtn(key: ValueKey('fr_${e.id}'), icon: null, label: s.t('exam_short_${e.id}'), on: _exam == e, height: 50, onTap: () => setState(() => _exam = e))),
                      ],
                    ]),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 6),
                  Row(children: [
                    for (final (j, g) in PetGender.values.indexed) ...[
                      if (j > 0) const SizedBox(width: 8),
                      Expanded(child: PlaceBtn(key: ValueKey('fr_${g.name}'), icon: g == PetGender.male ? Icons.male_rounded : Icons.female_rounded, label: s.t('gender_${g.name}'), on: _gender == g, height: 44, onTap: () => setState(() => _gender = g))),
                    ],
                  ]),
                  const SizedBox(height: 16),
                  Text(s.t('fr_note'), textAlign: TextAlign.center, style: wRow.copyWith(height: 1.4, color: PC.text.pg)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Center(child: SizedBox(width: 230, child: StartBtn(key: const ValueKey('fr_go'), label: s.t('fr_go'), onTap: () => widget.onStart((name: _name.text.trim(), exam: _exam, gender: _gender))))),
              ),
            ]),
          ),
        ),
      ));
}
