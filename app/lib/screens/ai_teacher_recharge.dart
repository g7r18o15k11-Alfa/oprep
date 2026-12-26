// AI टीचर — रिचार्ज (रिले का 402): वही एक मानक भुगतान पन्ना, डाउट के पैक ऊपर (₹10 = 25, ₹20 = 50, ₹100 = 300; 30 दिन)।
// भुगतान पक्का होते ही पे-रिले डाउट ख़ुद जोड़ती है; Navigator.pop(context, जुड़े डाउट) से टीचर वहीं से आगे।
import 'package:material_ui/material_ui.dart';

import '../core/ai_teacher_api.dart';
import '../core/payment.dart';
import '../widgets/premium_gate.dart' show openPayDesk;
import 'pay_screen.dart';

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
  PayDesk? _desk;

  @override
  void dispose() {
    _desk?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: const ValueKey('ait_recharge'),
        child: PayScreen(
          desk: _desk ??= openPayDesk(context, rzp: widget.rzp, ait: widget.api),
          packsFirst: true,
          onPack: (n) => Navigator.pop(context, n),
          onPro: () => Navigator.pop(context),
        ),
      );
}
