import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../engine/study_pick.dart' show notesComplete, wordCount;
import '../master/master_models.dart';
import '../master/master_ui.dart' show MbLoading, MbOffline;
import '../pdf/notes_pdf_repo.dart';
import '../widgets/note_view.dart';
import '../widgets/common.dart';
import '../widgets/diary_edge.dart';
import '../widgets/en_missing.dart';
import '../widgets/gfx/game.dart';
import '../widgets/markdown.dart';
import '../widgets/paged_reader.dart';
import '../widgets/rewards.dart' show EmptyState;
import '../widgets/study_zone.dart';
import '../core/read_spots.dart';
import 'notes.dart';
import 'notes_pdf.dart';

/// मास्टर बैंक › उप-टॉपिक के ALFA / NCERT नोट्स — दौर 3 (निदेशक, 20 दिसं, बिंदु 14): वही साझा e-book रीडर जो पढ़ाई टैब के
/// नोट्स में है (notes.dart): ऊपर ← · घड़ी · फ़ॉन्ट · A−/A+ · थीम · रोशनी, नीली टॉपिक-पट्टी, [ALFA] [NCERT] [फुल स्क्रीन],
/// रंगीन प्रगति-रेखा, किताब जैसे पन्ने (बाएँ-दाएँ स्वाइप/टैप), फुल स्क्रीन में बीच-टैप नियंत्रण-पट्टी, नीचे दाएँ हिं/EN।
/// पहले यहाँ अलग सादा ListView + हिंदी/English chip था — layout हर जगह एक जैसा नहीं था।
class MasterBookReader extends StatefulWidget {
  const MasterBookReader({super.key, required this.ref});
  final NoteRef ref;
  @override
  State<MasterBookReader> createState() => MasterBookReaderState();
}

class MasterBookReaderState extends State<MasterBookReader> with BookReaderChrome<MasterBookReader>, NoteViewMixin<MasterBookReader> {
  late NoteRef current = widget.ref;

  /// उसी उप-टॉपिक/टॉपिक के दूसरे नोट्स (kind → ref); null = पेड़ अभी खुल रहा है
  Map<String, NoteRef>? siblings;

  /// "विषय › भाग › टॉपिक › उप-टॉपिक" (पेड़ में न मिले तो नोट का शीर्षक)
  String? path;
  final Map<String, Future<MasterNote>> _notes = {};
  final reader = GlobalKey<PagedReaderState>();
  double scrolled = 0;

  /// गुरुजी (चरण 1, QA): मास्टर नोट का अपना समय और "पूरा पढ़ा" संकेत। मास्टर नोट किसी एक परीक्षा का टॉपिक नहीं,
  /// इसलिए खाता 'master|<अभी खुला नोट>' पर (परीक्षा-वार गिनती में नहीं मिलता); परीक्षा-टॉपिक से जोड़ना चरण 2 में।
  /// ALFA ↔ NCERT बदलने पर समय और "पूरा" दोनों नए नोट के खाते में (QA दौर 3)।
  /// पूरा = पढ़ाई टैब के नोट्स वाला ही नियम (notesComplete: 95% पन्ने + शब्दों के हिसाब से असली पढ़ाई-समय)।
  String get guruTopic => 'master|${current.id}';
  Timer? _timer;
  int activeSec = 0;
  int words = 0;
  final Set<String> _done = {};

  @override
  void initState() {
    super.initState();
    _findSiblings();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (AppScope.read(context).tracker.counting) activeSec++;
      _checkDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    disposeChrome();
    super.dispose();
  }

  void _checkDone() {
    final id = current.id;
    if (words == 0 || _done.contains(id)) return;
    if (!notesComplete(scrolled: scrolled, activeSeconds: activeSec, words: words)) return;
    _done.add(id);
    AppScope.read(context).guru.markNoteDone('master', id);
  }

  Future<void> _findSiblings() async {
    final st = AppScope.read(context);
    final ref = widget.ref;
    final map = <String, NoteRef>{ref.kind: ref};
    String? p;
    try {
      final tree = await st.master.tree();
      bool has(List<NoteRef> l) => l.any((n) => n.id == ref.id && n.kind == ref.kind);
      void take(List<NoteRef> l) {
        for (final n in l) {
          map.putIfAbsent(n.kind, () => n);
        }
      }

      outer:
      for (final sj in tree.subjects) {
        for (final c in sj.chapters) {
          for (final tp in c.topics) {
            // उप-टॉपिक पन्ने का क्रम: पहले उप-टॉपिक के अपने नोट्स, फिर टॉपिक के
            for (final sb in tp.subs) {
              if (has(sb.notes)) {
                take(sb.notes);
                take(tp.notes);
                p = [sj.name(st.lang), c.name(st.lang), tp.name(st.lang), sb.name(st.lang)].join(' › ');
                break outer;
              }
            }
            if (has(tp.notes)) {
              take(tp.notes);
              p = [sj.name(st.lang), c.name(st.lang), tp.name(st.lang)].join(' › ');
              break outer;
            }
          }
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        siblings = map;
        path = p;
      });
      unawaited(offerPdf());
    }
  }

  Future<MasterNote> _load(NoteRef r) => _notes[r.id] ??= AppScope.read(context).master.note(r).then((n) {
        if (mounted && (n.mdEn ?? '').trim().isEmpty) setState(() => _noEn.add(r.id));
        return n;
      });

  /// जिन नोट्स की अंग्रेज़ी प्रति नहीं (EN बटन धुंधला)
  final Set<String> _noEn = {};

