import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';
import 'pet_widgets.dart';

/// Weekly PET self-test entry. The host decides which day it is open (Monday in OPrep).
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
  });

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final String lang;
  final ValueChanged<PetTestEntry> onSave;

  /// Defaults to today.
  final DateTime? date;

  @override
  State<PetEntryScreen> createState() => _PetEntryScreenState();
}

class _PetEntryScreenState extends State<PetEntryScreen> {
  PStrings get s => PStrings(widget.lang);
  late final ExamPetRules rules = PetEngine.rules(widget.exam, widget.gender, region: widget.region);
  final Map<String, TextEditingController> _c = {};
  final Map<PetEvent, bool?> _bools = {};

  TextEditingController _ctl(String k) => _c.putIfAbsent(k, () => TextEditingController()..addListener(() => setState(() {})));

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(String k) {
    final t = _c[k]?.text.trim() ?? '';
    return t.isEmpty ? null : int.tryParse(t);
  }

  /// Returns null when the event is blank, throws FormatException when invalid.
  num? _value(PetEvent e) {
    switch (e) {
      case PetEvent.run:
        final m = _int('run_m'), sec = _int('run_s');
        if (m == null && sec == null) return null;
        final mm = m ?? 0, ss = sec ?? 0;
        if (ss > 59 || mm > 60 || mm * 60 + ss < 60) throw const FormatException();
        return mm * 60 + ss;
      case PetEvent.shotPut:
        // Director: shot put is entered and counted in whole feet only.
        final ft = _int('shot_put_ft');
        if (ft == null) return null;
        if (ft <= 0 || ft > 30) throw const FormatException();
        return ft * 12;
      case PetEvent.highJump || PetEvent.longJump:
        final ft = _int('${e.id}_ft'), inch = _int('${e.id}_in');
        if (ft == null && inch == null) return null;
        final f = ft ?? 0, i = inch ?? 0;
        final maxFt = e == PetEvent.highJump ? 8 : 30;
        if (i > 11 || f > maxFt || f * 12 + i <= 0) throw const FormatException();
        return f * 12 + i;
      case PetEvent.pullUps:
        final n = _int('pull');
        if (n == null) return null;
        if (n > 60) throw const FormatException();
        return n;
      case PetEvent.ditch || PetEvent.zigzag:
        final b = _bools[e];
        return b == null ? null : (b ? 1 : 0);
    }
  }

  PetResults? _results() {
    try {
      final v = {for (final r in rules.events) r.event: _value(r.event)};
      return PetResults(
        runSeconds: v[PetEvent.run]?.toDouble(),
        highJumpInches: v[PetEvent.highJump]?.toInt(),
        longJumpInches: v[PetEvent.longJump]?.toInt(),
        shotPutInches: v[PetEvent.shotPut]?.toInt(),
        pullUps: v[PetEvent.pullUps]?.toInt(),
        ditchPassed: _bools[PetEvent.ditch],
        zigzagPassed: _bools[PetEvent.zigzag],
      );
    } on FormatException {
      return null;
    }
  }

  void _save() {
    final r = _results();
    if (r == null) {
      pToast(context, s.t('invalid'));
      return;
    }
    if (rules.events.every((e) => r.valueOf(e.event) == null)) {
      pToast(context, s.t('nothing_entered'));
      return;
    }
    final now = widget.date ?? DateTime.now();
    widget.onSave(PetTestEntry(
        date: DateTime(now.year, now.month, now.day), exam: widget.exam, gender: widget.gender, region: widget.region, results: r));
    Navigator.of(context).maybePop();
  }

  Widget _num(String key, String label, {int maxLen = 2}) => Expanded(
        child: TextField(
          controller: _ctl(key),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(maxLen)],
          textAlign: TextAlign.center,
          style: numStyle(22),
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget _eventField(EventRule r) {
    final title = Row(children: [
      Text(eventName(s, r.event), style: pH2),
      const SizedBox(width: 8),
      Expanded(child: Text(r.implementKey == null ? '' : s.t(r.implementKey!), style: pSmall, textAlign: TextAlign.end)),
    ]);
    final Widget input;
    switch (r.event) {
      case PetEvent.run:
        input = Row(children: [_num('run_m', s.t('minutes')), const SizedBox(width: 12), _num('run_s', s.t('seconds'))]);
      case PetEvent.shotPut:
        input = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [_num('shot_put_ft', s.t('feet'))]),
          const SizedBox(height: 6),
          Text(s.t('note_shot_whole_feet'), style: pSmall),
        ]);
      case PetEvent.highJump || PetEvent.longJump:
        input = Row(children: [
          _num('${r.event.id}_ft', s.t('feet')),
          const SizedBox(width: 12),
          _num('${r.event.id}_in', s.t('inches')),
        ]);
      case PetEvent.pullUps:
        input = Row(children: [_num('pull', s.t('count'))]);
      case PetEvent.ditch || PetEvent.zigzag:
        input = Row(children: [
          Text(s.t('passed_q'), style: pBody),
          const SizedBox(width: 12),
          PChoice(label: s.t('yes'), selected: _bools[r.event] == true, onTap: () => setState(() => _bools[r.event] = true)),
          const SizedBox(width: 8),
          PChoice(label: s.t('no'), selected: _bools[r.event] == false, onTap: () => setState(() => _bools[r.event] = false)),
        ]);
    }
    return PBox(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, const SizedBox(height: 10), input]));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.date ?? DateTime.now();
    final res = _results();
    final preview = res == null ? null : PetEngine.score(widget.exam, widget.gender, res, region: widget.region);
    final anyEntered = res != null && rules.events.any((e) => res.valueOf(e.event) != null);
    return themed(Scaffold(
      appBar: AppBar(title: Text(s.t('entry_title'))),
      body: !rules.available
          ? Padding(padding: const EdgeInsets.all(16), child: PNote(s.t(rules.unavailableKey!)))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              Text('${examName(s, widget.exam)} · ${s.t('gender_${widget.gender.id}')}', style: pH2),
              Text(s.f('entry_date', {'d': fmtDate(s, d)}), style: pSmall),
              const SizedBox(height: 6),
              Text(s.t('entry_hint'), style: pSmall),
              const SizedBox(height: 12),
              for (final r in rules.events) ...[_eventField(r), const SizedBox(height: 10)],
              PNote(s.t('honest_note'), icon: Icons.verified_outlined),
              const SizedBox(height: 12),
              if (preview != null && anyEntered) PetScoreCard(score: preview, s: s, header: s.t('live_score')),
              const SizedBox(height: 16),
              PButton(label: s.t('save'), icon: Icons.check, onPressed: _save),
            ]),
    ));
  }
}
