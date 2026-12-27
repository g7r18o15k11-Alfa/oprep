import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';

/// जो हिस्सा अभी तैयार नहीं — साफ़ "जल्द" (कोई नक़ली सामग्री नहीं)
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.titleKey, required this.bodyKey, required this.icon});
  final String titleKey, bodyKey;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t(titleKey))),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 30),
        Center(
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(shape: BoxShape.circle, color: C.limeDark, border: Border.all(color: C.lime, width: 2)), // oval-ok: सजावटी आइकन-गोला (बटन नहीं)
            child: Icon(icon, size: 56, color: C.lime),
          ),
        ),
        const SizedBox(height: 24),
        Center(child: Text(s.t(titleKey), style: h1, textAlign: TextAlign.center)),
        const SizedBox(height: 10),
        const Center(child: SoonTag()),
        const SizedBox(height: 18),
        Text(s.t(bodyKey), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: C.muted, height: 1.5)),
      ]),
    );
  }
}
