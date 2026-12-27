import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'dart:async';
import 'dart:math';

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

import '../content/ca_tagger.dart' show caTagOrder;
import '../content/feeds.dart';
import '../content/label_en.dart';
import '../content/models.dart';
import '../core/app_state.dart' show AppState;
import '../engine/builder.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show ChamferShape, G, GameBtn, GameBtnKind, SlantBorder;
import '../widgets/study_zone.dart';
import 'oneliners.dart';
import 'test_runner.dart';

String fmtD(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// करंट अफ़ेयर्स — ALFA PRAHAR साप्ताहिक (alfaacademy.in; बिना इंटरनेट APK की प्रति)।
/// निदेशक, 25 दिसं 2026: अंक वाली पट्टी = ड्रॉप-डाउन, कोई भी पिछला अंक चुनो; तथ्य और वन-लाइनर का स्क्रोल अंक ख़त्म होने पर
/// रुकता नहीं — बीच में "PRAHAR अंक 14 · तारीख़" की पट्टी और फिर पिछला अंक (एक बार में एक ही उतरता है)।
class CurrentAffairsScreen extends StatefulWidget {
  const CurrentAffairsScreen({super.key, this.initialTab = 0});

  /// 0 = तथ्य-कार्ड · 1 = वन-लाइनर · 2 = MCQ (पढ़ाई टैब के "करंट अफ़ेयर्स" विषय से)
  final int initialTab;

  @override
  State<CurrentAffairsScreen> createState() => _CurrentAffairsScreenState();
}

class _CurrentAffairsScreenState extends State<CurrentAffairsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, initialIndex: widget.initialTab.clamp(0, 2), vsync: this)
    ..addListener(() {
      if (mounted) setState(() {});
    });

  /// चुना अंक (null = सबसे नया)
  String? _id;
  bool _failed = false;

  /// तथ्य और वन-लाइनर में अभी स्क्रीन पर कौन-सा अंक है (ऊपर की पट्टी वही दिखाती है)
  final _seen = [ValueNotifier<String?>(null), ValueNotifier<String?>(null), ValueNotifier<String?>(null)];

  @override
  void dispose() {
    _tabs.dispose();
    for (final n in _seen) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(String id) async {
    final feeds = AppScope.read(context).feeds;
    for (final n in _seen) {
      n.value = null;
    }
    setState(() {
      _id = id == feeds.ca?.issue.id ? null : id;
      _failed = false;
    });
    if (feeds.caIssue(id) != null) return;
    final ok = await feeds.loadIssue(id);
    if (mounted && _id == id) setState(() => _failed = !ok);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final newest = st.feeds.ca;
    if (newest == null) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(s.t('ca_title'))),
        body: Padding(padding: const EdgeInsets.all(20), child: EmptyNote(s.t('ca_none'))),
      );
    }
    final want = _id ?? newest.issue.id;
    final b = st.feeds.caIssue(want);
    // गिनती: चुने विषय की, चुने अंक में
    final n = b == null ? null : caCounts(b, caTagIn(st));
    return Scaffold(
        appBar: AppBar(
          title: Text(s.t('ca_title')),
          // गेम-रूप (19 दिसं 2026, निदेशक: "करंट अफ़ेयर्स अब भी पुराने मॉडल पर"): पतली तिरछी segmented पट्टी (40dp),
          // एक ही पंक्ति में नाम + गिनती-बिल्ला; चुना = आसमानी भराव
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: DecoratedBox(
                decoration: const ShapeDecoration(color: Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF), shape: SlantBorder(slant: 8, side: BorderSide(color: G.line))),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: TabBar(
                    controller: _tabs,
                    indicator: ShapeDecoration(
                      gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(C.ca, Colors.white, .15), C.ca]),
                      shape: const SlantBorder(slant: 8),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                    labelColor: const Duo(0xFF04131C, 0xFFFFFDF6, 0xFFFFFFFF),
                    unselectedLabelColor: C.muted,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    labelStyle: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5),
                    unselectedLabelStyle: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 14.5),
                    tabs: [
                      _CaTab(key: const ValueKey('ca_tab_0'), label: s.t('ca_tab_cards_t'), n: n?.cards ?? 0),
                      _CaTab(key: const ValueKey('ca_tab_1'), label: s.t('ca_tab_ol_t'), n: n?.ol ?? 0),
                      _CaTab(key: const ValueKey('ca_tab_2'), label: s.t('ca_tab_mcq_t'), n: n?.mcq ?? 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        body: StudyZone(
          kind: 'notes',
          child: Column(
            children: [
              ValueListenableBuilder<String?>(
                valueListenable: _seen[_tabs.index],
                builder: (context, seen, _) {
                  final id = seen ?? want;
                  return CaHeader(
                    issue: st.feeds.caIssues.where((i) => i.id == id).firstOrNull ?? newest.issue,
                    bundle: st.feeds.caIssue(id),
                    onPick: _pick,
                  );
                },
              ),
              // v0.3.2 (निदेशक): विषय का dropdown — कार्ड, वन-लाइनर और प्रश्न तीनों पर (याद रहता है)
              if (b != null) CaTagPicker(bundle: b, tab: _tabs.index),
              Expanded(
                child: b == null
                    ? Align(
                        alignment: Alignment.topCenter,
                        child: Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 0), child: _IssueWait(failed: _failed, onRetry: () => _pick(want))),
                      )
                    : TabBarView(
                        controller: _tabs,
                        children: [
                          _CardsTab(key: ValueKey('cards_$want'), first: b, seen: _seen[0]),
                          _OneLinersTab(key: ValueKey('ol_$want'), first: b, seen: _seen[1]),
                          _McqTab(key: ValueKey('mcq_$want'), first: b, seen: _seen[2]),
                        ],
                      ),
              ),
            ],
          ),
        ),
    );
  }
}

