import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../content/mind_map_access.dart' show ncertRefsOf;
import '../content/models.dart';
import '../core/app_state.dart';
import '../core/l10n.dart' show S;
import '../engine/study_pick.dart';
import '../master/master_models.dart' show NoteRef, noteMdForReading;
import '../pdf/notes_pdf_repo.dart';
import '../widgets/mcq_result_box.dart' show SlimBtn;
import '../widgets/note_view.dart';
import '../widgets/common.dart';
import '../widgets/diary_edge.dart';
import '../widgets/en_missing.dart';
import '../widgets/gfx/game.dart';
import '../widgets/markdown.dart';
import '../widgets/paged_reader.dart';
import '../widgets/rewards.dart';
import '../widgets/study_zone.dart';
import '../widgets/topic_picker.dart';
import 'launchers.dart';
import 'notes_pdf.dart';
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

class NotesScreenState extends State<NotesScreen> with BookReaderChrome<NotesScreen>, NoteViewMixin<NotesScreen> {
  late final Future<Note?> _note = AppScope.read(context).repo.note(widget.exam, widget.topic.id);
  /// ALFA पाठ (हिंदी, अंग्रेज़ी?) — एक बार लाया, भाषा बदलने पर उसी से (हिं/EN)
  late final Future<(String, String?)?> _alfaBoth = _note.then((n) async => n == null ? await _masterAlfa() : (n.md, n.mdEn));
  Future<String?>? _alfaMd;
  String? _alfaLang;
  Future<String?> get _alfa {
    final lang = AppScope.read(context).lang;
    if (_alfaMd == null || _alfaLang != lang) {
      _alfaLang = lang;
      _alfaMd = _alfaBoth.then((b) {
        if (b == null) return null;
        final en = (b.$2 ?? '').trim().isNotEmpty ? b.$2 : null;
        _setNoEn('alfa', en == null);
        return lang == 'en' && en != null ? en : b.$1;
      });
    }
    return _alfaMd!;
  }

  /// किस स्रोत की अंग्रेज़ी प्रति नहीं (null/ग़ायब = अभी पता नहीं)
  final Map<String, bool> _noEn = {};
  void _setNoEn(String src, bool v) {
    if (_noEn[src] == v || !mounted) return;
    setState(() => _noEn[src] = v);
  }

  /// खंड K: पैक में इस टॉपिक का ALFA नोट नहीं, पर मास्टर बैंक के उसी टॉपिक (topic.mt) का ALFA नोट है — वही दिखे
  Future<(String, String?)?> _masterAlfa() async {
    final t = widget.topic;
    if (t.mt == null || !t.noteKinds.contains('alfa')) return null;
    try {
      final st = AppScope.read(context);
      final ref = (await st.master.tree()).topicByCode[t.mt!]?.notes.where((n) => n.kind == 'alfa').firstOrNull;
      if (ref == null) return null;
      final n = await st.master.note(ref);
      return (noteMdForReading(n.md), (n.mdEn ?? '').trim().isEmpty ? null : noteMdForReading(n.mdEn!));
    } catch (_) {
      return null;
    }
  }

  /// v0.4 (निदेशक): उसी टॉपिक के NCERT मास्टर-नोट्स — build.py ने पुराने पैक-टॉपिक का ALFA नोट
  /// ('alfa-<परीक्षा>-<टॉपिक>') जिन मास्टर-टॉपिकों से जोड़ा, उन्हीं के 'ncert' स्लॉट। null = अभी पता नहीं।
  List<NoteRef>? ncertRefs;
  Future<String?>? _ncert;

  /// इस बार दिख रहा स्रोत: 'alfa' | 'ncert'
  String get source {
    final st = AppScope.read(context);
    final alfaOk = widget.topic.alfaNotes;
    final ncertOk = (ncertRefs ?? const []).isNotEmpty;
    if (st.noteSource == 'ncert' && (ncertOk || ncertRefs == null)) return 'ncert';
    if (alfaOk) return 'alfa';
    return 'ncert';
  }

  Future<void> _findNcert() async {
    final st = AppScope.read(context);
    final refs = <NoteRef>[];
    try {
      final tree = await st.master.tree();
      refs.addAll(ncertRefsOf(tree, widget.exam, widget.topic)); // माइंड मैप का ताला भी इसी सूची से
    } catch (_) {}
    if (!mounted) return;
    setState(() => ncertRefs = refs);
    unawaited(offerPdf());
  }

  /// NCERT पाठ (कई मास्टर-टॉपिक हों तो क्रम से जुड़े); अंग्रेज़ी चुनी हो और प्रति हो तो वही
  Future<String?> _loadNcert() async {
    final st = AppScope.read(context);
    final en = st.lang == 'en';
    _ncertLang = st.lang;
    final parts = <String>[];
    var anyEn = false;
    try {
      for (final r in ncertRefs ?? const <NoteRef>[]) {
        final n = await st.master.note(r);
        final has = (n.mdEn ?? '').trim().isNotEmpty;
        if (has) anyEn = true;
        final md = en && has ? n.mdEn! : n.md;
        parts.add(md.trim());
      }
    } catch (_) {
      // बिना इंटरनेट/सर्वर न मिले — पन्ने पर "फिर कोशिश" + ALFA का रास्ता (कभी ख़ाली नहीं)
      return null;
    }
    if (parts.isNotEmpty) _setNoEn('ncert', !anyEn);
    return parts.isEmpty ? null : parts.join('\n\n');
  }

  /// किस भाषा के लिए NCERT पाठ लाया गया (हिं/EN बदलते ही फिर से)
  String? _ncertLang;

  @override
  String get noteSrc => source;
  @override
  List<String> get noteSources => [if (widget.topic.alfaNotes) 'alfa', if ((ncertRefs ?? const []).isNotEmpty) 'ncert'];
  @override
  List<NotesPdfRef> get notePdfs {
    final lang = AppScope.read(context).lang, t = widget.topic;
    return [
      if (source == 'ncert')
        for (final r in ncertRefs ?? const <NoteRef>[]) (key: NotesPdfRepo.ncertKey(r.id), title: r.name(lang))
      else
        (key: NotesPdfRepo.examKey(widget.exam, t.id), title: t.name(lang)),
    ];
  }

  /// PDF के नीचे वाला पन्ना भी यही है, इसलिए इनाम की खिड़की PDF के ऊपर खुलती है
  @override
  void onPdfRead() => complete();

