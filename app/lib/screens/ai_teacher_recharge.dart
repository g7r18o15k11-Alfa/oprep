// AI टीचर — रिचार्ज पन्ना (रिले का 402)। पैक: ₹10 = 25, ₹20 = 50, ₹100 = 300 डाउट (30 दिन) — refill_design.md §7।
// भुगतान UPI पर, रसीद + ऐप-ID WhatsApp पर (प्रीमियम-अनलॉक वाला ही नंबर), कोड यहाँ डालें → रिले /redeem।
// Navigator.pop(context, जुड़े डाउट) — सफल कोड पर।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ai_teacher_api.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import 'home.dart' show whatsappUrl;

const aitUpi = '8899582096@axl';

/// (₹, डाउट) — 30 दिन
const aitPacks = [(10, 25), (20, 50), (100, 300)];

class AitRechargeScreen extends StatefulWidget {
  const AitRechargeScreen({super.key, required this.api, required this.appId});
  final AitApi api;
  final String appId;
  @override
  State<AitRechargeScreen> createState() => _AitRechargeScreenState();
}

class _AitRechargeScreenState extends State<AitRechargeScreen> {
  final _c = TextEditingController();
  String? _err;
  bool _busy = false;

  String get _idShown {
    final a = widget.appId.replaceAll('-', '');
    return a.length == 8 ? '${a.substring(0, 4)}-${a.substring(4)}' : a;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    if (_c.text.trim().length < 6 || _busy) return;
    final s = AppScope.read(context).s;
    setState(() {
      _busy = true;
      _err = null;
    });
    final r = await widget.api.redeem(_c.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok && r.json['ok'] == true) {
      final n = r.json['added'] is num ? (r.json['added'] as num).toInt() : 0;
      Navigator.pop(context, n > 0 ? n : 1);
      return;
    }
    final key = r.ok
        ? switch ('${r.json['reason']}') {
            'used' => 'ait_rc_used',
            'expired' => 'ait_rc_expired',
            'other_device' => 'ait_rc_other',
            _ => 'ait_rc_bad',
          }
        : switch (r.status) {
            429 => 'ait_e429',
            503 => 'ait_e503',
            -1 => 'ait_soon',
            0 => 'ait_enet',
            _ => 'ait_eother',
          };
    setState(() => _err = s.t(key));
  }

  void _copy(String v) {
    Clipboard.setData(ClipboardData(text: v));
    toast(context, AppScope.read(context).s.t('ait_copied'));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const body = TextStyle(fontFamily: 'Mukta', fontSize: 14.5, fontWeight: FontWeight.w600, color: G.text, height: 1.35);
    const head = TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w800, color: G.gold1, height: 1.3);
    Widget copyRow(String k, String label, String value) => Container(
      key: ValueKey(k),
      height: 48,
      padding: const EdgeInsets.only(left: 10),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 8, side: BorderSide(color: Color(0xFF34406E))),
        color: Color(0xFF10152B),
      ),
      child: Row(
        children: [
          if (label.isNotEmpty)
            Text(
              '$label  ',
              style: const TextStyle(fontFamily: 'Mukta', fontSize: 13, fontWeight: FontWeight.w600, color: G.muted),
            ),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w700, color: G.text),
            ),
          ),
          IconButton(
            key: ValueKey('${k}_copy'),
            tooltip: s.t('ait_copy'),
            icon: const Icon(Icons.copy_rounded, size: 20, color: G.cyan),
            onPressed: () => _copy(value),
          ),
        ],
      ),
    );
    return Scaffold(
      key: const ValueKey('ait_recharge'),
      backgroundColor: G.bg,
      appBar: AppBar(title: GameTitle(s.t('ait_rc_t'), size: 19)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        children: [
          Text(s.t('ait_rc_s'), style: body),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < aitPacks.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: GameCard(
                    key: ValueKey('ait_pack_${aitPacks[i].$1}'),
                    border: i == 1 ? G.gold2 : G.line,
                    pad: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                    child: Column(
                      children: [
                        Text(
                          '₹${aitPacks[i].$1}',
                          style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 22, fontWeight: FontWeight.w700, color: G.gold1, height: 1.1),
                        ),
                        Text(
                          s.f('ait_rc_pack', {'n': aitPacks[i].$2}),
                          maxLines: 1,
                          style: const TextStyle(fontFamily: 'Mukta', fontSize: 14, fontWeight: FontWeight.w800, color: G.text, height: 1.25),
                        ),
                        Text(
                          s.t('ait_rc_days'),
                          style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w600, color: G.muted, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(s.t('ait_rc_step1'), style: head),
          const SizedBox(height: 4),
          copyRow('ait_upi', 'UPI', aitUpi),
          const SizedBox(height: 12),
          Text(s.t('ait_rc_step2'), style: head),
          const SizedBox(height: 4),
          copyRow('ait_appid', s.t('ait_rc_appid'), _idShown),
          const SizedBox(height: 4),
          GameBtn(
            key: const ValueKey('ait_wa'),
            label: s.t('ait_rc_wa'),
            icon: Icons.chat_rounded,
            kind: GameBtnKind.accent,
            color: const Color(0xFF1FA855),
            height: 44,
            onTap: () => openLink(context, '$whatsappUrl?text=${Uri.encodeComponent(s.f('ait_rc_wa_text', {'id': _idShown}))}'),
          ),
          const SizedBox(height: 12),
          Text(s.t('ait_rc_step3'), style: head),
          const SizedBox(height: 4),
          TextField(
            key: const ValueKey('ait_code'),
            controller: _c,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w700, color: G.text),
            decoration: InputDecoration(hintText: s.t('ait_rc_code_hint'), errorText: _err, errorMaxLines: 2),
            onSubmitted: (_) => _redeem(),
          ),
          const SizedBox(height: 6),
          GameBtn(key: const ValueKey('ait_redeem'), label: s.t('ait_rc_redeem'), icon: Icons.vpn_key_rounded, height: 46, onTap: _busy ? null : _redeem),
        ],
      ),
    );
  }
}
