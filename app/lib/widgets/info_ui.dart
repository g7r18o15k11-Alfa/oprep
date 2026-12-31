// v0.3.8: "नौकरी की पूरी जानकारी" और "सिलेबस" के साझा टुकड़े — स्रोत-पंक्ति, दूसरे स्रोत का बिल्ला, पंक्तियाँ।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../data/job_info_data.dart';
import 'common.dart';

/// "स्रोत: csbc.bihar.gov.in · देखें ›" — छूने पर स्रोत खुलता है (≥40 dp)
class SourceLine extends StatelessWidget {
  const SourceLine(this.url, {super.key, this.label});
  final String url;

  /// host की जगह कुछ और दिखाना हो (जैसे "सूचना-पत्र (PDF)")
  final String? label;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Semantics(
      link: true,
      child: InkWell(
        borderRadius: opRadius(8),
        onTap: () => openLink(context, url),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: Plain.h(40)),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                s.f('c8_src', {'s': label ?? infoHost(url)}),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ts(13, w: FontWeight.w700, c: C.blue, h: 1.3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "दूसरा स्रोत — सरकारी पुष्टि बाकी" (नारंगी)
class SecondaryNote extends StatelessWidget {
  const SecondaryNote({super.key});
  @override
  Widget build(BuildContext context) =>
      Tag(AppScope.of(context).s.t('c8_sec2'), color: C.orange, bg: C.orangeBg, icon: Icons.info_outline_rounded);
}

/// एक पंक्ति: ऊपर छोटा शीर्षक (muted), नीचे मान — 320 dp पर भी पूरा पढ़ा जाए
class InfoRowView extends StatelessWidget {
  const InfoRowView(this.row, {super.key, required this.lang});
  final InfoRow row;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final l = row.label;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: l == null
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 8, right: 8), child: Icon(Icons.circle, size: 6, color: C.gold)),
              Expanded(child: Text(row.value.of(lang), style: ts(15, c: C.text, h: 1.45))),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(l.of(lang), style: ts(13, w: FontWeight.w800, c: C.muted, h: 1.25)),
              const SizedBox(height: 2),
              Text(row.value.of(lang), style: ts(15.5, w: FontWeight.w600, c: C.text, h: 1.4)),
            ]),
    );
  }
}

/// एक हिस्सा: पंक्तियाँ (बीच में पतली रेखा) + दूसरे स्रोत का बिल्ला + स्रोत-पंक्ति
class InfoPartView extends StatelessWidget {
  const InfoPartView(this.part, {super.key, required this.lang});
  final InfoPart part;
  final String lang;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        BoxRows(children: [for (final r in part.rows) InfoRowView(r, lang: lang)]),
        if (part.secondary) ...[const SizedBox(height: 4), const Align(alignment: Alignment.centerLeft, child: SecondaryNote())],
        if (part.src != null) SourceLine(part.src!, key: ValueKey('src_${part.id}_${part.src.hashCode}')),
      ]);
}

/// छात्र की परीक्षा की आधिकारिक सूचना हमने जाँची नहीं: साफ़ कहो, नीचे दिख रही दूसरी परीक्षा को उसकी न समझे
class NotCheckedNote extends StatelessWidget {
  const NotCheckedNote({super.key, required this.exam, required this.showing});
  final String exam, showing;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return SectionBox(
      key: const ValueKey('info_not_checked'),
      margin: const EdgeInsets.only(bottom: Bx.gap),
      tone: C.jobs,
      child: Text(s.f('c8_not_checked', {'exam': s.t('exam_short_$exam'), 'shown': showing}), style: const TextStyle(fontSize: 14.5, height: 1.4)),
    );
  }
}
