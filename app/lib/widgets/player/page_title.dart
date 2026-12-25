// हर मुख्य पन्ने का बड़ा, बीच का शीर्षक (निदेशक: "स्टडी एरिया" सुनहरी पट्टी में, बीच में; बड़ा पर कॉम्पैक्ट ऊँचाई) और
// उसके ठीक नीचे की साझा औज़ार-पंक्ति (आवाज़ · AI टीचर · 🔥 · घंटी · भाषा) — आइकन शीर्षक के बग़ल में नहीं।
import 'package:material_ui/material_ui.dart';

import '../../screens/home.dart' show LangDropChip, StreakFlame;
import '../../screens/inbox.dart' show NotifyBell;
import '../ai_teacher_button.dart' show AiTeacherButton;
import '../common.dart';
import '../gfx/game.dart';
import '../voice_button.dart';

/// बड़ा बीच का शीर्षक — सुनहरी तिरछी पट्टी (ऊँचाई [height] ≈ 40 dp), नाम लंबा हो तो अक्षर 24 → 17 तक छोटे।
/// [subtitle] = पट्टी के नीचे एक पतली पंक्ति (ज़रूरत हो तभी; निदेशक: कम शब्द)। [trailingRow] = उसके नीचे (जैसे [PageToolsRow])।
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.trailingRow, this.color});
  final String title;
  final String? subtitle;
  final Widget? trailingRow;

  /// पट्टी के किनारे की चमक का रंग (null = सुनहरा)
  final Color? color;

  static const double height = 40;

  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 14, side: BorderSide(color: G.goldLip, width: 1.2));
    final edge = color ?? G.gold2;
    final strip = Container(
      key: const ValueKey('page_title'),
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
        shadows: GfxScope.lite(context) ? null : [BoxShadow(color: edge.withValues(alpha: .45), blurRadius: 10), const BoxShadow(color: G.goldLip, offset: Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: LayoutBuilder(builder: (context, box) {
        TextStyle st(double f) => TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: f, color: G.onGold, height: 1.1, letterSpacing: .4);
        var f = 24.0;
        while (f > 17) {
          final tp = TextPainter(text: TextSpan(text: title, style: st(f)), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context), maxLines: 1)
            ..layout(maxWidth: box.maxWidth);
          if (!tp.didExceedMaxLines) break;
          f -= 1;
        }
        return Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown, // तंग फ़ोन पर नाम "…" से कटे नहीं
            child: Text(title, key: const ValueKey('tab_title'), maxLines: 1, textAlign: TextAlign.center, style: st(f)),
          ),
        );
      }),
    );
    if (subtitle == null && trailingRow == null) return strip;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      strip,
      if (subtitle != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 3, 12, 0),
          child: Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: G.muted, height: 1.2)),
        ),
      ?trailingRow,
    ]);
  }
}

/// शीर्षक के नीचे की साझा पंक्ति (44 dp — छूने का क्षेत्र): बाएँ 🔊 (आवाज़ से मार्गदर्शन) + AI टीचर · दाएँ 🔥 (लगातार दिन, [streak]) · 🔔 · भाषा।
class PageToolsRow extends StatelessWidget {
  const PageToolsRow({super.key, this.voiceId, this.streak = false, this.aiTeacher = true});

  /// आवाज़-मार्गदर्शन की क्लिप (VoiceGuide.allIds) — null = 🔊 नहीं
  final String? voiceId;

  /// 🔥 लगातार दिन दिखे (आज टैब)
  final bool streak;
  final bool aiTeacher;

  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final n = st.streak;
    return SizedBox(
      key: const ValueKey('page_tools'),
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          if (voiceId != null) VoiceReplayButton(voiceId!, size: 28, minWidth: 40, minHeight: 44),
          if (aiTeacher) ...[const SizedBox(width: 2), AiTeacherButton(label: w >= 340, height: 32)],
          const Spacer(),
          Flexible(
            flex: 20,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (streak && n > 0) ...[
                  Container(
                    key: const ValueKey('home_streak'),
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: ShapeDecoration(
                      shape: const SlantBorder(slant: 6, side: BorderSide(color: G.orange, width: 1.2)),
                      gradient: LinearGradient(colors: [G.deep(G.orange, .5), G.s1]),
                    ),
                    child: StreakFlame(streak: n, studiedToday: st.tracker.todaySeconds > 0, evening: st.now.hour >= 18),
                  ),
                  const SizedBox(width: 4),
                ],
                const NotifyBell(size: 34),
                const SizedBox(width: 2),
                LangDropChip(compact: w < 360),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