/// पिछला अंक उतर रहा है / नहीं मिला (फिर कोशिश)
class _IssueWait extends StatelessWidget {
  const _IssueWait({required this.failed, required this.onRetry});
  final bool failed;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    if (!failed) {
      return Row(key: const ValueKey('ca_issue_wait'), mainAxisAlignment: MainAxisAlignment.center, children: [
        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: C.ca)),
        const SizedBox(width: 10),
        Flexible(child: Text(s.t('ca_issue_wait'), style: small)),
      ]);
    }
    return Column(key: const ValueKey('ca_issue_fail'), mainAxisSize: MainAxisSize.min, children: [
      Text(s.t('ca_issue_fail'), style: small, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      GameBtn(key: const ValueKey('ca_issue_retry'), kind: GameBtnKind.dark, color: C.ca, height: 40, icon: Icons.refresh_rounded, label: s.t('lg_retry'), onTap: onRetry),
    ]);
  }
}

/// दो अंकों के बीच की पट्टी: "PRAHAR अंक 14 · 7–13 दिसंबर 2026"
class CaIssueDivider extends StatelessWidget {
  const CaIssueDivider({super.key, required this.bundle});
  final CaBundle bundle;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    Widget line() => Expanded(child: Container(height: 1.5, color: G.gold2.withValues(alpha: .55)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
      child: Column(children: [
        Row(children: [
          line(),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 64),
            decoration: ShapeDecoration(
              shape: const SlantBorder(slant: 8, side: BorderSide(color: G.gold2, width: 1.3)),
              gradient: OpLinear(colors: [G.deep(C.ca, .5), G.s1]),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('PRAHAR ${caIssueLabel(bundle.issue.label, st.lang)}',
                  maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Plain.title(G.gold1), height: 1.2)),
            ),
          ),
          line(),
        ]),
        if (st.lang == 'en' && !bundle.english) const Padding(padding: EdgeInsets.only(top: 6), child: HindiOnlyTag()),
      ]),
    );
  }
}

/// लगातार स्क्रोल: चुना अंक → पट्टी → उससे पिछला → … सूची का सिरा दिखते ही अगला (पुराना) अंक उतरता है।
class _IssueScroll extends StatefulWidget {
  const _IssueScroll({required this.first, required this.seen, required this.rows, this.lines = false, this.head});
  final CaBundle first;
  final ValueNotifier<String?> seen;

  /// एक अंक की पंक्तियाँ (चुने विषय के हिसाब से)
  final List<Widget Function(BuildContext)> Function(CaBundle b) rows;

  /// वन-लाइनर वाली सूची (अभ्यास-सामग्री), तथ्य-कार्ड नहीं
  final bool lines;

