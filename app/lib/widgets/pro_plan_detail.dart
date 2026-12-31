// चुने प्लान का पूरा विवरण (निदेशक, 27 दिसं 2026: "हर प्लान का जो फीचर है थोड़ा और डिस्क्राइब करके दीजिए, अच्छा से समझा करके")।
// प्लान छूने पर ही खुलता है, ताकि पन्ना लंबा न हो। हर संख्या कोड या परीक्षा की असली सामग्री से गिनी जाती है:
//   टॉपिक = manifest · खेल = kArcadeCatalog · पेपर = PaperAccess · रोज़ की क्विज़/पेपर = test_runner.freeGate · डाउट = AitQuota
// ताले का नियम बदले तो यह तालिका भी मिलाएँ (test/pricing_page_test.dart गिनती जाँचता है)।
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show kArcadeCatalog;

import '../content/models.dart';
import '../core/ai_teacher_api.dart' show AitQuota;
import '../core/app_state.dart' show appExams;
import '../core/payment.dart';
import '../core/premium.dart' show kFreeTopicsPerSubject;
import '../core/pro_access.dart';
import '../engine/paper_access.dart';
import '../screens/launchers.dart' show Launch;
import 'common.dart';
import 'pay_ui.dart';

/// (मुफ़्त, कुल) टॉपिक जिनमें सच में कुछ पढ़ने या हल करने को है
({int free, int all}) proTopicCount(Manifest m) {
  bool has(Topic t) => t.hasNotes || t.ol > 0 || t.q > 0;
  return (
    free: m.subjects.fold(0, (n, s) => n + s.topics.indexed.where((x) => ProAccess.freeRank(x.$1) && has(x.$2)).length),
    all: m.subjects.fold(0, (n, s) => n + s.topics.where(has).length),
  );
}

String _n(num r) => r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(2);

class ProPlanDetail extends StatefulWidget {
  const ProPlanDetail({super.key, this.plan, this.trial = false, this.priceOf = planRupees});

  /// null = PRO पहले से चालू: केवल तालिका
  final ProPlan? plan;

  /// फ़्री महीना चल रहा है: फ़र्क बाद में आएगा, यह साफ़ लिखें
  final bool trial;

  /// असली दाम (Play में Google से; null = अभी नहीं आया, तब हिसाब की पंक्ति नहीं)
  final num? Function(String plan) priceOf;
  @override
  State<ProPlanDetail> createState() => _ProPlanDetailState();
}

