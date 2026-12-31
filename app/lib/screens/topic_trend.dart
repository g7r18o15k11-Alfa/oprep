import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/topic_trend.dart';
import '../engine/study_pick.dart';
import '../widgets/analysis_pdf.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';
import '../widgets/topic_picker.dart' show StudyActions;

/// "एग्ज़ाम ट्रेंड एंड एनालिसिस" (निदेशक, 26 दिसंबर 2026): पढ़ाई पन्ने के STEP 2 का सबसे ऊपर वाला बटन।
/// टॉपिक चुना हो तो उसका विश्लेषण; पूरा भाग/विषय चुना हो तो उसके टॉपिकों की सूची, ज़्यादा पूछे गए पहले।
class TopicTrendScreen extends StatelessWidget {
  const TopicTrendScreen({super.key, required this.exam, required this.pick});
  final String exam;
  final StudyPick pick;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final t = pick.topic;
    return Scaffold(
      appBar: GoldTitleBar(title: st.s.t('tt_title')),
      body: AsyncBody<TopicTrends?>(
        id: 'topic_trend_$exam',
        load: () => TopicTrends.load(exam),
        isEmpty: (a) => a == null,
        builder: (context, all) {
          final d = t == null ? null : all!.topics[t.id];
          return ListView(key: const ValueKey('topic_trend'), padding: const EdgeInsets.fromLTRB(12, 6, 12, 28), children: [
            Text((t?.name(st.lang)) ?? pick.chapter?.name(st.lang) ?? pick.subject.name(st.lang),
                textAlign: TextAlign.center, style: ts(19, w: FontWeight.w900, c: Plain.title(G.gold1), h: 1.2)),
            Text([st.examName(exam), pick.subject.name(st.lang)].join(' · '), textAlign: TextAlign.center, style: ts(12.5, c: G.muted, h: 1.35)),
            const SizedBox(height: 8),
            AnalysisPdfButtons(exam: exam, pick: pick),
            if (d != null) ..._topic(context, t!, d) else ..._list(context, all!),
          ]);
        },
      ),
    );
  }

  List<Widget> _topic(BuildContext context, Topic t, TopicTrend d) {
    final st = AppScope.of(context);
    final s = st.s;
    final en = st.lang == 'en';
    String name(String hi, String e) => en ? e : hi;
    return [
      _Level(d),
      if (d.total > 0) ...[
        const SizedBox(height: 6),
        Row(children: [
          _stat(s.t('tt_total'), d.total, d.inPapers > 0 ? s.f('tt_in', {'p': d.inPapers}) : s.f('tt_of', {'p': d.papers}), G.gold2),
          if (d.before.papers > 0) const SizedBox(width: 6),
          if (d.before.papers > 0) _stat(s.f('tt_old', {'y': d.before.years}), d.old, s.f('tt_of', {'p': d.before.papers}), G.muted),
          const SizedBox(width: 6),
          _stat(s.f('tt_now', {'y': d.recent.years}), d.now, s.f('tt_of', {'p': d.recent.papers}), _tone(d.trend)),
        ]),
        const SizedBox(height: 4),
        if (d.before.papers > 0) KitNote(s.t(d.trend > 0 ? 'tt_up' : (d.trend < 0 ? 'tt_down' : 'tt_same')),
            icon: d.trend > 0 ? Icons.trending_up_rounded : (d.trend < 0 ? Icons.trending_down_rounded : Icons.trending_flat_rounded), color: _tone(d.trend)),
        if (d.papers < 20) KitNote(s.t('tt_few'), icon: Icons.warning_amber_rounded, color: G.orange),
        if (d.years.length > 1) ...[KitHead(s.t('tt_years'), color: G.cyan), _Years(d.years)],
        if (d.subs.isNotEmpty) ...[
          KitHead(s.t('tt_subs')),
          KitPanel(
            pad: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: Column(children: [for (final x in d.subs) _Bar(name(x.hi, x.en), x.old + x.now, d.subs.first.old + d.subs.first.now, G.gold2)]),
          ),
        ],
        if (d.forms.isNotEmpty) ...[
          KitHead(s.t('tt_forms'), color: G.violet),
          KitPanel(
            pad: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: Column(children: [for (final (k, n) in d.forms) _Bar(s.t('tt_f$k'), n, d.forms.first.$2, G.violet)]),
          ),
        ],
      ],
      if (d.what != null) ...[
        KitHead(s.t('tt_what'), color: G.green, trailing: const HindiOnlyTag()),
        KitPanel(
          key: const ValueKey('tt_what'),
          edge: G.green,
          pad: const EdgeInsets.fromLTRB(12, 9, 12, 10),
          child: Text(d.what!, style: ts(15, w: FontWeight.w600, c: C.text, h: 1.5)),
        ),
      ],
      _Real(exam: exam, topic: t, from: d.before.from),
      if (d.never.isNotEmpty) ...[
        KitHead(s.t('tt_no'), color: G.muted),
        KitPanel(
          pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Text([for (final x in d.never) name(x.hi, x.en)].join(' · '), style: ts(13.5, c: G.muted, h: 1.45)),
        ),
      ],
      KitHead(s.t('tt_go')),
      if (!d.noPapers) KitNote(s.t('tt_basis'), icon: Icons.verified_rounded, color: G.gold2),
      StudyActions(exam: exam, pick: pick, heading: false, trend: false),
      const SizedBox(height: 6),
      if (!d.noPapers) KitNote(s.t('tt_how')),
    ];
  }

  Widget _stat(String head, int n, String foot, Color c) => Expanded(
        child: KitPanel(
          pad: const EdgeInsets.fromLTRB(4, 7, 4, 7),
          edge: c,
          child: Column(children: [
            Text(head, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11.5, w: FontWeight.w700, c: C.text, h: 1.2)),
            Text('$n', style: ts(25, w: FontWeight.w900, c: c, h: 1.15)),
            Text(foot, textAlign: TextAlign.center, maxLines: 2, style: ts(11, c: G.muted, h: 1.2)),
          ]),
        ),
      );

  List<Widget> _list(BuildContext context, TopicTrends all) {
    final st = AppScope.of(context);
    final s = st.s;
    final topics = [
      for (final c in pick.chapter == null ? pick.subject.chapters : [pick.chapter!])
        for (final t in c.topics)
          if (all.topics[t.id] case final d?) (c, t, d),
    ]..sort((a, b) {
        // विषय वाला ही क्रम (प्रति पेपर औसत); जो नहीं पूछे गए वे अंत में
        final x = a.$3.rank == 0 ? 1 << 20 : a.$3.rank, y = b.$3.rank == 0 ? 1 << 20 : b.$3.rank;
        return x.compareTo(y);
      });
    if (topics.isEmpty) return [EmptyNote(s.t('ean_title'))];
    final top = topics.fold(1, (m, x) => x.$3.total > m ? x.$3.total : m);
    final none = topics.every((x) => x.$3.noPapers); // पूरे विषय का असली पेपर नहीं: कोई गिनती या क्रम नहीं
    return [
      if (none) _Level(topics.first.$3),
      KitHead(s.t(none ? 'tt_part0' : 'tt_part')),
      KitNote(s.t(none ? 'tt_part0_s' : 'tt_part_s'), icon: Icons.touch_app_rounded, color: G.gold2),
      for (final (c, t, d) in topics)
        OpGesture(
          key: ValueKey('tt_topic_${t.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.push(
            context,
            page(TopicTrendScreen(exam: exam, pick: StudyPick(subject: pick.subject, chapter: c, topic: t, scope: PickScope.topic, tab: pick.tab, lvl: pick.lvl, recOnly: pick.recOnly))),
          ),
          child: KitPanel(
            pad: const EdgeInsets.fromLTRB(10, 7, 10, 3),
            edge: _levelColor(d.level).withValues(alpha: .7),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (none)
                Text(t.name(st.lang), style: ts(14, w: FontWeight.w700, c: C.text, h: 1.25))
              else ...[
                _Bar(t.name(st.lang), d.total, top, _levelColor(d.level)),
                Text(s.t(d.levelKey), style: ts(11.5, w: FontWeight.w700, c: _levelColor(d.level), h: 1.2)),
              ],
              const SizedBox(height: 3),
            ]),
          ),
        ),
      if (!none) KitNote(s.t('tt_how')),
    ];
  }
}

