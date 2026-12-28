// हर पढ़ाई-पन्ने पर "रफ़ / नोट्स" का हत्था और डायरी का पैनल (निदेशक, 27 दिसं 2026)। लिखा हुआ सीधे "मेरी डायरी" में, अपने विषय और
// टॉपिक के साथ। हत्था पाठ के दाएँ हाशिये में समाता है, इसलिए कुछ ढकता नहीं; पैनल नीचे से खुलता है ताकि पढ़ा जा रहा हिस्सा दिखता रहे।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeStrings, MemoryRoughStore, RoughHandle, RoughPanel, RoughStore;

import '../content/models.dart';
import '../core/app_state.dart';
import '../screens/diary.dart' show DiaryWarn, diaryMaxText, openDiary;
import 'common.dart';

/// इस पन्ने का डायरी-पता: [id] एक, [meta] = विषय, टॉपिक… (core/diary_store.dart के write वाली कुंजियाँ)
class DiaryTarget {
  const DiaryTarget(this.id, this.meta);
  final String id;
  final Map<String, String> meta;

  /// एक टॉपिक का एक ही पन्ना: ALFA नोट, NCERT नोट, वन-लाइनर और PDF, सब से वही खुलता है
  static DiaryTarget topic(String exam, Topic t, String lang) => DiaryTarget('n:$exam|${t.id}', {
        'kind': 'note',
        'exam': exam,
        'subject': t.chapter.subject.id,
        'subjectName': t.chapter.subject.name(lang),
        'topic': t.id,
        'topicName': t.name(lang),
      });

  /// PDF की कुंजी 'sipahi/history-1-1' (टॉपिक मिला तो वही टॉपिक-पन्ना), 'ncert/PHY-MEC-01', 'analysis/…'
  static DiaryTarget pdf(AppState st, String key, String title) {
    final i = key.indexOf('/');
    final exam = i < 0 ? '' : key.substring(0, i), rest = key.substring(i + 1);
    final t = st.repo.manifestIfLoaded(exam)?.topicById[rest];
    if (t != null) return topic(exam, t, st.lang);
    return exam == 'ncert' ? DiaryTarget('m:ncert-$rest', {'kind': 'note', 'topicName': title}) : DiaryTarget('p:$key', {'kind': 'pdf', 'topicName': title});
  }
}

/// Android का "किनारे से वापस" इशारा इस जगह न चले (MainActivity `gesture_exclude`); null = सामान्य
void excludeBackGesture(BuildContext context, Rect? r) {
  // हटाते समय (null) पन्ना बंद हो रहा होता है, तब context से कुछ न पूछें
  final k = r == null ? 1.0 : MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
  const MethodChannel('oprep/secure').invokeMethod<void>('gesture_exclude', {
    'r': r == null ? null : [for (final v in [r.left, r.top, r.right, r.bottom]) (v * k).round()],
  }).catchError((_) {});
}

/// रीडर/PDF/मॉक के ऊपर का हत्था और पैनल। [target] null = कुछ नहीं। [scratch]: मॉक में केवल ख़ाली रफ़ पन्ना (पुराने नोट नहीं खुलते)।
class DiaryEdge extends StatefulWidget {
  const DiaryEdge({super.key, required this.target, required this.child, this.scratch, this.calculator = true, this.at = .38, this.ownsBack = true});

  /// false: "वापस" बाहर वाला पन्ना सँभालता है (टेस्ट: खुला पैनल पहले बंद, फिर "छोड़ें?")
  final bool ownsBack;
  final DiaryTarget? target;
  final Widget child;
  final MemoryRoughStore? scratch;
  final bool calculator;

  /// हत्थे की ऊँचाई की जगह (−1 ऊपर … 1 नीचे)
  final double at;
  @override
  State<DiaryEdge> createState() => DiaryEdgeState();
}

class DiaryEdgeState extends State<DiaryEdge> {
  bool open = false;
  bool _tall = false;
  final _handle = GlobalKey();
  Rect? _sent;

