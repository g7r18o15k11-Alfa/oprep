import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/tts.dart';
import '../engine/builder.dart';
import '../media/topic_media.dart';
import '../widgets/common.dart';
import '../widgets/rewards.dart';
import '../widgets/study_zone.dart';
import '../widgets/topic_media_bar.dart';
import '../widgets/topic_picker.dart';
import 'notes.dart';

/// वन-लाइनर — 10-10 के पन्ने; "अगले 10" दबाने पर वे 10 "देखे" गिने जाते हैं (सही गिनती, बिना अंदाज़े)।
/// v0.3.1: हर पंक्ति पर 🔊 · "सब सुनें" · छूने पर जुड़े तथ्य · हर 10 पर शाबाशी · set पूरा होने पर popup + अगला क़दम।
class OneLinersScreen extends StatelessWidget {
  const OneLinersScreen({super.key, required this.exam, required this.subject, this.topic, this.chapter});
  final String exam;
  final Subject subject;
  final Topic? topic;

  /// "पूरा भाग" के वन-लाइनर
  final Chapter? chapter;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return FutureBuilder<List<OneLiner>>(
      future: st.repo.oneliners(exam, subject.id),
      builder: (context, snap) {
        if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const Loading());
        var list = snap.data!;
        if (topic != null) list = list.where((o) => o.topic == topic!.id).toList();
        if (chapter != null) list = list.where((o) => o.chapter == chapter!.id).toList();
        return OneLinerPager(
          exam: exam,
          title: topic?.name(st.lang) ?? chapter?.name(st.lang) ?? subject.name(st.lang),
          items: [for (final o in list) OneLinerItem.ol(o)],
          topic: topic,
          startAt: topic == null ? 0 : st.progress.olSeenFor(exam, topic!.id),
        );
      },
    );
  }
}

/// आज के 50 वन-लाइनर: पहले आपके ग़लत प्रश्न, फिर कमज़ोर टॉपिक, फिर सिलेबस-अनुपात से मिक्स
class DailyOneLinersScreen extends StatelessWidget {
  const DailyOneLinersScreen({super.key, required this.exam});
  final String exam;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return FutureBuilder<List<OneLinerItem>>(
      future: st.builder.dailyOneLinerList(exam, st.now, st.lang),
      builder: (context, snap) {
        if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const Loading());
        return OneLinerPager(exam: exam, title: st.s.t('m_ol'), items: snap.data!, startAt: 0, daily: true);
      },
    );
  }
}

class OneLinerPager extends StatefulWidget {
  const OneLinerPager({super.key, required this.exam, required this.title, required this.items, this.topic, this.startAt = 0, this.daily = false});
  final String exam, title;
  final List<OneLinerItem> items;
  final Topic? topic;
  final int startAt;
  final bool daily;
  @override
  State<OneLinerPager> createState() => OneLinerPagerState();
}

class OneLinerPagerState extends State<OneLinerPager> {
  static const pageSize = 10;
  late int _page = widget.startAt >= widget.items.length ? 0 : widget.startAt ~/ pageSize;
  final _scroll = ScrollController();

  /// "सब सुनें": अभी कौन-सी पंक्ति (पन्ने में index), null = बंद
  int? playing;
  bool paused = false;
  int _gen = 0;

  /// इस टॉपिक का रिकॉर्ड किया ऑडियो/वीडियो (catalog में हो तो); न हो तो पुराना "सब सुनें"
  TopicMediaEntry? _media;

  @override
  void initState() {
    super.initState();
    final t = widget.topic;
    if (t != null) {
      TopicMedia.instance.entry(widget.exam, t.id).then((e) {
        if (mounted && e != null) setState(() => _media = e);
      });
    }
  }

  int get _pages => (widget.items.length / pageSize).ceil();
  int get pageIndex => _page;

  List<OneLinerItem> get slice {
    final from = _page * pageSize;
    return widget.items.sublist(from, (from + pageSize).clamp(0, widget.items.length));
  }

