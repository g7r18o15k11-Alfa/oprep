// इनाम का चक्र (REPORT §6): छोटा लक्ष्य → तुरंत जवाब → इनाम → अगला लक्ष्य।
// popup सिर्फ़ असली पढ़ाई के बाद; पढ़ते समय कोई इफ़ेक्ट नहीं। कोई डर/डाँट वाला शब्द नहीं।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'share_card.dart';

import '../content/models.dart';
import '../engine/study_pick.dart';
import '../screens/launchers.dart';
import '../screens/notes.dart';
import '../screens/oneliners.dart';
import '../screens/test_runner.dart';
import 'common.dart';

/// "अभी कुछ नहीं" — छोटा चित्र + एक सादी लाइन
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text, this.illo = 'empty', this.action});
  final String text, illo;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Glass(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Illo(illo, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: ts(15, c: C.muted, h: 1.4)),
              if (action != null) ...[const SizedBox(height: 6), action!],
            ]),
          ),
        ]),
      );
}

/// ऊपर एक छोटी चमक-पट्टी ("शाबाश! 20 पूरे") — 1.8 सेकंड, अपने-आप जाती है
void showMilestone(BuildContext context, String text, {Color color = C.ol}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry e;
  e = OverlayEntry(
    builder: (c) => Positioned(
      top: MediaQuery.paddingOf(c).top + 64,
      left: 24,
      right: 24,
      child: IgnorePointer(child: _MilestoneBanner(text: text, color: color, onDone: () => e.remove())),
    ),
  );
  overlay.insert(e);
}

class _MilestoneBanner extends StatefulWidget {
  const _MilestoneBanner({required this.text, required this.color, required this.onDone});
  final String text;
  final Color color;
  final VoidCallback onDone;
  @override
  State<_MilestoneBanner> createState() => _MilestoneBannerState();
}

class _MilestoneBannerState extends State<_MilestoneBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward().whenComplete(widget.onDone);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _c.value;
          final o = t < .12 ? t / .12 : (t > .8 ? (1 - t) / .2 : 1.0);
          return Opacity(opacity: o.clamp(0, 1), child: Transform.translate(offset: Offset(0, -8 * (1 - o)), child: child));
        },
        child: Material(
          color: Colors.transparent,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: ShapeDecoration(
                shape: ChamferBorder(cut: 10, gradient: neonEdge(widget.color), width: 1.4),
                gradient: OpLinear(colors: [C.tint(widget.color, .30), const Duo(0xF0121722, 0xF0FFFDF6, 0xF0FFFFFF)]),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_awesome_rounded, color: widget.color, size: 20),
                const SizedBox(width: 8),
                Flexible(child: Text(widget.text, style: ts(16, w: FontWeight.w800, c: C.text))),
              ]),
            ),
            Positioned(left: -40, child: Sparkles(color: widget.color, size: 90, count: 10)),
          ]),
        ),
      );
}

/// इनाम-popup का ढाँचा: कटे कोने, सुनहरी किनार, ऊपर तारे, कण
class RewardPanel extends StatelessWidget {
  const RewardPanel({super.key, required this.children, this.stars = 3, this.lit = 1, this.color = C.gold});
  final List<Widget> children;

