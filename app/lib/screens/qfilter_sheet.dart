import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../engine/qfilter.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/topic_picker.dart' show openStudyKind;
import 'shell.dart' show HomeShellState;
import 'launchers.dart';
import 'placement.dart';
import 'test_runner.dart';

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

/// प्रश्न-स्तर का रंग (1 आसान · 2 मध्यम · 3 कठिन)
Color dfColor(int df) => switch (df) { 1 => C.green, 2 => C.yellow, _ => C.red };

/// "प्रश्न कैसे चाहिए?" दिखाकर फ़िल्टर वाला अभ्यास शुरू करें
Future<void> startFiltered(
  BuildContext context, {
  required String exam,
  required Future<TypeCounts> counts,
  required String kind,
  required String title,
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
  // ग़लती-डायरी: sheet के ऊपर लाल शीर्षक — पता रहे कि ये अपनी ग़लतियाँ हैं (पहले सिर्फ़ आम "कैसे प्रश्न चाहिए?")
  final f = await showQFilterSheet(context, exam: exam, counts: counts, initial: initial, heading: mistakes ? title : null);
  if (f == null || !context.mounted) return;
  // v0.3.7: उपलब्ध (इसी स्तर/प्रकार के) प्रश्न तक ही लाएँ — कितने करने हैं, यह खेल के शुरू-पन्ने पर (पहले से 10)
  final avail = countFor(await counts, types: f.types, level: f.level);
  final pool = avail > 0 ? avail.clamp(1, n) : n;
  if (!context.mounted) return;
  await startTest(
      context,
      () => Launch.filtered(st, exam,
          kind: kind, title: title, filter: f, subject: subject, topics: topics, chapter: chapter, ref: ref, pyqOnly: pyqOnly, mistakes: mistakes, n: pool)
          .then((sp) => pageTitle == null ? sp : sp?.withStart(pageTitle: pageTitle)));
}

/// ग़लती-डायरी: आज दोहराने वाले प्रश्न (गिनती उन्हीं से)
Future<void> startMistakes(BuildContext context, String exam) async {
  final st = AppScope.read(context);
  if (st.progress.openMistakes(exam).isEmpty) {
    // पहले सिर्फ़ "प्रश्न नहीं मिले" का toast — टूटा हुआ लगता था। अब साफ़ खाली-पन्ना + "MCQ खेलें"।
    await showMistakesEmpty(context);
    return;
  }
  await startFiltered(context,
      exam: exam,
      counts: st.builder.resolveMistakes(st.progress.openMistakes(exam)).then(countsOf),
      kind: 'mistakes',
      title: st.s.t('mistake_review'),
      mistakes: true,
      // समीक्षा 09: खेल-पन्ने का शीर्षक "MCQ टेस्ट" (तीसरा नाम) नहीं — "ग़लतियों का अभ्यास"
      pageTitle: st.s.t('mk_page_title'),
      n: 30);
}

/// ग़लती-डायरी खाली: "अभी कोई ग़लती नहीं 🎉" + [MCQ खेलें] (पढ़ाई टैब → चुने टॉपिक का MCQ)
Future<void> showMistakesEmpty(BuildContext context) {
  final st = AppScope.read(context);
  final s = st.s;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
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
    ),
  );
}

Future<QFilter?> showQFilterSheet(BuildContext context, {required String exam, required Future<TypeCounts> counts, QFilter? initial, String? heading}) =>
    showModalBottomSheet<QFilter>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => QFilterSheet(exam: exam, counts: counts, initial: initial, heading: heading),
    );

class QFilterSheet extends StatefulWidget {
  const QFilterSheet({super.key, required this.exam, required this.counts, this.initial, this.heading});
  final String exam;

  /// ऊपर लाल शीर्षक (ग़लती-डायरी); null = सिर्फ़ आम प्रश्न
  final String? heading;
  final QFilter? initial;
  final Future<TypeCounts> counts;
  @override
  State<QFilterSheet> createState() => QFilterSheetState();
}

class QFilterSheetState extends State<QFilterSheet> {
  late QFilter f = widget.initial ?? AppScope.read(context).qFilterFor(widget.exam);
  TypeCounts? tc;

  @override
  void initState() {
    super.initState();
    widget.counts.then((v) {
      if (mounted) setState(() => tc = v);
    });
  }