  @override
  void pickSource(String v) {
    final st = AppScope.read(context);
    final s = st.s;
    if (v == 'ncert' && ncertRefs != null && ncertRefs!.isEmpty) {
      toast(context, s.t('ns_no_ncert'));
      return;
    }
    if (v == 'alfa' && !widget.topic.alfaNotes) {
      toast(context, s.t('ns_no_alfa'));
      return;
    }
    if (v == 'ncert' && _ncert == null) _ncert = _loadNcert();
    final before = source;
    st.setNoteSource(v);
    if (source != before) {
      setState(() {
        words = 0;
        scrolled = 0;
      });
    }
  }
  /// किताब जैसे पन्ने (निदेशक, 19 दिसं)
  final reader = GlobalKey<PagedReaderState>();

  /// पढ़ने की जगह याद (टॉपिक+स्रोत → 0..1)
  static const posKey = 'oprep_read_pos_v1';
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
    _findNcert();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (AppScope.read(context).tracker.counting) activeSec++;
      check();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      st.progress.setLastTopic(widget.exam, widget.topic.id);
      if (source == 'alfa') unawaited(offerPdf());
    });
  }

  String get _posId => '${widget.exam}|${widget.topic.id}|$source';

  double _savedPos() {
    final m = AppScope.read(context).store.read(posKey);
    final v = m?[_posId];
    return v is num ? v.toDouble().clamp(0.0, 1.0) : 0.0;
  }

  /// पन्ना बदला: प्रगति = पन्ना / (कुल − 1); आख़िरी पन्ना = 100%
  void onPage(int p, int n) {
    if (!mounted) return;
    final v = n <= 1 ? 1.0 : p / (n - 1);
    if ((v - scrolled).abs() > .001) setState(() => scrolled = v);
    final store = AppScope.read(context).store;
    final m = Map<String, dynamic>.of(store.read(posKey) ?? const {});
    m[_posId] = v >= .999 ? 0 : double.parse(v.toStringAsFixed(3)); // पूरा पढ़ा = अगली बार शुरू से
    store.write(posKey, m);
    check();
  }

  /// पूरा-पढ़ा नियम जाँचें; पूरा होते ही एक बार इनाम
  void check() {
    if (done || words == 0) return;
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
    st.guru.markNoteDone(widget.exam, t.id);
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
    disposeChrome();
    super.dispose();
  }

  /// "62% हो गया · बस ~4 मिनट बाकी 💪" — स्क्रॉल और नोट्स की लंबाई से (~180 हिंदी शब्द/मिनट)
  String encouragement(S s) {
    final pct = (scrolled * 100).round().clamp(0, 100);
    if (done || pct >= 98) return s.t('rd_left_done');
    final left = (words * (1 - scrolled) / readWpm).ceil();
    if (pct < 2) return s.f('rd_left_start', {'m': left < 1 ? 1 : left});
    if (left <= 1) return s.f('rd_left_almost', {'p': pct});
    return s.f('rd_left', {'p': pct, 'm': left});
  }

  /// नीचे की पन्ना-पट्टी के लिए छोटा रूप: "~9 मिनट" / पूरा होने पर "✓ पूरा"
  String minutesShort(S s) {
    if (words == 0) return '';
    final pct = ((done ? 1 : scrolled) * 100).round();
    if (done || pct >= 98) return s.t('rd_min_done');
    final left = (words * (1 - scrolled) / readWpm).ceil();
    return s.f('rd_min_short', {'m': left < 1 ? 1 : left});
  }

  /// हिंदी पढ़ने की औसत रफ़्तार (शब्द/मिनट) — हौसला-पट्टी के लिए
  static const readWpm = 180;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final t = widget.topic;
    final theme = st.readTheme;
    final src = source;
    final full = fullscreen;
    // भाषा बदली (हिं/EN बटन) — NCERT पाठ उस भाषा में फिर से
    if (src == 'ncert' && _ncert != null && _ncertLang != st.lang) _ncert = _loadNcert();
    return EnMissing(
      missing: _noEn[src] ?? false,
      child: readerShell(
      context,
      SafeArea(
          top: full,
          child: Column(children: [
          // चरण A (मॉकअप ④): ऊपर की जगह ~1/6 — एक पंक्ति: ← · घड़ी · फ़ॉन्ट ▾ · A− · A+ · 🎨 · ☀
          if (!full) ReaderTopBar(key: const ValueKey('notes_gold_bar'), amoled: theme == ReadTheme.amoled),
          Expanded(
            child: StudyZone(
              kind: 'notes',
              topic: '${widget.exam}|${t.id}',
              banner: !full,
              child: Column(children: [
                if (!full) ...[
                  TopicReaderHeader(exam: widget.exam, topic: t, tab: 0),
                  NoteSourceToggle(
                    value: source,
                    alfaOk: t.alfaNotes,
                    ncertOk: ncertRefs?.isNotEmpty,
                    onPick: pickSource,
                    onFullscreen: () => setFullscreen(true),
                    scrollToggle: ReaderScrollToggle(vertical: verticalScroll, onTap: toggleScroll),
                    pdf: NotesPdfButton(pdfs: notePdfs, onOpen: openNotePdf),
                    trailing: const VoiceReplayButton('notes', intro: true, size: 24, minHeight: 40),
                  ),
                  // समीक्षा 08: हौसला-पट्टी अब केवल पतली रंगीन रेखा; "~9 मिनट" नीचे पन्ना-संख्या के साथ
                  ReaderProgressLine(value: done ? 1 : scrolled),
                ],
                Expanded(
                  child: pdfPending ? const Loading() : ReaderSurface(
                    child: FutureBuilder<String?>(
                      key: ValueKey('notes_body_$src'),
                      future: src == 'ncert' ? (ncertRefs == null ? null : (_ncert ??= _loadNcert())) : _alfa,
                      builder: (context, snap) {
                        if (src == 'ncert' && ncertRefs == null) return const Loading();
                        if (snap.connectionState != ConnectionState.done) return const Loading();
                        final md = snap.data;
                        if (md == null || snap.hasError) {
                          // कभी ख़ाली पन्ना नहीं: दूसरे स्रोत का रास्ता
                          final other = src == 'ncert' ? t.alfaNotes : (ncertRefs ?? const []).isNotEmpty;
                          return Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              EmptyState(illo: 'notes', text: s.t(src == 'ncert' ? 'ns_offline' : 'notes_not_yet')),
                              if (src == 'ncert')
                                TonalBtn(s.t('ns_retry'), key: const ValueKey('ns_retry'), color: C.notes, icon: Icons.refresh_rounded, onPressed: () => setState(() {
                                      _ncert = _loadNcert();
                                    })),
                              if (other)
                                TonalBtn(s.t(src == 'ncert' ? 'ns_alfa' : 'ns_ncert'), color: src == 'ncert' ? C.gold : C.notes, icon: Icons.swap_horiz_rounded,
                                    onPressed: () => pickSource(src == 'ncert' ? 'alfa' : 'ncert')),
                            ]),
                          );
                        }
                        if (words == 0) {
                          words = wordCount(md);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted) return;
                            setState(() {});
                            check();
                          });
                        }
                        var blocks = parseMarkdown(md);
                        // नोट्स का अपना शीर्षक (H1) — ऊपर सुनहरा टॉपिक-नाम उसकी जगह
                        if (blocks.isNotEmpty && blocks.first is MdHeading && (blocks.first as MdHeading).level == 1) blocks = blocks.sublist(1);
                        // उसके ठीक नीचे वाली तिरछी अंग्रेज़ी उप-पंक्ति ("*Blood & Heart*") भी — नाम ऊपर की पट्टी में है, और हिंदी में अंग्रेज़ी उप-शीर्षक नहीं
                        if (blocks.isNotEmpty && blocks.first is MdPara && RegExp(r'^\*[^*]+\*$').hasMatch((blocks.first as MdPara).text.trim())) blocks = blocks.sublist(1);
                        // समीक्षा 06 (#2): ऊपर की जगह कम — टॉपिक-नाम ऊपर की पट्टी में और स्रोत ALFA/NCERT बटन में पहले से है,
                        // "~10 मिनट" हौसला-पट्टी में; इसलिए पन्ने में इन्हें दोहराया नहीं जाता। बचा केवल ज़रूरी सूचना-डिब्बा।
                        final header = <Widget>[
                          // दौर 3 (निदेशक): English चुनी पर इस नोट की अंग्रेज़ी प्रति नहीं — साफ़ संदेश, और पाठ हिंदी में (ख़ाली नहीं)
                          if (st.lang == 'en' && (_noEn[src] ?? false)) const NoteLangSoonStrip(),
                          if (t.chapter.subject.id == 'current_affairs') ...[
                            const SizedBox(height: 6),
                            EmptyNote(s.t('ca_note'), icon: Icons.update_rounded),
                          ],
                        ];
                        final (:items, :keep, :split) = noteReaderItems(blocks, s, header: header);
                        items.add(_EndCard(state: this));
                        return MediaQuery(
                          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.readScale)),
                          child: DefaultTextStyle.merge(
                            style: TextStyle(fontFamily: st.readFont),
                            child: PagedReader(
                              key: reader,
                              items: items,
                              keepWithNext: keep,
                              splittable: split,
                              keepWithPrevious: {items.length - 1},
                              layoutKey: '$src|${st.readScale}|${st.readFont}|${md.length}|${st.lang}|$done',
                              initialFraction: _savedPos(),
                              onPage: onPage,
                              footer: !full,
                              onCenterTap: full ? toggleControls : null,
                              vertical: verticalScroll,
                              centerSub: minutesShort(s),
                              padding: full ? const EdgeInsets.fromLTRB(18, 10, 18, 6) : const EdgeInsets.fromLTRB(18, 6, 18, 4),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ]),
        ),
        diary: DiaryTarget.topic(widget.exam, t, st.lang),
      ),
    );
  }
}

/// हौसला-पट्टी (समीक्षा 08): केवल 3dp की रंगीन प्रगति-रेखा (लाल→…→आसमानी), पढ़ाई के ऊपर कोई पंक्ति नहीं।
class ReaderProgressLine extends StatelessWidget {
  const ReaderProgressLine({super.key, required this.value});
  final double value;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 1).toDouble();
    return Padding(
      key: const ValueKey('reader_encourage'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
      child: Container(
        height: 3,
        decoration: BoxDecoration(color: C.hi.withValues(alpha: .10), borderRadius: opRadius(2)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          heightFactor: 1, // बिना इसके भराव की ऊँचाई 0 हो जाती थी
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: OpLinear(colors: ProgressHue.gradient(v)),
              borderRadius: opRadius(2),
              boxShadow: [OpGlow(color: ProgressHue.at(v).withValues(alpha: .6), blurRadius: 4)],
            ),
          ),
        ),
      ),
    );
  }
}

