import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../engine/study_pick.dart';
import '../widgets/common.dart';
import '../widgets/markdown.dart';
import '../widgets/rewards.dart';
import '../widgets/study_zone.dart';
import '../widgets/topic_picker.dart';
import 'launchers.dart';
import 'oneliners.dart';
import 'test_runner.dart';
import '../widgets/voice_button.dart';

/// ALFA स्टडी नोट्स — पढ़ते समय शांत (कोई इफ़ेक्ट/सुझाव बीच में नहीं)। ऊपर टिकी टॉपिक-पट्टी + 3 टैब।
/// "पूरा पढ़ा" (REPORT §6.2): अंत तक पहुँचे (95%+) और असली पढ़ने का समय ≥ अनुमानित समय का 40% (60 सेकंड–6 मिनट)।
/// तभी इनाम-popup (तारे, "टॉपिक पढ़ लिया!", सिक्के, भाग की प्रगति, अगला क़दम)।
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key, required this.exam, required this.topic});
  final String exam;
  final Topic topic;
  @override
  State<NotesScreen> createState() => NotesScreenState();
}

class NotesScreenState extends State<NotesScreen> {
  late final Future<Note?> _note = AppScope.read(context).repo.note(widget.exam, widget.topic.id);
  final _scroll = ScrollController();
  Timer? _timer;

  /// असली पढ़ाई के सेकंड (StudyTracker गिन रहा हो तभी — 3 मिनट idle घटकर)
  int activeSec = 0;
  double scrolled = 0;
  int words = 0;
  bool done = false;

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    done = st.progress.readOn(st.today).contains('${widget.exam}|${widget.topic.id}');
    _scroll.addListener(_onScroll);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (AppScope.read(context).tracker.counting) activeSec++;
      check();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) st.progress.setLastTopic(widget.exam, widget.topic.id);
    });
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final v = p.maxScrollExtent <= 0 ? 1.0 : (p.pixels / p.maxScrollExtent).clamp(0, 1).toDouble();
    if ((v - scrolled).abs() > .01 || v == 1) setState(() => scrolled = v);
    check();
  }

  /// पूरा-पढ़ा नियम जाँचें; पूरा होते ही एक बार इनाम
  void check() {
    if (done || words == 0) return;
    if (_scroll.hasClients && _scroll.position.maxScrollExtent <= 0) scrolled = 1;
    if (!notesComplete(scrolled: scrolled, activeSeconds: activeSec, words: words)) return;
    complete();
  }

  void complete() {
    if (done || !mounted) return;
    done = true;
    final st = AppScope.read(context);
    final t = widget.topic;
    final before = chapterNotesProgress(st.progress, widget.exam, t.chapter);
    final coins0 = st.coins.earned;
    st.progress.markNoteRead(widget.exam, t);
    st.settle();
    final got = st.coins.earned - coins0;
    final after = chapterNotesProgress(st.progress, widget.exam, t.chapter);
    setState(() {});
    st.fb.complete();
    showTopicComplete(context, exam: widget.exam, topic: t, coins: got, before: before, after: after);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final t = widget.topic;
    return Scaffold(
      // v0.3.8 (निदेशक): पूरी चौड़ाई की सुनहरी पट्टी — "स्टडी नोट्स" (टॉपिक का नाम नीचे की टॉपिक-पट्टी में) + A− / A+
      appBar: GoldTitleBar(title: s.t('t8_notes_title'), key: const ValueKey('notes_gold_bar'), actions: const [VoiceReplayButton('notes', intro: true, size: 34, onGold: true), ReadSizeButtons()]),
      body: StudyZone(
        kind: 'notes',
        topic: '${widget.exam}|${t.id}',
        child: Column(children: [
          TopicReaderHeader(exam: widget.exam, topic: t, tab: 0),
          LinearProgressIndicator(value: scrolled, minHeight: 3, backgroundColor: C.line, color: C.notes),
          Expanded(
            child: FutureBuilder<Note?>(
              future: _note,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Loading();
                final note = snap.data;
                if (note == null) return Padding(padding: const EdgeInsets.all(20), child: EmptyState(illo: 'notes', text: s.t('notes_not_yet')));
                if (words == 0) {
                  words = wordCount(note.md);
                  WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? check() : null);
                }
                var blocks = parseMarkdown(note.md);
                // नोट्स का अपना शीर्षक (H1) — ऊपर सुनहरा टॉपिक-नाम उसकी जगह
                if (blocks.isNotEmpty && blocks.first is MdHeading && (blocks.first as MdHeading).level == 1) blocks = blocks.sublist(1);
                final header = <Widget>[
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Tag(s.t('alfa_notes'), color: C.notes, bg: C.tint(C.notes, .18), icon: Icons.verified_rounded),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.schedule_rounded, size: 14, color: C.muted),
                      const SizedBox(width: 3),
                      Text(s.f('pk_about_min', {'m': readMinutes(words)}), style: ts(12.5, c: C.muted)),
                    ]),
                    if (st.lang == 'en') Tag(s.t('notes_in_hindi'), color: C.muted, bg: C.card2, icon: Icons.translate_rounded),
                  ]),
                  if (t.chapter.subject.id == 'current_affairs') ...[
                    const SizedBox(height: 10),
                    EmptyNote(s.t('ca_note'), icon: Icons.update_rounded),
                  ],
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 4), child: HudBracket(height: 24)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(t.name(st.lang), style: ts(23, w: FontWeight.w800, c: C.gold, h: 1.25))),
                  ]),
                ];
                final all = [
                  ...header,
                  ...blocks.map((b) => MdBlockView(b, tableHint: s.t('table_swipe'))),
                  _EndCard(state: this),
                ];
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.readScale)),
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    itemCount: all.length,
                    itemBuilder: (_, i) => all[i],
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// नोट्स का अंत: पूरा हुआ तो अगले क़दम (वन-लाइनर → 10 प्रश्न → अगला टॉपिक); नहीं तो सादी लाइन
class _EndCard extends StatelessWidget {
  const _EndCard({required this.state});
  final NotesScreenState state;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final w = state.widget;
    final t = w.topic;
    final next = nextTopicInChapter(t);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Glass(
        accent: state.done ? C.easy : C.line,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(state.done ? Icons.check_circle_rounded : Icons.flag_rounded, color: state.done ? C.easy : C.muted),
            const SizedBox(width: 10),
            Expanded(child: Text(state.done ? s.t('note_read_done') : s.t('note_read_hint'), style: body)),
          ]),
          if (state.done) ...[
            const SizedBox(height: 10),
            if (t.ol > 0)
              TonalBtn(s.f('rw_next_ol', {'n': t.ol}), color: C.ol, icon: Icons.bolt_rounded,
                  onPressed: () => Navigator.pushReplacement(context, page(OneLinersScreen(exam: w.exam, subject: t.chapter.subject, topic: t)))),
            if (t.q > 0)
              TonalBtn(s.t('pk_test10'), color: C.mcq, icon: Icons.task_alt_rounded,
                  onPressed: () => startTest(context, () => Launch.topicPractice(st, w.exam, t))),
            if (next != null && next.notes)
              TonalBtn(s.f('rw_next_topic_n', {'t': next.name(st.lang)}), color: C.notes, icon: Icons.arrow_forward_rounded,
                  onPressed: () => Navigator.pushReplacement(context, page(NotesScreen(exam: w.exam, topic: next)))),
          ],
        ]),
      ),
    );
  }
}
