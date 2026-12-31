import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import '../workouts.dart';

/// Workout suggestions. With [focus] set (the weakest event) that event is shown first.
/// [events] limits the list to the exam's events.
class WorkoutsScreen extends StatefulWidget {
  const WorkoutsScreen({super.key, required this.lang, this.focus, this.events});
  final String lang;
  final PetEvent? focus;
  final List<PetEvent>? events;

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  PStrings get s => PStrings(widget.lang);
  late PetEvent? _sel = widget.focus;

  @override
  void didUpdateWidget(WorkoutsScreen old) {
    super.didUpdateWidget(old);
    if (old.focus != widget.focus) _sel = widget.focus;
  }

  List<PetEvent> get _events {
    final withData = {for (final w in WorkoutLibrary.all) w.event};
    final base = widget.events ?? PetEvent.values;
    return [for (final e in base) if (withData.contains(e)) e];
  }

  @override
  Widget build(BuildContext context) {
    final evs = _events;
    final sel = _sel != null && evs.contains(_sel) ? _sel! : (evs.isEmpty ? null : evs.first);
    final list = sel == null ? const <Workout>[] : WorkoutLibrary.forEvent(sel);
    return themed(Scaffold(
      appBar: AppBar(title: Text(s.t('workouts'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        if (WorkoutLibrary.draft) ...[
          PNote(s.t('draft_banner'), icon: Icons.edit_note, fg: PC.yellowText, bg: PC.yellowBg),
          const SizedBox(height: 12),
        ],
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in evs) PChoice(label: eventName(s, e), selected: e == sel, onTap: () => setState(() => _sel = e)),
        ]),
        const SizedBox(height: 14),
        if (sel != null) Text(s.f('for_event', {'event': eventName(s, sel)}), style: pSmall.copyWith(color: PC.muted.pg)),
        const SizedBox(height: 6),
        for (final w in list) ...[_WorkoutCard(w: w, s: s), const SizedBox(height: 12)],
        PNote(WorkoutLibrary.commonSafety.of(widget.lang), icon: Icons.health_and_safety_outlined),
      ]),
    ));
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.w, required this.s});
  final Workout w;
  final PStrings s;

  Widget _head(String t, IconData i) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        child: Row(children: [
          Icon(i, size: 18, color: Plain.title(PC.lime)),
          const SizedBox(width: 6),
          Text(t, style: TextStyle(fontFamily: 'Mukta', fontSize: 14.5, fontWeight: FontWeight.w800, color: Plain.title(PC.lime))),
        ]),
      );

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 8, right: 8), child: Icon(Icons.circle, size: 6, color: PC.muted)),
          Expanded(child: Text(t, style: pBody.copyWith(fontSize: 15, fontWeight: FontWeight.w400))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final l = s.lang;
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(w.title.of(l), style: pH2.copyWith(color: Plain.title(PC.text)))),
          if (WorkoutLibrary.draft) PTag(s.t('draft_banner').split('—').first.trim(), fg: PC.yellowText, bg: PC.yellowBg),
        ]),
        Text(w.goal.of(l), style: pSmall),
        _head(s.t('warmup'), Icons.directions_walk),
        for (final x in w.warmup) _bullet(x.of(l)),
        _head(s.t('main_set'), Icons.fitness_center),
        for (final x in w.main)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(x.name.of(l), style: pBody.copyWith(fontSize: 15))),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(x.dose.of(l), style: numStyle(14, color: PC.lime).copyWith(height: 1.3), textAlign: TextAlign.end),
              ),
            ]),
          ),
        _head(s.t('how_often'), Icons.calendar_month),
        Text(w.frequency.of(l), style: pBody.copyWith(fontSize: 15, fontWeight: FontWeight.w400)),
        _head(s.t('safety'), Icons.warning_amber_rounded),
        Text(w.safety.of(l), style: pBody.copyWith(fontSize: 15, fontWeight: FontWeight.w400, color: PC.yellowText)),
      ]),
    );
  }
}
