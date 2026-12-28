// भुगतान की रसीद: पन्ने पर दिखती है और तस्वीर बनकर भेजी/सहेजी जा सकती है। केवल वही जो रिले ने दिया (नाम, फ़ोन, ईमेल नहीं)।
// यह GST का बिल नहीं है, इसलिए नीचे साफ़ लिखा है।
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/payment.dart';
import '../core/premium.dart' show Premium;
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import 'pay_screen.dart';

Future<void> showPayReceipt(BuildContext context, PayItem it) => showDialog<void>(context: context, barrierColor: const Color(0xB3000000), builder: (_) => PayReceipt(it));

class PayReceipt extends StatefulWidget {
  const PayReceipt(this.item, {super.key});
  final PayItem item;
  @override
  State<PayReceipt> createState() => _PayReceiptState();
}

class _PayReceiptState extends State<PayReceipt> {
  final _k = GlobalKey();

  Future<void> _share() async {
    final fail = AppScope.read(context).s.t('ait_eother');
    try {
      final img = await (_k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final f = File('${(await getTemporaryDirectory()).path}/OPrep_receipt_${widget.item.paymentId}.png');
      await f.writeAsBytes(png!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
    } catch (_) {
      if (mounted) toast(context, fail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), s = st.s, it = widget.item;
    const ink = Color(0xFF14192E), soft = Color(0xFF5B6480), gold = Color(0xFFB57A0A);
    TextStyle t(double z, {Color c = ink, FontWeight w = FontWeight.w700}) => TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk'], fontSize: z, fontWeight: w, color: c, height: 1.3);
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a, style: t(12.5, c: soft, w: FontWeight.w600)),
            const SizedBox(width: 12),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(b, maxLines: 1, style: t(13)))),
          ]),
        );
    return Dialog(
      shape: const ChamferShape(fixed: true, cut: 14, side: BorderSide(color: Color(0xFF8A6A1E), width: 1.2)),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepaintBoundary(
            key: _k,
            child: Container(
              key: const ValueKey('pay_receipt'),
              decoration: const ShapeDecoration(shape: ChamferShape(fixed: true, cut: 14, side: BorderSide(color: G.fixGold, width: 2)), color: Color(0xFFFFFDF6)),
              clipBehavior: Clip.antiAlias,
              child: Stack(children: [
                Positioned.fill(
                  child: Center(
                    child: Transform.rotate(
                      angle: -.42,
                      child: FittedBox(child: Text('ALFA ACADEMY', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: 2, color: gold.withValues(alpha: .09)))),
                    ),
                  ),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
                    decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.fixGrad)),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('ALFA ACADEMY', style: t(17, c: G.fixInk, w: FontWeight.w800)),
                          Text('OPrep · ${s.t('pay_rc_h')}', style: t(12.5, c: G.fixInk)),
                        ]),
                      ),
                      const Icon(Icons.verified_rounded, size: 30, color: G.fixInk),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (it.rupees > 0) Text('₹${it.rupees}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 34, fontWeight: FontWeight.w700, color: ink, height: 1.15)),
                      Text(s.t('pay_rc_ok'), textAlign: TextAlign.center, style: t(14, c: const Color(0xFF14803F), w: FontWeight.w800)),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Divider(height: 1, color: Color(0xFFE3D6B0))),
                      row(s.t('pay_rc_item'), '${payPlanName(s, it.plan, added: it.added)}${it.both && it.packRupees > 0 ? '  ·  ₹${it.rupees - it.packRupees}' : ''}'),
                      if (it.exp.isNotEmpty) row(s.t('pay_rc_till'), proExpText(it.exp, st.lang)),
                      if (it.isPack) row(s.t('pay_rc_till'), s.t('ait_rc_days')),
                      if (it.both) ...[
                        row(s.t('pay_rc_with'), '${payPlanName(s, it.pack, added: it.added)}${it.packRupees > 0 ? '  ·  ₹${it.packRupees}' : ''}'),
                        row(s.t('pay_rc_till'), s.t('ait_rc_days')),
                      ],
                      row(s.t('pay_rc_at'), payDate(s, it.at)),
                      row('Payment ID', it.paymentId),
                      if (it.orderId.isNotEmpty && !it.play) row('Order ID', it.orderId),
                      row(s.t('pay_rc_app'), Premium.instance.appIdShown),
                      row(s.t('pay_rc_by'), it.play ? 'Google Play' : 'Razorpay'),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Divider(height: 1, color: Color(0xFFE3D6B0))),
                      Text('ALFA Academy, Insan School Campus\nKishanganj, Bihar 855107', textAlign: TextAlign.center, style: t(11.5, c: soft, w: FontWeight.w600)),
                      Text(s.t('pay_rc_note'), textAlign: TextAlign.center, style: t(11.5, c: soft, w: FontWeight.w600)),
                    ]),
                  ),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: GameBtn(fixed: true, key: const ValueKey('pay_rc_share'), label: s.t('pay_rc_share'), icon: Icons.share_rounded, onTap: _share)),
            const SizedBox(width: 4),
            Expanded(child: GameBtn(fixed: true, key: const ValueKey('pay_rc_close'), kind: GameBtnKind.light, label: s.t('ait_close'), icon: Icons.close_rounded, onTap: () => Navigator.pop(context))),
          ]),
        ]),
      ),
    );
  }
}