  /// केवल पहले अंक के ऊपर
  final Widget? head;
  @override
  State<_IssueScroll> createState() => _IssueScrollState();
}

class _IssueScrollState extends State<_IssueScroll> with AutomaticKeepAliveClientMixin {
  /// चुने अंक के बाद जुड़े पिछले अंक
  final _more = <String>[];
  final _marks = <String, GlobalKey>{};
  bool _busy = false, _failed = false;

  @override
  bool get wantKeepAlive => true;

  CaIssue? _next() {
    final last = _more.lastOrNull ?? widget.first.issue.id;
    final all = AppScope.read(context).feeds.caIssues;
    final i = all.indexWhere((x) => x.id == last);
    return i < 0 || i + 1 >= all.length ? null : all[i + 1];
  }

  Future<void> _load() async {
    final n = _next();
    if (_busy || n == null) return;
    _busy = true;
    if (_failed) setState(() => _failed = false);
    final ok = await AppScope.read(context).feeds.loadIssue(n.id);
    _busy = false;
    if (!mounted) return;
    setState(() => ok ? _more.add(n.id) : _failed = true);
  }

  /// जिस अंक की पट्टी ऊपर तक आ चुकी, वही चालू है
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    String? cur;
    for (final id in _more) {
      final o = _marks[id]?.currentContext?.findRenderObject();
      if (o != null && RenderAbstractViewport.of(o).getOffsetToReveal(o, 0).offset <= n.metrics.pixels + 60) cur = id;
    }
    widget.seen.value = cur;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final st = AppScope.of(context);
    final s = st.s;
    Widget rows(CaBundle b) {
      final r = widget.rows(b);
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        sliver: r.isEmpty
            ? SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: EmptyNote(s.t(widget.lines && b.practice == null ? 'ca_practice_none' : 'ca_issue_no_tag'))))
            : SliverList.builder(itemCount: r.length, itemBuilder: (c, i) => r[i](c)),
      );
    }

    final more = [for (final id in _more) ?st.feeds.caIssue(id)];
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: widget.head)),
        rows(widget.first),
        for (final b in more) ...[
          SliverToBoxAdapter(
            key: _marks.putIfAbsent(b.issue.id, GlobalKey.new),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: CaIssueDivider(key: ValueKey('ca_div_${b.issue.id}'), bundle: b)),
          ),
          rows(b),
        ],
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
          // SliverList/ToBoxAdapter दूर रहते भी बनते हैं; अगला अंक तभी उतरे जब सूची का सिरा पास आए
          sliver: SliverLayoutBuilder(
            builder: (context, box) {
              if (box.remainingCacheExtent <= 0) return const SliverToBoxAdapter(child: SizedBox(height: 40));
              if (_next() == null) {
                return SliverToBoxAdapter(child: Text(s.t('ca_all_done'), key: const ValueKey('ca_all_done'), style: small, textAlign: TextAlign.center));
              }
              if (!_failed && !_busy) scheduleMicrotask(() => mounted ? _load() : null);
              return SliverToBoxAdapter(child: _IssueWait(failed: _failed, onRetry: _load));
            },
          ),
        ),
      ]),
    );
  }
}

/// "PRAHAR अंक 11 · 16–22 नवंबर 2026" + ताज़गी — एक पतली तिरछी पट्टी (गेम-रूप, 19 दिसं 2026): बाएँ आसमानी
/// किनार, 📰, अंक का नाम एक पंक्ति में; नीचे छोटी पंक्ति में ☁ ऑनलाइन/ऑफ़लाइन (+ English में "Hindi only")।
class CaHeader extends StatelessWidget {
  const CaHeader({super.key, required this.issue, required this.bundle, required this.onPick});
  final CaIssue issue;

  /// null = यह अंक अभी उतरा नहीं
  final CaBundle? bundle;
  final ValueChanged<String> onPick;

