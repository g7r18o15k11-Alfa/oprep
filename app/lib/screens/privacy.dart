// निजता और शर्तें — दौर 2 (जाँच-रिपोर्ट #21): पहले नीचे से खुलता सादा लंबा पाठ (bottom sheet, गोल ऊपरी कोने, बड़े
// अक्षरों की 25 पंक्तियाँ) — ऐप-रूप नहीं। अब पूरा पन्ना: सुनहरी शीर्ष-पट्टी, हर बात एक पतली एक-रंग पट्टी (अपने चिह्न के साथ),
// नीचे नीति/शर्तें/खाता-मिटाना के तिरछे लिंक। पाठ वही (strings: privacy_trial), केवल रूप नया।
import 'package:material_ui/material_ui.dart';

import '../core/flavor.dart';
import '../core/l10n.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';

Future<void> openPrivacy(BuildContext context) => Navigator.push(context, page(const PrivacyScreen()));

/// ऐप में दिखने वाला निजता-पाठ; फ़ोन की पहचान वाली पंक्तियाँ केवल वहाँ, जहाँ PRO और फ़्री महीना हैं (बाकी रूप वह नहीं भेजते), आख़िरी से पहले
String privacyText(S s) {
  final l = s.t('privacy_trial').split('\n');
  l.insertAll(l.length - 1, [s.t('privacy_ai')]);
  if (Flavor.shop) l.insertAll(l.length - 1, [s.t('privacy_phone'), s.t('privacy_pro_phone')]);
  return l.join('\n');
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  /// [privacyText] की पंक्तियों के क्रम में चिह्न + रंग (पंक्ति बढ़े तो आख़िरी चिह्न दोहराता है)
  static final _marks = <(IconData, Color)>[
    (Icons.person_rounded, G.green),
    (Icons.cloud_done_rounded, G.cyan),
    (Icons.block_rounded, G.green),
    (Icons.menu_book_rounded, G.amber),
    (Icons.directions_run_rounded, G.orange),
    (Icons.person_search_rounded, G.green),
    (Icons.forum_rounded, G.blue),
    (Icons.sports_kabaddi_rounded, G.violet),
    (Icons.notifications_rounded, G.blue),
    (Icons.mic_rounded, G.orange),
    (Icons.videocam_rounded, G.red),
    (Icons.blur_on_rounded, G.cyan),
    (Icons.account_circle_rounded, G.blue),
    (Icons.share_rounded, G.amber),
    (Icons.smart_toy_rounded, G.violet),
    if (Flavor.shop) ...[(Icons.fingerprint_rounded, G.cyan), (Icons.phonelink_lock_rounded, G.cyan)],
    (Icons.delete_forever_rounded, G.red),
  ];

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final lines = [
      for (final l in privacyText(s).split('\n'))
        if (l.trim().isNotEmpty) l.trim().replaceFirst(RegExp(r'^•\s*'), ''),
    ];
    return Scaffold(
      key: const ValueKey('privacy_screen'),
      appBar: GoldTitleBar(title: s.t('dr_privacy')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
        Row(children: [
          const KitIcon(Icons.verified_user_rounded, G.green, size: 34),
          const SizedBox(width: 10),
          Expanded(child: Text(s.t('privacy_t'), style: ts(17, w: FontWeight.w800, c: Plain.title(G.gold1), h: 1.2).pg)),
        ]),
        const SizedBox(height: 8),
        for (final (i, l) in lines.indexed)
          KitRow(
            key: ValueKey('privacy_line_$i'),
            icon: _marks[i < _marks.length ? i : _marks.length - 1].$1,
            color: _marks[i < _marks.length ? i : _marks.length - 1].$2,
            title: l,
            titleLines: 16, // छोटे फ़ोन और बड़े अक्षर पर भी निजता की कोई बात कटे नहीं
            plain: true,
          ),
        KitHead(s.t('pz_privacy_links')),
        for (final (label, url) in legalLinks(s))
          KitRow(
            key: ValueKey('info_link_$url'), // वही कुंजी जो पुराने sheet में (Play: ऐप में कानूनी लिंक)
            icon: Icons.open_in_new_rounded,
            color: G.gold2,
            title: label,
            onTap: () => openLink(context, url),
          ),
      ]),
    );
  }
}
