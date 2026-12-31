import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

/// दो पंक्तियों का नाम-चिह्न: ALFA / फ़िज़िकल (Physical)
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, required this.lang, this.size = 17});
  final String lang;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: lang == 'en' ? 'ALFA PET Coach' : 'ALFA PET कोच',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ALFA',
                style: TextStyle(
                    fontFamily: 'SpaceGrotesk', fontSize: size * .66, fontWeight: FontWeight.w700, fontVariations: const [FontVariation('wght', 700)], letterSpacing: size * .16, height: 1.1, color: G.hi.pg)),
            Text(lang == 'en' ? 'PET Coach' : 'PET कोच',
                style: TextStyle(fontFamily: 'Mukta', fontSize: size, fontWeight: FontWeight.w800, height: 1.2, color: Plain.title(G.gold1.pg))),
          ]),
        ),
      );
}
