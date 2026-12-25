// AI टीचर — रिचार्ज पन्ना (रिले का 402)। पैक: ₹10 = 25, ₹20 = 50, ₹100 = 300 डाउट (30 दिन)।
// निदेशक, 25 दिसं 2026: "सब अब रेज़रपे होगा" — UPI, WhatsApp और कोड का खाना हटा। भुगतान पक्का होते ही पे-रिले डाउट ख़ुद
// जोड़ती है (एक भुगतान = एक बार); बीच में नेट टूटे तो ऐप अगली बार ख़ुद जाँचता है ([RazorpayPay.recover])।
// Navigator.pop(context, जुड़े डाउट) — भुगतान पक्का होने पर।
import 'package:material_ui/material_ui.dart';

import '../core/ai_teacher_api.dart';
import '../core/payment.dart';
import '../core/premium.dart';
import '../core/razorpay_checkout.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/premium_gate.dart' show RzpCheckLink, RzpPayBlock;

class AitRechargeScreen extends StatefulWidget {
  const AitRechargeScreen({super.key, required this.api, required this.appId, this.rzp});
  final AitApi api;
  final String appId;

  /// टेस्ट: नक़ली रिले/checkout (null = असली)
  final RazorpayPay? rzp;
  @override
  State<AitRechargeScreen> createState() => _AitRechargeScreenState();
}

class _AitRechargeScreenState extends State<AitRechargeScreen> {
  DoubtPack _pack = kDoubtPacks[1];
  bool _busy = false;
  RzpResult? _res;
  RazorpayPay? _pay;
  RazorpayPay get _rzp => _pay ??= widget.rzp ??
      RazorpayPay(prefs: AppScope.read(context).store.prefs, appId: widget.appId, checkout: openRazorpayCheckout, redeem: (c) => Premium.instance.unlock(c));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _rzp.probe();
      if (mounted) setState(() {});
    });
  }

  Future<void> _run(Future<RzpResult?> Function() f) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _res = null;
    });
    final r = await f();
    if (!mounted) return;
    if (r != null && r.outcome == RzpOutcome.ok && r.added > 0) {
      Navigator.pop(context, r.added);
      return;
    }
    setState(() {
      _busy = false;
      _res = r;
    });
  }

  Future<void> _go() {
    final s = AppScope.read(context).s;
    return _run(() async {
      if (_rzp.up != true || !_rzp.packsUp) {
        await _rzp.probe();
        if (_rzp.up != true || !_rzp.packsUp) return const RzpResult(RzpOutcome.relayDown);
      }
      return _rzp.buyPack(_pack, description: s.f('ait_rc_pack', {'n': _pack.doubts}));
    });
  }

  Future<void> _check() {
    final s = AppScope.read(context).s;
    return _run(() async {
      final l = await _rzp.recover(always: true);
      final n = l.fold(0, (n, r) => n + r.added);
      if (n > 0) return RzpResult(RzpOutcome.ok, added: n);
      if (_rzp.pendingFor(pack: true)) return RzpResult(RzpOutcome.pending, paymentId: _rzp.pendingPaymentId);
      if (mounted) toast(context, s.t(_rzp.reached ? 'rzp_none' : 'rzp_net'));
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const body = TextStyle(fontFamily: 'Mukta', fontSize: 14.5, fontWeight: FontWeight.w600, color: G.text, height: 1.35);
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
              for (final (i, p) in kDoubtPacks.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: _PackCard(pack: p, selected: p.id == _pack.id, onTap: _busy ? null : () => setState(() => _pack = p))),
              ],
            ],
          ),
          const SizedBox(height: 14),
          RzpPayBlock(pay: _rzp, pack: true, busy: _busy, result: _res, rupees: _pack.rupees, head: s.t('ait_rc_h'), onPay: _go),
          const SizedBox(height: 10),
          RzpCheckLink(key: const ValueKey('rzp_check'), onTap: _busy ? null : _check),
        ],
      ),
    );
  }
}

/// एक पैक: पूरा कार्ड छूने लायक; चुना = सुनहरी किनार + ✔
class _PackCard extends StatelessWidget {
  const _PackCard({required this.pack, required this.selected, required this.onTap});
  final DoubtPack pack;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: ValueKey('ait_pack_${pack.rupees}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: GameCard(
          border: selected ? G.gold2 : G.line,
          pad: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('₹${pack.rupees}', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 22, fontWeight: FontWeight.w700, color: selected ? G.gold1 : G.text, height: 1.1)),
                  if (selected) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.check_circle_rounded, size: 17, color: G.gold2)),
                ]),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(s.f('ait_rc_pack', {'n': pack.doubts}), maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontSize: 14, fontWeight: FontWeight.w800, color: G.text, height: 1.25)),
              ),
              Text(s.t('ait_rc_days'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w600, color: G.muted, height: 1.2)),
            ],
          ),
        ),
      ),
    );
  }
}