Color _tone(int trend) => trend > 0 ? G.green : (trend < 0 ? G.red : G.gold2);
Color _levelColor(int level) => const [G.muted, G.green, G.gold2, G.cyan][level];

/// सबसे ऊपर का फ़ैसला: "पहले पढ़ें" + क्यों
class _Level extends StatelessWidget {
  const _Level(this.d);
  final TopicTrend d;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final c = _levelColor(d.level);
    return Container(
      key: const ValueKey('tt_level'),
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 10),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 10, side: BorderSide(color: c, width: 1.6)),
        gradient: OpLinear(colors: [G.deep(c, .5), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)]),
      ),
      child: Row(children: [
        Icon(const [Icons.hourglass_empty_rounded, Icons.local_fire_department_rounded, Icons.low_priority_rounded, Icons.schedule_rounded][d.level], color: G.lift(c, .3), size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t(d.levelKey), style: ts(18, w: FontWeight.w900, c: G.lift(c, .3), h: 1.2)),
            Text(d.noPapers ? s.t('tt_nodata_s') : d.level == 0 && d.inApp > 0 ? s.f('tt_k0q_s', {'n': d.inApp}) : d.level == 0 ? s.f('tt_none', {'p': d.papers, 'y': d.allYears}) : s.f('tt_rank', {'r': d.rank, 'of': d.of}), style: ts(12.5, w: FontWeight.w600, c: C.text, h: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

/// नाम + गिनती + पट्टी
class _Bar extends StatelessWidget {
  const _Bar(this.label, this.n, this.max, this.color);
  final String label;
  final int n, max;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(label, style: ts(14, w: FontWeight.w700, c: C.text, h: 1.25))),
            const SizedBox(width: 8),
            Text('$n', style: ts(16, w: FontWeight.w900, c: color, h: 1.1)),
          ]),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: (n / max).clamp(.01, 1), child: Container(height: 6, color: color)),
          ),
        ]),
      );
}