  RoughStore get _store => widget.scratch ?? AppScope.read(context).diary;

  @override
  void didUpdateWidget(DiaryEdge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.target == null) open = false;
  }

  @override
  void dispose() {
    if (_sent != null) const MethodChannel('oprep/secure').invokeMethod<void>('gesture_exclude', {'r': null}).catchError((_) {});
    super.dispose();
  }

  void _exclude() {
    if (!mounted) return;
    final b = _handle.currentContext?.findRenderObject();
    final cur = ModalRoute.of(context)?.isCurrent ?? true;
    Rect? r;
    if (cur && widget.target != null && b is RenderBox && b.hasSize) r = b.localToGlobal(Offset.zero) & b.size;
    if (r == _sent) return;
    _sent = r;
    excludeBackGesture(context, r);
  }

  void setOpen(bool v) => setState(() {
        open = v;
        if (!v) {
          _tall = false;
          FocusManager.instance.primaryFocus?.unfocus();
        }
      });

  Widget _head(BuildContext context, DiaryTarget t) {
    final st = AppScope.of(context);
    final s = st.s;
    final name = widget.scratch != null ? s.t('dy_scratch') : [t.meta['subjectName'], t.meta['topicName']].whereType<String>().where((x) => x.isNotEmpty).join(' · ');
    Widget btn(String key, IconData i, String label, VoidCallback f) => Tooltip(
          message: label,
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: InkWell(key: ValueKey(key), onTap: f, child: SizedBox(width: 40, height: 32, child: Icon(i, size: 20, color: C.gold))),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 2, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [Row(children: [
        Expanded(child: Text(name, key: const ValueKey('dy_head'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w700, c: C.muted, h: 1.15))),
        btn('dy_tall', _tall ? Icons.close_fullscreen_rounded : Icons.open_in_full_rounded, s.t(_tall ? 'dy_short' : 'dy_tall'), () => setState(() => _tall = !_tall)),
        if (widget.scratch == null)
          btn('dy_open', Icons.menu_book_rounded, s.t('dy_t'), () {
            setOpen(false);
            openDiary(context);
          }),
      ]),
        if (widget.scratch == null) DiaryWarn(id: t.id),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.target;
    if (t == null) return widget.child;
    final st = AppScope.of(context);
    final mq = MediaQuery.of(context);
    final kb = mq.viewInsets.bottom;
    final a = ArcadeStrings(st.lang);
    WidgetsBinding.instance.addPostFrameCallback((_) => _exclude());
    final room = mq.size.height - mq.padding.top - kb - (kb > 0 ? 0 : mq.padding.bottom);
    final h = _tall ? room - 8 : (room * (kb > 0 ? .8 : .55)).clamp(220.0, room - 8);
    return PopScope(
      canPop: !open || !widget.ownsBack,
      onPopInvokedWithResult: (did, _) {
        if (!did && open && widget.ownsBack) setOpen(false);
      },
      child: Stack(children: [
        widget.child,
        if (!open)
          Positioned.fill(
            child: SafeArea(
              child: Align(
                alignment: Alignment(1, widget.at),
                child: ListenableBuilder(
                  listenable: st.diary,
                  builder: (_, _) => KeyedSubtree(
                    key: _handle,
                    child: Material(
                      type: MaterialType.transparency,
                      child: RoughHandle(slim: true, label: a.t('rgh.handle'), saved: _store.read(t.id) != null, onOpen: () => setOpen(true)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (open)
          Positioned(
            left: 8,
            right: 0,
            bottom: kb > 0 ? kb : mq.padding.bottom,
            height: h,
            child: RoughPanel(
              id: t.id,
              store: _store,
              meta: t.meta,
              lang: st.lang,
              calculator: widget.calculator,
              maxText: widget.scratch == null ? diaryMaxText : 2000,
              hint: st.s.t(widget.scratch == null ? 'dy_hint' : 'dy_hint_scratch'),
              head: _head(context, t),
              onClose: () => setOpen(false),
            ),
          ),
      ]),
    );
  }
}