  Future<void> _menu(BuildContext context) async {
    final st = AppScope.read(context);
    final box = context.findRenderObject()! as RenderBox;
    final over = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final at = box.localToGlobal(Offset(0, box.size.height), ancestor: over) & Size(box.size.width, 0);
    final all = st.feeds.caIssues;
    final v = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(at, Offset.zero & over.size),
      constraints: BoxConstraints(minWidth: box.size.width, maxWidth: box.size.width, maxHeight: over.size.height * .6),
      color: G.s1,
      shape: const ChamferShape(cut: 8, side: BorderSide(color: G.gold2, width: 1.2)),
      items: [
        for (final (n, i) in all.indexed)
          PopupMenuItem<String>(
            key: ValueKey('ca_issue_${i.id}'),
            value: i.id,
            height: Plain.h(46),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Icon(i.id == issue.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 18, color: G.gold2),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('PRAHAR ${caIssueLabel(i.label, st.lang)}',
                      maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: i.id == issue.id ? G.gold1 : C.hi)),
                ),
              ),
              if (n == 0) ...[const SizedBox(width: 6), Tag(st.s.t('dr_new'), color: C.ca, bg: C.ca.withValues(alpha: .16))],
            ]),
          ),
      ],
    );
    if (v != null) onPick(v);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final i = issue;
    final b = bundle;
    final newest = st.feeds.ca?.issue.id == i.id;
    final live = b?.live ?? false;
    // समीक्षा 12 🟡: English UI में "PRAHAR अंक 11" नहीं, "PRAHAR Issue 11 · 16–22 November 2026"
    final label = caIssueLabel(i.label, st.lang);
    final status = !newest
        ? s.t('ca_old_issue')
        : live
            ? s.f('feed_live', {'d': b?.fetchedAt == null ? '' : fmtD(b!.fetchedAt!)})
            : s.t('feed_offline');
    final tone = newest && !live ? C.yellowText : C.greenText;
    return Padding(
      key: const ValueKey('ca_header'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Semantics(
        button: true,
        label: 'PRAHAR $label, ${s.f('ca_source', {'from': fmtD(i.from), 'to': fmtD(i.to)})}, ${s.t('ca_pick_issue')}',
        child: Builder(builder: (context) => OpGesture(
          key: const ValueKey('ca_issue_dd'),
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(_menu(context)),
          child: Container(
          constraints: BoxConstraints(minHeight: Plain.h(46)),
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 9, both: false),
            gradient: OpLinear(colors: [G.deep(C.ca, .45), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .7]),
          ),
          child: Stack(children: [
            Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 4, color: C.ca)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 5, 14, 5),
              child: Row(children: [
                const Icon(Icons.newspaper_rounded, size: 22, color: C.ca),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('PRAHAR $label', maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi, height: 1.15)),
                    ),
                    const SizedBox(height: 1),
                    Row(children: [
                      Icon(!newest ? Icons.history_rounded : live ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, size: 13, color: tone),
                      const SizedBox(width: 4),
                      Expanded(
                        // समीक्षा 12 🟠5: "Offline copy (refreshes when …" न कटे — दो पंक्ति तक
                        child: Text(status, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 11.5, color: tone, height: 1.15)),
                      ),
                    ]),
                  ]),
                ),
                if (st.lang == 'en' && b != null && !b.english) ...[const SizedBox(width: 6), const HindiOnlyTag()],
                const SizedBox(width: 6),
                const DropArrow(icon: Icons.arrow_drop_down_rounded, color: G.gold2, size: 30),
              ]),
            ),
          ]),
        ),
        )),
      ),
    );
  }
}

class _CardsTab extends StatefulWidget {
  const _CardsTab({super.key, required this.first, required this.seen});
  final CaBundle first;
  final ValueNotifier<String?> seen;
  @override
  State<_CardsTab> createState() => _CardsTabState();
}

class _CardsTabState extends State<_CardsTab> {
  /// "आज के करंट अफ़ेयर्स पढ़ें" (v0.3.6): 10वाँ समाचार-कार्ड (कम हों तो आख़िरी) सामने आते ही काम पूरा
  static const readTarget = 10;
  bool _marked = false;

  void _seen(int i, int n) {
    if (_marked || i < min(readTarget, n) - 1) return;
    _marked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).progress.markTask('ca');
    });
  }

  @override
  Widget build(BuildContext context) {
    final tag = caTagIn(AppScope.of(context));
    return _IssueScroll(
      first: widget.first,
      seen: widget.seen,
      rows: (b) {
        final list = [
          for (final c in b.cards)
            if (tag == null || c.tag == tag) c,
        ];
        return [
          for (final (i, c) in list.indexed)
            (_) {
              _seen(i, list.length);
              return Padding(padding: const EdgeInsets.only(bottom: 8), child: CaCardView(card: c));
            },
        ];
      },
    );
  }
}