/// साल-वार खड़ी पट्टियाँ; बहुत साल हों तो आख़िरी 10
class _Years extends StatelessWidget {
  const _Years(this.years);
  final Map<int, int> years;
  @override
  Widget build(BuildContext context) {
    final all = years.keys.toList()..sort();
    final ys = all.length > 10 ? all.sublist(all.length - 10) : all;
    final max = ys.map((y) => years[y]!).reduce((a, b) => a > b ? a : b);
    return KitPanel(
      pad: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: SizedBox(
        height: 92,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final y in ys)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${years[y]}', style: ts(12, w: FontWeight.w800, c: G.cyan, h: 1.2)),
                  Container(height: 4 + 46 * years[y]! / max, constraints: const BoxConstraints(maxWidth: 34), color: G.cyan),
                  const SizedBox(height: 3),
                  FittedBox(child: Text('$y', maxLines: 1, style: ts(11, c: G.muted, h: 1.1))),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// असली पेपर के 5 तक प्रश्न (नए पहले), उत्तर सहित, हमारे ही बैंक से
class _Real extends StatefulWidget {
  const _Real({required this.exam, required this.topic, required this.from});
  final String exam;
  final Topic topic;

  /// गिनती वाले पेपर इस साल से हैं। इनसे पुराने प्रश्न ऊपर की गिनती में नहीं, इसलिए वे तभी दिखें जब नए न हों, और अलग शीर्षक के साथ।
  final int from;
  @override
  State<_Real> createState() => _RealState();
}

class _RealState extends State<_Real> {
  static const limit = 5;
  late final Future<List<Question>> _qs = _load();

  Future<List<Question>> _load() async {
    if (widget.topic.q == 0) return const [];
    final all = await AppScope.read(context).repo.topicQuestions(widget.exam, widget.topic);
    // एक पंक्ति में साफ़ पढ़े जाने वाले ही: चित्र, सुमेलन और लंबे कथन वाले यहाँ नहीं (वे MCQ में हैं)
    final real = [
      for (final q in all)
        if (q.origin == 'pyq' && q.year != null && q.img == null && q.ml == null && q.qt != 'match' && q.text('hi').length < 170 && !q.text('hi').contains('\n')) q,
    ]..sort((a, b) => b.year!.compareTo(a.year!));
    final counted = [for (final q in real) if (q.year! >= widget.from) q];
    return (counted.isEmpty ? real : counted).take(limit).toList();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Question>>(
        future: _qs,
        builder: (context, snap) {
          final qs = snap.data ?? const <Question>[];
          if (qs.isEmpty) return const SizedBox.shrink();
          final st = AppScope.of(context);
          return Column(key: const ValueKey('tt_real'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            KitHead(st.s.t(qs.first.year! >= widget.from ? 'tt_real' : 'tt_real_old'), color: G.cyan),
            for (final q in qs)
              KitPanel(
                pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${q.year}  ', style: ts(12.5, w: FontWeight.w900, c: G.cyan)),
                    TextSpan(text: q.text(st.lang), style: ts(14.5, w: FontWeight.w600, c: C.text, h: 1.4)),
                  ])),
                  const SizedBox(height: 3),
                  Text('${st.s.t('tt_ans')}: ${q.options(st.lang)[q.answer]}', style: ts(14, w: FontWeight.w800, c: G.green, h: 1.35)),
                ]),
              ),
          ]);
        },
      );
}
