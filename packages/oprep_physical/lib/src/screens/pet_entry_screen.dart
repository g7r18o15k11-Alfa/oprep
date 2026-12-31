import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../practice_result.dart';
import '../strings.dart';
import '../theme.dart';
import 'event_fields.dart';
import 'home_widgets.dart' show PFit, PSlab;
import 'pet_widgets.dart';

/// Full PET self-test entry — open on any day.
/// Calls [onSave] with the entry and pops.
class PetEntryScreen extends StatefulWidget {
  const PetEntryScreen({
    super.key,
    required this.exam,
    required this.gender,
    required this.lang,
    required this.onSave,
    this.region = PetRegion.general,
    this.date,
    this.initial,
  });

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final String lang;
  final ValueChanged<PetTestEntry> onSave;

  /// Defaults to today.
  final DateTime? date;

  /// An existing entry to correct: fields start filled, and the saved entry keeps its date.
  final PetTestEntry? initial;

  @override
  State<PetEntryScreen> createState() => _PetEntryScreenState();
}

class _PetEntryScreenState extends State<PetEntryScreen> {
  PStrings get s => PStrings(widget.lang);
  late final ExamPetRules rules = PetEngine.rules(widget.exam, widget.gender, region: widget.region);
  late final Map<PetEvent, EventFields> _fields = {
    for (final r in rules.events)
      if (!r.boolean) r.event: EventFields(r, () => setState(() => _odd = const []), initial: widget.initial?.results.valueOf(r.event)),
  };
  late final Map<PetEvent, bool?> _bools = {
    for (final r in rules.events)
      if (r.boolean) r.event: switch (widget.initial?.results.valueOf(r.event)) { null => null, final v => v >= 1 },
  };

  /// Values that look like a typing mistake, waiting for the student's answer.
  List<EventRule> _odd = const [];
  DateTime get _date => widget.initial?.date ?? widget.date ?? DateTime.now();

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Returns null when the event is blank, throws FormatException when invalid.
  num? _value(EventRule r) {
    if (!r.boolean) return _fields[r.event]!.value();
    final b = _bools[r.event];
    return b == null ? null : (b ? 1 : 0);
  }

  PetResults? _results() {
    try {
      return PetResults.fromValues({for (final r in rules.events) r.event: ?_value(r)});
    } on FormatException {
      return null;
    }
  }

  void _save({bool confirmed = false}) {
    final r = _results();
    if (r == null) {
      pToast(context, s.t('invalid'), ok: false);
      return;
    }
    if (rules.events.every((e) => r.valueOf(e.event) == null)) {
      pToast(context, s.t('nothing_entered'), ok: false);
      return;
    }
    if (!confirmed) {
      final odd = [for (final e in rules.events) if (r.valueOf(e.event) case final v? when looksWrong(e, v)) e];
      if (odd.isNotEmpty) {
        FocusScope.of(context).unfocus();
        setState(() => _odd = odd);
        return;
      }
    }
    HapticFeedback.lightImpact();
    final now = _date;
    widget.onSave(PetTestEntry(
        date: DateTime(now.year, now.month, now.day), exam: widget.exam, gender: widget.gender, region: widget.region, results: r));
    Navigator.of(context).maybePop();
  }

  /// एक स्पर्धा = एक पंक्ति: बाएँ नाम, दाएँ खाने। छोटे फ़ोन या बड़े अक्षर पर खाने नाम के नीचे।
  Widget _eventField(EventRule r) {
    final name = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      PFit(Text(eventName(s, r.event), style: pH3.copyWith(color: Plain.title(PC.text)))),
      if (r.implementKey != null) PFit(Text(s.t(r.implementKey!), style: pSmall.copyWith(height: 1.2))),
    ]);
    void pick(bool v) => setState(() => _bools[r.event] = v);
    final fields = r.boolean ? null : _fields[r.event]!;
    return PBox(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 7),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, c) {
          final narrow = c.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 270;
          if (fields != null && narrow) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [name, const SizedBox(height: 8), fields.row(s)]);
          return Row(children: [
            Expanded(child: name),
            const SizedBox(width: 8),
            if (fields != null)
              SizedBox(width: fields.boxes * 84 + (fields.boxes - 1) * 8, child: fields.row(s))
            else ...[
              SizedBox(width: 68, child: PSlab(label: s.t('pass'), selected: _bools[r.event] == true, expand: true, onTap: () => pick(true))),
              const SizedBox(width: 4),
              SizedBox(width: 68, child: PSlab(label: s.t('fail'), selected: _bools[r.event] == false, expand: true, onTap: () => pick(false))),
            ],
          ]);
        }),
        if (r.wholeFeet) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t('note_shot_whole_feet'), style: pSmall)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _date;
    final res = _results();
    final preview = res == null ? null : PetEngine.score(widget.exam, widget.gender, res, region: widget.region);
    final anyEntered = res != null && rules.events.any((e) => res.valueOf(e.event) != null);
    return themed(Scaffold(
      appBar: pAppBar(context, s.t('entry_title')),
      body: !rules.available
          ? Padding(padding: const EdgeInsets.all(16), child: PNote(s.t(rules.unavailableKey!)))
          : ListView(padding: PS.page, children: [
              Text('${examName(s, widget.exam)} · ${s.t('gender_${widget.gender.id}')}', style: pH2.copyWith(color: Plain.title(PC.text.pg))),
              Text('${fmtDate(s, d)} · ${s.t('entry_hint')}', style: pSmall.copyWith(color: PC.muted.pg)),
              const SizedBox(height: 6),
              for (final r in rules.events) ...[_eventField(r), const SizedBox(height: PS.tight)],
              Text(s.t('honest_note'), style: pSmall.copyWith(color: PC.muted.pg)),
              SizedBox(height: PS.gap),
              if (preview != null && anyEntered) PetScoreCard(score: preview, s: s, header: s.t('live_score')),
              SizedBox(height: PS.gap),
              if (_odd.isEmpty || res == null)
                PButton(label: s.t('save'), icon: Icons.check, onPressed: _save)
              else
                SanityQuestion(
                  s: s,
                  values: [for (final e in _odd) (e, res.valueOf(e.event)!)],
                  onYes: () => _save(confirmed: true),
                  onFix: () => setState(() => _odd = const []),
                ),
            ]),
    ));
  }
}
