import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/secure_screen.dart';
import '../pdf/notes_pdf_repo.dart';
import '../pdf/pdf_source.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/pdf_pager.dart';
import '../widgets/study_zone.dart';

/// एक नोट की PDF का पता: सूची की कुंजी ('sipahi/history-1-1', 'ncert/PHY-MEC-01') और दिखने वाला नाम
typedef NotesPdfRef = ({String key, String title});

/// स्टडी नोट की PDF ऐप के अंदर (निदेशक, 25 दिसं): Share, Save, Print का कोई बटन नहीं; स्क्रीनशॉट/रिकॉर्ड बंद (FLAG_SECURE)।
class NotesPdfScreen extends StatefulWidget {
  const NotesPdfScreen({super.key, required this.pdf, required this.lang, this.repo, this.open});
  final NotesPdfRef pdf;
  final String lang;
  final NotesPdfRepo? repo;

  /// टेस्ट: फ़ाइल → पन्ने
  final Future<PdfSource> Function(Object file)? open;
  @override
  State<NotesPdfScreen> createState() => _NotesPdfScreenState();
}

class _NotesPdfScreenState extends State<NotesPdfScreen> {
  PdfSource? source;
  bool failed = false;
  int bytes = 0;

  @override
  void initState() {
    super.initState();
    SecureScreen.acquire();
    unawaited(_open());
  }

  @override
  void dispose() {
    SecureScreen.release();
    unawaited(source?.close());
    super.dispose();
  }

  Future<void> _open() async {
    if (failed) setState(() => failed = false);
    try {
      final repo = widget.repo ?? NotesPdfRepo.instance;
      final hit = await repo.find(widget.pdf.key, widget.lang);
      if (hit == null) throw StateError('no pdf');
      if (mounted) setState(() => bytes = hit.file.bytes);
      final f = await repo.load(widget.pdf.key, hit.lang, hit.file);
      final p = await (widget.open?.call(f) ?? NativePdfSource.open(f));
      if (!mounted) return unawaited(p.close());
      setState(() => source = p);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  /// पढ़ाई का समय उसी खाते में जिसमें text नोट का (NCERT: 'master|ncert-…')
  String get studyTopic {
    final k = widget.pdf.key;
    if (k.startsWith('analysis/')) return k.substring(9).replaceFirst('/', '|analysis-');
    return k.startsWith('ncert/') ? 'master|ncert-${k.substring(6)}' : k.replaceFirst('/', '|');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = source;
    return Scaffold(
      appBar: GoldTitleBar(title: widget.pdf.title),
      body: SafeArea(
        top: false,
        child: p != null
            ? StudyZone(kind: 'notes', topic: studyTopic, child: PdfPager(source: p, hint: s.t('npdf_hint'), spot: '${widget.pdf.key}|${widget.lang}'))
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(failed ? Icons.wifi_off_rounded : Icons.picture_as_pdf_rounded, size: 46, color: failed ? C.redText : C.gold),
                    const SizedBox(height: 14),
                    Text(s.t(failed ? 'npdf_fail' : 'npdf_loading'), textAlign: TextAlign.center, style: h2),
                    const SizedBox(height: 14),
                    if (failed)
                      GameBtn(key: const ValueKey('npdf_retry'), label: s.t('mpdf_retry'), icon: Icons.refresh_rounded, onTap: _open)
                    else ...[
                      ClipRRect(borderRadius: BorderRadius.circular(3), child: const LinearProgressIndicator(minHeight: 8, color: C.gold, backgroundColor: C.card2)),
                      if (bytes > 0) ...[
                        const SizedBox(height: 8),
                        Text(s.f('npdf_size', {'n': (bytes / 1048576).toStringAsFixed(1)}), style: small),
                      ],
                    ],
                  ]),
                ),
              ),
      ),
    );
  }
}

/// नोट के पन्ने पर "PDF" बटन: जिस नोट की PDF सूची में हो तभी दिखता है। कई NCERT नोट जुड़े हों तो पहले नाम चुनना।
class NotesPdfButton extends StatefulWidget {
  const NotesPdfButton({super.key, required this.pdfs, this.repo});
  final List<NotesPdfRef> pdfs;
  final NotesPdfRepo? repo;
  @override
  State<NotesPdfButton> createState() => _NotesPdfButtonState();
}

class _NotesPdfButtonState extends State<NotesPdfButton> {
  Set<String> _have = const {};

  /// मिली PDF, नाम हमेशा अभी की भाषा में
  List<NotesPdfRef> get ready => [for (final p in widget.pdfs) if (_have.contains(p.key)) p];

  static String _keys(List<NotesPdfRef> l) => l.map((p) => p.key).join('|');

  @override
  void initState() {
    super.initState();
    unawaited(_find());
  }

  @override
  void didUpdateWidget(NotesPdfButton old) {
    super.didUpdateWidget(old);
    if (_keys(old.pdfs) != _keys(widget.pdfs)) unawaited(_find());
  }

  Future<void> _find() async {
    final want = widget.pdfs;
    final repo = widget.repo ?? NotesPdfRepo.instance;
    final l = <String>{};
    for (final p in want) {
      if (await repo.find(p.key, 'hi') != null) l.add(p.key);
    }
    // सूची वही, केवल पन्ना बीच में दोबारा बना (भाषा, सिक्के…): पहले ऐसे में नतीजा फेंक दिया जाता था और बटन कभी नहीं आता था
    if (mounted && _keys(want) == _keys(widget.pdfs)) setState(() => _have = l);
  }

  Future<void> _tap() async {
    final lang = AppScope.read(context).lang;
    var pick = ready.first;
    if (ready.length > 1) {
      final got = await showModalBottomSheet<NotesPdfRef>(
        context: context,
        showDragHandle: true,
        backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6),
        builder: (c) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            for (final p in ready)
              ListTile(
                key: ValueKey('npdf_pick_${p.key}'),
                leading: const Icon(Icons.picture_as_pdf_rounded, color: C.redText),
                title: Text(p.title, style: ts(16, w: FontWeight.w700, c: C.hi)),
                onTap: () => Navigator.pop(c, p),
              ),
          ]),
        ),
      );
      if (got == null) return;
      pick = got;
    }
    if (!mounted) return;
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => NotesPdfScreen(pdf: pick, lang: lang, repo: widget.repo)));
  }

  @override
  Widget build(BuildContext context) {
    if (ready.isEmpty) return const SizedBox.shrink();
    final label = AppScope.of(context).s.t('npdf_btn');
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('note_pdf_btn'),
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: SizedBox(
            width: 46,
            height: 44,
            child: Center(
              child: Container(
                width: 46,
                height: 36,
                alignment: Alignment.center,
                decoration: const ShapeDecoration(
                  shape: SlantBorder(slant: 7),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE53935), Color(0xFFB71C1C)]),
                  shadows: [BoxShadow(color: Duo(0xFF7F1010, 0xFFF6C1C1), offset: Offset(0, 2.5))],
                ),
                child: const Text('PDF', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, height: 1.1, color: Colors.white)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