  /// कितने तारे दिखें / कितने चमकें (बीच वाला सबसे बड़ा)
  final int stars, lit;
  final Color color;
  @override
  Widget build(BuildContext context) {
    Widget star(double size, bool on) => Icon(Icons.star_rounded,
        size: size,
        color: on ? const Duo(0xFFF5C451, 0xFFE08A00, 0xFF1457B8) : const Duo(0xFF6B5420, 0xFFB3A375, 0xFFB9C4D3),
        shadows: on && !GfxScope.lite(context) ? [const OpTextGlow(color: Duo(0xAAF5C451, 0xAAF5C451, 0xAA1457B8), blurRadius: 18)] : null);
    return Dialog(
      backgroundColor: Colors.transparent, shape: Plain.on ? const RoundedRectangleBorder() : null,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          margin: const EdgeInsets.only(top: 34),
          padding: const EdgeInsets.fromLTRB(18, 54, 18, 12),
          decoration: ShapeDecoration(
            shape: ChamferBorder(cut: 18, gradient: neonEdge(color), width: 1.6),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(const Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA), color, .08)!, const Duo(0xFF14161C, 0xFFFFFDF6, 0xFFFFFFFF)]),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
        Positioned(top: -30, child: Sparkles(color: C.gold, size: 200, count: 22)),
        if (stars > 0)
          Positioned(
            top: 0,
            child: Breathe(
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (stars == 3) Padding(padding: const EdgeInsets.only(bottom: 4), child: star(44, lit >= 2)),
                star(78, lit >= 1),
                if (stars == 3) Padding(padding: const EdgeInsets.only(bottom: 4), child: star(44, lit >= 3)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// नोट्स पूरे (REPORT §6.1, v8): बड़ा तारा · "टॉपिक पढ़ लिया!" · +सिक्के · भाग 2/7 → 3/7 · पढ़ो→याद करो→परखो ·
/// मुख्य: "अब इसी के N वन-लाइनर" (न हों तो 10 प्रश्न / अगला टॉपिक) · "बाद में"
Future<void> showTopicComplete(BuildContext context, {required String exam, required Topic topic, required int coins, required (int, int) before, required (int, int) after}) {
  final st = AppScope.read(context);
  final s = st.s;
  final steps = pathDone(st.progress, exam, topic);
  final next = nextTopicInChapter(topic);
  final (label, icon, color, go) = topic.ol > 0
      ? (s.f('rw_next_ol', {'n': topic.ol}), Icons.bolt_rounded, C.ol, () => Navigator.pushReplacement(context, page(OneLinersScreen(exam: exam, subject: topic.chapter.subject, topic: topic))))
      : topic.q > 0
          ? (s.t('pk_test10'), Icons.play_arrow_rounded, C.mcq, () => startTest(context, () => Launch.topicPractice(st, exam, topic)))
          : next != null && next.hasNotes
              ? (s.t('rw_next_topic'), Icons.arrow_forward_rounded, C.notes, () => Navigator.pushReplacement(context, page(NotesScreen(exam: exam, topic: next))))
              : (s.t('ok'), Icons.check_rounded, C.notes, () {});
  return showDialog<void>(
    context: context,
    barrierColor: const Duo(0xCC05070B, 0xCC05070B, 0xCCF3F6FA),
    builder: (c) {
      final s = AppScope.of(c).s;
      return RewardPanel(
      color: C.gold,
      children: [
        Text(s.t('rw_topic_read'), key: const ValueKey('rw_topic_read'), textAlign: TextAlign.center, style: ts(26, w: FontWeight.w800, c: Plain.title(C.gold), h: 1.2)),
        const SizedBox(height: 4),
        Text(topic.name(st.lang), textAlign: TextAlign.center, style: ts(15, w: FontWeight.w700, c: C.text)),
        if (coins > 0) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.toll_rounded, color: C.gold, size: 24),
            const SizedBox(width: 6),
            Text(s.f('rw_coins', {'n': coins}), style: ts(22, w: FontWeight.w800, c: C.gold)),
          ]),
        ],
        if (after.$2 > 0) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(topic.chapter.name(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, w: FontWeight.w700, c: C.muted))),
            Text('${before.$1}/${before.$2} → ${after.$1}/${after.$2}', style: numStyle(15, color: C.notes)),
          ]),
          const SizedBox(height: 6),
          HudBar(value: after.$1 / after.$2, segments: after.$2.clamp(1, 16), color: C.notes, height: 10),
        ],
        const SizedBox(height: 10),
        PathTicks(done: steps, labels: [s.t('pk_path_1'), s.t('pk_path_2'), s.t('pk_path_3')]),
        const SizedBox(height: 14),
        PrimaryBtn(label, key: const ValueKey('rw_next'), icon: icon, color: color, onPressed: () {
          Navigator.pop(c);
          go();
        }),
        Center(child: LinkBtn(s.t('rw_later'), color: C.muted, chevron: false, onPressed: () => Navigator.pop(c))),
      ],
    );
    },
  );
}