  @override
  String get noteSrc => current.kind == 'ncert' ? 'ncert' : 'alfa';
  @override
  List<String> get noteSources => [for (final k in const ['alfa', 'ncert']) if (siblings?.containsKey(k) ?? false) k];
  @override
  List<NotesPdfRef> get notePdfs => [
        if (NotesPdfRepo.masterKey(current.kind, current.id) case final k?) (key: k, title: current.name(AppScope.read(context).lang)),
      ];
  @override
  void onPdfRead() {
    if (_done.add(current.id)) AppScope.read(context).guru.markNoteDone('master', current.id);
  }

  @override
  void pickSource(String kind) {
    final s = AppScope.read(context).s;
    final r = siblings?[kind];
    if (r == null) {
      toast(context, s.t(kind == 'ncert' ? 'ns_no_ncert' : 'ns_no_alfa'));
      return;
    }
    if (r.id == current.id) return;
    setState(() {
      current = r;
      scrolled = 0;
      activeSec = 0;
      words = 0;
    });
  }

  /// जहाँ छोड़ा था वहीं से (हिंदी/English में एक ही जगह: पन्ने का अनुपात); आख़िरी पन्ना = अगली बार शुरू से
  late final ReadSpots _spots = AppScope.read(context).spots;
  String get _spot => 'master|${current.id}';
  double get _savedAt {
    final p = _spots.read(_spot);
    return p == null || p.n < 2 || p.i >= p.n - 1 ? 0 : p.i / (p.n - 1);
  }

  void onPage(int p, int n) {
    if (!mounted) return;
    final v = n <= 1 ? 1.0 : p / (n - 1);
    if ((v - scrolled).abs() > .001) setState(() => scrolled = v);
    if (n > 1) _spots.put(_spot, '$p', p, n);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final full = fullscreen;
    final ref = current;
    final sib = siblings;
    return EnMissing(
      missing: _noEn.contains(ref.id),
      child: readerShell(
      context,
      SafeArea(
        top: full,
        child: Column(children: [
          if (!full) ReaderTopBar(key: const ValueKey('notes_gold_bar'), amoled: st.readTheme == ReadTheme.amoled),
          // पढ़ाई का असली समय (ऊपर की घड़ी) — पढ़ाई टैब के नोट्स जैसा
          Expanded(
            child: StudyZone(
              kind: 'notes',
              topic: guruTopic,
              banner: !full,
              child: Column(children: [
          if (!full) ...[
            _PathBar(text: path ?? ref.name(st.lang)),
            NoteSourceToggle(
              value: ref.kind == 'ncert' ? 'ncert' : 'alfa',
              alfaOk: sib == null ? ref.kind == 'alfa' : sib.containsKey('alfa'),
              ncertOk: sib?.containsKey('ncert'),
              onPick: pickSource,
              onFullscreen: () => setFullscreen(true),
              scrollToggle: ReaderScrollToggle(vertical: verticalScroll, onTap: toggleScroll),
              pdf: NotesPdfButton(pdfs: notePdfs, onOpen: openNotePdf),
            ),
            ReaderProgressLine(value: scrolled),
          ],
          Expanded(
            child: pdfPending ? const Loading() : ReaderSurface(
              child: FutureBuilder<MasterNote>(
                key: ValueKey('master_note_body_${ref.id}'),
                future: _load(ref),
                builder: (context, snap) {
                  if (snap.hasError) return MbOffline(onRetry: () => setState(() => _notes.remove(ref.id)));
                  if (!snap.hasData) return const MbLoading();
                  final n = snap.data!;
                  final enOk = (n.mdEn ?? '').trim().isNotEmpty;
                  final en = st.lang == 'en' && enOk;
                  final md = noteMdForReading(en ? n.mdEn! : n.md);
                  if (words == 0) words = wordCount(md);
                  final header = <Widget>[if (st.lang == 'en' && !en) const NoteLangSoonStrip()];
                  final (:items, :keep, :split) = noteReaderItems(trimNoteTitle(parseMarkdown(md)), s, header: header);
                  if (items.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: EmptyState(illo: 'notes', text: s.t('notes_not_yet')));
                  return MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.readScale)),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(fontFamily: st.readFont),
                      child: PagedReader(
                        key: reader,
                        items: items,
                        keepWithNext: keep,
                        splittable: split,
                        layoutKey: '${ref.id}|${st.readScale}|${st.readFont}|${md.length}|${st.lang}',
                        initialFraction: _savedAt,
                        onPage: onPage,
                        footer: !full,
                        onCenterTap: full ? toggleControls : null,
                        vertical: verticalScroll,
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
      diary: DiaryTarget('m:${ref.id}', {'kind': 'note', 'topicName': ref.name(st.lang), 'subjectName': ?path?.split(' › ').first, 'subject': ?path == null ? null : 'mb:${path!.split(' › ').first}'}),
      ),
    );
  }
}

/// नीली→आसमानी तिरछी पट्टी "विषय › भाग › टॉपिक" — पढ़ाई टैब के नोट्स जैसी (वहाँ नीचे 3 टैब भी; यहाँ केवल रास्ता)
class _PathBar extends StatelessWidget {
  const _PathBar({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
        child: Container(
          key: const ValueKey('topic_bar'),
          constraints: BoxConstraints(minHeight: Plain.h(40)),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.fromLTRB(12, 4, 10, 4),
          decoration: const ShapeDecoration(
            shape: SlantBorder(slant: 10),
            gradient: OpLinear(colors: [Duo(0xFF2C5BFF, 0xFF2C5BFF, 0xFF157A3C), Duo(0xFF22C1E8, 0xFF0A6F89, 0xFF157A3C)]),
            shadows: [OpGlow(color: Duo(0x5522C1E8, 0x5522C1E8, 0x551457B8), blurRadius: 10)],
          ),
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: Colors.white, height: 1.15,
                  shadows: [OpTextGlow(color: Duo(0x66000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)])),
        ),
      );
}
