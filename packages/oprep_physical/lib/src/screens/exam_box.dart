import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../strings.dart';
import '../theme.dart';
import 'band_boxes.dart';
import 'home_widgets.dart';
import 'photo_strip.dart';

/// एक परीक्षा का अपना डिब्बा: बंद हो तो एक पंक्ति में पूरी कहानी, खुला हो तो "कुल" और हर स्पर्धा की
/// अपनी खुलने वाली पट्टी (एक बार में एक ही खुली)।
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
    required this.onRun,
    required this.onEvent,
    required this.onBool,
    required this.onEdit,
    this.onDelete,
    this.onDeleteRun,
    required this.onOpenRun,
    this.onShare,
    this.photos = const PhotoActions(),
    this.show,
  });

  /// Open this event's strip; a new object opens it again.
  final ({PetEvent event})? show;

  final PhysicalLog log;
  final PStrings s;
  final DateTime today;
  final bool open;
  final VoidCallback onToggle;

  /// अभी इसी परीक्षा की तैयारी चल रही है; नहीं तो सब केवल देखने के लिए।
  final bool selected;

  /// "इस परीक्षा की तैयारी चुनें" (null = बटन नहीं)
  final VoidCallback? onChoose;
  final VoidCallback onRun;

  /// हाथ से नाप दर्ज करना
  final ValueChanged<EventRule> onEvent;
  final void Function(EventRule rule, bool passed) onBool;

  /// उस दिन की केवल इसी स्पर्धा की नाप सुधारना / हटाना
  final void Function(PetTestEntry entry, EventRule rule) onEdit;

  /// null = हटाने का बटन नहीं (host हटाना नहीं सँभालता)
  final void Function(PetTestEntry entry, EventRule rule)? onDelete;
  final ValueChanged<RunSession>? onDeleteRun;
  final ValueChanged<RunSession> onOpenRun;
  final VoidCallback? onShare;

  /// कूद/गोले की फ़ोटो डायरी (केवल चुनी हुई परीक्षा में)
  final PhotoActions photos;

  static const listMax = 5;

  @override
  State<ExamBox> createState() => _ExamBoxState();
}

class _ExamBoxState extends State<ExamBox> with AutomaticKeepAliveClientMixin {
  static const _totalStrip = 'total';

  /// खुली पट्टी: स्पर्धा की id या [_totalStrip]; null = सब बंद
  late String? _strip = widget.show?.event.id;
  bool _week = false, _bars = true, _all = false;

  // स्क्रोल से बाहर जाने पर भी ग्राफ़ का चुनाव बना रहे
  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(ExamBox old) {
    super.didUpdateWidget(old);
    // डिब्बा हर बार सब पट्टियाँ बंद लेकर खुले, ताकि पूरी परीक्षा एक नज़र में दिखे
    if (!widget.open || old.selected != widget.selected) _strip = null;
    if (!identical(old.show, widget.show)) _strip = widget.show?.event.id ?? _strip;
  }