/// वन-लाइनर set पूरा: तारे · "सेट पूरा!" · N दोहराए · "अब 10 प्रश्न से परखें"
/// [count] = इस बार सच में गिने वन-लाइनर; [uncounted] = बहुत जल्दी पलटने से न गिने (20 दिसं 2026: पहले पुष्टि हमेशा पूरे
/// set की संख्या कहती थी, गिनती चाहे 0 हुई हो)। नीचे आज के मिशन की असली प्रगति ("आज का मिशन: 50/50 ✔")।
Future<void> showSetComplete(BuildContext context, {required String exam, Topic? topic, required int count, int uncounted = 0}) {
  final st = AppScope.read(context);
  final canTest = topic != null && topic.q > 0;
  final ol = st.mission().where((m) => m.id == 'ol').firstOrNull;
  return showDialog<void>(
    context: context,
    barrierColor: const Duo(0xCC05070B, 0xCC05070B, 0xCCF3F6FA),
    builder: (c) {
      final s = AppScope.of(c).s;
      return RewardPanel(
      color: C.ol,
      lit: 3,
      children: [
        Text(s.t('rw_set_done'), key: const ValueKey('rw_set_done'), textAlign: TextAlign.center, style: ts(26, w: FontWeight.w800, c: Plain.title(C.gold), h: 1.2)),
        const SizedBox(height: 4),
        Text(s.f('rw_set_done_s', {'n': count}), textAlign: TextAlign.center, style: ts(15, w: FontWeight.w700)),
        if (uncounted > 0) ...[
          const SizedBox(height: 4),
          Text(s.f('aaj_ol_uncounted', {'n': uncounted}), key: const ValueKey('rw_ol_uncounted'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w700, c: C.red)),
        ],
        if (ol != null) ...[
          const SizedBox(height: 8),
          Row(
            key: const ValueKey('rw_ol_today'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (ol.done) ...[const Icon(Icons.check_rounded, color: C.green, size: 20), const SizedBox(width: 4)],
              Flexible(
                child: Text(s.f('aaj_ol_today', {'n': ol.progress, 't': ol.target}),
                    textAlign: TextAlign.center, style: ts(14, w: FontWeight.w800, c: ol.done ? C.green : C.gold)),
              ),
            ],
          ),
        ],
        if (topic != null) ...[
          const SizedBox(height: 12),
          Center(child: PathTicks(done: pathDone(st.progress, exam, topic), labels: [s.t('pk_path_1'), s.t('pk_path_2'), s.t('pk_path_3')])),
        ],
        const SizedBox(height: 14),
        if (canTest)
          PrimaryBtn(s.t('pk_test10'), key: const ValueKey('rw_next'), icon: Icons.task_alt_rounded, color: C.mcq, onPressed: () {
            Navigator.pop(c);
            unawaited(startTest(context, () => Launch.topicPractice(st, exam, topic)));
          })
        else
          PrimaryBtn(s.t('ok'), key: const ValueKey('rw_next'), icon: Icons.check_rounded, color: C.ol, onPressed: () => Navigator.pop(c)),
        if (canTest) Center(child: LinkBtn(s.t('rw_later'), color: C.muted, chevron: false, onPressed: () => Navigator.pop(c))),
      ],
    );
    },
  );
}

/// लगातार दिनों का पड़ाव (3/7/14/30/50/100) — पूरी स्क्रीन का जश्न, एक बार
const streakMilestones = [3, 7, 14, 30, 50, 100];

Future<void> showStreakCelebration(BuildContext context, int days) {
  final s = AppScope.read(context).s;
  AppScope.read(context).fb.levelUp();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: s.t('ok'),
    barrierColor: const Duo(0xEE05070B, 0xEE05070B, 0xEEF3F6FA),
    pageBuilder: (c, _, _) {
      final s = AppScope.of(c).s;
      return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(alignment: Alignment.center, children: [
                SizedBox(width: 260, height: 220, child: LightRays(color: C.physical.pg)),
                Sparkles(color: C.physical.pg, size: 240, count: 26),
                Breathe(child: Icon(Icons.local_fire_department_rounded, size: 120, color: C.physical.pg, shadows: const [OpTextGlow(color: Duo(0xAAFF9F43, 0xAAFF9F43, 0xAA1457B8), blurRadius: 30)])),
                Positioned(bottom: 26, child: Text('$days', style: numStyle(40, color: C.hi.pg))),
              ]),
              Text(s.f('streak_ms_t', {'n': days}), key: const ValueKey('streak_ms'), textAlign: TextAlign.center, style: ts(28, w: FontWeight.w800, c: Plain.title(C.gold.pg), h: 1.2)),
              const SizedBox(height: 8),
              Text(s.t('streak_ms_b'), textAlign: TextAlign.center, style: ts(16, c: C.text.pg, h: 1.45)),
              const SizedBox(height: 22),
              PrimaryBtn(s.t('streak_ms_go'), expand: false, icon: Icons.bolt_rounded, onPressed: () => Navigator.pop(c)),
              const SizedBox(height: 10),
              // v0.3.3 पड़ाव → शेयर-कार्ड
              TonalBtn(s.t('sc_share'), key: const ValueKey('streak_share'), expand: false, color: C.physical, icon: Icons.share_rounded, onPressed: () {
                Navigator.pop(c);
                shareAchievement(context, ShareAch.streak(days: days));
              }),
            ]),
          ),
        ),
      ),
    );
    },
  );
}
