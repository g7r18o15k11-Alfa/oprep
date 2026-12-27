// Settings में सबसे नीचे: "PRO या डाउट का कोड है?" (केवल Direct)। ऐप दोबारा डालने पर पुराना PRO लौटाना, अकादमी का दिया PRO खोलना,
// या नया फ़ोन लेने पर AI टीचर के बचे डाउट वापस पाना (अनलॉकर का T-कोड; जाँच और गिनती AI-रिले पर)।
// भुगतान का रास्ता नहीं; भुगतान केवल Razorpay से (screens/pay_screen.dart)।
import 'package:oprep_style/plain.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ai_teacher_api.dart';
import '../core/premium.dart';
import 'common.dart';
import 'gfx/game.dart';

/// false = यह पंक्ति ऐप में कहीं नहीं (निदेशक मना करें तो केवल यही बदलें)
const kOldCodeRow = true;

class OldCodeRow extends StatelessWidget {
  const OldCodeRow({super.key});
  @override
  Widget build(BuildContext context) {
    if (!kOldCodeRow || !Premium.instance.enabled) return const SizedBox.shrink();
    final s = AppScope.of(context).s;
    return Center(
      child: TextButton(
        key: const ValueKey('old_code_row'),
        onPressed: () => showDialog<void>(context: context, builder: (_) => const _OldCodeDialog()),
        child: Text(s.t('oc_row'), style: ts(13.5, c: C.muted, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline, decorationColor: C.muted)),
      ),
    );
  }
}

class _OldCodeDialog extends StatefulWidget {
  const _OldCodeDialog();
  @override
  State<_OldCodeDialog> createState() => _OldCodeDialogState();
}

class _OldCodeDialogState extends State<_OldCodeDialog> {
  final _c = TextEditingController();
  String? _err;
  bool _busy = false;

  /// AI टीचर का रिचार्ज-कोड: T + पैक + तारीख़…; बाकी सब PRO के कोड
  static final _doubtCode = RegExp(r'^\s*T[A-Z]\W*\d{6}', caseSensitive: false);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy) return;
    if (_doubtCode.hasMatch(_c.text)) return _addDoubts();
    final s = AppScope.read(context).s;
    final r = await Premium.instance.unlock(_c.text);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _err = s.t(r.expired ? 'oc_expired' : 'oc_bad'));
      return;
    }
    Navigator.pop(context);
    toast(navigatorKey.currentContext ?? context, s.t('oc_ok'));
  }

  Future<void> _addDoubts() async {
    final st = AppScope.read(context), s = st.s;
    setState(() => _busy = true);
    final r = await AitApi(prefs: st.store.prefs, appId: Premium.instance.appId).redeem(_c.text);
    if (!mounted) return;
    if (!r.ok || r.json['ok'] != true) {
      setState(() {
        _busy = false;
        _err = s.t(!r.ok ? 'oc_net' : const {'used': 'oc_used', 'expired': 'oc_expired'}[r.json['reason']] ?? 'oc_bad');
      });
      return;
    }
    Navigator.pop(context);
    toast(navigatorKey.currentContext ?? context, s.f('ait_added', {'n': r.json['added'] ?? 0}));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Premium.instance;
    return Dialog(
      key: const ValueKey('old_code_dialog'),
      backgroundColor: const Duo(0xFF111631, 0xFFFFFDF6, 0xFFFFFFFF),
      shape: const ChamferShape(cut: 12, side: BorderSide(color: Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8), width: 1.4)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.t('oc_row'), textAlign: TextAlign.center, style: ts(18, w: FontWeight.w800, c: G.gold1, h: 1.2)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(s.f('oc_id', {'id': p.appIdShown}), style: ts(14, w: FontWeight.w700, c: C.muted))),
            IconButton(
              key: const ValueKey('old_code_copy'),
              tooltip: s.t('oc_copy'),
              icon: const Icon(Icons.copy_rounded, size: 20, color: G.gold1),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: p.appIdShown));
                HapticFeedback.selectionClick();
              },
            ),
          ]),
          TextField(
            key: const ValueKey('old_code_field'),
            controller: _c,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            style: ts(16, w: FontWeight.w700),
            decoration: InputDecoration(hintText: s.t('oc_hint'), errorText: _err, errorMaxLines: 2),
            onChanged: (_) {
              if (_err != null) setState(() => _err = null);
            },
            onSubmitted: (_) => _go(),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GameBtn(key: const ValueKey('old_code_cancel'), label: s.t('cancel'), kind: GameBtnKind.dark, onTap: () => Navigator.pop(context))),
            const SizedBox(width: 6),
            Expanded(child: GameBtn(key: const ValueKey('old_code_go'), label: s.t('oc_go'), icon: Icons.lock_open_rounded, onTap: _busy ? null : _go)),
          ]),
        ]),
      ),
    );
  }
}
