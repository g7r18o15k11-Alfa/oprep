import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../engine/qfilter.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/topic_picker.dart' show openStudyKind;
import 'shell.dart' show HomeShellState;
import 'launchers.dart';
import 'placement.dart';
import 'mcq_setup.dart';
import 'test_runner.dart';
import '../engine/study_pick.dart';

/// स्तर के निशान (emoji की जगह icon — हर फ़ोन/टेस्ट में एक जैसे दिखें)
IconData levelIcon(StudentLevel l) => switch (l) {
      StudentLevel.beginner => Icons.eco_rounded,
      StudentLevel.intermediate => Icons.menu_book_rounded,
      StudentLevel.advanced => Icons.local_fire_department_rounded,
    };

Color levelColor(StudentLevel l) => switch (l) {
      StudentLevel.beginner => C.green,
      StudentLevel.intermediate => C.blue,
      StudentLevel.advanced => C.orange,
    };

/// दौर 2 (निदेशक, 20 दिसं): पहले यहाँ "प्रश्न कैसे चाहिए?" शीट (कठिनाई + प्रकार) खुलती थी — अब **कोई बीच की शीट नहीं**:
/// सीधे साझा MCQ-सेटअप (mcq_setup.dart), जहाँ प्रकार और गिनती चुनते हैं। पुराने बुलाने वाले (टॉपिक/विषय पन्ने) वैसे ही चलें,
/// इसलिए नाम और तर्क वही; [counts]/[initial]/[n]/[kind]/[title] अब सेटअप ख़ुद तय करता है।
Future<void> startFiltered(
  BuildContext context, {
  required String exam,
  Future<TypeCounts>? counts,
  String? kind,
  String? title,
  String? subject,
  List<String>? topics,
  String? chapter,
  String? ref,
  bool pyqOnly = false,
  bool mistakes = false,
  int n = Launch.practicePool,
  QFilter? initial,
  String? pageTitle,
}) async {
  final st = AppScope.read(context);
  if (mistakes) return startMistakes(context, exam);
  if (pyqOnly) return openMcqSetup(context, McqSetup.pyq(exam, subject: subject), pageTitle: pageTitle ?? st.s.t('pyq_practice'));
  final Manifest m;
  try {
    m = await st.repo.manifest(exam);
  } catch (e) {
    debugPrint('startFiltered: $e');
    if (context.mounted) launchFailNote(context, missing: true);
    return;
  }
  if (!context.mounted) return;
  StudyPick? p;
  final t = topics == null || topics.isEmpty ? null : m.topicById[topics.first];
  final c = chapter == null ? null : m.chapterById[chapter];
  final sub = subject == null ? null : m.subject(subject);
  if (t != null) {
    p = StudyPick(subject: t.chapter.subject, chapter: t.chapter, topic: t, scope: PickScope.topic, tab: 2);
  } else if (c != null) {
    p = StudyPick(subject: c.subject, chapter: c, scope: PickScope.chapter, tab: 2);
  } else if (sub != null) {
    p = StudyPick(subject: sub, scope: PickScope.subject, tab: 2);
  }
  await openMcqSetup(context, McqSetup.scope(exam, p), pageTitle: pageTitle);
}

/// ग़लती-डायरी (पढ़ाई टैब की "ग़लतियाँ" पट्टी, साइड पैनल, आज, प्रगति): दबाते ही साझा सेटअप का **ग़लतियाँ-रूप** — केवल "किस तरह के
/// प्रश्न" (जिस प्रकार में ग़लती नहीं की वह फीका, "इसमें आपने ग़लती नहीं की") + गिनती + स्टार्ट। ग़लती ही नहीं = ख़ाली-पन्ना।
Future<void> startMistakes(BuildContext context, String exam, {String? subject, String? topic}) async {
  final st = AppScope.read(context);
  if (st.progress.openMistakes(exam).isEmpty) {
    // पहले सिर्फ़ "प्रश्न नहीं मिले" का toast — टूटा हुआ लगता था। अब साफ़ खाली-पन्ना + "MCQ खेलें"।
    await showMistakesEmpty(context);
    return;
  }
  // समीक्षा 09: खेल-पन्ने का शीर्षक "MCQ टेस्ट" (तीसरा नाम) नहीं — "ग़लतियों का अभ्यास"
  await openMcqSetup(context, McqSetup.mistakes(exam, subject: subject, topic: topic), pageTitle: st.s.t('mk_page_title'), tag: 'mistakes');
}

