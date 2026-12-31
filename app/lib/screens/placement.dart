import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../engine/qfilter.dart';
import '../engine/shuffle.dart';
import '../widgets/common.dart';
import 'qfilter_sheet.dart';
import 'test_runner.dart';

/// "स्तर-जाँच" (वैकल्पिक): 10 मिले-जुले स्तर के प्रश्न → स्तर का सुझाव। छात्र चाहे तो माने, वरना ख़ुद चुने।
/// प्रगति/ग़लती-डायरी में नहीं जुड़ता।
Future<StudentLevel?> openPlacement(BuildContext context, {String? exam}) {
  final st = AppScope.read(context);
  final e = exam ?? (st.examAvailable(st.exam) ? st.exam : st.profile.exams.firstWhere(st.examAvailable, orElse: () => 'sipahi'));
  return Navigator.push<StudentLevel>(context, page(PlacementScreen(exam: e)));
}

/// स्तर-जाँच के प्रश्न: हर विषय का पहला भाग (जल्दी खुले) → placementSet
Future<List<Question>> loadPlacement(AppState st, String exam, {int? seed}) async {
  final m = await st.repo.manifest(exam);
  final pool = <Question>[];
  for (final s in m.subjects.where((s) => s.parts > 0)) {
    pool.addAll(await st.repo.questionPart(exam, s.id, 0));
  }
  final rnd = Random(seed ?? st.now.millisecondsSinceEpoch);
  return displayPaper(placementSet(pool, rnd), 'placement-${st.today}');
}

class PlacementScreen extends StatefulWidget {
  const PlacementScreen({super.key, required this.exam, this.questions});
  final String exam;

  /// टेस्ट के लिए पहले से तय प्रश्न
  final List<Question>? questions;
  @override
  State<PlacementScreen> createState() => PlacementScreenState();
}

class PlacementScreenState extends State<PlacementScreen> {
  List<Question>? qs;
  int i = 0;
  final answers = <int, int>{};

  @override
  void initState() {
    super.initState();
    if (widget.questions != null) {
      qs = widget.questions;
    } else {
      loadPlacement(AppScope.read(context), widget.exam).then((v) {
        if (mounted) setState(() => qs = v);
      });
    }
  }

  bool get finished => qs != null && i >= qs!.length;

  StudentLevel get suggestion => suggestLevel([for (var k = 0; k < qs!.length; k++) (qs![k].df, answers[k] == qs![k].answer)]);

  void select(int a) => setState(() => answers[i] = a);

  void next() => setState(() => i++);

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final list = qs;
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('pl_title'))),
      body: list == null
          ? const Loading()
          : list.isEmpty
              ? EmptyNote(s.t('no_questions'), icon: Icons.hourglass_top_rounded)
              : finished
                  ? _result(context, st)
                  : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                      Row(children: [
                        Text('${i + 1}/${list.length}', style: numStyle(15, color: C.mcq)),
                        const SizedBox(width: 12),
                        Expanded(child: Bar(value: (i + 1) / list.length, height: 6)),
                      ]),
                      const SizedBox(height: 6),
                      Text(s.t('pl_help'), style: small),
                      const SizedBox(height: 14),
                      QuestionView(q: list[i], lang: st.lang, selected: answers[i], onSelect: select),
                    ]),
      bottomNavigationBar: list == null || list.isEmpty || finished
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(children: [
                  Expanded(child: PrimaryButton(label: s.t('skip'), outline: true, onPressed: next)),
                  const SizedBox(width: 10),
                  Expanded(child: PrimaryButton(label: s.t('next'), onPressed: answers[i] == null ? null : next)),
                ]),
              ),
            ),
    );
  }

  Widget _result(BuildContext context, AppState st) {
    final s = st.s;
    final l = suggestion;
    final right = [for (var k = 0; k < qs!.length; k++) answers[k] == qs![k].answer].where((x) => x).length;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      Center(
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(color: levelColor(l).withValues(alpha: .15), shape: BoxShape.circle), // oval-ok: सजावटी आइकन-गोला (बटन नहीं)
          child: Icon(levelIcon(l), size: 40, color: levelColor(l)),
        ),
      ),
      const SizedBox(height: 14),
      Text(s.f('pl_score', {'n': right, 't': qs!.length}), style: small, textAlign: TextAlign.center),
      const SizedBox(height: 4),
      Text(s.f('pl_suggest', {'l': s.t('lv_${l.name}')}), style: h2, textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text(s.t('lv_${l.name}_s'), style: small, textAlign: TextAlign.center),
      const SizedBox(height: 22),
      PrimaryButton(label: s.t('pl_accept'), icon: Icons.check_rounded, onPressed: () => Navigator.pop(context, l)),
      const SizedBox(height: 10),
      PrimaryButton(label: s.t('pl_own'), outline: true, onPressed: () => Navigator.pop(context)),
    ]);
  }
}
