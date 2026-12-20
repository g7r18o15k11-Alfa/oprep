// AI टीचर तक पहुँच (निदेशक, 19 दिसं): टीचर का असली चेहरा (चुना हुआ सर 'r' / मैम 'rf'), बैंगनी-गुलाबी "स्पेशल" रंग,
// तिरछे कटे कोने (गोल नहीं)। दो रूप:
// - [AiTeacherButton] — हर मुख्य टैब के ऊपरी हिस्से में छोटा चेहरा-बटन (TabHeader और "आज" का हेडर)।
// - [AiTeacherStrip] — साइड पैनल में सबसे ऊपर, "ग़लतियाँ और सुधार" के ठीक नीचे उभरी पट्टी।
// नोट्स-पाठक जैसे पूर्ण-स्क्रीन पढ़ाई-पन्नों में नहीं रखा (शांत पढ़ाई-क्षेत्र)। कोई लगातार एनिमेशन नहीं (गति-बजट)।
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
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.special1, Color(0xFFC2369A), G.special2]),
        shadows: GfxScope.lite(context) ? null : [BoxShadow(color: G.special2.withValues(alpha: .45), blurRadius: 9, spreadRadius: -2)],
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
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            child: Center(widthFactor: 1, child: b),
          ),
        ),
      ),
    );
  }
}

/// साइड पैनल की उभरी पट्टी: बड़ा चेहरा + "AI टीचर" + "कोई भी डाउट पूछो" + सुनहरा "पूछो ▶"
class AiTeacherStrip extends StatelessWidget {
  const AiTeacherStrip({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final teacher = aiTeacherOf(st);
    const shape = SlantBorder(slant: 10, both: false, side: BorderSide(color: G.gold2, width: 1.2));
    return Semantics(
      button: true,
      label: '${s.t('ait_title')} — ${s.t('aib_strip_s')}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Container(
            height: 52,
            padding: const EdgeInsets.fromLTRB(5, 4, 12, 4),
            decoration: ShapeDecoration(
              shape: shape,
              gradient: LinearGradient(colors: [G.special1, G.deep(G.special2, .7), const Color(0xFF1A1030)], stops: const [0, .5, 1]),
              shadows: GfxScope.lite(context) ? null : [BoxShadow(color: G.special2.withValues(alpha: .4), blurRadius: 12, spreadRadius: -3)],
            ),
            child: Row(children: [
              AiTeacherFace(teacher: teacher, size: 42),
              const SizedBox(width: 9),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('ait_title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, height: 1.1)),
                  Text(s.t('aib_strip_s'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11.5, color: G.gold1, height: 1.2)),
                ]),
              ),
              const SizedBox(width: 6),
              StripGo(color: G.gold2, label: s.t('aib_go')),
            ]),
          ),
        ),
      ),
    );
  }
}
