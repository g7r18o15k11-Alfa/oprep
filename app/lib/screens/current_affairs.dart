import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../content/feeds.dart';
import '../content/label_en.dart';
import '../content/models.dart';
import '../engine/builder.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show ChamferShape, G, GameBtn, GameBtnKind, SlantBorder;
import '../widgets/study_zone.dart';
import 'oneliners.dart';
import 'test_runner.dart';

String fmtD(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// करंट अफ़ेयर्स — ALFA PRAHAR साप्ताहिक (alfaacademy.in; बिना इंटरनेट APK की प्रति)
class CurrentAffairsScreen extends StatelessWidget {
  const CurrentAffairsScreen({super.key, this.initialTab = 0});

  /// 0 = तथ्य-कार्ड · 1 = वन-लाइनर · 2 = MCQ (पढ़ाई टैब के "करंट अफ़ेयर्स" विषय से)
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final b = st.feeds.ca;
    if (b == null) {
      return Scaffold(
        appBar: AppBar(title: Text(s.t('ca_title'))),
        body: Padding(padding: const EdgeInsets.all(20), child: EmptyNote(s.t('ca_none'))),
      );
    }
    final p = b.practice;
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('ca_title')),
          // गेम-रूप (19 दिसं 2026, निदेशक: "करंट अफ़ेयर्स अब भी पुराने मॉडल पर"): पतली तिरछी segmented पट्टी (40dp),
          // एक ही पंक्ति में नाम + गिनती-बिल्ला; चुना = आसमानी भराव
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: DecoratedBox(
                decoration: const ShapeDecoration(color: Color(0xFF0D1122), shape: SlantBorder(slant: 8, side: BorderSide(color: G.line))),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: TabBar(
                    indicator: ShapeDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(C.ca, Colors.white, .15)!, C.ca]),
                      shape: const SlantBorder(slant: 8),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                    labelColor: const Color(0xFF04131C),
                    unselectedLabelColor: C.muted,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    labelStyle: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5),
                    unselectedLabelStyle: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 14.5),
                    tabs: [
                      _CaTab(key: const ValueKey('ca_tab_0'), label: s.t('ca_tab_cards_t'), n: b.cards.length),
                      _CaTab(key: const ValueKey('ca_tab_1'), label: s.t('ca_tab_ol_t'), n: p?.oneLiners.length ?? 0),
                      _CaTab(key: const ValueKey('ca_tab_2'), label: s.t('ca_tab_mcq_t'), n: p?.mcq.length ?? 0),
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
              CaHeader(bundle: b),
              // v0.3.2 (निदेशक): विषय का dropdown — कार्ड, वन-लाइनर और प्रश्न तीनों पर (याद रहता है)
              CaTagPicker(bundle: b),
              Expanded(
                child: TabBarView(
                  children: [
                    _CardsTab(
                      cards: [
                        for (final c in b.cards)
                          if (caTagOk(st.caTag, c.tag, b)) c,
                      ],
                    ),
                    _OneLinersTab(bundle: b),
                    _McqTab(bundle: b),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "PRAHAR अंक 11 · 16–22 नवंबर 2026" + ताज़गी — एक पतली तिरछी पट्टी (गेम-रूप, 19 दिसं 2026): बाएँ आसमानी
/// किनार, 📰, अंक का नाम एक पंक्ति में; नीचे छोटी पंक्ति में ☁ ऑनलाइन/ऑफ़लाइन (+ English में "Hindi only")।
class CaHeader extends StatelessWidget {
  const CaHeader({super.key, required this.bundle});
  final CaBundle bundle;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final i = bundle.issue;
    final live = bundle.live;
    // समीक्षा 12 🟡: English UI में "PRAHAR अंक 11" नहीं, "PRAHAR Issue 11 · 16–22 November 2026"
    final label = caIssueLabel(i.label, st.lang);
    final status = live ? s.f('feed_live', {'d': bundle.fetchedAt == null ? '' : fmtD(bundle.fetchedAt!)}) : s.t('feed_offline');
    return Padding(
      key: const ValueKey('ca_header'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Semantics(
        label: 'PRAHAR $label, ${s.f('ca_source', {'from': fmtD(i.from), 'to': fmtD(i.to)})}',
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 9, both: false),
            gradient: LinearGradient(colors: [G.deep(C.ca, .45), const Color(0xFF121730)], stops: const [0, .7]),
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
                      child: Text('PRAHAR $label', maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: Colors.white, height: 1.15)),
                    ),
                    const SizedBox(height: 1),
                    Row(children: [
                      Icon(live ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, size: 13, color: live ? C.greenText : C.yellowText),
                      const SizedBox(width: 4),
                      Expanded(
                        // समीक्षा 12 🟠5: "Offline copy (refreshes when …" न कटे — दो पंक्ति तक
                        child: Text(status, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 11.5, color: live ? C.greenText : C.yellowText, height: 1.15)),
                      ),
                    ]),
                  ]),
                ),
                if (st.lang == 'en' && !bundle.english) ...[const SizedBox(width: 6), const HindiOnlyTag()],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _CardsTab extends StatefulWidget {
  const _CardsTab({required this.cards});
  final List<CaCard> cards;
  @override
  State<_CardsTab> createState() => _CardsTabState();
}

class _CardsTabState extends State<_CardsTab> {
  /// "आज के करंट अफ़ेयर्स पढ़ें" (v0.3.6): 10वाँ समाचार-कार्ड (कम हों तो आख़िरी) सामने आते ही काम पूरा
  static const readTarget = 10;
  bool _marked = false;

  void _seen(int i) {
    if (_marked || i < (widget.cards.length < readTarget ? widget.cards.length - 1 : readTarget - 1)) return;
    _marked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).progress.markTask('ca');
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.cards;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: list.length,
      itemBuilder: (context, i) {
        _seen(i);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: CaCardView(card: list[i]),
        );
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

/// चुना विषय इस अंक में हो तभी लगे (पुराने अंक का विषय नए में न हो = सभी)
bool caTagOk(String? chosen, String? tag, CaBundle b) {
  if (chosen == null || !caTags(b).any((t) => t.$1 == chosen)) return true;
  return tag == chosen;
}

/// विषय का ड्रॉप-डाउन (गेम-रूप): एक पतला तिरछा बटन "🏷 विषय: सभी विषय (50) ▾" — छूने पर सूची (सभी विषय · बिहार (17) · …)।
/// कार्ड, वन-लाइनर और प्रश्न तीनों पर लगता है (याद रहता है)।
class CaTagPicker extends StatelessWidget {
  const CaTagPicker({super.key, required this.bundle});
  final CaBundle bundle;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final tags = caTags(bundle);
    if (tags.isEmpty) return const SizedBox.shrink();
    final cur = tags.any((t) => t.$1 == st.caTag) ? st.caTag : null;
    final practiceTagged = caPracticeTagged(bundle);
    TextStyle item(bool on) => TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: on ? C.ca : Colors.white, height: 1.15);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          label: s.t('ca_pick_subject'),
          child: Container(
            height: 40,
            padding: const EdgeInsets.only(left: 10),
            decoration: ShapeDecoration(
              shape: SlantBorder(slant: 8, side: BorderSide(color: C.ca.withValues(alpha: .75), width: 1.2)),
              gradient: LinearGradient(colors: [G.deep(C.ca, .25), G.s1]),
            ),
            child: Row(children: [
              const Icon(Icons.sell_rounded, size: 16, color: C.ca),
              const SizedBox(width: 6),
              Text('${s.t('aaj_ca_subject')}:', style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13.5, color: C.muted, height: 1.1)),
              const SizedBox(width: 4),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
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
                      DropdownMenuItem<String?>(value: null, child: Text(s.f('ca_all_subjects', {'n': bundle.cards.length}), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      for (final (t, n) in tags) DropdownMenuItem<String?>(value: t, child: Text('${caTagLabel(t, st.lang)} ($n)', maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: st.setCaTag,
                  ),
                ),
              ),
            ]),
          ),
        ),
        if (cur != null && !practiceTagged)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(s.t('ca_practice_untagged'), style: tiny),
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
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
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
                    color: const Color(0xFF15130C),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.lightbulb_rounded, size: 14, color: G.gold2),
                        const SizedBox(width: 4),
                        Text(s.t('ca_related_gk'), style: const TextStyle(fontSize: 13, color: G.gold1, fontWeight: FontWeight.w800)),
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