  void _toggleType(String t) {
    final ts = {...f.types};
    if (!ts.remove(t)) ts.add(t);
    setState(() => f = f.copyWith(types: ts));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = tc;
    final avail = c == null ? null : countFor(c, types: f.types, level: f.level);
    final total = c == null ? null : countFor(c, types: f.types);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
          if (widget.heading != null) ...[
            Row(children: [
              const Icon(Icons.replay_rounded, color: G.red, size: 22),
              const SizedBox(width: 6),
              Expanded(child: Text(widget.heading!, key: const ValueKey('qf_heading'), maxLines: 2, style: ts(19, w: FontWeight.w800, c: G.danger1, h: 1.2))),
            ]),
            const SizedBox(height: 4),
            Text(s.t('qf_title'), style: ts(14, w: FontWeight.w700, c: C.muted)),
          ] else
            Text(s.t('qf_title'), style: ts(19, w: FontWeight.w800, c: C.gold)),
          const SizedBox(height: 14),
          // शीर्षक को कम-से-कम आधी जगह (English में पहले 5 पंक्ति में पिस जाता था)
          Row(children: [
            Expanded(child: Text(s.t('qf_level'), style: h3)),
            Flexible(child: Align(alignment: Alignment.centerRight, child: _MyLevel(onChanged: () => setState(() {})))),
          ]),
          const SizedBox(height: 8),
          // "सभी (मिला-जुला)" अपनी लाइन में; आसान हरा · मध्यम पीला · कठिन लाल (REPORT §4.4 Q2, निदेशक)
          Align(
            alignment: Alignment.centerLeft,
            child: ChipX(
              '${s.t('qf_mix')} · ${s.t('lv_${st.level.name}_short')}',
              selected: f.level == null,
              icon: Icons.shuffle_rounded,
              onTap: () => setState(() => f = f.copyWith(clearLevel: true)),
            ),
          ),
          Wrap(spacing: 8, children: [
            for (final l in [1, 2, 3])
              ChipX(s.t('df_$l'), key: ValueKey('qf_lvl_$l'), dot: true, color: C.level(l), selected: f.level == l, onTap: () => setState(() => f = f.copyWith(level: l))),
          ]),
          const SizedBox(height: 18),
          Text(s.t('qf_types'), style: h3),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _TypeChip(label: s.t('qt_all'), n: c == null ? null : countFor(c), selected: f.types.isEmpty, onTap: () => setState(() => f = f.copyWith(types: {}))),
            // शून्य वाले प्रकार छिपे (समीक्षा 06: धुँधले "· 0" भीड़ बढ़ाते थे) — चुना हुआ हो तो दिखे
            for (final t in qTypes)
              if (c == null || countFor(c, types: {t}) > 0 || f.types.contains(t))
              _TypeChip(
                key: ValueKey('qt_$t'),
                label: s.t('qt_$t'),
                n: c == null ? null : countFor(c, types: {t}),
                selected: f.types.contains(t),
                onTap: () => _toggleType(t),
              ),
          ]),
          const SizedBox(height: 16),
          if (c == null)
            const Loading()
          else ...[
            Row(children: [
              const Icon(Icons.inventory_2_outlined, size: 18, color: C.mcq),
              const SizedBox(width: 6),
              Expanded(child: Text(s.f('qf_avail', {'n': avail!}), style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
            if (f.level != null && avail < 10 && total! > avail)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t('qf_low'), style: small)),
          ],
          const SizedBox(height: 14),
          PrimaryButton(
            label: s.t('qf_start'),
            icon: Icons.play_arrow_rounded,
            onPressed: c == null || (total ?? 0) == 0
                ? null
                : () {
                    st.setQFilter(widget.exam, f);
                    Navigator.pop(context, f);
                  },
          ),
        ]),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({super.key, required this.label, required this.n, required this.selected, required this.onTap});
  final String label;
  final int? n;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final empty = n == 0;
    // ऊपर के कठिनाई-chip जैसा तिरछा (समीक्षा 08: एक sheet में गोल + तिरछे साथ नहीं)
    final chip = ChipX(
      label,
      trailing: n == null ? null : '$n',
      selected: selected && !empty,
      enabled: !empty,
      onTap: empty ? null : onTap,
    );
    return empty ? Tooltip(message: s.t('qf_none_here'), triggerMode: TooltipTriggerMode.tap, child: chip) : chip;
  }
}

class _MyLevel extends StatelessWidget {
  const _MyLevel({required this.onChanged});
  static const _lvStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.2);
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return TextButton.icon(
      style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: C.mcq),
      onPressed: () async {
        await showLevelPicker(context);
        onChanged();
      },
      icon: Icon(levelIcon(st.level), size: 18, color: levelColor(st.level)),
      // "· बदलें" शब्द की जगह ✎ निशान — तंग जगह (English) में भी पूरा स्तर दिखे
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        // समीक्षा 10 (#3): 320 पर "In / termediate" शब्द के बीच टूटता था — अब "My level:" और स्तर-नाम अलग टुकड़े: जगह हो तो
        // एक पंक्ति, न हो तो स्तर-नाम अगली पंक्ति में पूरा (बहुत तंग हो तो थोड़ा छोटा), शब्द के बीच कभी नहीं।
        Flexible(
          child: Wrap(spacing: 4, children: [
            Text('${st.s.t('my_level')}:', maxLines: 1, overflow: TextOverflow.ellipsis, style: _lvStyle),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(st.s.t('lv_${st.level.name}_short'), maxLines: 1, style: _lvStyle)),
          ]),
        ),
        const SizedBox(width: 4),
        Icon(Icons.edit_rounded, size: 14, semanticLabel: st.s.t('change')),
      ]),
    );
  }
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
              height: 44,
              decoration: BoxDecoration(color: levelColor(l).withValues(alpha: .15), borderRadius: BorderRadius.circular(12)),
              child: Icon(levelIcon(l), color: levelColor(l)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('lv_${l.name}'), style: h3),
                Text(s.t('lv_${l.name}_s'), style: small),
              ]),
            ),
            if (value == l) const Icon(Icons.check_circle_rounded, color: C.mcq),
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
