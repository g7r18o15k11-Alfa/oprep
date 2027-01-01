import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PStrings, PetExam, PC;
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'ui.dart';

/// नाम (ज़रूरी नहीं), लिंग, परीक्षाएँ। पहली बार वाला पन्ना और "मेरी जानकारी", दोनों में यही।
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.action, required this.onDone});
  final String action;
  final VoidCallback onDone;
  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late final AppState _st = AppScope.read(context);
  late final _name = TextEditingController(text: _st.name);
  late String _gender = _st.gender;
  late final Set<String> _exams = {..._st.exams};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<PetExam> get _all => examsFor(_gender);
  bool get _ready => _gender.isNotEmpty && _all.any((e) => _exams.contains(e.id));

  void _save() {
    FocusManager.instance.primaryFocus?.unfocus();
    AppScope.read(context).setProfile(name: _name.text, gender: _gender, exams: [for (final e in _all) if (_exams.contains(e.id)) e.id]);
    widget.onDone();
  }

  Widget _label(String t, [String? note]) => Padding(
        padding: const EdgeInsets.only(top: 9, bottom: 2),
        child: Text.rich(
          TextSpan(text: t, children: [if (note != null) TextSpan(text: '  $note', style: tSmall.copyWith(color: PC.muted.pg, fontWeight: FontWeight.w400))]),
          style: tBody.copyWith(fontWeight: FontWeight.w800, color: Plain.on ? Plain.green : G.gold1.pg),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), ps = PStrings(st.lang);
    final exams = _all;
    Widget exam(PetExam e) {
      final on = _exams.contains(e.id);
      return Slab(
        key: ValueKey('exam_${e.id}'),
        label: ps.t('exam_short_${e.id}'),
        icon: on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
        selected: on,
        onTap: () => setState(() => on ? _exams.remove(e.id) : _exams.add(e.id)),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _label(st.s('नाम', 'Name'), st.s('(ज़रूरी नहीं) कोच इसी नाम से पुकारे', '(optional) the coach calls you by it')),
      SizedBox(
        height: MediaQuery.textScalerOf(context).scale(16) * 1.3 + 18,
        child: TextField(
          key: const ValueKey('pf_name'),
          controller: _name,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
          style: tBody.copyWith(fontSize: 16),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            hintText: st.s('अपना नाम लिखें', 'Type your name'),
            hintStyle: tBody.copyWith(color: PC.faint, fontWeight: FontWeight.w400),
          ),
        ),
      ),
      _label(st.s('लिंग', 'Gender'), st.s('मानक इसी से तय होते हैं', 'decides the standards')),
      SlabRow<String>(
        items: [('M', st.s('पुरुष', 'Male')), ('F', st.s('महिला', 'Female')), ('T', st.s('ट्रांसजेंडर', 'Transgender'))],
        value: _gender,
        height: 38,
        fontSize: 16,
        onPick: (g) => setState(() => _gender = g),
      ),
      _label(st.s('परीक्षा', 'Exams'), st.s('एक या ज़्यादा चुनें', 'choose one or more')),
      for (var i = 0; i < exams.length; i += 2)
        Row(children: [
          Expanded(child: exam(exams[i])),
          if (i + 1 < exams.length) ...[const SizedBox(width: 6), Expanded(child: exam(exams[i + 1]))],
        ]),
      const SizedBox(height: 12),
      OpBtn(key: const ValueKey('pf_save'), label: widget.action, icon: Icons.check_rounded, fontSize: 16, maxLines: 2, onTap: _ready ? _save : null),
      if (!_ready)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(st.s('लिंग और कम से कम एक परीक्षा चुनें', 'Choose your gender and at least one exam'), textAlign: TextAlign.center, style: tSmall.copyWith(color: PC.muted.pg)),
        ),
    ]);
  }
}

/// मेनू → मेरी जानकारी
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return AppPage(
      title: st.s('मेरी जानकारी', 'My details'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
        child: ProfileForm(
          action: st.s('सहेजें', 'Save'),
          onDone: () {
            toast(context, st.s('जानकारी सहेज ली', 'Details saved'));
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}