/// पाठ की सतह: थीम के रंग (गहरा · AMOLED काला · सेपिया · हल्का)। markdown के रंग गहरे-थीम के लिए बने हैं, इसलिए
/// हल्के/सेपिया में पूरी सतह पर "उलटा + रंग वापस घुमाओ" (invert + hue 180°) फ़िल्टर — रंग अपने अर्थ में रहते हैं,
/// सफ़ेद पृष्ठ पर गहरे अक्षर; सेपिया में ऊपर से गर्म रंगत।
class ReaderSurface extends StatelessWidget {
  const ReaderSurface({super.key, required this.child});
  final Widget child;

  static List<double> _flip(double r, double g, double b) => [
        .574 * r, -1.43 * r, -.144 * r, 0, 255 * r,
        -.426 * g, -.43 * g, -.144 * g, 0, 255 * g,
        -.426 * b, -1.43 * b, .856 * b, 0, 255 * b,
        0, 0, 0, 1, 0,
      ];

  /// लाइट ऐप में पन्ना हल्का बनता है, इसलिए वहाँ गहरे रंग उलटकर: सफ़ेद काग़ज़ → [to], काले अक्षर → हल्के
  static List<double> _flipTo(Color to) {
    final m = _flip(1 - to.r, 1 - to.g, 1 - to.b);
    m[4] += 255 * to.r;
    m[9] += 255 * to.g;
    m[14] += 255 * to.b;
    return m;
  }

  /// फ़िल्टर-मैट्रिक्स (null = कोई फ़िल्टर नहीं)
  static List<double>? matrixFor(ReadTheme t) => Duo.light
      ? switch (t) {
          ReadTheme.light => null,
          ReadTheme.sepia => const [.945, 0, 0, 0, 0, 0, .885, 0, 0, 0, 0, 0, .765, 0, 0, 0, 0, 0, 1, 0],
          _ => _flipTo(swatchFor(t)),
        }
      : switch (t) {
        ReadTheme.light => _flip(1, 1, 1),
        ReadTheme.sepia => _flip(1, .93, .79),
        _ => null,
      };

  /// सतह का रंग (फ़िल्टर से पहले)। गहरे रंगों में सिर्फ़ पृष्ठभूमि बदलती है, अक्षर वही सफ़ेद/रंगीन।
  static Color bgFor(ReadTheme t) => Duo.light
      ? const Duo(0xFFFFFDF6, 0xFFFFFDF6, 0xFFFFFFFF)
      : switch (t) {
        ReadTheme.amoled => Colors.black,
        ReadTheme.dark => const Color(0xFF0C1020), // plain-ok: छात्र का चुना पढ़ने का रंग
        ReadTheme.slate => const Color(0xFF1C2026), // plain-ok: छात्र का चुना पढ़ने का रंग
        ReadTheme.green => const Color(0xFF0C1A15), // plain-ok: छात्र का चुना पढ़ने का रंग
        // उलटने पर लगभग सफ़ेद/सेपिया
        ReadTheme.sepia || ReadTheme.light => const Color(0xFF0E0E10), // plain-ok: छात्र का चुना पढ़ने का रंग
      };

