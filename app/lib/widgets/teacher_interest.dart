// "क्या आप पढ़ाते हैं? शिक्षक मोड जल्द आ रहा है" (निदेशक, 27 दिसं 2026: "पेमेंट वाले पेज में ही जो एज ए टीचर ऐड होना चाहते हैं
// उनके लिए ऑप्शन दीजिए")। शिक्षक मोड अभी बना नहीं: न दाम, न तारीख़, न "ऐप में सूचना मिलेगी" जैसा वादा। छूने पर खुलता है;
// नाम, विषय, परीक्षा अकादमी के WhatsApp पर भरे संदेश में जाते हैं, ऐप या सर्वर में कहीं नहीं रखे जाते।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'gfx/game.dart';
import 'pay_ui.dart';

class TeacherInterest extends StatefulWidget {
  const TeacherInterest({super.key, required this.send});

  /// अकादमी के WhatsApp पर भरा संदेश ([PayDesk.sendMessage]); false = इस फ़ोन में WhatsApp नहीं
  final Future<bool> Function(String text, {String subject, bool mail}) send;
  @override
  State<TeacherInterest> createState() => _TeacherInterestState();
}

class _TeacherInterestState extends State<TeacherInterest> {
  final _name = TextEditingController(), _subject = TextEditingController(), _exam = TextEditingController();
  bool _open = false, _busy = false, _sent = false, _noWa = false;

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _exam.dispose();
    super.dispose();
  }

  void _toggle() => setState(() {
        _open = !_open;
        if (_open && _exam.text.isEmpty) {
          final st = AppScope.read(context);
          _exam.text = st.examName(st.exam);
        }
      });

  Future<void> _send({bool mail = false}) async {
    final s = AppScope.read(context).s;
    final v = [for (final c in [_name, _subject, _exam]) c.text.trim()];
    if (v.any((x) => x.isEmpty)) return toast(context, s.t('ti_need'));
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final head = s.t('ti_m_head');
    final ok = await widget.send('$head\n${s.f('ti_m', {'n': v[0], 's': v[1], 'e': v[2]})}', subject: head, mail: mail);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = ok && !mail;
      _noWa = !ok && !mail;
    });
    if (!ok && mail) toast(context, s.t('pay_no_mail'));
  }

  Widget _field(String key, TextEditingController c, String hint) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: TextField(
          key: ValueKey(key),
          controller: c,
          maxLength: 60,
          cursorColor: PayInk.gold,
          textInputAction: TextInputAction.next,
          style: payText(14.5, w: FontWeight.w600),
          decoration: InputDecoration(
            labelText: hint,
            labelStyle: payText(14, color: PayInk.soft, w: FontWeight.w600),
            counterText: '',
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            enabledBorder: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(4)), borderSide: BorderSide(color: PayInk.line, width: 1.2)),
            focusedBorder: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(4)), borderSide: BorderSide(color: PayInk.gold, width: 1.8)),
            contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return PayCard(
      key: const ValueKey('teacher_interest'),
      border: PayInk.navy,
      pad: const EdgeInsets.fromLTRB(10, 0, 8, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: _open,
          child: OpGesture(
            key: const ValueKey('ti_head'),
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: Plain.h(46)),
              child: Row(children: [
                const Icon(Icons.co_present_rounded, size: 22, color: PayInk.navy),
                const SizedBox(width: 8),
                Expanded(child: Text(s.t('ti_h'), style: payText(14.5, color: PayInk.navy, w: FontWeight.w800, h: 1.2))),
                Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 24, color: PayInk.navy),
              ]),
            ),
          ),
        ),
        if (_open) ...[
          for (final (i, ic) in const [Icons.group_add_rounded, Icons.fact_check_rounded, Icons.insights_rounded, Icons.cast_for_education_rounded].indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 1), child: Icon(ic, size: 18, color: PayInk.teal)),
                const SizedBox(width: 8),
                Expanded(child: Text(s.t('ti_${i + 1}'), style: payText(13.5, w: FontWeight.w600, h: 1.3))),
              ]),
            ),
          Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(s.t('ti_18'), key: const ValueKey('ti_18'), style: payText(13, color: PayInk.red))),
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s.t('ti_soon'), key: const ValueKey('ti_soon'), style: payText(13, color: PayInk.soft, w: FontWeight.w600))),
          _field('ti_name', _name, s.t('ti_name')),
          _field('ti_subject', _subject, s.t('ti_subject')),
          _field('ti_exam', _exam, s.t('ti_exam')),
          GameBtn(key: const ValueKey('ti_send'), label: s.t('ti_send'), icon: Icons.chat_rounded, height: 40, onTap: _busy ? null : _send),
          if (_sent) Padding(padding: const EdgeInsets.only(top: 5), child: Text(s.t('ti_sent'), key: const ValueKey('ti_sent'), style: payText(13, color: PayInk.green))),
          if (_noWa) ...[
            Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(s.t('pay_no_wa'), key: const ValueKey('ti_no_wa'), style: payText(13, color: PayInk.red))),
            GameBtn(key: const ValueKey('ti_mail'), kind: GameBtnKind.light, icon: Icons.mail_rounded, label: s.t('pay_mail'), onTap: _busy ? null : () => _send(mail: true)),
          ],
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}