  /// अगले 10 — गिनती, सिक्के, शाबाशी; आख़िरी पन्ने पर set पूरा
  Future<void> next() async {
    await _stopAll();
    if (!mounted) return;
    final st = AppScope.read(context);
    final end = ((_page + 1) * pageSize).clamp(0, widget.items.length);
    final newly = end - _page * pageSize;
    st.progress.markOneLiners(newly, exam: widget.exam, topic: widget.topic, highWater: widget.topic == null ? null : end);
    st.settle();
    if (_page + 1 < _pages) {
      st.fb.coin();
      showMilestone(context, st.s.f('ol_milestone', {'n': end}));
      unawaited(_stopAll());
      setState(() => _page++);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else {
      st.fb.complete();
      await showSetComplete(context, exam: widget.exam, topic: widget.topic, count: widget.items.length);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _stopAll() async {
    _gen++;
    if (playing != null) await Speaker.instance.stop();
    if (mounted) setState(() => playing = null);
  }

  /// एक पंक्ति बोलें
  Future<void> speakOne(String text) async {
    await _stopAll();
    if (!mounted) return;
    final st = AppScope.read(context);
    final r = await Speaker.instance.speak(text, st.lang == 'en' && !RegExp(r'[ऀ-ॿ]').hasMatch(text) ? 'en' : 'hi');
    if (mounted) _speakError(r);
  }

  void _speakError(SpeakResult r) {
    final s = AppScope.read(context).s;
    if (r == SpeakResult.noVoice) infoSheet(context, s.t('tts_no_voice_t'), s.t('tts_no_voice'));
    if (r == SpeakResult.failed) toast(context, s.t('tts_fail'));
  }

  /// "सब सुनें": इस पन्ने के वन-लाइनर एक-एक करके; रोकें/अगला
  Future<void> listenAll({int from = 0}) async {
    final st = AppScope.read(context);
    final gen = ++_gen;
    final items = slice;
    setState(() {
      playing = from;
      paused = false;
    });
    for (var i = from; i < items.length; i++) {
      if (gen != _gen || !mounted) return;
      setState(() => playing = i);
      final text = items[i].text(st.lang);
      final r = await Speaker.instance.speak(text, st.lang == 'en' && !RegExp(r'[ऀ-ॿ]').hasMatch(text) ? 'en' : 'hi');
      if (gen != _gen || !mounted) return;
      if (r != SpeakResult.ok) {
        _speakError(r);
        setState(() => playing = null);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    if (gen == _gen && mounted) setState(() => playing = null);
  }

  void pause() {
    _gen++;
    Speaker.instance.stop();
    setState(() => paused = true);
  }

  void resume() => listenAll(from: playing ?? 0);

  void skip() {
    final i = (playing ?? -1) + 1;
    Speaker.instance.stop();
    if (i >= slice.length) {
      _stopAll();
    } else {
      listenAll(from: i);
    }
  }

  @override
  void dispose() {
    _gen++;
    // स्क्रीन छोड़ते ही आवाज़ बंद — एक पंक्ति वाली 🔊 भी (वह playing नहीं बदलती)
    Speaker.instance.stop();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (widget.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyState(illo: 'empty', text: s.t('ol_not_yet')),
        ),
      );
    }
    final from = _page * pageSize;
    final items = slice;
    final done = from;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.topic == null ? widget.title : s.t('tab_study'), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: const [ReadSizeButtons()],
      ),
      body: StudyZone(
        kind: 'oneliners',
        topic: widget.topic == null ? null : '${widget.exam}|${widget.topic!.id}',
        child: Column(
          children: [
            if (widget.topic != null) TopicReaderHeader(exam: widget.exam, topic: widget.topic!, tab: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
              child: Row(
                children: [
                  Text('$done/${widget.items.length}', style: numStyle(15, color: C.ol)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HudBar(value: done / widget.items.length, color: C.ol, segments: 10, height: 8),
                  ),
                  const SizedBox(width: 4),
                  if (_media?.audio == null) _ListenAllButton(state: this),
                ],
              ),
            ),
            if (_media != null) TopicMediaBar(entry: _media!),
            if (playing != null || paused) _PlayerBar(state: this),
            Expanded(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.oneLinerScale)),
                child: ListView.separated(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => OneLinerCard(
                    key: ValueKey('ol_${from + i}'),
                    item: items[i],
                    n: from + i + 1,
                    active: playing == i,
                    onSpeak: () => speakOne(items[i].text(st.lang)),
                    onOpen: () => _openFacts(items[i]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: PrimaryBtn(
            _page + 1 < _pages ? s.t('next_10') : s.t('finish'),
            key: const ValueKey('ol_next'),
            icon: _page + 1 < _pages ? Icons.arrow_forward_rounded : Icons.check_rounded,
            onPressed: next,
          ),
        ),
      ),
    );
  }

  /// छूने पर: जुड़े तथ्य (हर एक पर 🔊) + "नोट्स में पढ़ें"। न तथ्य हों न नोट्स — तो कुछ नहीं।
  void _openFacts(OneLinerItem item) {
    final st = AppScope.read(context);
    final m = st.repo.manifestIfLoaded(widget.exam);
    final t = item.topic == null ? null : m?.topicById[item.topic];
    final facts = item.oneLiner?.factsIn(st.lang) ?? item.question?.factsIn(st.lang) ?? const [];
    final notes = t != null && t.notes;
    if (facts.isEmpty && !notes) return;
    showFactsSheet(
      context,
      text: item.text(st.lang),
      facts: facts,
      onNotes: notes ? () => Navigator.push(context, page(NotesScreen(exam: widget.exam, topic: t))) : null,
    );
  }
}

class _ListenAllButton extends StatelessWidget {
  const _ListenAllButton({required this.state});
  final OneLinerPagerState state;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final on = state.playing != null || state.paused;
    return TonalBtn(
      on ? s.t('ol_listen_stop') : s.t('ol_listen_all'),
      key: const ValueKey('ol_listen_all'),
      color: C.ol,
      expand: false,
      icon: on ? Icons.stop_rounded : Icons.headphones_rounded,
      onPressed: () => on ? state._stopAll() : state.listenAll(),
    );
  }
}

class _PlayerBar extends StatelessWidget {
  const _PlayerBar({required this.state});
  final OneLinerPagerState state;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final i = (state.playing ?? 0) + 1;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: C.tint(C.ol, .14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.ol.withValues(alpha: .5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.graphic_eq_rounded, color: C.ol, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.f('ol_listening', {'i': i, 'n': state.slice.length}),
              style: ts(14, w: FontWeight.w700, c: C.ol),
            ),
          ),
          IconButton(
            key: const ValueKey('ol_pause'),
            tooltip: state.paused ? s.t('ol_resume') : s.t('ol_pause'),
            onPressed: state.paused ? state.resume : state.pause,
            icon: Icon(state.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: C.ol),
          ),
          IconButton(
            key: const ValueKey('ol_skip'),
            tooltip: s.t('ol_skip'),
            onPressed: state.skip,
            icon: const Icon(Icons.skip_next_rounded, color: C.ol),
          ),
        ],
      ),
    );
  }
}