  /// 🎨 पत्रक के नमूने का रंग (जैसा पन्ना दिखेगा)
  static Color swatchFor(ReadTheme t) => switch (t) {
        ReadTheme.amoled => Colors.black,
        ReadTheme.dark => const Color(0xFF0C1020), // plain-ok: छात्र का चुना पढ़ने का रंग
        ReadTheme.slate => const Color(0xFF1C2026), // plain-ok: छात्र का चुना पढ़ने का रंग
        ReadTheme.green => const Color(0xFF0C1A15), // plain-ok: छात्र का चुना पढ़ने का रंग
        ReadTheme.sepia => const Color(0xFFF1E0BC), // plain-ok: छात्र का चुना पढ़ने का रंग
        ReadTheme.light => Duo.light ? const Duo(0xFFFFFDF6, 0xFFFFFDF6, 0xFFFFFFFF) : const Color(0xFFF2F2F2), // plain-ok: छात्र का चुना पढ़ने का रंग
      };

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).readTheme;
    final bg = bgFor(t);
    final m = matrixFor(t);
    Widget w = ColoredBox(key: ValueKey('reader_surface_${t.name}'), color: bg, child: child);
    if (m != null) w = ColorFiltered(colorFilter: ColorFilter.matrix(m), child: w);
    return w;
  }
}

/// पाठक की ऊपर की एक पंक्ति: ← · असली पढ़ाई की स्टॉप-वॉच (स्टडी रूम सत्र चालू = उसकी घड़ी, नहीं तो आज की पढ़ाई) ·
/// फ़ॉन्ट ▾ · A− · A+ · 🎨 थीम · ☀ रोशनी
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({super.key, this.amoled = false});
  final bool amoled;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return StatusIcons(
      dark: Duo.light,
      child: Container(
      decoration: BoxDecoration(
        color: amoled && !Duo.light ? Colors.black : G.bg,
        border: Border(bottom: BorderSide(color: G.gold2.withValues(alpha: .35))),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            _BarBtn(
              key: const ValueKey('reader_back'),
              tip: MaterialLocalizations.of(context).backButtonTooltip,
              onTap: () => Navigator.maybePop(context),
              child: const Icon(Icons.arrow_back_rounded, size: 18, color: C.hi),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Tooltip(
                message: s.t('rd_clock'),
                child: Align(
                  alignment: Alignment.centerLeft,
                  // दौर 2: असली बीता समय, मिली-सेकंड तक — स्टडी रूम चालू हो तो उसकी वही घड़ी (हरी पट्टी जैसी), नहीं तो आज की
                  // असली पढ़ाई (StudyTracker.todayMs, wall-clock)। रुकती केवल: रूम रोका / ऐप पीछे / 3 मिनट बिना छुए (idle)।
                  child: StudyClock(
                    key: const ValueKey('reader_clock'),
                    size: 20,
                    millis: () => st.room.active ? st.room.clockMs : st.tracker.todayMs,
                    running: () => st.room.active ? !st.room.paused : st.tracker.counting,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            const _FontMenu(),
            const ReadSizeButtons(compact: true),
            _ThemeMenu(),
            _BarBtn(
              key: const ValueKey('reader_bright'),
              tip: s.t('rd_bright'),
              onTap: () => _brightSheet(context),
              child: const Icon(Icons.wb_sunny_rounded, size: 17, color: G.gold1),
            ),
          ]),
        ),
      ),
      ),
    );
  }

  static void _brightSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
      barrierColor: Colors.transparent,
      builder: (c) => SafeArea(
        child: Builder(builder: (c) {
          final st = AppScope.of(c);
          final s = st.s;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.t('rd_bright'), style: ts(17, w: FontWeight.w800, c: G.gold1)),
              Text(s.t('rd_bright_hint'), style: small),
              Row(children: [
                const Icon(Icons.brightness_low_rounded, color: G.muted),
                Expanded(
                  child: Slider(
                    key: const ValueKey('reader_dim_slider'),
                    // बायाँ = कम रोशनी (ज़्यादा परत)
                    value: ReadTheme.maxDim - st.readDim,
                    max: ReadTheme.maxDim,
                    activeColor: G.gold2,
                    onChanged: (v) => st.setReadDim(ReadTheme.maxDim - v, persist: false),
                    onChangeEnd: (v) => st.setReadDim(ReadTheme.maxDim - v),
                  ),
                ),
                const Icon(Icons.brightness_high_rounded, color: G.gold1),
              ]),
            ]),
          );
        }),
      ),
    );
  }
}

/// पतला तिरछा गहरा बटन (30; छूने में 44 TouchReach से)
class _BarBtn extends StatelessWidget {
  const _BarBtn({super.key, required this.tip, required this.onTap, required this.child});
  final String tip;
  final VoidCallback? onTap;
  final Widget child;
  static const width = 34.0;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Semantics(
          button: true,
          label: tip,
          excludeSemantics: true,
          child: OpGesture(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(width: width, height: 34, child: Center(child: _barBox(child, width - 2))),
          ),
        ),
      );
}

Widget _barBox(Widget child, double w) => Container(
      width: w,
      height: 30,
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        shape: SlantBorder(slant: 5, side: BorderSide(color: Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6), width: 1.2)),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF1A2140, 0xFFF4EBD3, 0xFFF3F6FA)]),
      ),
      child: child,
    );

/// "Aa मुक्ता ▾" — 5 पढ़ने लायक़ देवनागरी फ़ॉन्ट (हर नाम अपने ही फ़ॉन्ट में दिखता है)
class _FontMenu extends StatelessWidget {
  const _FontMenu();
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return PopupMenuButton<String>(
      key: const ValueKey('reader_font'),
      tooltip: s.t('rd_font'),
      color: const Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA),
      initialValue: st.readFont,
      onSelected: st.setReadFont,
      itemBuilder: (_) => [
        for (final id in ReadFont.ids)
          PopupMenuItem<String>(
            key: ValueKey('reader_font_$id'),
            value: id,
            child: Row(children: [
              Icon(id == st.readFont ? Icons.check_rounded : null, size: 18, color: G.gold1),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${ReadFont.name(id, st.lang)} · ${st.lang == 'en' ? 'Aa Bb' : 'अक्षर'}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: id, fontSize: 16, color: C.hi)),
              ),
            ]),
          ),
      ],
      child: SizedBox(
        height: 34,
        child: Center(
          child: Container(
            height: 30,
            constraints: const BoxConstraints(maxWidth: 96),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: const ShapeDecoration(
              shape: SlantBorder(slant: 5, side: BorderSide(color: Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6), width: 1.2)),
              gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF1A2140, 0xFFF4EBD3, 0xFFF3F6FA)]),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Text('Aa ', style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 11.5, color: G.gold1, height: 1)),
              Flexible(
                child: Text(ReadFont.name(st.readFont, st.lang),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: st.readFont, fontWeight: FontWeight.w700, fontSize: 11.5, color: C.hi, height: 1.1)),
              ),
              DropArrow(icon: Icons.arrow_drop_down_rounded, size: 16, color: G.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 🎨 पढ़ने का रंग (दौर 7, निदेशक: "गहरा काला और दूसरे") — छूते ही नीचे छोटा पत्रक: रंग के नमूने, हिंदी नाम,
/// चुना हुआ सुनहरी किनार + ✓। 320×640 पर भी सब दिखे (3×2 जाल)।
class _ThemeMenu extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return _BarBtn(
      key: const ValueKey('reader_theme'),
      tip: s.t('rd_theme'),
      onTap: () => showReadThemeSheet(context),
      child: const Icon(Icons.palette_rounded, size: 17, color: G.violet),
    );
  }
}

