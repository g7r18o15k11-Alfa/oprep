import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart' show Topic;
import '../core/secure_screen.dart';
import '../engine/study_pick.dart' show notesComplete;
import '../pdf/notes_pdf_repo.dart';
import '../pdf/pdf_source.dart';
import '../widgets/common.dart';
import '../widgets/diary_edge.dart';
import '../widgets/gfx/game.dart';
import '../widgets/note_view.dart';
import '../widgets/pdf_pager.dart';
import '../widgets/q_tools.dart';
import '../widgets/study_zone.dart';

/// एक नोट की PDF का पता: सूची की कुंजी ('sipahi/history-1-1', 'ncert/PHY-MEC-01') और दिखने वाला नाम
typedef NotesPdfRef = ({String key, String title});

/// स्टडी नोट की PDF ऐप के अंदर (निदेशक, 25 दिसं): Share, Save, Print का कोई बटन नहीं; स्क्रीनशॉट/रिकॉर्ड बंद (FLAG_SECURE)।
class NotesPdfScreen extends StatefulWidget {
  const NotesPdfScreen({super.key, required this.pdf, required this.lang, this.repo, this.open, this.view, this.onRead});
  final NotesPdfRef pdf;

  /// नोट की PDF: ऊपर ALFA/NCERT और PDF/टेक्स्ट (विश्लेषण-PDF में null)। चुनाव पन्ने का नतीजा बनकर लौटता है।
  final NotesPdfSwitch? view;

  /// आख़िरी पन्ना + सच में लगा समय = नोट पूरा पढ़ा (टेक्स्ट वाला ही नियम)
  final VoidCallback? onRead;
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

  /// PDF के एक पन्ने में औसत शब्द (पढ़ने के समय का अनुमान)
  static const pageWords = 150;
  Timer? _timer;
  int _sec = 0;
  bool _last = false, _read = false;

  @override
  void initState() {
    super.initState();
    SecureScreen.acquire();
    unawaited(_open());
    if (widget.onRead != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || source == null) return;
        if (AppScope.read(context).tracker.counting) _sec++;
        _check();
      });
    }
  }

  void _onPage(int i, int n) {
    _last = i >= n - 1;
    _check();
  }

  void _check() {
    final p = source;
    if (_read || p == null || !_last || !notesComplete(scrolled: 1, activeSeconds: _sec, words: p.count * pageWords)) return;
    _read = true;
    widget.onRead!();
  }

  @override
  void dispose() {
    _timer?.cancel();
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
      if (!mounted) return;
      // नोट हो तो वही टेक्स्ट में खुले (छोटी सूचना के साथ), ख़ाली पन्ना नहीं
      if (widget.view != null && ModalRoute.of(context)?.isCurrent == true) return Navigator.pop(context, 'fail');
      setState(() => failed = true);
    }
  }

  /// पढ़ाई का समय उसी खाते में जिसमें text नोट का (NCERT: 'master|ncert-…')
  String get studyTopic {
    final k = widget.pdf.key;
    if (k.startsWith('analysis/')) return k.substring(9).replaceFirst('/', '|analysis-');
    return k.startsWith('ncert/') ? 'master|ncert-${k.substring(6)}' : k.replaceFirst('/', '|');
  }

  /// परीक्षा का नोट हो तो उसका टॉपिक (⭐ के लिए)
  (String, Topic)? get _topic {
    final k = widget.pdf.key, i = k.indexOf('/');
    if (i <= 0) return null;
    final e = k.substring(0, i), t = AppScope.read(context).repo.manifestIfLoaded(e)?.topicById[k.substring(i + 1)];
    return t == null ? null : (e, t);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = source;
    return DiaryEdge(
      target: DiaryTarget.pdf(AppScope.read(context), widget.pdf.key, widget.pdf.title),
      child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: GoldTitleBar(title: widget.pdf.title, actions: [
        if (_topic case (final exam, final t)?) FavStar(favOfTopic(exam, t, widget.lang), onGold: true),
      ]),
      body: SafeArea(
        top: false,
        child: Column(children: [
          if (widget.view != null) widget.view!.bar(context, (r) => Navigator.pop(context, r)),
          Expanded(child: p != null
            ? StudyZone(kind: 'notes', topic: studyTopic, child: PdfPager(source: p, hint: s.t('npdf_hint'), spot: '${widget.pdf.key}|${widget.lang}', onPage: widget.onRead == null ? null : _onPage))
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
                      ClipRRect(borderRadius: opRadius(3), child: const LinearProgressIndicator(minHeight: 8, color: C.gold, backgroundColor: C.card2)),
                      if (bytes > 0) ...[
                        const SizedBox(height: 8),
                        Text(s.f('npdf_size', {'n': (bytes / 1048576).toStringAsFixed(1)}), style: small),
                      ],
                    ],
                  ]),
                ),
              )),
        ]),
      ),
      ),
    );
  }
}