  void _toggle(String id, BuildContext strip) {
    setState(() {
      _strip = _strip == id ? null : id;
      _all = false;
    });
    if (_strip == null) return;
    // ऊपर की पट्टी बंद होने से यह पट्टी स्क्रीन के ऊपर निकल सकती है: तब उसे वापस दिखाएँ
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!strip.mounted) return;
      Scrollable.ensureVisible(strip,
          duration: MediaQuery.disableAnimationsOf(strip) ? Duration.zero : _speed, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    });
  }

  PhysicalLog get log => widget.log;
  PStrings get s => widget.s;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final edge = widget.selected ? G.gold2 : PC.line;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(),
      if (widget.open) Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 6), child: _body()),
    ]);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: edge, width: 1.2)),
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
      ),
      // AnimatedSize शून्य समय नहीं सहता, इसलिए animation बंद हो तो उसके बिना
      child: still ? content : AnimatedSize(duration: _speed, curve: Curves.easeOut, alignment: Alignment.topCenter, child: content),
    );
  }

  // ------------------------------------------------------------ शीर्ष पट्टी

  Widget _header() {
    final day = log.lastDay;
    final (verdict, color) = headline(s, log);
    return _StripHeader(
      key: ValueKey('ph_box_${log.exam.id}'),
      open: widget.open,
      onTap: widget.onToggle,
      trend: log.trend,
      trendKey: 'ph_trend_${log.exam.id}',
      child: PFit(Text.rich(
        key: ValueKey('ph_head_${log.exam.id}'),
        TextSpan(children: [
          // खुले डिब्बे का नतीजा "कुल" वाली पट्टी पर: दोबारा नहीं लिखते
          TextSpan(
              text: s.t('exam_short_${log.exam.id}'),
              style: pH3.copyWith(color: Plain.title(widget.selected ? PC.lime : PC.text))),
          TextSpan(text: ' · ${day == null ? s.t('b_none') : fmtDate(s, day)}', style: pSmall),
          if (day != null && !widget.open) TextSpan(text: ' · $verdict', style: numStyle(nRow, color: color)),
        ]),
      )),
    );
  }

  // ------------------------------------------------------------ अंदर

  Widget _body() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _total(),
        for (final e in log.standing.events) ...[const SizedBox(height: PS.tight), e.rule.boolean ? _boolRow(e) : _event(e.rule)],
        const SizedBox(height: 2),
        if (widget.onChoose != null) PSlab(label: s.t('b_choose'), icon: Icons.flag_rounded, expand: true, onTap: widget.onChoose!),
        if (widget.onShare != null && log.hasData)
          PSlab(key: ValueKey('ph_share_${log.exam.id}'), label: s.t('b_share'), icon: Icons.share_rounded, expand: true, onTap: widget.onShare!),
      ]);

  static Color _tone(String id) => id == 'total' ? G.gold2 : const [G.blue, G.violet, G.orange, G.cyan][math.max(0, PetEvent.values.indexWhere((e) => e.id == id)) % 4];

  /// एक पट्टी; [body] null = खुलती नहीं। खुली = सुनहरी किनार।
  Widget _stripCard({required String id, required Widget line, Color edge = PC.line, int? trend, List<Widget> Function()? body}) {
    final open = body != null && _strip == id;
    return DecoratedBox(
      key: ValueKey('ph_strip_${log.exam.id}_$id'),
      // लाइट: हर स्पर्धा की हल्की रंगीन ढाल और गहरी किनार, जैसे प्रगति पन्ने पर
      decoration: Duo.golden && !open
          ? ShapeDecoration(
              gradient: OpLinear(colors: [G.deep(_tone(id), .50), G.deep(_tone(id), .16)]),
              shape: ChamferShape(cut: 8, side: BorderSide(color: _tone(id), width: 1.2)),
            )
          : ShapeDecoration(color: PC.card2, shape: ChamferShape(cut: 8, side: BorderSide(color: open ? G.gold2 : edge, width: 1.2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Builder(
          builder: (context) => _StripHeader(
            key: ValueKey('ph_striphead_${log.exam.id}_$id'),
            open: open,
            onTap: body == null ? null : () => _toggle(id, context),
            trend: trend,
            trendKey: 'ph_evtrend_${log.exam.id}_$id',
            child: line,
          ),
        ),
        if (open)
          Padding(
            key: ValueKey('ph_open_${log.exam.id}'),
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body()),
          ),
      ]),
    );
  }

  Widget _graph(PetEvent? m) => ProgressGraph(
        key: ValueKey('ph_graph_${log.exam.id}'),
        log: log,
        s: s,
        today: widget.today,
        metric: m,
        week: _week,
        bars: _bars,
        onWeek: (w) => setState(() => _week = w),
        onBars: (b) => setState(() => _bars = b),
      );

  // ------------------------------------------------------------ एक स्पर्धा

  Widget _event(EventRule r) {
    final ev = r.event, best = log.best(ev);
    final sc = PetEngine.scoreEvent(r, best);
    final open = _strip == ev.id;
    return _stripCard(
      id: ev.id,
      trend: log.eventTrend(ev),
      // नाम, नाप और अंक अपने-अपने खाने में: सब पट्टियों में सीध एक
      line: Row(key: ValueKey('ph_evhead_${log.exam.id}_${ev.id}'), children: [
        Expanded(flex: 5, child: PFit(Text(eventName(s, ev), style: pH3.copyWith(color: open ? PC.lime : PC.text)))),
        const SizedBox(width: 6),
        if (best == null)
          Expanded(flex: 9, child: PFit(Text(s.t('ev_none'), style: pBody.copyWith(color: PC.muted)), alignment: Alignment.centerRight))
        else ...[
          Expanded(flex: 5, child: PFit(Text(fmtEventValue(s, ev, best, wholeFeet: r.wholeFeet), style: numStyle(17)))),
          const SizedBox(width: 6),
          Expanded(flex: 4, child: PFit(Text(verdictText(s, sc), style: numStyle(17, color: gradeColor(sc))), alignment: Alignment.centerRight)),
        ],
      ]),
      body: () => [
        if (widget.selected) ...[_record(r), const SizedBox(height: 2)],
        _graph(ev),
        const SizedBox(height: 8),
        RunBandBoxes(key: ValueKey('ph_bands_${log.exam.id}'), s: s, rule: r),
        if (r.noteKey != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t(r.noteKey!), style: pSmall)),
        if (log.samples(ev).isNotEmpty) ...[const SizedBox(height: 8), _list(r)],
        if (widget.selected && widget.photos.shows(ev)) ...[const SizedBox(height: 10), PhotoDiary(log: log, rule: r, s: s, actions: widget.photos)],
      ],
    );
  }

  Widget _record(EventRule r) {
    if (r.event != PetEvent.run) return PButton(label: s.t('ev_write'), icon: Icons.edit_rounded, onPressed: () => widget.onEvent(r));
    final start = PButton(label: s.t('start_run'), icon: Icons.play_arrow_rounded, onPressed: widget.onRun);
    final write = PButton(label: s.t('ev_write_time'), icon: Icons.edit_rounded, outline: true, onPressed: () => widget.onEvent(r));
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 270
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [start, write])
          : Row(children: [Expanded(flex: 6, child: start), const SizedBox(width: 8), Expanded(flex: 5, child: write)]),
    );
  }

  /// बिना नाप वाली स्पर्धा (गड्ढा, ज़िग-ज़ैग): पास/फ़ेल एक पंक्ति में।
  Widget _boolRow(EventScore e) {
    final r = e.rule;
    final name = [eventName(s, r.event), if (r.implementKey != null) s.t(r.implementKey!)].join(' · ');
    return Padding(
      key: ValueKey('ph_bool_${log.exam.id}_${r.event.id}'),
      padding: const EdgeInsets.only(left: 12),
      child: Row(children: [
        Expanded(child: PFit(Text(name, style: pBody))),
        const SizedBox(width: 8),
        if (!widget.selected)
          SizedBox(
              height: PS.strip,
              child: Center(
                  child: Text(e.entered ? verdictText(s, e) : s.t('not_set'),
                      style: pH3.copyWith(color: gradeColor(e)))))
        else ...[
          SizedBox(width: 68, child: PSlab(label: s.t('pass'), selected: e.entered && e.passed, expand: true, onTap: () => widget.onBool(r, true))),
          const SizedBox(width: 4),
          SizedBox(width: 68, child: PSlab(label: s.t('h_fail'), selected: e.entered && !e.passed, expand: true, onTap: () => widget.onBool(r, false))),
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
    final open = _strip == _totalStrip;
    final bold = pH3.copyWith(height: 1.25);
    final fine = missing.isEmpty && failed.isEmpty;
    final parts = [
      if (missing.isEmpty && sc.scored)
        TextSpan(text: s.f('h_total', {'n': sc.total, 'max': sc.maxTotal}), style: numStyle(nLead, color: color))
      else if (sc.scored)
        TextSpan(text: s.t('g_total'), style: bold.copyWith(color: open ? PC.lime : PC.text))
      else if (fine)
        TextSpan(text: s.t('pass'), style: pH2.copyWith(color: color)),
      if (fine) TextSpan(text: s.t('h_estimate'), style: pBody.copyWith(color: PC.muted)),
      if (missing.isNotEmpty)
        TextSpan(text: s.f('h_missing', {'events': missing.map((e) => eventName(s, e)).join(', ')}), style: bold.copyWith(color: PC.yellowText)),
      if (failed.isNotEmpty) TextSpan(text: s.f('h_failing', {'events': failed.map(need).join(', ')}), style: bold.copyWith(color: PC.redText)),
    ];
    final text = Text.rich(
      key: ValueKey('ph_total_${log.exam.id}'),
      TextSpan(children: [
        for (final (i, p) in parts.indexed) ...[if (i > 0) TextSpan(text: ' · ', style: bold.copyWith(color: PC.muted)), p],
      ]),
    );
    // पट्टियों पर सबसे अच्छी नाप है और कुल सबसे नई से: अलग हों तो बता दें
    final differs = log.rules.events.any((r) => !r.boolean && log.best(r.event) != log.latest(r.event));
    return _stripCard(
      id: _totalStrip,
      edge: color,
      // कई स्पर्धाएँ बाकी/फ़ेल हों तो पंक्ति मुड़ती है, अक्षर छोटे नहीं होते
      line: fine ? PFit(text) : Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: text),
      // केवल-पास वाली परीक्षा में कुल अंक नहीं होते, इसलिए खोलने को कुछ नहीं
      body: !sc.scored
          ? null
          : () => [
                _graph(null),
                if (differs) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('h_total_latest'), style: pSmall)),
              ],
    );
  }

  // ------------------------------------------------------------ अभ्यास की सूची

  Widget _list(EventRule rule) {
    final ev = rule.event;
    // एक दिन, एक पंक्ति (जैसे PhysicalLog.samples)
    final byDay = {
      for (final e in log.entries)
        if (e.results.valueOf(ev) != null) DateUtils.dateOnly(e.date): e,
    };
    final rows = <(DateTime, Object)>[
      for (final e in byDay.values) (e.date, e),
      if (ev == PetEvent.run)
        for (final r in log.runs) (r.startedAt, r),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final shown = _all ? rows : rows.take(ExamBox.listMax).toList();
    return Column(key: ValueKey('ph_list_${log.exam.id}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.only(left: 6, bottom: 2), child: Text(s.t('pl_title'), style: pH3)),
      for (final (i, r) in shown.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, color: PC.line),
        switch (r.$2) {
          final PetTestEntry e => _row(
              date: e.date,
              rule: rule,
              value: e.results.valueOf(ev)!,
              onEdit: widget.selected ? () => widget.onEdit(e, rule) : null,
              onDelete: widget.selected && widget.onDelete != null ? () => widget.onDelete!(e, rule) : null,
            ),
          final RunSession x => _row(
              date: x.startedAt,
              rule: rule,
              value: x.targetTimeMs! / 1000,
              gps: true,
              onTap: () => widget.onOpenRun(x),
              onDelete: widget.selected && widget.onDeleteRun != null ? () => widget.onDeleteRun!(x) : null,
            ),
          _ => const SizedBox.shrink(),
        },
      ],
      if (rows.length > ExamBox.listMax)
        PSlab(label: _all ? s.t('pl_less') : s.f('pl_all', {'n': rows.length}), expand: true, onTap: () => setState(() => _all = !_all)),
    ]);
  }

  /// तारीख़ (GPS दौड़ हो तो नीचे लिखा), नाप, अंक, सुधारें/हटाएँ
  Widget _row({
    required DateTime date,
    required EventRule rule,
    required num value,
    bool gps = false,
    VoidCallback? onTap,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) {
    final sc = PetEngine.scoreEvent(rule, value);
    Widget button(IconData i, String key, Color c, VoidCallback f) => IconButton(
          onPressed: f,
          icon: Icon(i, size: 19, color: c),
          tooltip: s.t(key),
          constraints: BoxConstraints.tightFor(width: _iconW, height: PS.strip),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(shape: const ChamferShape(cut: 6), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: 6),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: PS.strip),
          child: Row(children: [
            Expanded(
              flex: 4,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                PFit(Text(fmtDate(s, date), style: pBody.copyWith(height: 1.2))),
                if (gps) PFit(Text(s.t('pl_gps'), style: pSmall.copyWith(height: 1.2))),
              ]),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 6,
              child: PFit(Text(gps ? fmtFinish(value) : fmtEventValue(s, rule.event, value, wholeFeet: rule.wholeFeet), style: numStyle(nRow))),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 4,
              child: PFit(Text(verdictText(s, sc), style: numStyle(nRow, color: gradeColor(sc))), alignment: Alignment.centerRight),
            ),
            const SizedBox(width: 6),
            if (onEdit != null) button(Icons.edit_rounded, 'pl_edit', PC.lime, onEdit)
            // GPS दौड़ सुधरती नहीं: ख़ाली जगह से खाने सीध में रहते हैं
            else if (onDelete != null) const SizedBox(width: _iconW),
            if (onDelete != null) button(Icons.delete_outline_rounded, 'pl_delete', PC.redText, onDelete),
          ]),
        ),
      ),
    );
  }
}

