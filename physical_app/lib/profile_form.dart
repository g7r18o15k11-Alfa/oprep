import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PStrings, PetExam, PC, RuleBook, BookState, GoldHead, PageBack, ActTone, ActionBtn, PlaceBtn, pAppBar, themed;
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'ui.dart';
import 'voice.dart';
import 'wheels.dart';

/// मेरी जानकारी: नाम, लिंग, जन्मतिथि, लंबाई, वज़न, राज्य, पसंद की परीक्षाएँ। पहली बार ([first]) रास्ते में, बाद में मेनू से।
/// लिंग और एक परीक्षा ज़रूरी, बाकी बाद में भी।
class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key, this.first = false});
  final bool first;
  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late final AppState _st = AppScope.read(context);
  late final _name = TextEditingController(text: _st.name);
  late String _gender = _st.gender;
  late final List<String> _states = [..._st.states];
  late final Set<String> _exams = {..._st.exams};
  late DateTime? _dob = _st.dob;
  late double? _height = _st.physical.body?.heightCm, _weight = _st.weight;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<PetExam> get _all => examsFor(_gender, _states);
  bool get _ready => _gender.isNotEmpty && _all.any((e) => _exams.contains(e.id));

  /// सहेज लिया: बटन पर ही पक्का निशान, फिर आगे (नीचे की सूचना अगले पन्ने का बटन ढक देती)
  bool _saved = false;

  Future<void> _save() async {
    if (_saved) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final st = _st;
    HapticFeedback.mediumImpact();
    st.setProfile(
        name: _name.text, gender: _gender, exams: [for (final e in _all) if (_exams.contains(e.id)) e.id], states: _states, dob: _dob, heightCm: _height, weightKg: _weight);
    setState(() => _saved = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    if (!widget.first) Navigator.of(context).pop();
    st.stepDone('details');
  }

  Future<void> _addState() async {
    final st = _st;
    final id = await showAppSheet<String>(
      context,
      title: st.s('दूसरा राज्य जोड़ें', 'Add another state'),
      builder: (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final x in RuleBook.states)
          if (!_states.contains(x.id))
            Strip(
                key: ValueKey('state_add_${x.id}'),
                icon: Icons.place_rounded,
                label: st.s(x.name.hi, x.name.en),
                trailing: x.ready ? null : st.s('जल्द', 'Soon'),
                onTap: () => Navigator.of(c).pop(x.id)),
      ]),
    );
    if (id != null && mounted) setState(() => _states.add(id));
  }

  Widget _head(String t, [String? note]) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Column(children: [GoldHead(t, size: 18), if (note != null) Text(note, textAlign: TextAlign.center, style: tSmall.copyWith(color: PC.text.pg))]),
      );

  Widget _fact(String id, IconData icon, String label, String? value, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Semantics(
          button: true,
          label: '$label, ${value ?? ''}',
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            key: ValueKey('pf_$id'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              height: 46,
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: value == null ? const Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFB9C4D3) : G.gold2, width: 1.3)),
                gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.s2, G.s1]),
              ),
              child: Row(children: [
                Icon(icon, size: 20, color: G.gold1),
                const SizedBox(width: 10),
                Text(label, style: tBody.copyWith(fontWeight: FontWeight.w700, height: 1.2)),
                const SizedBox(width: 10),
                Expanded(
                    child: Fit(value ?? _st.s('चुनें', 'Choose'),
                        align: Alignment.centerRight, style: tBody.copyWith(height: 1.2, fontWeight: value == null ? FontWeight.w600 : FontWeight.w800, color: value == null ? G.muted : Plain.title(G.gold1)))),
              ]),
            ),
          ),
        ),
      );

  Widget _grid(List<Widget> items) => Column(children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(children: [
              Expanded(child: items[i]),
              const SizedBox(width: 7),
              Expanded(child: i + 1 < items.length ? items[i + 1] : const SizedBox.shrink()),
            ]),
          ),
      ]);

  Widget _examBtn(PetExam e, PStrings ps) {
    final on = _exams.contains(e.id), name = ps.t('exam_short_${e.id}');
    return PlaceBtn(
      key: ValueKey('exam_${e.id}'),
      icon: on ? Icons.star_rounded : Icons.star_outline_rounded,
      // राज्य का नाम ऊपर लिखा है, हर बटन पर दोबारा नहीं
      label: name.replaceFirst(RegExp(r'^(बिहार|Bihar) '), ''),
      on: on,
      height: 46,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => on ? _exams.remove(e.id) : _exams.add(e.id));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), ps = PStrings(st.lang), all = _all;
    final shown = [for (final id in _states) RuleBook.states.firstWhere((x) => x.id == id, orElse: () => BookState(id, (hi: 'बिहार', en: 'Bihar'), true))];
    final body = SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(st.s('नाम', 'Name')),
      SizedBox(
        height: MediaQuery.textScalerOf(context).scale(18) * 1.3 + 20,
        child: TextField(
          key: const ValueKey('pf_name'),
          controller: _name,
          textAlign: TextAlign.center,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
          style: tBody.copyWith(fontSize: 18, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            hintText: st.s('कोच इसी नाम से पुकारेगा', 'The coach calls you by it'),
            hintStyle: tBody.copyWith(color: PC.faint, fontWeight: FontWeight.w400),
          ),
        ),
      ),
      const SizedBox(height: 12),
      SlabRow<String>(
        items: [('M', st.s('पुरुष', 'Male')), ('F', st.s('महिला', 'Female')), ('T', st.s('ट्रांसजेंडर', 'Transgender'))],
        value: _gender,
        height: 42,
        fontSize: 16,
        onPick: (g) => setState(() => _gender = g),
      ),
      const SizedBox(height: 6),
      _fact('dob', Icons.cake_rounded, st.s('जन्मतिथि', 'Date of birth'), _dob == null ? null : dobText(st, _dob!), () async {
        final d = await pickDob(context, st, _dob);
        if (d != null && mounted) setState(() => _dob = d);
      }),
      _fact('height', Icons.height_rounded, st.s('लंबाई', 'Height'), _height == null ? null : heightText(st, _height!), () async {
        final v = await pickHeight(context, st, _height);
        if (v != null && mounted) setState(() => _height = v);
      }),
      _fact('weight', Icons.monitor_weight_rounded, st.s('वज़न', 'Weight'), _weight == null ? null : weightText(st, _weight!), () async {
        final v = await pickWeight(context, st, _weight);
        if (v != null && mounted) setState(() => _weight = v);
      }),
      _head(st.s('पसंद की परीक्षाएँ', 'Favourite exams'), st.s('जो देनी हैं, उन्हें छुएँ', 'Touch the ones you will take')),
      for (final x in shown) ...[
        Row(children: [
          const Icon(Icons.place_rounded, size: 20, color: G.gold1),
          const SizedBox(width: 6),
          Expanded(child: Text(st.s(x.name.hi, x.name.en), style: tTitle.copyWith(color: PC.text.pg))),
          if (_states.length > 1)
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                  key: ValueKey('state_off_${x.id}'),
                  tooltip: st.s('हटाएँ', 'Remove'),
                  onPressed: () => setState(() => _states.remove(x.id)),
                  icon: Icon(Icons.close_rounded, size: 20, color: PC.muted.pg)),
            ),
        ]),
        const SizedBox(height: 4),
        if ([for (final e in all) if (regionOf(e) == x.id) e] case final list when list.isNotEmpty)
          _grid([for (final e in list) _examBtn(e, ps)])
        else
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(st.s('जल्द आ रहा है', 'Coming soon'), style: tBody.copyWith(color: PC.muted.pg))),
      ],
      Row(children: [
        const Icon(Icons.flag_rounded, size: 20, color: G.gold1),
        const SizedBox(width: 6),
        Text(st.s('केंद्र', 'Central'), style: tTitle.copyWith(color: PC.text.pg)),
      ]),
      const SizedBox(height: 6),
      _grid([for (final e in all) if (regionOf(e) == central) _examBtn(e, ps)]),
      if (RuleBook.states.any((x) => !_states.contains(x.id)))
        PlaceBtn(key: const ValueKey('state_add'), icon: Icons.add_location_alt_rounded, label: st.s('दूसरा राज्य जोड़ें', 'Add another state'), on: false, height: 46, onTap: _addState),
    ]));

    return themed(Scaffold(
      backgroundColor: G.page,
      appBar: pAppBar(context, st.s('मेरी जानकारी', 'My details'), actions: [if (widget.first) const GuideSwitch('details')]),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: body),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (!_ready)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(_gender.isEmpty ? st.s('पहले पुरुष या महिला चुनें', 'First choose male or female') : st.s('कम से कम एक परीक्षा चुनें', 'Choose at least one exam'),
                        key: const ValueKey('pf_need'), textAlign: TextAlign.center, style: tSmall.copyWith(color: PC.text.pg)),
                  ),
                ActionBtn(key: const ValueKey('pf_save'), tone: _saved ? ActTone.green : ActTone.gold, label: _saved ? st.s('जानकारी सहेज ली', 'Details saved') : st.s('सेव करें', 'Save'), icon: _saved ? Icons.check_circle_rounded : Icons.save_rounded, onTap: _ready ? _save : null),
              ]),
            ),
          ]),
        ),
      ),
    ));
  }
}