/// एक वन-लाइनर: क्रम · पाठ (उत्तर फ़िरोज़ी) · 🔊 · "पेपर में आया" (★ वर्ष)। छूने पर जुड़े तथ्य।
class OneLinerCard extends StatelessWidget {
  const OneLinerCard({super.key, required this.item, required this.n, required this.onSpeak, this.onOpen, this.active = false});
  final OneLinerItem item;
  final int n;
  final VoidCallback onSpeak;
  final VoidCallback? onOpen;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final full = item.text(st.lang);
    // "★ 2025" = किस वर्ष पेपर में आया — फ़ॉन्ट में ★ नहीं, इसलिए आइकन-टैग
    final star = full.indexOf('★');
    final text = star >= 0 ? full.substring(0, star).trimRight() : full;
    final pyqYears = star >= 0 ? full.substring(star + 1).trim() : null;
    final arrow = text.indexOf('→');
    final hasFacts = (item.oneLiner?.facts.isNotEmpty ?? false) || (item.question?.facts.isNotEmpty ?? false);
    const base = TextStyle(fontSize: 16, height: 1.45, fontWeight: FontWeight.w600, color: C.text);
    final edge = item.isMistake ? C.medium : (active ? C.ol : C.line);
    return Material(
      color: item.isMistake ? C.tint(C.medium, .10) : (active ? C.tint(C.ol, .12) : const Color(0xD9151A23)),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: edge, width: active ? 1.6 : 1),
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 2, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SizedBox(
                  width: 24,
                  child: Text('$n', style: numStyle(12.5, color: C.faint)),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.isMistake) ...[
                      Tag(s.t('not_done_before'), color: C.medium, bg: C.tint(C.medium, .18), icon: Icons.history_rounded),
                      const SizedBox(height: 4),
                    ],
                    // v0.3.8 (निदेशक): प्रश्न ऊपर, उत्तर अपनी अलग पंक्ति में (→ के साथ, हरे गाढ़े अक्षर)
                    if (arrow > 0) ...[
                      Text(text.substring(0, arrow).trimRight(), key: const ValueKey('ol_q'), style: base),
                      const SizedBox(height: 3),
                      Row(key: const ValueKey('ol_a'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(padding: EdgeInsets.only(top: 3, right: 6), child: Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: C.ol)),
                        Expanded(child: Text(text.substring(arrow + 1).trim(), style: base.copyWith(color: C.ol, fontWeight: FontWeight.w800))),
                      ]),
                    ] else
                      Text(text, style: base),
                    if ((pyqYears != null && pyqYears.isNotEmpty) || hasFacts) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (pyqYears != null && pyqYears.isNotEmpty)
                            Tag(s.f('ol_in_paper', {'y': pyqYears}), color: C.gold, bg: C.tint(C.gold, .14), icon: Icons.history_edu_rounded),
                          if (hasFacts) Tag(s.t('ol_has_facts'), color: C.ol, bg: C.tint(C.ol, .12), icon: Icons.hub_rounded),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              SpeakButton(onTap: onSpeak, active: active, label: s.t('tts_listen')),
            ],
          ),
        ),
      ),
    );
  }
}

