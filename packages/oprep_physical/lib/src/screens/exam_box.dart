import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../strings.dart';
import '../theme.dart';
import 'home_widgets.dart';

/// एक परीक्षा का अपना डिब्बा: बंद हो तो एक पंक्ति में पूरी कहानी, खुला हो तो नापें, कुल, ग्राफ़ और अभ्यास की सूची।
class ExamBox extends StatefulWidget {
  const ExamBox({
    super.key,
    required this.log,
    required this.s,
    required this.today,
    required this.open,
    required this.onToggle,
    required this.selected,
    this.onChoose,
    required this.onEvent,
    required this.onBool,
    required this.onFullEntry,
    required this.onEdit,
    this.onDelete,
    this.onDeleteRun,
    required this.onOpenRun,
    this.onShare,
  });

  final PhysicalLog log;
  final PStrings s;
  final DateTime today;
  final bool open;
  final VoidCallback onToggle;

  /// अभी इसी परीक्षा की तैयारी चल रही है; नहीं तो टाइलें केवल दिखाने के लिए।
  final bool selected;

  /// "इस परीक्षा की तैयारी चुनें" (null = बटन नहीं)
  final VoidCallback? onChoose;
  final ValueChanged<EventRule> onEvent;
  final void Function(EventRule rule, bool passed) onBool;
  final VoidCallback onFullEntry;
  final ValueChanged<PetTestEntry> onEdit;

  /// null = हटाने का बटन नहीं (host हटाना नहीं सँभालता)
  final ValueChanged<PetTestEntry>? onDelete;
  final ValueChanged<RunSession>? onDeleteRun;
  final ValueChanged<RunSession> onOpenRun;
  final VoidCallback? onShare;

  static const listMax = 5;

  @override
  State<ExamBox> createState() => _ExamBoxState();
}

class _ExamBoxState extends State<ExamBox> with AutomaticKeepAliveClientMixin {
  /// ग्राफ़: null = कुल अंक
  PetEvent? _metric;
  bool _week = false, _bars = true, _all = false;

  // स्क्रोल से बाहर जाने पर भी ग्राफ़ का चुनाव बना रहे
  @override
  bool get wantKeepAlive => true;