class _ProPlanDetailState extends State<ProPlanDetail> {
  Manifest? _m;
  String _exam = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = AppScope.of(context);
    if (st.exam == _exam) return;
    _exam = st.exam;
    _m = st.repo.manifestIfLoaded(_exam);
    if (_m != null) return;
    final ask = _exam;
    st.repo.manifest(ask).then((m) {
      if (mounted && _exam == ask) setState(() => _m = m);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), s = st.s, p = widget.plan;
    final n = _m == null ? null : proTopicCount(_m!);
    final price = p == null ? null : widget.priceOf(p.id), month = widget.priceOf(kProPlans.first.id);
    // (चाबी, निशान, नाम, मुफ़्त, PRO); '' = नहीं, '✓' = हाँ
    final rows = <(String, IconData, String, String, String)>[
      ('topics', Icons.menu_book_rounded, s.t('pd_topics'), n == null ? s.f('pd_topics_f', {'n': kFreeTopicsPerSubject}) : '${n.free}', n == null ? s.t('pd_all') : s.f('pd_all_n', {'n': n.all})),
      ('papers', Icons.description_rounded, s.t('pd_papers'), s.f('pd_papers_f', {'n': PaperAccess.freePerType}), s.t('pd_all')),
      ('whole', Icons.fact_check_rounded, s.t('pd_whole'), '', '✓'),
      ('daily', Icons.today_rounded, s.t('pd_daily'), s.f('pd_daily_f', {'n': Launch.missionQuizTarget}), s.t('pd_nolimit')),
      ('sunday', Icons.event_busy_rounded, s.t('pd_sunday'), '', '✓'),
      ('games', Icons.sports_esports_rounded, s.t('pd_games'), '${kFreeArcadeGames.length}', s.f('pd_all_n', {'n': kArcadeCatalog.length})),
      ('ai', Icons.psychology_rounded, s.t('pd_ai'), s.f('pd_ai_f', {'n': AitQuota.freePerDay}), s.f('pd_ai_f', {'n': AitQuota.freePerDay})),
    ];
    Widget line(String key, IconData ic, Color c, String text) => Padding(
          key: ValueKey(key),
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(ic, size: 18, color: c)),
            const SizedBox(width: 7),
            Expanded(child: Text(text, style: payText(13.5, w: FontWeight.w600, h: 1.3))),
          ]),
        );
    return Column(key: const ValueKey('pay_detail'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (p != null) ...[
        line('pd_who', Icons.person_pin_circle_rounded, PayInk.navy, s.t('pd_who_${p.id}')),
        if (price != null && month != null)
          line(
          'pd_math',
          Icons.calculate_rounded,
          PayInk.green,
          p.months == 1 ? s.f('pd_math_1', {'r': _n(price)}) : s.f('pd_math', {'r': _n(price), 'm': p.months, 'p': (price / p.months).round(), 'x': _n(month * p.months), 's': _n(month * p.months - price)}),
        ),
        const SizedBox(height: 4),
      ],
      if (widget.trial) Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 4), child: Text(s.t('pd_trial'), key: const ValueKey('pd_trial'), style: payText(12.5, color: PayInk.green, h: 1.3))),
      DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: PayInk.line, width: 1.2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _row(null, null, st.examName(_exam), s.t('pd_free'), 'PRO', head: true),
          for (final (i, (k, ic, name, a, b)) in rows.indexed) _row('pd_row_$k', ic, name, a, b, odd: i.isOdd),
        ]),
      ),
      const SizedBox(height: 4),
      line('pd_ai_note', Icons.info_rounded, PayInk.teal, s.t('pd_ai_note')),
      line('pd_exams', Icons.school_rounded, PayInk.goldInk, s.f('pd_exams', {'n': appExams.length})),
      line('pd_phone', Icons.phone_android_rounded, PayInk.navy, s.t('pd_phone')),
    ]);
  }

  Widget _row(String? key, IconData? ic, String name, String a, String b, {bool head = false, bool odd = false}) {
    Widget cell(String v, Color c, {bool pro = false}) => Expanded(
          flex: 24,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
            color: pro ? (head ? PayInk.goldInk : PayInk.pick.withValues(alpha: .55)) : null,
            child: v.isEmpty
                ? const Icon(Icons.remove_rounded, size: 17, color: PayInk.soft)
                : v == '✓'
                    ? const Icon(Icons.check_rounded, size: 19, color: PayInk.green)
                    : FittedBox(fit: BoxFit.scaleDown, child: Text(v, textAlign: TextAlign.center, style: payText(13, color: c, w: head || pro ? FontWeight.w800 : FontWeight.w600, h: 1.2))),
          ),
        );
    return Container(
      key: key == null ? null : ValueKey(key),
      color: head ? PayInk.navy : (odd ? const Color(0xFFFBF6E8) : null),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 47,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(7, 4, 4, 4),
              child: Row(children: [
                if (ic != null) ...[Icon(ic, size: 16, color: PayInk.navy), const SizedBox(width: 6)],
                Expanded(child: Text(name, style: payText(13, color: head ? Colors.white : PayInk.ink, h: 1.2))),
              ]),
            ),
          ),
          cell(a, head ? Colors.white : PayInk.soft),
          cell(b, head ? Colors.white : PayInk.goldInk, pro: true),
        ]),
      ),
    );
  }
}
