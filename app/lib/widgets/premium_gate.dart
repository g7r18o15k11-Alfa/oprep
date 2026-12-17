import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/premium.dart';
import 'common.dart';

/// true = आगे जाने दो। तंत्र बंद (Play build) या प्रीमियम चालू हो तो सीधे true; नहीं तो अनलॉक-पन्ना, और सफल अनलॉक पर true।
Future<bool> ensurePremium(BuildContext context) async {
  final p = Premium.instance;
  if (p.active()) return true;
  final ok = await Navigator.push<bool>(context, page(const PremiumScreen()));
  return ok == true;
}

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final _c = TextEditingController();
  String? _err;

  Future<void> _go() async {
    final r = await Premium.instance.unlock(_c.text);
    if (!mounted) return;
    if (r.ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _err = r.expired ? 'यह कोड पुराना हो चुका है' : 'कोड सही नहीं है');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Premium.instance;
    const plans = [('1 माह', '₹50'), ('6 माह', '₹250'), ('1 साल', '₹500'), ('लाइफ़टाइम', '₹1000')];
    return Scaffold(
      appBar: AppBar(title: const Text('प्रीमियम')),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
        const Text('हर विषय के पहले 2 टॉपिक मुफ़्त हैं। बाकी सब खोलने के लिए प्रीमियम लें।', style: TextStyle(fontSize: 16, height: 1.5, color: C.text)),
        const SizedBox(height: 14),
        for (final pl in plans)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [Expanded(child: Text(pl.$1, style: ts(15, w: FontWeight.w700))), Text(pl.$2, style: ts(15, w: FontWeight.w800))]),
          ),
        const Divider(height: 28),
        const Text('1. नीचे का UPI पर भुगतान करें:  8899582096@axl', style: TextStyle(fontSize: 15, height: 1.6, color: C.text)),
        const Text('2. भुगतान की रसीद और अपना ऐप-ID WhatsApp 9955150786 पर भेजें।', style: TextStyle(fontSize: 15, height: 1.6, color: C.text)),
        const Text('3. जो कोड मिले, यहाँ डालें।', style: TextStyle(fontSize: 15, height: 1.6, color: C.text)),
        const SizedBox(height: 12),
        Box(
          child: Row(children: [
            Expanded(child: Text('आपका ऐप-ID:  ${p.appIdShown}', style: ts(16, w: FontWeight.w800))),
            IconButton(
              tooltip: 'कॉपी',
              icon: const Icon(Icons.copy_rounded, size: 20),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: p.appIdShown));
                toast(context, 'ऐप-ID कॉपी हो गया');
              },
            ),
          ]),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('premium_code'),
          controller: _c,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(hintText: 'जैसे 270131-ABCD-EFGH', errorText: _err),
          onSubmitted: (_) => _go(),
        ),
        const SizedBox(height: 10),
        PrimaryBtn('खोलें', key: const ValueKey('premium_unlock'), icon: Icons.lock_open_rounded, onPressed: _go),
      ]),
    );
  }
}