/// फ़ीड के अपने `tag` से विषय (गिनती सहित, ज़्यादा वाले पहले)
List<(String, int)> caTags(CaBundle b) {
  final c = <String, int>{};
  for (final x in b.cards) {
    if (x.tag.isNotEmpty) c[x.tag] = (c[x.tag] ?? 0) + 1;
  }
  return [for (final e in c.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
}

/// चुनने लायक़ विषय: तय छह, फिर उतरे अंकों का कोई नया विषय। हर अंक में वही सूची, ताकि "बिहार" चुना रहे।
List<String> caAllTags(AppState st) {
  final out = [...caTagOrder];
  for (final i in st.feeds.caIssues) {
    for (final (t, _) in st.feeds.caIssue(i.id) == null ? const <(String, int)>[] : caTags(st.feeds.caIssue(i.id)!)) {
      if (!out.contains(t)) out.add(t);
    }
  }
  return out;
}

/// अभी चुना विषय (null = सभी)
String? caTagIn(AppState st) => caAllTags(st).contains(st.caTag) ? st.caTag : null;

/// एक अंक में चुने विषय की तीनों गिनती: तथ्य-कार्ड · वन-लाइनर · MCQ
({int cards, int ol, int mcq}) caCounts(CaBundle b, String? tag) => (
      cards: b.cards.where((c) => tag == null || c.tag == tag).length,
      ol: caOneLiners(b, tag).length,
      mcq: caQuestions(b, tag: tag).length,
    );

/// विषय चुना हो तो अभ्यास इतने अंकों का साथ में (चुना अंक + उससे पुराने), वरना केवल चुना अंक
const caPoolIssues = 5;

/// [first] और उससे पुराने अंक (विषय चुना हो तो); जो अभी नहीं उतरे वे एक-एक करके उतरते हैं, न मिले तो छोड़ दिए जाते हैं।
Future<List<CaBundle>> caPool(AppState st, CaBundle first, String? tag) async {
  if (tag == null) return [first];
  final all = st.feeds.caIssues;
  final at = all.indexWhere((x) => x.id == first.issue.id);
  if (at < 0) return [first];
  final out = <CaBundle>[];
  for (final i in all.skip(at).take(caPoolIssues)) {
    if (st.feeds.caIssue(i.id) == null) await st.feeds.loadIssue(i.id);
    if (st.feeds.caIssue(i.id) case final b?) out.add(b);
  }
  return out;
}

/// विषय का ड्रॉप-डाउन (गेम-रूप): एक पतला तिरछा बटन "🏷 विषय: सभी विषय (50) ▾" — छूने पर सूची (सभी विषय · बिहार (17) · …)।
/// कार्ड, वन-लाइनर और प्रश्न तीनों पर लगता है (याद रहता है)।
class CaTagPicker extends StatelessWidget {
  const CaTagPicker({super.key, required this.bundle, required this.tab});
  final CaBundle bundle;

  /// 0 = तथ्य-कार्ड · 1 = वन-लाइनर · 2 = MCQ (गिनती उसी की)
  final int tab;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final cur = caTagIn(st);
    int n(String? t) {
      final c = caCounts(bundle, t);
      return [c.cards, c.ol, c.mcq][tab];
    }

    TextStyle item(bool on) => TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: on ? C.ca : C.hi, height: 1.15);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          label: s.t('ca_pick_subject'),
          child: Container(
            height: Plain.h(40),
            padding: const EdgeInsets.only(left: 10),
            decoration: ShapeDecoration(
              shape: SlantBorder(slant: 8, side: BorderSide(color: C.ca.withValues(alpha: .75), width: 1.2)),
              gradient: OpLinear(colors: [G.deep(C.ca, .25), G.s1]),
            ),
            child: Row(children: [
              const Icon(Icons.sell_rounded, size: 16, color: C.ca),
              const SizedBox(width: 6),
              Text('${s.t('aaj_ca_subject')}:', style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13.5, color: C.muted, height: 1.1)),
              const SizedBox(width: 4),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(elevation: Plain.on ? 0 : 8, 
                    key: const ValueKey('ca_tag_dd'),
                    value: cur,
                    isExpanded: true,
                    isDense: true,
                    padding: const EdgeInsets.only(right: 6),
                    dropdownColor: G.s1,
                    iconEnabledColor: C.ca,
                    icon: DropArrow(icon: Icons.arrow_drop_down_rounded, color: C.ca, size: 26),
                    style: item(false),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(s.f('ca_all_subjects', {'n': n(null)}), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      for (final t in caAllTags(st)) DropdownMenuItem<String?>(value: t, child: Text('${caTagLabel(t, st.lang)} (${n(t)})', maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: st.setCaTag,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class CaCardView extends StatelessWidget {
  const CaCardView({super.key, required this.card});
  final CaCard card;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    // गेम-रूप: कटे-कोने वाला कार्ड, बाएँ आसमानी पतली किनार; विषय = छोटा तिरछा टैग; पढ़ाई-क्षेत्र शांत (कोई चमक नहीं)
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: G.line, width: 1.1)),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
      ),
      child: Stack(children: [
        Positioned(left: 0, top: 12, bottom: 12, child: Container(width: 3, color: C.ca)),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (card.tag.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
                      decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), color: C.ca.withValues(alpha: .18)),
                      child: Text(caTagLabel(card.tag, AppScope.of(context).lang), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: C.ca, height: 1.25)),
                    ),
                  if (card.date != null) Text(card.date!, style: tiny),
                ],
              ),
              const SizedBox(height: 6),
              Text(card.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.35)),
              const SizedBox(height: 6),
              for (final p in card.points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8, right: 8),
                        child: Transform.rotate(angle: .785, child: Container(width: 5, height: 5, color: C.ca)),
                      ),
                      Expanded(child: Text(p, style: const TextStyle(fontSize: 15, height: 1.45))),
                    ],
                  ),
                ),
              if (card.gk.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                  decoration: ShapeDecoration(
                    shape: ChamferShape(cut: 7, side: BorderSide(color: G.gold2.withValues(alpha: .35))),
                    color: const Duo(0xFF15130C, 0xFFF2F0E8, 0xFFF3F6FA),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.lightbulb_rounded, size: 14, color: Plain.title(G.gold2)),
                        const SizedBox(width: 4),
                        Text(s.t('ca_related_gk'), style: TextStyle(fontSize: 13, color: Plain.title(G.gold1), fontWeight: FontWeight.w800)),
                      ]),
                      const SizedBox(height: 3),
                      for (final g in card.gk)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text('• $g', style: const TextStyle(fontSize: 14, height: 1.4, color: C.muted)),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

