// "आज का टेस्ट": one exam's test of one day, event by event. After a run and after every entry the student sees the same
// board: what came, what is next, and the card to share.
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/emboss.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'home_widgets.dart' show PFit, gradeColor, verdictText;

/// What the host has sold and what is still closed. null = everything is open (OPrep).
class ProGate {
  const ProGate({required this.locked, required this.onPro, this.freeLeft});
  final bool locked;

  /// Free tests left; null = not counted (PRO).
  final int? freeLeft;

  /// Opens the PRO page. Never called during a run.
  final VoidCallback onPro;
}

IconData eventIcon(PetEvent e) => switch (e) {
      PetEvent.run => Icons.directions_run_rounded,
      PetEvent.highJump => Icons.height_rounded,
      PetEvent.longJump => Icons.straighten_rounded,
      PetEvent.shotPut => Icons.sports_baseball_rounded,
      PetEvent.pullUps => Icons.fitness_center_rounded,
      _ => Icons.sports_score_rounded,
    };

/// The day's events of an exam with what was done.
class DayTest {
  const DayTest({required this.exam, required this.rules, required this.values});
  final PetExam exam;
  final ExamPetRules rules;
  final Map<PetEvent, num> values;

  List<EventScore> get scores => [for (final e in rules.events) PetEngine.scoreEvent(e, values[e.event])];
  bool get complete => rules.events.every((e) => values.containsKey(e.event));
  EventRule? get next {
    for (final e in rules.events) {
      if (!values.containsKey(e.event)) return e;
    }
    return null;
  }

  int get total => scores.fold(0, (n, e) => n + (e.passed ? e.marks : 0));
}

class TestBoard extends StatelessWidget {
  const TestBoard({super.key, required this.s, required this.day, required this.onEnter, this.locked = false, this.onLocked});
  final PStrings s;
  final DayTest day;
  final ValueChanged<EventRule> onEnter;
  final bool locked;
  final VoidCallback? onLocked;

  @override
  Widget build(BuildContext context) {
    final scores = day.scores, scored = day.rules.scored;
    final failed = scores.where((e) => e.entered && !e.passed).length;
    return Column(key: const ValueKey('tb_board'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: PFit(Text(s.t('tb_title'), style: wTitle.copyWith(fontSize: 20, color: WC.title.pg)))),
        const SizedBox(width: 8),
        if (locked)
          Icon(Icons.lock_rounded, size: 22, color: G.gold1.pg)
        else if (scored)
          Text.rich(TextSpan(children: [
            TextSpan(text: '${day.total}', style: numStyle(26, color: failed > 0 ? PC.redText.pg : PC.greenText.pg)),
            TextSpan(text: '/${day.rules.maxTotal} ${s.t('est_tag')}', style: wSmall.copyWith(color: PC.muted.pg)),
          ]))
        else if (day.complete)
          Text(s.t(failed == 0 ? 'pass' : 'fail'), style: numStyle(24, color: failed == 0 ? PC.greenText.pg : PC.redText.pg)),
      ]),
      const SizedBox(height: 6),
      for (final (i, e) in scores.indexed) ...[_row(e, i), const SizedBox(height: 7)],
    ]);
  }

  Widget _row(EventScore e, int i) {
    final open = !e.entered && !e.rule.boolean, hide = locked && e.event != PetEvent.run;
    final body = Container(
      height: 48,
      decoration: ShapeDecoration(
        color: Duo.golden || Plain.on ? WC.row : null,
        gradient: Duo.golden || Plain.on ? null : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A3668), Color(0xFF151C3A)]),
        shape: SlantBorder(slant: 8, side: BorderSide(color: e.entered ? gradeColor(e).withValues(alpha: .8) : WC.boxLine, width: 1.2)),
      ),
      child: CustomPaint(
        foregroundPainter: const Emboss(SlantBorder(slant: 8), depth: 2.5, light: .28, gloss: .05),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
          child: Row(children: [
            RowBadge(eventIcon(e.event), WC.badges[i % WC.badges.length]),
            const SizedBox(width: 10),
            Expanded(flex: 5, child: PFit(Text(eventName(s, e.event), style: wRow.copyWith(fontWeight: FontWeight.w700)))),
            const SizedBox(width: 6),
            if (hide)
              Row(children: [Text(s.t('pro'), style: wRow.copyWith(color: WC.title)), const SizedBox(width: 4), const Icon(Icons.lock_rounded, size: 20, color: G.gold1)])
            else if (!e.entered)
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: const ShapeDecoration(shape: SlantBorder(slant: 7), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF27B163, 0xFF1B8A4B, 0xFF157A3C), Duo(0xFF116335, 0xFF116335, 0xFF157A3C)])),
                child: Text(s.t('tb_enter'), style: wRow.copyWith(fontSize: 16, color: const Color(0xFFFFFFFF))),
              )
            else ...[
              Expanded(
                  flex: 6,
                  child: PFit(Text(e.event == PetEvent.run ? fmtFinish(e.value!) : (e.rule.boolean ? '' : fmtEventValue(s, e.event, e.value, wholeFeet: e.rule.wholeFeet)), style: wRow.copyWith(fontSize: 18)),
                      alignment: Alignment.centerRight)),
              const SizedBox(width: 10),
              SizedBox(
                  width: 58,
                  child: locked
                      ? const Align(alignment: Alignment.centerRight, child: Icon(Icons.lock_rounded, size: 20, color: G.gold1))
                      : PFit(Text(verdictText(s, e), style: numStyle(19, color: gradeColor(e))), alignment: Alignment.centerRight)),
            ],
          ]),
        ),
      ),
    );
    final tap = locked ? onLocked : (open ? () => onEnter(e.rule) : null);
    return tap == null ? body : Tap(key: ValueKey('tb_${e.event.id}'), onTap: tap, child: body);
  }
}

