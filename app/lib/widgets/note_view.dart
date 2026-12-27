// नोट PDF में पढ़ना है या टेक्स्ट में (निदेशक, 27 दिसं 2026): पहली बार दो बड़े बटन, चुनाव याद, ऊपर एक छूने में बदलना।
// PDF न हो या न खुले (इंटरनेट नहीं) तो वही नोट टेक्स्ट में, छोटी सूचना के साथ। ALFA और NCERT, सब नोट पर एक ही चुनाव।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/storage.dart';
import '../pdf/notes_pdf_repo.dart';
import '../screens/notes_pdf.dart';
import 'common.dart';
import 'gfx/game.dart';

/// छात्र का चुनाव और "PDF भी है" वाला हाथ (फ़ोन में)
class NoteViewPref {
  const NoteViewPref(this._store);
  final Store _store;
  static const key = 'oprep_note_view_v1';

  /// हाथ कुल इतने नोट तक (हर नोट पर 3 बार हिलकर रुक जाता है); PDF एक बार खुली तो कभी नहीं
  static const maxHands = 6;

  Map<String, dynamic> get _m => _store.read(key) ?? const {};
  void _put(Map<String, dynamic> v) => _store.write(key, {..._m, ...v});

  /// 'pdf' | 'text' | null (अभी चुना नहीं)
  String? get value => switch (_m['v']) { 'pdf' => 'pdf', 'text' => 'text', _ => null };
  set value(String? v) => _put({'v': v});

  bool get hand => _m['opened'] != true && value != 'pdf' && ((_m['hands'] as num?) ?? 0) < maxHands;
  void handShown() => _put({'hands': ((_m['hands'] as num?)?.toInt() ?? 0) + 1});
  void opened() {
    if (_m['opened'] != true) _put({'opened': true});
  }
}

/// नोट के पन्ने (पढ़ाई टैब और मास्टर रीडर) पर: खुलते ही चुना हुआ रूप
mixin NoteViewMixin<T extends StatefulWidget> on State<T> {
  NoteViewPref get _pref => NoteViewPref(AppScope.read(context).store);

  /// PDF चुनी हुई है और अभी खुल रही है: नीचे टेक्स्ट एक पल को भी न झलके
  late bool pdfPending = _pref.value == 'pdf';

  /// इस पन्ने पर टेक्स्ट ही देखना है (ख़ुद बदला, या PDF नहीं खुली)
  bool _textHere = false;
  final _asked = <String>{};

  /// 'alfa' | 'ncert'
  String get noteSrc;

  /// अभी वाले स्रोत की PDF (सूची में हों या न हों)
  List<NotesPdfRef> get notePdfs;

  /// PDF के पन्ने पर ALFA / NCERT के बटन: जो स्रोत इस टॉपिक में हैं
  List<String> get noteSources;
  void pickSource(String v);

  /// PDF आख़िर तक पढ़ ली = नोट पूरा
  void onPdfRead();

  /// स्रोत पता चलते ही, और स्रोत बदलने पर
  Future<void> offerPdf({bool again = false}) async {
    final src = noteSrc;
    if (!mounted || _textHere || (!_asked.add(src) && !again)) return;
    final want = _pref.value;
    if (want == 'text') return;
    final have = <NotesPdfRef>[];
    for (final p in notePdfs) {
      if (await NotesPdfRepo.instance.find(p.key, 'hi') != null) have.add(p);
    }
    if (!mounted || noteSrc != src) return;
    if (have.isEmpty) {
      if (want == 'pdf') {
        setState(() => pdfPending = false);
        toast(context, AppScope.read(context).s.t('nv_no_pdf'));
      }
      return;
    }
    var pick = want;
    if (pick == null) {
      // पहले से कोई और खिड़की खुली हो तो अगली बार पूछें
      if (ModalRoute.of(context)?.isCurrent == false) return;
      pick = await showNoteViewChoice(context);
      if (!mounted || pick == null) return;
      _pref.value = pick;
      if (pick == 'text') return;
    }
    await openNotePdf(have, auto: true);
  }

  Future<void> openNotePdf(List<NotesPdfRef> have, {bool auto = false}) async {
    final lang = AppScope.read(context).lang;
    var pdf = have.first;
    if (have.length > 1) {
      final got = await pickNotePdf(context, have);
      if (!mounted) return;
      if (got == null) return setState(() => pdfPending = false);
      pdf = got;
    }
    _pref
      ..value = 'pdf'
      ..opened();
    final sw = NotesPdfSwitch(source: noteSrc, sources: noteSources);
    Widget build(BuildContext _) => NotesPdfScreen(pdf: pdf, lang: lang, view: sw, onRead: onPdfRead);
    final r = await Navigator.push<String>(
        context, auto ? PageRouteBuilder<String>(pageBuilder: (c, _, _) => build(c), transitionDuration: Duration.zero, reverseTransitionDuration: Duration.zero) : MaterialPageRoute<String>(builder: build));
    if (!mounted) return;
    switch (r) {
      case null:
        // अपने-आप खुली PDF से वापस = नोट से बाहर; टेक्स्ट से ख़ुद खोली थी तो वहीं लौटें
        // (PDF की जगह अगला पन्ना, जैसे वन-लाइनर, आया हो तो नीचे वाला यह पन्ना भी चुपचाप हटे)
        final route = ModalRoute.of(context);
        if (auto && route != null && route.isActive) {
          route.isCurrent ? Navigator.pop(context) : Navigator.removeRoute(context, route);
        } else {
          setState(() => pdfPending = false);
        }
      case 'text':
        _pref.value = 'text';
        setState(() => pdfPending = false);
      case 'fail':
        _textHere = true; // पसंद PDF ही रहती है, केवल यह नोट अभी टेक्स्ट में
        setState(() => pdfPending = false);
        toast(context, AppScope.read(context).s.t('nv_fail'));
      default:
        setState(() => pdfPending = true);
        pickSource(r.substring(4));
        await offerPdf(again: true);
    }
  }
}