const _speed = Duration(milliseconds: 220);

/// सुधारें/हटाएँ के खाने की चौड़ाई (अंगूठे भर)
const _iconW = 40.0;

/// खुलने वाली पट्टी का शीर्ष (परीक्षा का डिब्बा, कुल, स्पर्धा): एक पंक्ति, रुझान का तीर, और पूरे ऐप वाला चलता तीर।
class _StripHeader extends StatelessWidget {
  const _StripHeader({super.key, required this.open, this.onTap, this.trend, required this.trendKey, required this.child});
  final bool open;

  /// null = खुलती नहीं, तीर भी नहीं
  final VoidCallback? onTap;
  final int? trend;
  final String trendKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final t = trend;
    return Semantics(
      button: onTap != null,
      expanded: onTap == null ? null : open,
      child: Material(
        type: MaterialType.transparency,
        shape: const ChamferShape(cut: 10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: PS.strip),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
              child: Row(children: [
                Expanded(child: child),
                const SizedBox(width: 6),
                if (t != null)
                  Icon(
                    t > 0 ? Icons.trending_up_rounded : (t < 0 ? Icons.trending_down_rounded : Icons.trending_flat_rounded),
                    key: ValueKey('${trendKey}_$t'),
                    size: 19,
                    color: t > 0 ? PC.greenText : (t < 0 ? PC.redText : PC.muted),
                  ),
                if (onTap != null) ...[
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: still ? Duration.zero : _speed,
                    child: DropArrow(color: PC.lime, animate: !still),
                  ),
                ],
              ]),
            ),
          ),
        ),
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