/// अभ्यास के बटनों की सामग्री: विषय चुना हो तो पुराने अंक भी पीछे-पीछे उतरकर गिनती में जुड़ते हैं
class _CaPooled extends StatefulWidget {
  const _CaPooled({required this.first, required this.tag, required this.builder});
  final CaBundle first;
  final String? tag;
  final Widget Function(BuildContext context, List<CaBundle> pool, bool loading) builder;
  @override
  State<_CaPooled> createState() => _CaPooledState();
}

class _CaPooledState extends State<_CaPooled> {
  bool _busy = false;
  String? _for;

  Future<void> _load() async {
    final key = '${widget.first.issue.id}|${widget.tag}';
    if (_for == key) return;
    _for = key;
    _busy = widget.tag != null;
    if (widget.tag == null) return;
    await caPool(AppScope.read(context), widget.first, widget.tag);
    if (mounted && _for == key) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final feeds = AppScope.of(context).feeds;
    if (_for != '${widget.first.issue.id}|${widget.tag}') scheduleMicrotask(() => mounted ? _load() : null);
    final all = feeds.caIssues;
    final at = all.indexWhere((x) => x.id == widget.first.issue.id);
    final pool = widget.tag == null || at < 0
        ? [widget.first]
        : [for (final i in all.skip(at).take(caPoolIssues)) ?feeds.caIssue(i.id)];
    return widget.builder(context, pool, _busy);
  }
}