/// नोट के पन्ने पर "PDF" बटन: जिस नोट की PDF सूची में हो तभी दिखता है। कई NCERT नोट जुड़े हों तो पहले नाम चुनना।
class NotesPdfButton extends StatefulWidget {
  const NotesPdfButton({super.key, required this.pdfs, this.repo, this.onOpen});
  final List<NotesPdfRef> pdfs;

  /// नोट का पन्ना ख़ुद खोले (चुनाव याद, पूरा पढ़ा); null = सीधे PDF
  final Future<void> Function(List<NotesPdfRef> have)? onOpen;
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
    if (widget.onOpen != null) return widget.onOpen!(ready);
    final pick = ready.length > 1 ? await pickNotePdf(context, ready) : ready.first;
    if (pick == null || !mounted) return;
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => NotesPdfScreen(pdf: pick, lang: AppScope.read(context).lang, repo: widget.repo)));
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
        child: OpGesture(
          key: const ValueKey('note_pdf_btn'),
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: SizedBox(
            width: 46,
            height: Plain.h(44),
            child: Center(
              child: PdfShine(child: Container(
                width: 46,
                height: Plain.h(36),
                alignment: Alignment.center,
                decoration: const ShapeDecoration(
                  shape: SlantBorder(slant: 7),
                  gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFE53935, 0xFFE53935, 0xFFC62828), Duo(0xFFB71C1C, 0xFFB71C1C, 0xFFC02020)]),
                  shadows: [OpGlow(color: Duo(0xFF7F1010, 0xFFF6C1C1, 0xFFFDEBEA), offset: Offset(0, 2.5))],
                ),
                child: const Text('PDF', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, height: 1.1, color: Colors.white)),
              )),
            ),
          ),
        ),
      ),
    );
  }
}

/// PDF बटन की चमक, और शुरू के नोटों में छोटा हाथ (3 बार हिलकर रुकता है)। PDF चुनी हो तो कुछ नहीं; गति बंद हो तो सब स्थिर।
class PdfShine extends StatefulWidget {
  const PdfShine({super.key, required this.child});
  final Widget child;
  @override
  State<PdfShine> createState() => _PdfShineState();
}

class _PdfShineState extends State<PdfShine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..addStatusListener(_again);
  bool _on = false, _hand = false;
  int _rounds = 0;

  void _again(AnimationStatus s) {
    if (s != AnimationStatus.completed || !mounted) return;
    if (_hand && ++_rounds >= 3) setState(() => _hand = false);
    _c.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pref = NoteViewPref(AppScope.of(context).store);
    final on = !GfxScope.still(context) && pref.value != 'pdf';
    if (on == _on) return;
    _on = on;
    if (on) {
      if (pref.hand) {
        _hand = true;
        pref.handShown();
      }
      _c.forward(from: 0);
    } else {
      _hand = false;
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final t = _c.value;
          final x = -1.6 + 3.2 * (t / .35).clamp(0.0, 1.0); // पहले 35% में चमक पार, फिर ठहराव
          final up = _hand ? (1 - (2 * ((t * 3) % 1) - 1).abs()) : 0.0;
          return Stack(clipBehavior: Clip.none, children: [
            child!,
            if (_on && t > 0 && t < .35)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const SlantBorder(slant: 7),
                      gradient: OpLinear(
                        begin: Alignment(x - .5, -.4),
                        end: Alignment(x + .5, .4),
                        colors: const [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)],
                      ),
                    ),
                  ),
                ),
              ),
            if (_hand)
              Positioned(
                left: 24,
                top: 18 - 7 * up,
                child: const IgnorePointer(child: Icon(Icons.touch_app_rounded, key: ValueKey('pdf_hand'), size: 28, color: Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), shadows: [OpTextGlow(color: Color(0xCC000000), blurRadius: 5)])),
              ),
          ]);
        },
      );
}