/// ग़लती-डायरी खाली: "अभी कोई ग़लती नहीं 🎉" + [MCQ खेलें] (पढ़ाई टैब → चुने टॉपिक का MCQ)
Future<void> showMistakesEmpty(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
      child: Padding(
        key: const ValueKey('mistakes_empty'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(shape: BoxShape.circle, color: C.tint(G.green, .25), border: Border.all(color: G.green, width: 1.5)), // oval-ok: सजावटी आइकन-गोला (बटन नहीं)
              child: const Icon(Icons.verified_rounded, color: G.green, size: 36),
            ),
          ),
          const SizedBox(height: 12),
          Text(s.t('mk_empty_t'), textAlign: TextAlign.center, maxLines: 2, style: ts(19, w: FontWeight.w800, h: 1.2)),
          const SizedBox(height: 6),
          Text(s.t('mk_empty_s'), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(14, c: C.muted, h: 1.35)),
          const SizedBox(height: 16),
          GameBtn(
            key: const ValueKey('mistakes_empty_mcq'),
            label: s.t('mk_empty_btn'),
            icon: Icons.play_arrow_rounded,
            onTap: () {
              Navigator.pop(c);
              final ctx = HomeShellState.current?.context ?? navigatorKey.currentContext ?? c;
              openStudyKind(ctx, 2);
            },
          ),
        ]),
      ),
    );
    },
  );
}

/// स्तर के तीन कार्ड (onboarding और "बदलें" दोनों में)
class LevelCards extends StatelessWidget {
  const LevelCards({super.key, required this.value, required this.onPick});
  final StudentLevel? value;
  final ValueChanged<StudentLevel> onPick;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(children: [
      for (final l in StudentLevel.values) ...[
        Box(
          key: ValueKey('level_${l.name}'),
          onTap: () => onPick(l),
          color: value == l ? C.mcqBg : C.card,
          border: value == l ? C.mcq : C.line,
          child: Row(children: [
            Container(
              width: 44,
              height: Plain.h(44),
              decoration: BoxDecoration(color: levelColor(l).withValues(alpha: .15), borderRadius: opRadius(12)),
              child: Icon(levelIcon(l), color: levelColor(l)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('lv_${l.name}'), style: h3),
                Text(s.t('lv_${l.name}_s'), style: small),
              ]),
            ),
            if (value == l) Icon(Icons.check_circle_rounded, color: Plain.on ? Plain.green : C.mcq),
          ]),
        ),
        const SizedBox(height: 10),
      ],
    ]);
  }
}

/// सेटिंग / फ़िल्टर-शीट से स्तर बदलें (कभी अपने-आप नहीं बदलता)
Future<void> showLevelPicker(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) {
        final st = AppScope.of(c);
        return SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
            Text(st.s.t('my_level'), style: h2),
            const SizedBox(height: 4),
            Text(st.s.t('lv_help'), style: small),
            const SizedBox(height: 12),
            LevelCards(
              value: st.profile.level == null ? null : st.level,
              onPick: (l) {
                st.setLevel(l);
                Navigator.pop(c);
              },
            ),
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: C.mcq),
              onPressed: () async {
                Navigator.pop(c);
                final l = await openPlacement(context);
                if (l != null) st.setLevel(l);
              },
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(st.s.t('pl_take')),
            ),
          ]),
        );
      },
    );