/// पढ़ने के रंग का पत्रक (टेस्ट/golden भी इसी से खोलते हैं)
Future<void> showReadThemeSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
      barrierColor: Colors.black26,
      builder: (c) => const SafeArea(child: ReadThemeSheet()),
    );

class ReadThemeSheet extends StatelessWidget {
  const ReadThemeSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    const order = ReadTheme.values; // गहरा काला पहले
    return Padding(
      key: const ValueKey('reader_theme_sheet'),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('rd_theme'), style: ts(17, w: FontWeight.w800, c: Plain.title(G.gold1))),
        const SizedBox(height: 10),
        for (var r = 0; r < order.length; r += 3) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(children: [
            for (var i = r; i < r + 3 && i < order.length; i++) ...[
              if (i > r) const SizedBox(width: 8),
              Expanded(child: _Swatch(theme: order[i], selected: order[i] == st.readTheme, onTap: () => st.setReadTheme(order[i]))),
            ],
          ]),
        ],
      ]),
    );
  }
}

/// एक रंग-नमूना: ऊपर उस रंग का तिरछा पन्ना जिसमें "अ" (उसी रंग में पाठ जैसा दिखेगा), नीचे नाम
class _Swatch extends StatelessWidget {
  const _Swatch({required this.theme, required this.selected, required this.onTap});
  final ReadTheme theme;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final name = s.t('rd_th_${theme.name}');
    final bg = ReaderSurface.swatchFor(theme);
    final light = theme == ReadTheme.sepia || theme == ReadTheme.light;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: OpGesture(
        key: ValueKey('reader_theme_${theme.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            height: Plain.h(48),
            decoration: ShapeDecoration(
              color: bg,
              shape: SlantBorder(slant: 8, side: BorderSide(color: selected ? G.gold1 : const Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6), width: selected ? 2.5 : 1.2)),
            ),
            child: Stack(children: [
              Center(
                child: Text('अ',
                    style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 20, height: 1.1, color: light ? const Duo(0xFF1B1B1F, 0xFF1B1B1F, 0xFF17212F) : Colors.white)),
              ),
              if (selected)
                Positioned(right: 6, top: 4, child: Icon(Icons.check_circle_rounded, size: 16, color: light ? const Duo(0xFF7F5200, 0xFF7F5200, 0xFF157A3C) : const Duo(0xFFFFB300, 0xFFFFB300, 0xFF157A3C))),
            ]),
          ),
          const SizedBox(height: 4),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ts(12.5, w: selected ? FontWeight.w800 : FontWeight.w600, c: selected ? G.gold1 : C.hi)),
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
            if (next != null && next.hasNotes)
              TonalBtn(s.f('rw_next_topic_n', {'t': next.name(st.lang)}), color: C.notes, icon: Icons.arrow_forward_rounded,
                  onPressed: () => Navigator.pushReplacement(context, page(NotesScreen(exam: w.exam, topic: next)))),
          ],
        ]),
      ),
    );
  }
}

/// v0.4 (निदेशक): नोट्स-पाठक के ऊपर दो बड़े, कम ऊँचाई वाले बटन — [ALFA स्टडी नोट्स] [NCERT नोट्स]।
/// चुना = चमकीला सुनहरा भरा (20 दिसं: NCERT भी सुनहरा, पहले हरा), दूसरा धुँधला; जो इस टॉपिक का न हो वह धुँधला + "उपलब्ध नहीं"।
class NoteSourceToggle extends StatelessWidget {
  const NoteSourceToggle({super.key, required this.value, required this.alfaOk, required this.ncertOk, required this.onPick, this.trailing, this.onFullscreen, this.scrollToggle, this.pdf});
  final String value;

  /// इसी नोट की PDF (NotesPdfButton; PDF न हो तो कुछ नहीं दिखता)
  final Widget? pdf;

  /// F1: पूरी-स्क्रीन बटन के ठीक बाएँ — पढ़ने की दिशा ([ReaderScrollToggle])
  final Widget? scrollToggle;

  /// दौर 2: तीसरा बटन "फुल स्क्रीन" (नीला भराव, जैसा "विषय" का नीला) — null = नहीं
  final VoidCallback? onFullscreen;

  /// पंक्ति के आख़िर में छोटा वर्ग (जैसे 🔊 आवाज़ बटन)
  final Widget? trailing;
  final bool alfaOk;