  PhysicalLog get log => widget.log;
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final still = MediaQuery.disableAnimationsOf(context);
    const speed = Duration(milliseconds: 220);
    final edge = widget.selected ? G.gold2 : PC.line;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(still ? Duration.zero : speed),
      if (widget.open) Padding(padding: const EdgeInsets.fromLTRB(8, 2, 8, 8), child: _body()),
    ]);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: edge, width: 1.2)),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
      ),
      // AnimatedSize शून्य समय नहीं सहता, इसलिए animation बंद हो तो उसके बिना
      child: still ? content : AnimatedSize(duration: speed, curve: Curves.easeOut, alignment: Alignment.topCenter, child: content),
    );
  }

  // ------------------------------------------------------------ शीर्ष पट्टी

  Widget _header(Duration speed) {
    final day = log.lastDay, trend = log.trend;
    final (verdict, color) = headline(s, log);
    return Semantics(
      button: true,
      expanded: widget.open,
      child: Material(
        type: MaterialType.transparency,
        shape: const ChamferShape(cut: 10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('ph_box_${log.exam.id}'),
          onTap: widget.onToggle,
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
              child: Row(children: [
                Expanded(
                  child: PFit(Text.rich(
                    key: ValueKey('ph_head_${log.exam.id}'),
                    TextSpan(children: [
                      TextSpan(text: s.t('exam_short_${log.exam.id}'), style: pBody.copyWith(fontWeight: FontWeight.w800, color: widget.selected ? PC.lime : PC.text)),
                      TextSpan(text: ' · ${day == null ? s.t('b_none') : fmtDate(s, day)}', style: pSmall.copyWith(fontSize: 14)),
                      if (day != null) TextSpan(text: ' · $verdict', style: pBody.copyWith(fontWeight: FontWeight.w800, color: color)),
                    ]),
                  )),
                ),
                const SizedBox(width: 6),
                if (trend != null)
                  Icon(
                    trend > 0 ? Icons.trending_up_rounded : (trend < 0 ? Icons.trending_down_rounded : Icons.trending_flat_rounded),
                    key: ValueKey('ph_trend_${log.exam.id}_$trend'),
                    size: 21,
                    color: trend > 0 ? PC.greenText : (trend < 0 ? PC.redText : PC.muted),
                  ),
                const SizedBox(width: 2),
                AnimatedRotation(
                  turns: widget.open ? .5 : 0,
                  duration: speed,
                  child: DropArrow(color: PC.lime, animate: speed != Duration.zero),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ अंदर

  Widget _body() {
    const gap = SizedBox(height: 8);
    final events = log.standing.events;
    final tiles = [for (final e in events) if (!e.rule.boolean) e];
    Widget tile(EventScore e) => EventTile(
        key: ValueKey('ph_tile_${log.exam.id}_${e.event.id}'), score: e, s: s, onTap: widget.selected ? () => widget.onEvent(e.rule) : null);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < tiles.length; i += 2) ...[
        pPair(tile(tiles[i]), i + 1 < tiles.length ? tile(tiles[i + 1]) : null),
        gap,
      ],
      for (final e in events)
        if (e.rule.boolean) _boolRow(e),
      _total(),
      gap,
      ProgressGraph(
        key: ValueKey('ph_graph_${log.exam.id}'),
        log: log,
        s: s,
        today: widget.today,
        metric: _metric,
        week: _week,
        bars: _bars,
        onMetric: (m) => setState(() => _metric = m),
        onWeek: (w) => setState(() => _week = w),
        onBars: (b) => setState(() => _bars = b),
      ),
      if (log.hasData) ...[gap, _list()],
      if (widget.onChoose != null) PSlab(label: s.t('b_choose'), icon: Icons.flag_rounded, expand: true, onTap: widget.onChoose!),
      if (widget.onShare != null && log.hasData)
        PSlab(key: ValueKey('ph_share_${log.exam.id}'), label: s.t('b_share'), icon: Icons.share_rounded, expand: true, onTap: widget.onShare!),
    ]);
  }

  /// बिना नाप वाली स्पर्धा (गड्ढा, ज़िग-ज़ैग): पास/फ़ेल एक पंक्ति में।
  Widget _boolRow(EventScore e) {
    final r = e.rule;
    final name = [eventName(s, r.event), if (r.implementKey != null) s.t(r.implementKey!)].join(' · ');
    return Padding(
      key: ValueKey('ph_bool_${log.exam.id}_${r.event.id}'),
      padding: const EdgeInsets.fromLTRB(6, 0, 0, 6),
      child: Row(children: [
        Expanded(child: PFit(Text(name, style: pBody.copyWith(fontSize: 15)))),
        const SizedBox(width: 8),
        if (!widget.selected)
          SizedBox(
              height: 32,
              child: Center(
                  child: Text(e.entered ? verdictText(s, e) : s.t('not_set'),
                      style: pBody.copyWith(fontWeight: FontWeight.w800, color: gradeColor(e)))))
        else ...[
          SizedBox(width: 72, child: PSlab(label: s.t('pass'), selected: e.entered && e.passed, expand: true, onTap: () => widget.onBool(r, true))),
          const SizedBox(width: 2),
          SizedBox(width: 72, child: PSlab(label: s.t('h_fail'), selected: e.entered && !e.passed, expand: true, onTap: () => widget.onBool(r, false))),
        ],
      ]),
    );
  }

  Widget _total() {
    final sc = log.standing;
    final failed = sc.failed, missing = log.missing;
    String need(EventScore e) => e.tip == null || e.rule.boolean
        ? eventName(s, e.event)
        : s.f('h_need', {'event': eventName(s, e.event), 'd': fmtDelta(s, e.event, e.tip!.delta, wholeFeet: e.rule.wholeFeet)});
    final color = missing.isEmpty || failed.isNotEmpty ? totalColor(sc) : PC.yellowText;
    final head = sc.scored ? s.f('h_total', {'n': sc.total, 'max': sc.maxTotal}) : s.t(failed.isEmpty ? 'pass' : 'h_fail');
    return PBox(
      key: ValueKey('ph_total_${log.exam.id}'),
      border: color,
      padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
      onTap: missing.isEmpty || !widget.selected ? null : widget.onFullEntry,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (missing.isEmpty)
          PFit(Row(mainAxisSize: MainAxisSize.min, children: [
            Text(head, style: sc.scored ? numStyle(24, color: color) : pH1.copyWith(color: color)),
            Text(' · ${s.t('h_estimate')}', style: pBody.copyWith(color: PC.muted)),
          ]))
        else
          Text(s.f('h_missing', {'events': missing.map((e) => eventName(s, e)).join(', ')}), style: pBody.copyWith(fontWeight: FontWeight.w800, color: PC.yellowText)),
        if (failed.isNotEmpty) Text(s.f('h_failing', {'events': failed.map(need).join(', ')}), style: pBody.copyWith(fontSize: 14.5, color: PC.redText)),
      ]),
    );
  }

  // ------------------------------------------------------------ अभ्यास की सूची

  Widget _list() {
    final rows = <(DateTime, Object)>[
      for (final e in log.entries) (e.date, e),
      for (final r in log.runs) (r.startedAt, r),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final shown = _all ? rows : rows.take(ExamBox.listMax).toList();
    return Column(key: ValueKey('ph_list_${log.exam.id}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.only(left: 6), child: Text(s.t('pl_title'), style: pBody.copyWith(fontWeight: FontWeight.w800))),
      for (final (i, r) in shown.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, color: PC.line),
        switch (r.$2) {
          final PetTestEntry e => _entryRow(e),
          final RunSession x => _runRow(x),
          _ => const SizedBox.shrink(),
        },
      ],
      if (rows.length > ExamBox.listMax)
        PSlab(label: _all ? s.t('pl_less') : s.f('pl_all', {'n': rows.length}), expand: true, onTap: () => setState(() => _all = !_all)),
      const SizedBox(height: 4),
    ]);
  }

  Widget _entryRow(PetTestEntry e) {
    final sc = PetEngine.score(e.exam, e.gender, e.results, region: e.region);
    return _row(
      date: e.date,
      verdict: !sc.complete ? null : (sc.scored ? '${sc.total}/${sc.maxTotal}' : s.t(sc.qualified ? 'pass' : 'h_fail')),
      color: totalColor(sc),
      detail: [
        for (final x in sc.events)
          if (x.entered) TextSpan(text: '${eventName(s, x.event)} ${fmtEventValue(s, x.event, x.value, wholeFeet: x.rule.wholeFeet)}'.replaceAll(' ', '\u00A0'), style: TextStyle(color: x.passed ? null : PC.redText)),
      ],
      onEdit: () => widget.onEdit(e),
      onDelete: widget.onDelete == null ? null : () => widget.onDelete!(e),
    );
  }

  Widget _runRow(RunSession r) {
    final sc = PetEngine.scoreEvent(log.rules.run!, r.targetTimeMs! / 1000);
    return _row(
      date: r.startedAt,
      verdict: verdictText(s, sc),
      color: gradeColor(sc),
      detail: [TextSpan(text: '${s.t('pl_gps')} ${fmtFinish(r.targetTimeMs! / 1000)}')],
      onTap: () => widget.onOpenRun(r),
      onDelete: widget.onDeleteRun == null ? null : () => widget.onDeleteRun!(r),
    );
  }

  Widget _row({
    required DateTime date,
    String? verdict,
    required Color color,
    required List<TextSpan> detail,
    VoidCallback? onTap,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) {
    Widget button(IconData i, String key, Color c, VoidCallback f) => IconButton(
          onPressed: f,
          icon: Icon(i, size: 20, color: c),
          tooltip: s.t(key),
          constraints: const BoxConstraints.tightFor(width: 40, height: 44),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(shape: const ChamferShape(cut: 6)),
        );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 5, 0, 5),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: fmtDate(s, date), style: pBody.copyWith(fontSize: 15)),
                if (verdict != null) TextSpan(text: '  $verdict', style: pBody.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
              ])),
              Text.rich(TextSpan(style: pSmall, children: [
                for (final (i, d) in detail.indexed) ...[if (i > 0) const TextSpan(text: ', '), d],
              ])),
            ]),
          ),
          if (onEdit != null) button(Icons.edit_rounded, 'pl_edit', PC.lime, onEdit),
          if (onDelete != null) button(Icons.delete_outline_rounded, 'pl_delete', PC.redText, onDelete),
        ]),
      ),
    );
  }
}

/// बंद डिब्बे का नतीजा: "82/100", "पास", "फ़ेल" या "अधूरा", और उसका रंग।
(String, Color) headline(PStrings s, PhysicalLog log) {
  final sc = log.standing;
  if (!sc.scored && sc.failed.isNotEmpty) return (s.t('h_fail'), PC.redText);
  if (!sc.complete) return (s.t('incomplete'), PC.yellowText);
  return (sc.scored ? '${sc.total}/${sc.maxTotal}' : s.t('pass'), totalColor(sc));
}
