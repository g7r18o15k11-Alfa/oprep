import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../content/feeds.dart';
import '../content/models.dart';
import '../engine/builder.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show ChamferShape, G, SlantBorder;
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
          // गेम-रूप: Material टैब-पट्टी की जगह तिरछे खानों वाली segmented पट्टी (चुना = आसमानी भराव)
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(58),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
              child: DecoratedBox(
                decoration: const ShapeDecoration(color: Color(0xFF0D1122), shape: ChamferShape(cut: 8, side: BorderSide(color: G.line))),
                child: Padding(
                  padding: const EdgeInsets.all(3),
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
                    labelPadding: EdgeInsets.zero,
                    labelStyle: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15),
                    // v0.3.4: 320 dp पर "वन-लाइनर (78)" कटता था — नाम ऊपर, गिनती नीचे (दो पंक्ति, पूरा दिखे)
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

/// "PRAHAR अंक 11 · 16–22 नवंबर 2026" + स्रोत + ताज़गी
class CaHeader extends StatelessWidget {
  const CaHeader({super.key, required this.bundle});
  final CaBundle bundle;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final i = bundle.issue;
    // v0.3.6: अंक की जानकारी अपने डिब्बे में
    return InfoBox(
      tone: C.ca,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PRAHAR ${i.label}', style: h2.copyWith(color: C.ca)),
          const SizedBox(height: 2),
          Text(s.f('ca_source', {'from': fmtD(i.from), 'to': fmtD(i.to)}), style: small),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [
            bundle.live
                ? Tag(
                    s.f('feed_live', {'d': bundle.fetchedAt == null ? '' : fmtD(bundle.fetchedAt!)}),
                    color: C.greenText,
                    bg: C.greenBg,
                    icon: Icons.cloud_done_rounded,
                  )
                : Tag(s.t('feed_offline'), color: C.yellowText, bg: C.yellowBg, icon: Icons.cloud_off_rounded),
            const HindiOnlyTag(),
          ]),
        ],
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
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      itemCount: list.length,
      itemBuilder: (context, i) {
        _seen(i);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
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

/// "अपनी पसंद के विषय के करंट अफ़ेयर्स चुनें:" + dropdown (सभी विषय · बिहार (17) · …)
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
    return InfoBox(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('ca_pick_subject'), style: ts(14.5, w: FontWeight.w800, h: 1.3)),
          const SizedBox(height: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.ca.withValues(alpha: .6)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                key: const ValueKey('ca_tag_dd'),
                value: cur,
                isExpanded: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                borderRadius: BorderRadius.circular(12),
                dropdownColor: C.card,
                iconEnabledColor: C.ca,
                style: ts(15.5, w: FontWeight.w700),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text(s.f('ca_all_subjects', {'n': bundle.cards.length}))),
                  for (final (t, n) in tags) DropdownMenuItem<String?>(value: t, child: Text('$t ($n)')),
                ],
                onChanged: st.setCaTag,
              ),
            ),
          ),
          if (cur != null && !practiceTagged)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(s.t('ca_practice_untagged'), style: tiny),
            ),
        ],
      ),
    );
  }
}

class CaCardView extends StatelessWidget {
  const CaCardView({super.key, required this.card});
  final CaCard card;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (card.tag.isNotEmpty) Tag(card.tag, color: C.ca, bg: C.caBg),
              if (card.date != null) Text(card.date!, style: tiny),
            ],
          ),
          const SizedBox(height: 8),
          Text(card.title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.4)),
          const SizedBox(height: 8),
          for (final p in card.points)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 8, right: 8),
                    child: Icon(Icons.circle, size: 5, color: C.ca),
                  ),
                  Expanded(child: Text(p, style: const TextStyle(fontSize: 15, height: 1.45))),
                ],
              ),
            ),
          if (card.gk.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: C.card2,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: C.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('ca_related_gk'),
                    style: const TextStyle(fontSize: 13, color: C.gold, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  for (final g in card.gk)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('• $g', style: const TextStyle(fontSize: 14, height: 1.4, color: C.muted)),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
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
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        PrimaryButton(
          icon: Icons.bolt_rounded,
          label: s.f('ca_ol_start', {'n': ol.length}),
          onPressed: () => Navigator.push(context, page(OneLinerPager(exam: st.exam, title: 'PRAHAR · ${s.t('oneliners')}', items: items))),
        ),
        const SizedBox(height: 14),
        for (final (q, a) in ol.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Box(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$q  '),
                    TextSpan(
                      text: a,
                      style: const TextStyle(color: C.ca, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                style: const TextStyle(fontSize: 15.5, height: 1.45, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        if (ol.length > 5) Text(s.f('ca_more', {'n': ol.length - 5}), style: small, textAlign: TextAlign.center),
      ],
    );
  }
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
    return TestSpec(kind: 'ca_quiz', exam: st.exam, title: 'PRAHAR ${b.issue.label}', questions: qs, track: false);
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
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.quiz_rounded, color: C.ca, size: 30),
              const SizedBox(height: 8),
              Text(s.f('ca_mcq_t', {'n': n}), style: h2),
              const SizedBox(height: 4),
              Text(s.t('ca_mcq_s'), style: small),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(icon: Icons.play_arrow_rounded, label: s.f('ca_quiz_n', {'n': min(20, n)}), onPressed: () => startCaQuiz(context, n: 20)),
        const SizedBox(height: 10),
        PrimaryButton(outline: true, label: s.f('ca_quiz_all', {'n': n}), onPressed: () => startCaQuiz(context)),
      ],
    );
  }
}


/// दो पंक्ति वाला टैब: नाम + (गिनती) — कोई अक्षर नहीं कटता
class _CaTab extends StatelessWidget {
  const _CaTab({super.key, required this.label, required this.n});
  final String label;
  final int n;
  @override
  Widget build(BuildContext context) => Tab(
        height: 46,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, height: 1.15))),
          Text('($n)', maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 12.5, height: 1.1)),
        ]),
      );
}