  /// null = अभी पता नहीं (जाँच चल रही)
  final bool? ncertOk;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget seg(String id, String label, List<Color> fill, Color ink, bool ok, {int flex = 1}) {
      final on = value == id;
      return Expanded(
        flex: flex,
        child: Semantics(
          button: true,
          selected: on,
          label: ok ? label : '$label · ${s.t('ns_na')}',
          excludeSemantics: true,
          child: OpGesture(
            key: ValueKey('note_src_$id'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onPick(id),
            child: SizedBox(
              height: 32,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: double.infinity,
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: ShapeDecoration(
                    shape: SlantBorder(slant: 7, side: BorderSide(color: on ? fill.last : const Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6), width: 1.3)),
                    gradient: OpLinear(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: on ? fill : const [Duo(0xFF1C2342, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA)],
                    ),
                  ),
                  child: Opacity(
                    opacity: on ? 1 : (ok ? .62 : .42),
                    // पट्टी की ऊँचाई तय है: बड़े अक्षर (1.3) पर दूसरी पंक्ति बाहर न जाए
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.0,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        LayoutBuilder(builder: (context, box) {
                          // छोटा फ़ोन: एक पंक्ति में अक्षर ~8 रह जाते थे; जगह कम हो तो दो पंक्तियाँ ("ALFA / स्टडी नोट्स")
                          final two = ok && box.maxWidth < 78;
                          return FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(two ? label.replaceFirst(' ', '\n') : label,
                                maxLines: two ? 2 : 1,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: two ? 12 : 15, height: two ? 1.08 : 1.1, color: on ? ink : C.hi)),
                          );
                        }),
                        if (!ok)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(s.t('ns_na'), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 10, height: 1.1, color: G.muted)),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      key: const ValueKey('note_src_toggle'),
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: Row(children: [
        seg('alfa', s.t('ns_alfa'), G.goldGrad, G.onGold, alfaOk, flex: 5),
        const SizedBox(width: 6),
        // निदेशक (20 दिसं): चुना = सुनहरा (ALFA हो या NCERT), बाक़ी = डिम
        seg('ncert', s.t('ns_ncert'), G.goldGrad, G.onGold, ncertOk ?? true, flex: 4),
        ?pdf,
        if (scrollToggle != null) ...[const SizedBox(width: 4), scrollToggle!],
        if (onFullscreen != null) ...[SizedBox(width: scrollToggle != null ? 2 : 6), Expanded(flex: 4, child: ReaderFullBtn(onTap: onFullscreen!))],
        // बहुत छोटा फ़ोन (320): PDF बटन की जगह बने, इसलिए आवाज़ का छोटा बटन नहीं
        if (trailing != null && (pdf == null || MediaQuery.sizeOf(context).width >= 350)) ...[const SizedBox(width: 4), trailing!],
      ]),
    );
  }
}

/// "फुल स्क्रीन" — (नोट्स और वन-लाइनर दोनों में) नीला भराव, सफ़ेद अक्षर, 30 ऊँचा (छूने में 44, TouchReach)
class ReaderFullBtn extends StatelessWidget {
  const ReaderFullBtn({super.key = const ValueKey('note_src_full'), this.label = true, required this.onTap});

  /// false = केवल चिह्न (तंग पंक्ति)
  final bool label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final text = AppScope.of(context).s.t('ns2_full');
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: SlimBtn.barHeight,
          child: Center(
            child: Container(
              width: double.infinity,
              height: SlimBtn.barHeight,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: const ShapeDecoration(
                shape: SlantBorder(slant: 7),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF3D7BFF, 0xFF3D7BFF, 0xFF1457B8), Duo(0xFF1F55E0, 0xFF1F55E0, 0xFF1457B8)]),
                shadows: [OpGlow(color: Duo(0xFF13348F, 0xFF13348F, 0xFF1457B8), offset: Offset(0, 2.5))],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.fullscreen_rounded, size: label ? 18 : 22, color: Colors.white),
                  if (label) const SizedBox(width: 3),
                  if (label) Text(text, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, height: 1.1, color: Colors.white)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// साझा e-book रीडर (नोट्स + मास्टर-बैंक नोट्स): markdown-हिस्सों से पन्नों के टुकड़े। अनुच्छेदों के डिब्बे नहीं — बड़े हिस्सों
/// (शीर्षक) के बीच पतली सुनहरी रेखा; "याद रखें" जैसे बक्से वैसे ही। पन्नों में: रेखा अपने शीर्षक के साथ एक ही हिस्सा, और शीर्षक
/// पन्ने के आख़िर में अकेला नहीं छूटता; लंबे अनुच्छेद/सूची/तालिका पन्ने की सीमा पर टूटते हैं।
({List<Widget> items, Set<int> keep, Map<int, ReaderSplittable> split}) noteReaderItems(List<MdBlock> blocks, S s, {List<Widget> header = const []}) {
  final items = <Widget>[if (header.isNotEmpty) Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: header)];
  final keep = <int>{};
  final split = <int, ReaderSplittable>{};
  for (final (i, b) in blocks.indexed) {
    final view = MdBlockView(b, tableHint: s.t('ns2_table_swipe'));
    if (b is MdPara && RegExp(r'^\*\*[^*]+\*\*:?$').hasMatch(b.text.trim())) {
      // समीक्षा 08: केवल-बोल्ड पंक्ति ("**परीक्षा की नज़र से**") भी शीर्षक है — पन्ने के आख़िर में अकेली नहीं
      keep.add(items.length);
      items.add(view);
    } else if (b is MdTable && b.rows.length >= 3) {
      // बड़ी तालिका पन्ने की सीमा पर पंक्तियों में टूटे; शीर्ष-पंक्ति दोनों टुकड़ों में
      final head = b.rows.first, body = b.rows.sublist(1);
      split[items.length] = WidgetSplit(body.length, (a, z) => MdBlockView(MdTable([head, ...body.sublist(a, z)]), tableHint: s.t('ns2_table_swipe')));
      items.add(view);
    } else if (b is MdBullet && ParaSplit.ok(b.text)) {
      split[items.length] = ParaSplit.bullet(b);
      items.add(view);
    } else if (b is MdPara && ParaSplit.ok(b.text)) {
      split[items.length] = ParaSplit(b.text);
      items.add(view);
    } else if (b is MdHeading) {
      keep.add(items.length);
      items.add(i > 0 && b.level <= 2
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              const GoldDivider(margin: EdgeInsets.fromLTRB(8, 14, 8, 0)),
              view,
            ])
          : view);
    } else {
      items.add(view);
    }
  }
  return (items: items, keep: keep, split: split);
}

/// नोट्स का अपना शीर्षक (H1) और उसके ठीक नीचे की तिरछी अंग्रेज़ी उप-पंक्ति ("*Blood & Heart*") हटाएँ — नाम ऊपर की पट्टी में है
List<MdBlock> trimNoteTitle(List<MdBlock> blocks) {
  var b = blocks;
  if (b.isNotEmpty && b.first is MdHeading && (b.first as MdHeading).level == 1) b = b.sublist(1);
  if (b.isNotEmpty && b.first is MdPara && RegExp(r'^\*[^*]+\*$').hasMatch((b.first as MdPara).text.trim())) b = b.sublist(1);
  return b;
}