class _OneLinersTab extends StatelessWidget {
  const _OneLinersTab({required this.bundle});
  final CaBundle bundle;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final ol = caOneLiners(bundle, st.caTag);
    if (ol.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: EmptyNote(s.t('ca_practice_none')));
    final items = [
      for (final (i, (q, a)) in ol.indexed) OneLinerItem.ol(OneLiner('ca-${bundle.issue.id}-ol-$i', 'current_affairs', null, null, '$q → $a', null, 0)),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      children: [
        GameBtn(
          key: const ValueKey('ca_ol_go'),
          icon: Icons.bolt_rounded,
          height: 44,
          label: s.f('ca_ol_start', {'n': ol.length}),
          onTap: () => Navigator.push(context, page(OneLinerPager(exam: st.exam, title: 'PRAHAR · ${s.t('oneliners')}', items: items))),
        ),
        const SizedBox(height: 10),
        for (final (i, (q, a)) in ol.take(5).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: CaLine(n: i + 1, q: q, a: a),
          ),
        if (ol.length > 5) Text(s.f('ca_more', {'n': ol.length - 5}), style: small, textAlign: TextAlign.center),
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
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 20,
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

/// अभ्यास-सामग्री (वन-लाइनर/MCQ) पर विषय-टैग हैं? (v0.3.3: बंडल वाला अंक tools/content_pack/ca_tags.py से टैग होता है;
/// वेबसाइट से आया नया अंक बिना टैग हो सकता है)
bool caPracticeTagged(CaBundle b) {
  final p = b.practice;
  return p != null && (p.olTags.any((t) => t != null) || p.mcq.any((m) => m.tag != null));
}

/// एक अभ्यास-पंक्ति चुने विषय में दिखे? टैग वाले अंक में: चुना विषय = सिर्फ़ उसी विषय की पंक्तियाँ, बिना टैग वाली
/// पंक्ति सिर्फ़ "सभी विषय" में। बिना टैग वाले अंक में सब दिखती हैं (साथ में "अभी विषय-वार नहीं बँटे" वाली पंक्ति)।
bool caItemShown(String? chosen, String? itemTag, CaBundle b) {
  if (chosen == null || !caTags(b).any((t) => t.$1 == chosen)) return true;
  if (!caPracticeTagged(b)) return true;
  return itemTag == chosen;
}

/// चुने विषय के वन-लाइनर
List<(String, String)> caOneLiners(CaBundle b, String? tag) {
  final p = b.practice;
  if (p == null) return const [];
  return [
    for (var i = 0; i < p.oneLiners.length; i++)
      if (caItemShown(tag, i < p.olTags.length ? p.olTags[i] : null, b)) p.oneLiners[i],
  ];
}

/// CA MCQ → प्रश्न (मौजूदा test runner के लिए)
List<Question> caQuestions(CaBundle b, {String? tag}) => [
  for (final (i, m) in (b.practice?.mcq ?? const <CaMcq>[]).indexed)
    if (caItemShown(tag, m.tag, b))
      Question(id: 'ca-${b.issue.id}-$i', subject: 'current_affairs', qHi: m.q, oHi: m.options, answer: m.answer, xHi: m.exp, origin: 'ca'),
];

Future<void> startCaQuiz(BuildContext context, {int? n}) {
  final st = AppScope.read(context);
  final b = st.feeds.ca;
  return startTest(context, () async {
    if (b == null) return null;
    final qs = caQuestions(b, tag: st.caTag);
    if (n != null && n < qs.length) {
      qs.shuffle(Random(st.now.millisecondsSinceEpoch));
      qs.removeRange(n, qs.length);
    }
    // track: false — ये प्रश्न सामग्री-पैक में नहीं, इसलिए ग़लती-डायरी/महारत में नहीं; सिक्के और पढ़ाई-समय हाँ
    return TestSpec(kind: 'ca_quiz', exam: st.exam, title: 'PRAHAR ${caIssueLabel(b.issue.label, st.lang)}', questions: qs, track: false);
  });
}

class _McqTab extends StatelessWidget {
  const _McqTab({required this.bundle});
  final CaBundle bundle;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final n = bundle.practice?.mcq.length ?? 0;
    if (n == 0) return Padding(padding: const EdgeInsets.all(20), child: EmptyNote(s.t('ca_practice_none')));
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      children: [
        // पतला सूचना-डिब्बा: ❓ · "80 MCQ — इस सप्ताह की घटनाएँ" · छोटी पंक्ति
        DecoratedBox(
          key: const ValueKey('ca_mcq_info'),
          decoration: ShapeDecoration(
            shape: const ChamferShape(cut: 10, side: BorderSide(color: G.line)),
            gradient: LinearGradient(colors: [G.deep(G.mcq, .40), const Color(0xFF0D1122)]),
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
                  Text(s.f('ca_mcq_t', {'n': n}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: Colors.white, height: 1.2)),
                  const SizedBox(height: 2),
                  Text(s.t('ca_mcq_s'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 12.5, color: G.muted, height: 1.3)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        GameBtn(key: const ValueKey('ca_quiz_20'), icon: Icons.play_arrow_rounded, height: 44, label: s.f('ca_quiz_n', {'n': min(20, n)}), onTap: () => startCaQuiz(context, n: 20)),
        const SizedBox(height: 10),
        GameBtn(key: const ValueKey('ca_quiz_all'), kind: GameBtnKind.dark, color: C.ca, height: 44, label: s.f('ca_quiz_all', {'n': n}), onTap: () => startCaQuiz(context)),
      ],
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
        height: 38,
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
