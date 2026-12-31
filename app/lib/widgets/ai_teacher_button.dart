// AI टीचर तक पहुँच (निदेशक, 19 दिसं): टीचर का असली चेहरा (चुना हुआ सर 'r' / मैम 'rf'), बैंगनी-गुलाबी "स्पेशल" रंग,
// तिरछे कटे कोने (गोल नहीं)। दो रूप:
// - [AiTeacherButton] — हर मुख्य टैब के ऊपरी हिस्से में छोटा चेहरा-बटन (TabHeader और "आज" का हेडर)।
// - [AiTeacherStrip] — साइड पैनल में सबसे ऊपर, "ग़लतियाँ और सुधार" के ठीक नीचे उभरी पट्टी।
// नोट्स-पाठक जैसे पूर्ण-स्क्रीन पढ़ाई-पन्नों में नहीं रखा (शांत पढ़ाई-क्षेत्र)। कोई लगातार एनिमेशन नहीं (गति-बजट)।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../screens/ai_teacher.dart';
import '../core/ai_teacher_api.dart' show AitKeys;
import '../core/app_state.dart' show AppState;
import 'common.dart';
import 'gfx/game.dart';

/// चुना हुआ टीचर (AI टीचर पन्ने वाला ही नियम: 'rf' = मैम, बाकी सब = सर)
String aiTeacherOf(AppState st) => st.store.prefs.getString(AitKeys.teacher) == 'rf' ? 'rf' : 'r';

/// AI टीचर पन्ना खोलें; लौटने पर [then] (टीचर बदला हो तो चेहरा नया दिखे)
Future<void> openAiTeacher(BuildContext context, {VoidCallback? then}) async {
  await Navigator.of(context).push(page(const AiTeacherScreen()));
  then?.call();
}

/// टीचर का चेहरा — तिरछे कटे कोने वाला फ़्रेम, सुनहरी बारीक किनार
class AiTeacherFace extends StatelessWidget {
  const AiTeacherFace({super.key, required this.teacher, this.size = 28, this.edge = G.gold2});
  final String teacher;
  final double size;
  final Color edge;
  @override
  Widget build(BuildContext context) {
    final cut = size * .22;
    return Container(
      key: ValueKey('ait_face_$teacher'),
      width: size,
      height: size,
      decoration: ShapeDecoration(shape: ChamferShape(cut: cut, side: BorderSide(color: edge, width: 1.3))),
      padding: const EdgeInsets.all(1.3),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: ChamferShape(cut: cut - .8)),
        child: Image.asset(aitFace(teacher), width: size, height: size, fit: BoxFit.cover, cacheWidth: 128, filterQuality: FilterQuality.medium),
      ),
    );
  }
}

/// ऊपरी पट्टी का छोटा AI-टीचर बटन: चेहरा + (जगह हो तो) "डाउट"। छूने का क्षेत्र ≥ 44×48।
class AiTeacherButton extends StatefulWidget {
  const AiTeacherButton({super.key, this.label = false, this.height = 34});

  /// चेहरे के बगल में छोटा शब्द ("डाउट") — तंग पंक्ति में false
  final bool label;
  final double height;
  @override
  State<AiTeacherButton> createState() => _AiTeacherButtonState();
}

class _AiTeacherButtonState extends State<AiTeacherButton> {
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final teacher = aiTeacherOf(st);
    final h = widget.height;
    const shape = SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.2));
    final b = Container(
      height: h,
      padding: EdgeInsets.fromLTRB(4, 2, widget.label ? 9 : 5, 2),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: const OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.special1, Duo(0xFFC2369A, 0xFFC2369A, 0xFF1457B8), G.special2]),
        shadows: GfxScope.lite(context) ? null : [OpGlow(color: G.special2.withValues(alpha: .45), blurRadius: 9, spreadRadius: -2)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AiTeacherFace(teacher: teacher, size: h - 6),
        if (widget.label) ...[
          const SizedBox(width: 5),
          Text(s.t('aib_btn'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: Colors.white, height: 1)),
        ],
      ]),
    );
    return Tooltip(
      message: s.t('aib_tip'),
      child: Semantics(
        button: true,
        label: s.t('aib_tip'),
        excludeSemantics: true,
        child: InkWell(
          key: const ValueKey('ai_teacher_btn'),
          customBorder: const ChamferShape(cut: 8),
          onTap: () => openAiTeacher(context, then: () {
            if (mounted) setState(() {});
          }),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: 44, minHeight: Plain.h(48)),
            child: Center(widthFactor: 1, child: b),
          ),
        ),
      ),
    );
  }
}

/// साइड पैनल की एक पट्टी के तीन बराबर हिस्से: AI टीचर · Study Bot · माइंड मैप (निदेशक, 27 दिसं 2026)।
/// ऊपर निशान, नीचे छोटा नाम, ताकि 320 चौड़ाई पर भी पाठ पूरा आए।
class AiPartBtn extends StatelessWidget {
  const AiPartBtn.teacher({super.key, required this.onTap}) : part = 0;
  const AiPartBtn.bot({super.key, required this.onTap}) : part = 1;
  const AiPartBtn.map({super.key, required this.onTap}) : part = 2;
  final int part;
  final VoidCallback onTap;

  static double get height => Plain.on ? 30 : 44;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final title = st.s.t(const ['lay_part_ait', 'lay_part_bot', 'lay_part_map'][part]);
    final shape = SlantBorder(slant: 8, side: BorderSide(color: const [Duo(0xFFFF9BE3, 0xFFB30582, 0xFF1457B8), Duo(0xFFFFF0B8, 0xFFFFF0B8, 0xFF1457B8), Duo(0xFF7FE3D4, 0xFF0A5A50, 0xFF1457B8)][part], width: 1.1));
    final ink = part == 1 ? G.onGold : Colors.white;
    Widget body = Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(9, 2, 9, 2),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: OpLinear(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            [Duo(0xFFB02A8E, 0xFFB02A8E, 0xFF1457B8), Duo(0xFF8A1F78, 0xFF8A1F78, 0xFF1457B8)],
            G.goldGrad,
            [Duo(0xFF0F766E, 0xFF0F766E, 0xFF1457B8), Duo(0xFF0A5A50, 0xFF0A5A50, 0xFF1457B8)],
          ][part],
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Flex(direction: Plain.on ? Axis.horizontal : Axis.vertical, mainAxisSize: MainAxisSize.min, children: [
          if (part == 0) AiTeacherFace(teacher: aiTeacherOf(st), size: 20) else Icon(part == 1 ? Icons.smart_toy_rounded : Icons.hub_rounded, size: 20, color: ink),
          const SizedBox(height: 4, width: 5),
          Text(title, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: ink, height: 1.15)),
        ]),
      ),
    );
    if (part == 1) body = ShimmerSweep(period: const Duration(milliseconds: 2800), strength: .5, shape: shape, child: body);
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: body),
    );
  }
}