// ============================================================ साझा e-book रीडर का ढाँचा
/// एक ही रीडर-ढाँचा हर स्टडी-नोट्स के लिए (पढ़ाई टैब के ALFA/NCERT नोट्स, मास्टर-बैंक के ALFA/NCERT नोट्स):
/// फुल स्क्रीन (immersive, उसी पन्ने में, बैक = सामान्य), फुल स्क्रीन में बीच में टैप → Play Books/Kindle जैसी नियंत्रण-पट्टी
/// (फ़ॉन्ट · A− · A+ · थीम · रोशनी कम/ज़्यादा · हिं/EN; 5 सेकंड बिना छुए अपने-आप छिपे), ☀ रोशनी की परत, और सामान्य
/// पन्ने पर नीचे दाएँ हिं/EN बटन (निदेशक, 20 दिसं: पहले वहाँ फुल-स्क्रीन बटन था — वह ALFA/NCERT पट्टी पर है)।
mixin BookReaderChrome<T extends StatefulWidget> on State<T> {
  bool fullscreen = false;

  /// F1: पढ़ने की दिशा — true = खड़ा scroll (↕), false = आड़े पन्ने (↔, Kindle जैसा)। याद रहता है ([ReaderScrollPref])।
  bool get verticalScroll => ReaderScrollPref.vertical(AppScope.read(context));
  void toggleScroll() {
    ReaderScrollPref.set(AppScope.read(context), !verticalScroll);
    pokeControls();
    if (mounted) setState(() {});
  }

  /// फुल स्क्रीन की नियंत्रण-पट्टी दिख रही है?
  bool controls = false;
  Timer? _ctlTimer;

  /// बिना छुए इतनी देर बाद नियंत्रण-पट्टी छिपे
  static const controlsFor = Duration(seconds: 5);

  void setFullscreen(bool v) {
    if (v == fullscreen || !mounted) return;
    setState(() => fullscreen = v);
    applyReaderSystemUi(v);
    // अंदर जाते ही एक बार पट्टी दिखे — बच्चे को पता चले कि नियंत्रण कहाँ हैं (फिर अपने-आप छिपे)
    showControls(v);
  }

  void showControls(bool v) {
    _ctlTimer?.cancel();
    if (!mounted) return;
    if (controls != v) setState(() => controls = v);
    if (v) {
      _ctlTimer = Timer(controlsFor, () {
        if (mounted && controls) setState(() => controls = false);
      });
    }
  }

  void toggleControls() => showControls(!controls);

  /// पट्टी पर कुछ छुआ — छिपने की घड़ी फिर से
  void pokeControls() {
    if (controls) showControls(true);
  }

  void disposeChrome() {
    _ctlTimer?.cancel();
    // फुल स्क्रीन में ही पन्ना बंद हुआ (अगला टॉपिक, सिस्टम-बैक का किनारा…) — फ़ोन की पट्टियाँ वापस
    if (fullscreen) applyReaderSystemUi(false);
  }

  /// पूरा पन्ना: PopScope (फुल स्क्रीन में बैक = बाहर) + Scaffold + ऊपर की परतें
  Widget readerShell(BuildContext context, Widget body, {DiaryTarget? diary}) {
    final st = AppScope.of(context);
    final full = fullscreen;
    return PopScope(
      canPop: !full,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && fullscreen) setFullscreen(false);
      },
      child: DiaryEdge(
        target: diary,
        child: Scaffold(
        // डायरी में टाइप करते समय कीबोर्ड से किताब के पन्ने दोबारा न बँटें
        resizeToAvoidBottomInset: false,
        backgroundColor: st.readTheme == ReadTheme.amoled && !Duo.light ? Colors.black : G.bg,
        body: Stack(children: [
          body,
          // ☀ रोशनी: ऐप के अंदर की काली परत (फ़ोन की अनुमति नहीं चाहिए); छूना पार जाता है
          if (st.readDim > 0)
            Positioned.fill(
              child: IgnorePointer(child: ColoredBox(key: const ValueKey('reader_dim'), color: Colors.black.withValues(alpha: st.readDim))),
            ),
          // सामान्य पन्ना: नीचे की पतली पन्ना-रेखा के दाएँ सिरे पर हिं/EN
          if (!full)
            Positioned(
              right: 6,
              bottom: MediaQuery.paddingOf(context).bottom + 1,
              child: const NoteLangButton(key: ValueKey('reader_lang_fab')),
            ),
          if (full)
            Positioned.fill(
              child: ReaderControls(visible: controls, onExit: () => setFullscreen(false), onPoke: pokeControls),
            ),
          // F1: फुल स्क्रीन में भी हमेशा दिखे (नियंत्रण-पट्टी छिपी हो तब भी) — नीचे दाएँ कोने में, पट्टी दिखे तो उसके ऊपर
          if (full)
            Positioned(
              right: 8,
              bottom: MediaQuery.paddingOf(context).bottom + (controls ? 56 : 8),
              child: ReaderScrollToggle(key: const ValueKey('reader_scroll_toggle_full'), vertical: verticalScroll, onTap: toggleScroll, translucent: !controls),
            ),
        ]),
      ),
      ),
    );
  }
}

/// F1: पढ़ने की दिशा याद (Store `oprep_reader_scroll_v1` = {'v': true/false}); पहले से = आड़े पन्ने
class ReaderScrollPref {
  static const key = 'oprep_reader_scroll_v1';
  static bool vertical(AppState st) => st.store.read(key)?['v'] == true;
  static void set(AppState st, bool v) => st.store.write(key, {'v': v});
}

/// F1 (निदेशक, फ़ोन-जाँच 3): पढ़ने की दिशा का स्थायी बटन — अभी आड़े पन्ने (↔) हैं तो ↔ दिखे, छूने पर खड़ा scroll (↕)।
/// तिरछा आयत, 40 dp ऊँचा; पूरी-स्क्रीन बटन के बाएँ और फुल स्क्रीन में कोने पर।
class ReaderScrollToggle extends StatelessWidget {
  const ReaderScrollToggle({super.key, required this.vertical, required this.onTap, this.translucent = false});
  final bool vertical;
  final VoidCallback onTap;