/// "बिहार · इस अंक और 4 पिछले अंकों से"
class _PoolNote extends StatelessWidget {
  const _PoolNote({required this.tag, required this.older, required this.loading});
  final String tag;
  final int older;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        loading ? st.s.t('ca_issue_wait') : st.s.f('ca_pool_note', {'t': caTagLabel(tag, st.lang), 'k': older}),
        key: const ValueKey('ca_pool_note'),
        style: tiny.pg,
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _OneLinersTab extends StatelessWidget {
  const _OneLinersTab({super.key, required this.first, required this.seen});
  final CaBundle first;
  final ValueNotifier<String?> seen;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final tag = caTagIn(st);
    return _IssueScroll(
      first: first,
      seen: seen,
      lines: true,
      head: _CaPooled(
        first: first,
        tag: tag,
        builder: (context, pool, loading) {
          final items = [
            for (final b in pool)
              for (final (i, (q, a)) in caOneLiners(b, tag).indexed) OneLinerItem.ol(OneLiner('ca-${b.issue.id}-ol-${tag == null ? '' : '$tag-'}$i', 'current_affairs', null, null, '$q → $a', null, 0)),
          ];
          if (items.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GameBtn(
                key: const ValueKey('ca_ol_go'),
                icon: Icons.bolt_rounded,
                height: Plain.h(44),
                label: tag == null ? s.f('ca_ol_start', {'n': items.length}) : s.f('ca_ol_start_tag', {'t': caTagLabel(tag, st.lang), 'n': items.length}),
                onTap: () => Navigator.push(
                  context,
                  page(OneLinerPager(exam: st.exam, title: 'PRAHAR · ${tag == null ? s.t('oneliners') : caTagLabel(tag, st.lang)}', items: items, scope: 'ca|${pool.first.issue.id}|${tag ?? ''}', stamp: 'ca')),
                ),
              ),
              if (tag != null) _PoolNote(tag: tag, older: pool.length - 1, loading: loading),
            ]),
          );
        },
      ),
      rows: (b) => [
        for (final (i, (q, a)) in caOneLiners(b, tag).indexed)
          (_) => Padding(padding: const EdgeInsets.only(bottom: 6), child: CaLine(n: i + 1, q: q, a: a)),
      ],
    );
  }
}

/// वन-लाइनर की एक पंक्ति: क्रमांक · प्रश्न · उत्तर (आसमानी, मोटा) — कटे-कोने वाला पतला डिब्बा
class CaLine extends StatelessWidget {
  const CaLine({super.key, required this.n, required this.q, required this.a});
  final int n;
  final String q, a;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const ShapeDecoration(
          shape: ChamferShape(cut: 8, side: BorderSide(color: G.line)),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 26,
              child: Text('$n', style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 14, color: C.ca, height: 1.5)),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$q  '),
                  TextSpan(text: a, style: const TextStyle(color: C.ca, fontWeight: FontWeight.w800)),
                ]),
                style: const TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ),
      );
}

/// चुने विषय के वन-लाइनर (null = सभी)। हर पंक्ति का विषय पहले से तय है (ca_tagger.dart), इसलिए फ़िल्टर हमेशा पक्का।
List<(String, String)> caOneLiners(CaBundle b, String? tag) {
  final p = b.practice;
  if (p == null) return const [];
  return [
    for (var i = 0; i < p.oneLiners.length; i++)
      if (tag == null || (i < p.olTags.length && p.olTags[i] == tag)) p.oneLiners[i],
  ];
}

/// CA MCQ → प्रश्न (मौजूदा test runner के लिए)
List<Question> caQuestions(CaBundle b, {String? tag}) => [
  for (final (i, m) in (b.practice?.mcq ?? const <CaMcq>[]).indexed)
    if (tag == null || m.tag == tag)
      Question(id: 'ca-${b.issue.id}-$i', subject: 'current_affairs', qHi: m.q, oHi: m.options, answer: m.answer, xHi: m.exp, origin: 'ca'),
];

