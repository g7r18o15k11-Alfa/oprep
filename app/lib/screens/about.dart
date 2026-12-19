import 'package:material_ui/material_ui.dart';

import '../core/version.dart';
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show ChamferShape;
import 'home.dart';

/// About — ALFA Academy का परिचय और संपर्क (निदेशक: एक About पेज; ऑफ़लाइन कोचिंग/फ़िज़िकल का प्रचार ठीक)
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final cat = st.master.catalog;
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
            decoration: const ShapeDecoration(color: C.gold, shape: ChamferShape(cut: 12)),
            child: Text('OP', style: numStyle(26, color: C.bg)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('OPrep', style: numStyle(26)),
              // सिपाही-ऐप (flavor constable)
              if (Flavor.isConstable) Text(s.t('flavor_bpc'), key: const ValueKey('about_flavor'), style: ts(16, w: FontWeight.w800, c: C.goldLight)),
              Text('Powered by ALFA Academy · $appVersionLabel', key: const ValueKey('about_version'), style: small),
              // सामग्री-संस्करण (पहले मास्टर बैंक के नीचे छात्रों को दिखता था) — अब सिर्फ़ यहाँ
              if (cat != null)
                Text(s.f('mb_data_version', {'v': cat.version, 'b': cat.bank}), key: const ValueKey('about_data_version'), style: tiny),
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
        // Play नीति (Misleading Claims / सरकारी जानकारी): सरकार/आयोग से संबद्ध नहीं — आधिकारिक स्रोत
        SectionBox(
          key: const ValueKey('about_notice'),
          title: s.t('about_notice_t'),
          icon: Icons.info_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(s.t(Flavor.isConstable ? 'about_notgov_bpc' : 'about_notgov'), style: const TextStyle(fontSize: 15.5, height: 1.55, color: C.text)),
            if (Flavor.isConstable) ...[
              const SizedBox(height: 10),
              KeyedSubtree(
                key: const ValueKey('about_official_site'),
                child: contact(Icons.account_balance_rounded, s.t('about_official_site'), 'csbc.bihar.gov.in', 'https://csbc.bihar.gov.in'),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        const CampusCard(),
        SectionTitle(s.t('contact')),
        contact(Icons.call_rounded, s.t('phone'), '9955150786', 'tel:9955150786'),
        contact(Icons.mail_rounded, s.t('email'), 'help@alfaacademy.in', 'mailto:help@alfaacademy.in'),
        contact(Icons.location_on_rounded, s.t('address'), s.t('address_v'), null),
        contact(Icons.language_rounded, s.t('website'), 'www.alfaacademy.in', 'https://www.alfaacademy.in'),
        contact(Icons.send_rounded, 'Telegram', 't.me/alfaacademykne', telegramUrl),
        // निजता नीति · शर्तें · खाता मिटाना (Play User Data नीति)
        for (final (i, (label, url)) in legalLinks(s).indexed)
          KeyedSubtree(
            key: ValueKey('about_legal_$i'),
            child: contact(const [Icons.lock_rounded, Icons.gavel_rounded, Icons.delete_forever_rounded][i], label, Uri.parse(url).host + Uri.parse(url).path, url),
          ),
        const SizedBox(height: 10),
        Text(s.t('about_trial'), style: tiny),
      ]),
    );
  }
}