  /// फुल स्क्रीन में पट्टी छिपी हो: पाठ पर कम भारी
  final bool translucent;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final tip = s.t(vertical ? 'f1_scroll_v' : 'f1_scroll_h');
    return Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        label: tip,
        excludeSemantics: true,
        child: OpGesture(
          key: const ValueKey('reader_scroll_toggle'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(
            width: translucent ? 44 : 38,
            height: translucent ? 40 : 32,
            child: Center(
              child: Opacity(
                opacity: translucent ? .72 : 1,
                child: Container(
                  width: translucent ? 42 : 36,
                  height: translucent ? 34 : 30,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: const Duo(0xE6121830, 0xFFFFFDF6, 0xE6FFFFFF),
                    shape: SlantBorder(slant: 6, side: BorderSide(color: G.gold2.withValues(alpha: .85), width: 1.2)),
                  ),
                  child: Icon(
                    vertical ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded,
                    key: ValueKey(vertical ? 'reader_scroll_v' : 'reader_scroll_h'),
                    size: 22,
                    color: G.gold1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void applyReaderSystemUi(bool immersive) {
  if (immersive) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  } else {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
  }
}

/// "हिंदी | English" — नोट्स की भाषा (ऐप की भाषा बदलती है; पन्ना और पढ़ने की जगह वही)। चुना = सुनहरा, दूसरा डिम; तिरछा आयत।
class NoteLangButton extends StatelessWidget {
  const NoteLangButton({super.key, this.height = 30});
  final double height;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final noEn = EnMissing.of(context);
    Widget seg(String code, String label) {
      final on = noEn ? code == 'hi' : st.lang == code;
      return Container(
        key: ValueKey('reader_lang_$code'),
        height: height - 8,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: ShapeDecoration(
          shape: const SlantBorder(slant: 5),
          gradient: on ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad) : null,
        ),
        child: Text(label, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, height: 1, color: on ? G.onGold : C.hi.withValues(alpha: noEn ? EnMissing.dim : (Duo.light ? .75 : .6)))),
      );
    }

    return Semantics(
      button: true,
      label: noEn ? st.s.t('en_missing') : 'हिंदी / English',
      excludeSemantics: true,
      child: OpGesture(
        key: const ValueKey('reader_lang'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          toggleContentLang(context, enMissing: noEn);
        },
        child: SizedBox(
          height: height,
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: ShapeDecoration(
                color: const Duo(0xE6121830, 0xFFFFFDF6, 0xE6FFFFFF),
                shape: SlantBorder(slant: 7, side: BorderSide(color: G.gold2.withValues(alpha: .8), width: 1.2)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [seg('hi', 'हिंदी'), seg('en', 'English')]),
            ),
          ),
        ),
      ),
    );
  }
}

/// इस भाषा में नोट नहीं (अभी केवल हिंदी) — साफ़ एक पंक्ति, पाठ नीचे हिंदी में (कभी ख़ाली पन्ना नहीं)
class NoteLangSoonStrip extends StatelessWidget {
  const NoteLangSoonStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      key: const ValueKey('notes_lang_soon'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 7, side: BorderSide(color: G.gold2.withValues(alpha: .7), width: 1.1)),
          gradient: const OpLinear(colors: [Duo(0xFF3A2C0C, 0xFFF9F2E1, 0xFFF3F6FA), Duo(0xFF181A26, 0xFFFFFDF6, 0xFFFFFFFF)], stops: [0, .75]),
        ),
        child: Row(children: [
          const Icon(Icons.translate_rounded, size: 16, color: G.gold1),
          const SizedBox(width: 7),
          Expanded(
            child: Text(s.t('d3_lang_soon'),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: G.gold1, height: 1.2)),
          ),
        ]),
      ),
    );
  }
}

/// फुल स्क्रीन की नियंत्रण-पट्टी (Play Books/Kindle जैसी): बीच में टैप से आती-जाती, 5 सेकंड बिना छुए अपने-आप छिपे।
/// ऊपर: ⤡ बाहर · फ़ॉन्ट ▾ · A− · A+ · 🎨 थीम। नीचे: ☀− · रोशनी-स्लाइडर · ☀+ · हिं/EN। छिपी हो तो छूना पाठ तक पहुँचता है।
class ReaderControls extends StatelessWidget {
  const ReaderControls({super.key, required this.visible, required this.onExit, required this.onPoke});
  final bool visible;
  final VoidCallback onExit, onPoke;

  static const _panel = Duo(0xF0101524, 0xF0FFFDF6, 0xF0FFFFFF);

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final still = GfxScope.still(context);
    void dim(double d) {
      onPoke();
      st.setReadDim(st.readDim + d);
    }

    final top = Container(
      key: const ValueKey('reader_ctl_top'),
      decoration: BoxDecoration(color: _panel, border: Border(bottom: BorderSide(color: G.gold2.withValues(alpha: .6), width: 1.2))),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            _BarBtn(
              key: const ValueKey('reader_ctl_exit'),
              tip: s.t('ns2_full_exit'),
              onTap: onExit,
              child: const Icon(Icons.fullscreen_exit_rounded, size: 19, color: C.hi),
            ),
            const Spacer(),
            const _FontMenu(),
            const ReadSizeButtons(compact: true),
            _ThemeMenu(),
          ]),
        ),
      ),
    );
    final bottom = Container(
      key: const ValueKey('reader_ctl_bottom'),
      decoration: BoxDecoration(color: _panel, border: Border(top: BorderSide(color: G.gold2.withValues(alpha: .6), width: 1.2))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 6, 2),
          child: Row(children: [
            _BarBtn(
              key: const ValueKey('reader_ctl_dim_more'),
              tip: s.t('d3_dim_more'),
              onTap: st.readDim >= ReadTheme.maxDim ? null : () => dim(.1),
              child: const _SunStep(sign: '−', color: G.muted),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(trackHeight: 3, overlayShape: SliderComponentShape.noOverlay),
                child: Slider(
                  key: const ValueKey('reader_ctl_dim_slider'),
                  value: ReadTheme.maxDim - st.readDim,
                  max: ReadTheme.maxDim,
                  activeColor: G.gold2,
                  inactiveColor: C.hi24,
                  onChanged: (v) {
                    onPoke();
                    st.setReadDim(ReadTheme.maxDim - v, persist: false);
                  },
                  onChangeEnd: (v) => st.setReadDim(ReadTheme.maxDim - v),
                ),
              ),
            ),
            _BarBtn(
              key: const ValueKey('reader_ctl_dim_less'),
              tip: s.t('d3_dim_less'),
              onTap: st.readDim <= 0 ? null : () => dim(-.1),
              child: const _SunStep(sign: '+', color: G.gold1),
            ),
            const SizedBox(width: 6),
            NoteLangButton(key: const ValueKey('reader_ctl_lang'), height: Plain.h(36)),
          ]),
        ),
      ),
    );
    final dur = still ? Duration.zero : const Duration(milliseconds: 180);
    return IgnorePointer(
      ignoring: !visible,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => onPoke(),
        child: Column(children: [
          AnimatedSlide(offset: visible ? Offset.zero : const Offset(0, -1), duration: dur, curve: Curves.easeOutCubic,
              child: AnimatedOpacity(opacity: visible ? 1 : 0, duration: dur, child: top)),
          const Spacer(),
          AnimatedSlide(offset: visible ? Offset.zero : const Offset(0, 1), duration: dur, curve: Curves.easeOutCubic,
              child: AnimatedOpacity(opacity: visible ? 1 : 0, duration: dur, child: bottom)),
        ]),
      ),
    );
  }
}

/// ☀− / ☀+ — रोशनी कम/ज़्यादा का छोटा चिह्न (साफ़ पढ़ने लायक़, गियर जैसा नहीं)
class _SunStep extends StatelessWidget {
  const _SunStep({required this.sign, required this.color});
  final String sign;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.wb_sunny_rounded, size: 14, color: color),
        Text(sign, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, height: 1, color: color)),
      ]);
}