/// कई NCERT नोट जुड़े हों तो कौन-सी PDF
Future<NotesPdfRef?> pickNotePdf(BuildContext context, List<NotesPdfRef> have) => showModalBottomSheet<NotesPdfRef>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final p in have)
            ListTile(
              key: ValueKey('npdf_pick_${p.key}'),
              leading: const Icon(Icons.picture_as_pdf_rounded, color: C.redText),
              title: Text(p.title, style: ts(16, w: FontWeight.w700, c: C.hi)),
              onTap: () => Navigator.pop(c, p),
            ),
        ]),
      ),
    );

/// पहली बार: "यह नोट कैसे पढ़ेंगे?" दो बड़े बटन। बिना चुने वापस = अभी टेक्स्ट, अगली बार फिर पूछें।
Future<String?> showNoteViewChoice(BuildContext context) => showDialog<String>(
      context: context,
      barrierColor: const Duo(0xCC05070B, 0xCC05070B, 0xCCF3F6FA),
      builder: (c) {
        final s = AppScope.of(c).s;
        Widget big(String id, IconData icon, List<Color> grad, Color lip) => Semantics(
              button: true,
              label: '${s.t('nv_$id')}. ${s.t('nv_${id}_s')}',
              excludeSemantics: true,
              child: OpGesture(
                key: ValueKey('nv_$id'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(c, id),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 84),
                  padding: const EdgeInsets.fromLTRB(20, 10, 18, 10),
                  decoration: ShapeDecoration(
                    shape: const SlantBorder(slant: 12),
                    gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad),
                    shadows: [OpGlow(color: lip, offset: const Offset(0, 4))],
                  ),
                  child: Row(children: [
                    Icon(icon, size: 36, color: Colors.white),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(s.t('nv_$id'), style: ts(22, w: FontWeight.w800, c: Colors.white, h: 1.15)),
                        const SizedBox(height: 2),
                        Text(s.t('nv_${id}_s'), style: ts(14, w: FontWeight.w600, c: Colors.white, h: 1.25)),
                      ]),
                    ),
                  ]),
                ),
              ),
            );
        return Dialog(
          key: const ValueKey('nv_choice'),
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          backgroundColor: const Duo(0xFF0F1426, 0xFFFFFDF6, 0xFFFFFFFF),
          shape: const ChamferShape(side: BorderSide(color: G.gold2, width: 1.5)),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.t('nv_title'), textAlign: TextAlign.center, style: ts(21, w: FontWeight.w800, c: C.hi, h: 1.2)),
              const SizedBox(height: 14),
              big('pdf', Icons.picture_as_pdf_rounded, const [Duo(0xFFD63A36, 0xFFD63A36, 0xFFC62828), Duo(0xFFA51B1B, 0xFFA51B1B, 0xFFC02020)], const Duo(0xFF6E0F0F, 0xFF6E0F0F, 0xFFC02020)),
              const SizedBox(height: 14),
              big('text', Icons.text_fields_rounded, const [Duo(0xFF2F63E6, 0xFF2F63E6, 0xFF1457B8), Duo(0xFF1B47C2, 0xFF1B47C2, 0xFF1457B8)], const Duo(0xFF12307F, 0xFF12307F, 0xFF1457B8)),
              const SizedBox(height: 16),
              Text(s.t('nv_later'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w600, c: C.muted, h: 1.3)),
            ]),
          ),
        );
      },
    );

/// PDF के पन्ने की ऊपर वाली पट्टी: [ALFA][NCERT] … [PDF][टेक्स्ट]
class NotesPdfSwitch {
  const NotesPdfSwitch({required this.source, required this.sources});
  final String source;
  final List<String> sources;

  /// [onPick]: 'text' या 'src:<स्रोत>'
  Widget bar(BuildContext context, ValueChanged<String> onPick) {
    final s = AppScope.of(context).s;
    Widget seg(String key, String label, bool on, VoidCallback? tap, {IconData? icon}) => Expanded(
          child: Semantics(
            button: true,
            selected: on,
            label: label,
            excludeSemantics: true,
            child: OpGesture(
              key: ValueKey(key),
              behavior: HitTestBehavior.opaque,
              onTap: tap,
              child: SizedBox(
                height: Plain.h(44),
                child: Center(
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: ShapeDecoration(
                      shape: SlantBorder(slant: 7, side: on ? BorderSide.none : const BorderSide(color: Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6), width: 1.2)),
                      gradient: on
                          ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)
                          : const OpLinear(colors: [Duo(0xFF1C2342, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA)]),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (icon != null) ...[Icon(icon, size: 17, color: on ? G.onGold : C.hi), const SizedBox(width: 4)],
                        Text(label, maxLines: 1, style: ts(14.5, w: FontWeight.w800, c: on ? G.onGold : C.hi, h: 1.1)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 0),
      child: Row(children: [
        if (sources.length > 1) ...[
          for (final x in sources) ...[
            seg('npdf_src_$x', x == 'ncert' ? 'NCERT' : 'ALFA', x == source, x == source ? null : () => onPick('src:$x')),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 10),
        ],
        seg('npdf_on', 'PDF', true, null, icon: Icons.picture_as_pdf_rounded),
        const SizedBox(width: 4),
        seg('npdf_to_text', s.t('nv_text'), false, () => onPick('text'), icon: Icons.text_fields_rounded),
      ]),
    );
  }
}