/// 🔊 बटन (48 छूने की जगह)
class SpeakButton extends StatelessWidget {
  const SpeakButton({super.key, required this.onTap, required this.label, this.active = false, this.color = C.ol});
  final VoidCallback onTap;
  final String label;
  final bool active;
  final Color color;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    icon: Icon(active ? Icons.graphic_eq_rounded : Icons.volume_up_rounded, color: color, size: 22),
  );
}

/// जुड़े तथ्य की शीट — हर तथ्य पर 🔊, नीचे "नोट्स में पढ़ें"। तथ्य कभी गढ़े नहीं जाते (pack से ही)।
Future<void> showFactsSheet(BuildContext context, {required String text, required List<String> facts, VoidCallback? onNotes}) {
  final st = AppScope.read(context);
  final s = st.s;
  Future<void> say(String t) async {
    final r = await Speaker.instance.speak(t, st.lang == 'en' && !RegExp(r'[ऀ-ॿ]').hasMatch(t) ? 'en' : 'hi');
    if (!context.mounted) return;
    if (r == SpeakResult.noVoice) infoSheet(context, s.t('tts_no_voice_t'), s.t('tts_no_voice'));
    if (r == SpeakResult.failed) toast(context, s.t('tts_fail'));
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121722),
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(text.replaceAll(RegExp(r'\s*★.*$'), ''), style: ts(17, w: FontWeight.w800, h: 1.4)),
                  ),
                ),
                SpeakButton(onTap: () => say(text), label: s.t('tts_listen')),
              ],
            ),
            if (facts.isNotEmpty) ...[
              GoldHeading(s.t('related_facts'), icon: Icons.hub_rounded, size: 16, padding: const EdgeInsets.only(top: 10, bottom: 4)),
              for (final f in facts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 12, right: 10),
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(color: C.ol, shape: BoxShape.circle),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(f, style: ts(15, w: FontWeight.w600, h: 1.45)),
                        ),
                      ),
                      SpeakButton(onTap: () => say(f), label: s.t('tts_listen')),
                    ],
                  ),
                ),
            ],
            if (onNotes != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TonalBtn(
                  s.t('ol_read_notes'),
                  key: const ValueKey('facts_notes'),
                  color: C.notes,
                  icon: Icons.menu_book_rounded,
                  onPressed: () {
                    Navigator.pop(c);
                    onNotes();
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