/// चुने विषय का क्विज़। विषय चुना हो तो पिछले अंकों के प्रश्न भी ([oneIssue] = केवल [issue] के)।
Future<void> startCaQuiz(BuildContext context, {int? n, CaBundle? issue, bool oneIssue = false}) {
  final st = AppScope.read(context);
  final b = issue ?? st.feeds.ca;
  return startTest(context, () async {
    if (b == null) return null;
    final tag = caTagIn(st);
    final pool = oneIssue ? [b] : await caPool(st, b, tag);
    final qs = [for (final x in pool) ...caQuestions(x, tag: tag)];
    if (n != null && n < qs.length) {
      qs.shuffle(Random(st.now.millisecondsSinceEpoch));
      qs.removeRange(n, qs.length);
    }
    final label = tag == null || oneIssue ? caIssueLabel(b.issue.label, st.lang) : caTagLabel(tag, st.lang);
    // track: false — ये प्रश्न सामग्री-पैक में नहीं, इसलिए ग़लती-डायरी/महारत में नहीं; सिक्के और पढ़ाई-समय हाँ
    return TestSpec(kind: 'ca_quiz', exam: st.exam, title: 'PRAHAR $label', questions: qs, track: false);
  });
}

/// MCQ: ऊपर सूचना + क्विज़ के बटन; नीचे स्क्रोल पर हर पुराने अंक का अपना बटन (चुने विषय की गिनती के साथ)
class _McqTab extends StatelessWidget {
  const _McqTab({super.key, required this.first, required this.seen});
  final CaBundle first;
  final ValueNotifier<String?> seen;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final tag = caTagIn(st);
    return _IssueScroll(
      first: first,
      seen: seen,
      lines: true,
      head: _CaPooled(first: first, tag: tag, builder: (context, pool, loading) {
        final n = pool.fold(0, (a, b) => a + caQuestions(b, tag: tag).length);
        if (n == 0) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // पतला सूचना-डिब्बा: ❓ · "80 MCQ — इस सप्ताह की घटनाएँ" · छोटी पंक्ति
          DecoratedBox(
            key: const ValueKey('ca_mcq_info'),
            decoration: ShapeDecoration(
              shape: const ChamferShape(cut: 10, side: BorderSide(color: G.line)),
              gradient: OpLinear(colors: [G.deep(G.mcq, .40), const Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)]),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const ShapeDecoration(shape: ChamferShape(cut: 7), color: G.mcq),
                  child: const Icon(Icons.quiz_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tag == null ? s.f('ca_mcq_t', {'n': n}) : s.f('ca_mcq_t_tag', {'t': caTagLabel(tag, st.lang), 'n': n}),
                        style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi, height: 1.2)),
                    const SizedBox(height: 2),
                    Text(s.t('ca_mcq_s'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 12.5, color: G.muted, height: 1.3)),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          if (n > 20) ...[
            GameBtn(key: const ValueKey('ca_quiz_20'), icon: Icons.play_arrow_rounded, height: 44, label: s.f('ca_quiz_n', {'n': 20}), onTap: () => startCaQuiz(context, n: 20, issue: first)),
            const SizedBox(height: 10),
          ],
          GameBtn(key: const ValueKey('ca_quiz_all'), kind: n > 20 ? GameBtnKind.dark : GameBtnKind.gold, color: C.ca, height: 44, label: s.f('ca_quiz_all', {'n': n}), onTap: () => startCaQuiz(context, issue: first)),
          if (tag != null) _PoolNote(tag: tag, older: pool.length - 1, loading: loading),
          const SizedBox(height: 10),
        ]);
      }),
      rows: (b) {
        final n = caQuestions(b, tag: tag).length;
        if (n == 0) return const [];
        // बिना विषय के चुने अंक का यही बटन ऊपर है
        if (tag == null && b.issue.id == first.issue.id) return [(_) => const SizedBox.shrink()];
        return [
          (c) => GameBtn(key: ValueKey('ca_quiz_${b.issue.id}'), kind: GameBtnKind.dark, color: C.ca, height: 44, icon: Icons.quiz_rounded, label: s.f('ca_quiz_issue', {'n': n}), onTap: () => startCaQuiz(c, issue: b, oneIssue: true)),
        ];
      },
    );
  }
}

/// एक पंक्ति वाला टैब: नाम + छोटा गिनती-बिल्ला (जगह कम हो तो पूरा टैब थोड़ा छोटा — कुछ नहीं कटता)
class _CaTab extends StatelessWidget {
  const _CaTab({super.key, required this.label, required this.n});
  final String label;
  final int n;
  @override
  Widget build(BuildContext context) => Tab(
        height: Plain.h(38),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, maxLines: 1),
            const SizedBox(width: 4),
            Text('$n', maxLines: 1, style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12, height: 1.1)),
          ]),
        ),
      );
}
