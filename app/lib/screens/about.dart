import 'package:material_ui/material_ui.dart';

import '../core/version.dart';
import '../widgets/common.dart';
import 'home.dart';

/// About — ALFA Academy का परिचय और संपर्क (निदेशक: एक About पेज; ऑफ़लाइन कोचिंग/फ़िज़िकल का प्रचार ठीक)
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget contact(IconData icon, String label, String value, String? url) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Box(
            onTap: url == null ? null : () => openLink(context, url),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(icon, color: C.gold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: tiny),
                  Text(value, style: body),
                ]),
              ),
              if (url != null) const Icon(Icons.open_in_new_rounded, color: C.muted, size: 18),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(s.t('about'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        Row(children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(18)),
            child: Text('OP', style: numStyle(26, color: C.bg)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('OPrep', style: numStyle(26)),
              Text('Powered by ALFA Academy · $appVersionLabel', key: const ValueKey('about_version'), style: small),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        // "हर हिस्सा अपने डिब्बे में" (निदेशक, 1 दिसंबर 2026): ALFA परिचय
        SectionBox(
          title: s.t('about_alfa_t'),
          margin: EdgeInsets.zero,
          child: Text(s.t('about_alfa_b'), style: const TextStyle(fontSize: 15.5, height: 1.55, color: C.text)),
        ),
        const SizedBox(height: 16),
        const CampusCard(),
        SectionTitle(s.t('contact')),
        contact(Icons.call_rounded, s.t('phone'), '9955150786', 'tel:9955150786'),
        contact(Icons.mail_rounded, s.t('email'), 'help@alfaacademy.in', 'mailto:help@alfaacademy.in'),
        contact(Icons.location_on_rounded, s.t('address'), s.t('address_v'), null),
        contact(Icons.language_rounded, s.t('website'), 'www.alfaacademy.in', 'https://www.alfaacademy.in'),
        contact(Icons.send_rounded, 'Telegram', 't.me/alfaacademykne', telegramUrl),
        const SizedBox(height: 10),
        Text(s.t('about_trial'), style: tiny),
      ]),
    );
  }
}