/// The board on its own page, after an entry by hand.
class TestBoardScreen extends StatelessWidget {
  const TestBoardScreen({super.key, required this.s, required this.day, required this.tick, required this.onEnter, this.onShare, this.playerName});
  final PStrings s;
  final DayTest Function() day;
  final Listenable tick;
  final ValueChanged<EventRule> onEnter;
  final VoidCallback? onShare;
  final String? playerName;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: tick,
      builder: (context, _) {
        final d = day();
        return themed(Scaffold(
          appBar: pAppBar(context, s.t('tb_result')),
          body: PageBack(
            stadium: true,
            child: SafeArea(
              top: false,
              child: Column(children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 10), children: [
                    if (playerName?.trim() case final n? when n.isNotEmpty) ...[Center(child: PlayerTag(n)), const SizedBox(height: 10)],
                    GoldHead(examName(s, d.exam), size: 26),
                    const SizedBox(height: 12),
                    TestBoard(s: s, day: d, onEnter: onEnter),
                  ]),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: ResultActions(s: s, onShare: onShare, next: d.next, onEnter: onEnter)),
              ]),
            ),
          ),
        ));
      });
}

/// The two ways on: share the card, or the next event of the same exam.
class ResultActions extends StatelessWidget {
  const ResultActions({super.key, required this.s, required this.onShare, required this.next, required this.onEnter});
  final PStrings s;
  final VoidCallback? onShare;
  final EventRule? next;
  final ValueChanged<EventRule> onEnter;

  @override
  Widget build(BuildContext context) => Row(children: [
        if (onShare != null) Expanded(child: ActionBtn(key: const ValueKey('rc_share'), label: s.t('tb_share'), icon: Icons.ios_share_rounded, tight: true, onTap: onShare)),
        if (next case final n? when !n.boolean) ...[
          if (onShare != null) const SizedBox(width: 10),
          Expanded(child: ActionBtn(key: const ValueKey('tb_next'), label: s.f('tb_next', {'e': eventName(s, n.event)}), icon: eventIcon(n.event), tone: ActTone.green, tight: true, onTap: () => onEnter(n))),
        ],
      ]);
}

/// Something that is there but closed: seen faintly, a touch opens PRO.
class LockedView extends StatelessWidget {
  const LockedView({super.key, required this.s, required this.child, required this.onPro});
  final PStrings s;
  final Widget child;
  final VoidCallback onPro;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: s.t('lock_title'),
        child: GestureDetector(
          key: const ValueKey('pro_lock'),
          behavior: HitTestBehavior.opaque,
          onTap: onPro,
          child: Stack(alignment: Alignment.topCenter, children: [
            ExcludeSemantics(child: IgnorePointer(child: Opacity(opacity: .32, child: ImageFiltered(imageFilter: _blur, child: child)))),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 40, 8, 20),
              child: LockCard(s: s, onPro: onPro),
            ),
          ]),
        ),
      );

  static final _blur = ui.ImageFilter.blur(sigmaX: 2.2, sigmaY: 2.2);
}

class LockCard extends StatelessWidget {
  const LockCard({super.key, required this.s, required this.onPro});
  final PStrings s;
  final VoidCallback onPro;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 330),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: ShapeDecoration(
          color: const Duo(0xF5101830, 0xFFFFF9E6, 0xFFFFFFFF),
          shape: ChamferShape(cut: 14, side: BorderSide(color: G.gold2.pg, width: 2)),
          shadows: const [OpGlow(color: Color(0x99000000), offset: Offset(0, 6), blurRadius: 14)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_rounded, size: 40, color: G.gold1),
          const SizedBox(height: 4),
          Text(s.t('lock_title'), textAlign: TextAlign.center, style: wTitle.copyWith(color: WC.title)),
          const SizedBox(height: 2),
          Text(s.t('lock_body'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 16)),
          const SizedBox(height: 10),
          ActionBtn(key: const ValueKey('lock_open'), label: s.t('lock_open'), icon: Icons.workspace_premium_rounded, onTap: onPro),
        ]),
      );
}
