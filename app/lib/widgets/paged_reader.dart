import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo, G;

import 'gfx/fx.dart' show GfxScope;

/// पन्ने की सीमा पर टूट सकने वाला हिस्सा (लंबा अनुच्छेद), शब्दों की इकाई में।
/// पन्ने के आख़िर में बची जगह ख़ाली न छूटे: जितने शब्द आएँ उतने इस पन्ने पर, बाकी अगले पर।
abstract class ReaderSplittable {
  const ReaderSplittable();
  /// कुल इकाइयाँ (शब्द)
  int get units;

  /// [from, to) टुकड़े की ऊँचाई (अपनी नीचे की जगह सहित)। [head] = पन्ने का आख़िरी टुकड़ा (बीच में कटा)
  double measure(BuildContext context, int from, int to, double width, {required bool head});

  Widget build(int from, int to, double width, {required bool head});

  /// नीचे की अपनी जगह (अनुच्छेद के बाद का अंतर) — पन्ने के आख़िर में यह ज़रूरी नहीं
  double get trailingGap => 0;

  /// पूरा बचा हिस्सा, पर नीचे की जगह बिना (पन्ने का आख़िरी हिस्सा हो तब)
  Widget buildTight(int from, int to, double width) => build(from, to, width, head: false);
}

/// विजेट के टुकड़ों वाला टूटने लायक हिस्सा (जैसे तालिका: पंक्तियों में, ऊपर की शीर्ष-पंक्ति हर टुकड़े में)।
/// टुकड़ों की ऊँचाई पहले से छिपकर नापी जाती है: (0,k) = पहले k, (k,units) = बाकी — यानी एक बार टूटना।
class WidgetSplit extends ReaderSplittable {
  WidgetSplit(this.units, this.piece);
  @override
  final int units;
  final Widget Function(int from, int to) piece;
  final Map<(int, int), double> _h = {};

  Iterable<(int, int)> get wanted sync* {
    for (var k = 1; k < units; k++) {
      yield (0, k);
      yield (k, units);
    }
  }

  @override
  double measure(BuildContext context, int from, int to, double width, {required bool head}) => _h[(from, to)] ?? double.infinity;

  @override
  Widget build(int from, int to, double width, {required bool head}) => piece(from, to);
}

/// किताब जैसा पाठक (निदेशक, 19 दिसं): नोट्स ऊपर-नीचे खिसकने वाली लंबी सूची नहीं, पन्ने।
/// आगे-पीछे: बाएँ-दाएँ स्वाइप, या पन्ने के बाएँ (<28%)/दाएँ (>72%) हिस्से पर टैप। दौर 2 (निदेशक): नीचे के
/// "पिछला/अगला" बटन हटे — वह जगह पाठ को; नीचे बस एक पतली रेखा "3 / 12 · ~9 मिनट" ([footer], फुल स्क्रीन में वह भी नहीं)।
///
/// कैसे: हर हिस्सा (शीर्षक, अनुच्छेद, बक्सा, तालिका) पहले छिपकर नापा जाता है, फिर पूरे-पूरे
/// हिस्से पन्नों में भरे जाते हैं; कोई पंक्ति दो पन्नों में नहीं कटती। शीर्षक पन्ने के आख़िर में
/// अकेला नहीं छूटता (अगले पन्ने पर अपने अनुच्छेद के साथ जाता है)। जो एक हिस्सा अकेले ही
/// पन्ने से लंबा हो (बड़ी तालिका), उसका अपना पन्ना बनता है और वह उसी पन्ने में खिसकता है।
/// अक्षर का नाप/फ़ॉन्ट/स्क्रीन बदलने पर ([layoutKey]) फिर से नाप होता है और पढ़ने की जगह बनी रहती है।
class PagedReader extends StatefulWidget {
  const PagedReader({
    super.key,
    required this.items,
    required this.layoutKey,
    this.keepWithNext = const {},
    this.splittable = const {},
    this.keepWithPrevious = const {},
    this.initialFraction = 0,
    this.onPage,
    this.centerSub = '',
    this.footer = true,
    this.padding = const EdgeInsets.fromLTRB(18, 6, 18, 8),
    this.onCenterTap,
    this.vertical = false,
  });

  /// F1 (निदेशक, फ़ोन-जाँच 3): खड़ा scroll (↕) — पन्ने नहीं, एक लंबी सूची; false = किताब जैसे आड़े पन्ने (↔, Kindle)।
  /// पढ़ने की जगह (भिन्न) दोनों में एक — बदलने पर वहीं रहे; पन्ना-संख्या (onPage/नीचे की रेखा) खड़े में अंदाज़े से।
  final bool vertical;

  /// पन्ने के बीच (28%–72%) टैप — फुल स्क्रीन में नियंत्रण-पट्टी दिखाने/छिपाने को (Play Books/Kindle जैसा); null = कुछ नहीं
  final VoidCallback? onCenterTap;

  final List<Widget> items;

  /// बदलते ही फिर से नाप (नाप, फ़ॉन्ट, स्रोत…)
  final Object layoutKey;

  /// इन क्रम-संख्या वाले हिस्सों (शीर्षक) को पन्ने के आख़िर में अकेला न छोड़ें
  final Set<int> keepWithNext;

  /// पन्ने की सीमा पर टूट सकने वाले हिस्से (क्रम-संख्या → कैसे टूटे)
  final Map<int, ReaderSplittable> splittable;

  /// इन हिस्सों (जैसे आख़िरी इनाम-डिब्बा) से आख़िरी पन्ना अकेला न बने: पिछले पन्ने का आख़िरी पूरा हिस्सा साथ आए
  final Set<int> keepWithPrevious;

  /// खुलते समय कहाँ (0..1)
  final double initialFraction;

  /// पन्ना बदला: (अभी का पन्ना 0-से, कुल पन्ने)
  final void Function(int page, int pages)? onPage;

  /// पन्ना-संख्या के साथ छोटा हिस्सा (जैसे "~9 मिनट"); ख़ाली = नहीं
  final String centerSub;

  /// नीचे की पतली पन्ना-रेखा (फुल स्क्रीन में false — सिर्फ़ पाठ)
  final bool footer;
  final EdgeInsets padding;

  /// नाप के समय (छिपी परत में) true — भारी/आवाज़ वाले बटन तब खाली जगह भर दें
  static bool measuring(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Measuring>() != null;

  /// नीचे की पतली पन्ना-रेखा की ऊँचाई (पहले बटनों वाली पट्टी 52 थी)
  static const navHeight = 32.0; // हिं/EN बटन (30) इसी पंक्ति में, पाठ के ऊपर नहीं

  @override
  State<PagedReader> createState() => PagedReaderState();
}

class PagedReaderState extends State<PagedReader> {
  List<List<(int, Widget?)>>? _pages;
  Object? _keyFor;
  Size? _sizeFor;
  List<GlobalKey> _keys = const [];
  List<(WidgetSplit, (int, int), GlobalKey)> _extra = const [];
  PageController? _pc;
  int _page = 0;
  double _frac = 0;
  bool _scheduled = false;

  ScrollController? _sc;

  int get page => _page;
  int get pages => _pages?.length ?? 0;
  bool get ready => _pages != null;

  @override
  void initState() {
    super.initState();
    _frac = widget.initialFraction.clamp(0.0, 1.0);
  }

  @override
  void didUpdateWidget(PagedReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layoutKey != widget.layoutKey || oldWidget.items.length != widget.items.length) _invalidate();
    if (oldWidget.vertical != widget.vertical && _pages != null) {
      final n = _pages!.length;
      if (widget.vertical) {
        if (n > 1) _frac = _page / (n - 1);
        _sc?.dispose();
        _sc = null;
      } else {
        _page = n <= 1 ? 0 : (_frac * (n - 1)).round();
        _pc?.dispose();
        _pc = PageController(initialPage: _page);
      }
    }
  }

  /// खड़े scroll की नई ScrollController — पहली बार लेआउट के बाद [_frac] पर
  ScrollController _vertical() {
    final sc = _sc;
    if (sc != null) return sc;
    final c = ScrollController();
    c.addListener(() {
      if (!c.hasClients) return;
      final max = c.position.maxScrollExtent;
      _frac = max <= 0 ? 0 : (c.offset / max).clamp(0.0, 1.0);
      final n = pages;
      final p = n <= 1 ? 0 : (_frac * (n - 1)).round();
      if (p != _page) {
        setState(() => _page = p);
        widget.onPage?.call(p, n);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !c.hasClients) return;
      c.jumpTo(c.position.maxScrollExtent * _frac);
    });
    return _sc = c;
  }

  void _invalidate() {
    if (_pages != null && _pages!.length > 1) _frac = _page / (_pages!.length - 1);
    _pages = null;
  }

  @override
  void dispose() {
    _pc?.dispose();
    _sc?.dispose();
    super.dispose();
  }

  /// पन्ने पर जाएँ (एनिमेशन के साथ, हल्के मोड में सीधे)
  void goTo(int p, {bool animate = true}) {
    final n = pages;
    if (n == 0) return;
    final to = p.clamp(0, n - 1);
    if (widget.vertical) {
      // खड़े scroll में: उसी भिन्न पर (पन्ना ≈ लंबाई का हिस्सा)
      final sc = _sc;
      if (sc == null || !sc.hasClients) return;
      final y = n <= 1 ? 0.0 : sc.position.maxScrollExtent * to / (n - 1);
      if (animate && !GfxScope.calm(context)) {
        sc.animateTo(y, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
      } else {
        sc.jumpTo(y);
      }
      return;
    }
    final pc = _pc;
    if (pc == null || !pc.hasClients) return;
    if (animate && !GfxScope.calm(context)) {
      pc.animateToPage(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    } else {
      pc.jumpToPage(to);
    }
  }

  void next() => goTo(_page + 1);
  void prev() => goTo(_page - 1);

  void _measure(double pageH, double width) {
    _scheduled = false;
    if (!mounted) return;
    final hs = <double>[];
    for (final k in _keys) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) {
        // अभी नाप नहीं बना — अगले फ़्रेम में फिर
        _schedule(pageH, width);
        return;
      }
      hs.add(box.size.height);
    }
    for (final (sp, r, k) in _extra) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) {
        _schedule(pageH, width);
        return;
      }
      sp._h[r] = box.size.height;
    }
    final pages = <List<(int, Widget?)>>[];
    var cur = <(int, Widget?)>[];
    var h = 0.0;
    double hOf((int, Widget?) e, [double? known]) => known ?? hs[e.$1];
    final heights = <double>[];
    // पन्ना बंद: अकेला शीर्षक आख़िर में न छूटे (अगले पन्ने पर अपने अनुच्छेद के साथ)
    void flush({bool keep = true}) {
      final moved = <(int, Widget?)>[];
      final movedH = <double>[];
      while (keep && cur.length > 1 && cur.last.$2 == null && widget.keepWithNext.contains(cur.last.$1)) {
        moved.insert(0, cur.removeLast());
        movedH.insert(0, heights.removeLast());
      }
      pages.add(cur);
      cur = moved;
      heights
        ..clear()
        ..addAll(movedH);
      h = movedH.fold(0.0, (a, b) => a + b);
    }

    void put((int, Widget?) e, double eh) {
      cur.add(e);
      heights.add(eh);
      h += eh;
    }

    for (var i = 0; i < hs.length; i++) {
      final sp = widget.splittable[i];
      if (h + hs[i] > pageH && sp != null && sp.units > 1 && (cur.isEmpty || pageH - h >= 50)) {
        // लंबा अनुच्छेद: बची जगह में जितने शब्द आएँ, बाकी अगले पन्ने पर (ज़रूरत हो तो कई पन्नों तक)
        var from = 0;
        while (true) {
          final restH = from == 0 ? hs[i] : sp.measure(context, from, sp.units, width, head: false);
          if (h + restH <= pageH || (cur.isEmpty && from > 0 && restH <= pageH)) {
            put((i, from == 0 ? null : sp.build(from, sp.units, width, head: false)), restH);
            break;
          }
          final avail = pageH - h;
          if (restH - sp.trailingGap <= avail) {
            // बाकी पूरा समा जाता है अगर नीचे का अंतर छोड़ें — पन्ने के आख़िर में वैसे भी नहीं चाहिए
            put((i, sp.buildTight(from, sp.units, width)), restH - sp.trailingGap);
            flush(keep: false);
            break;
          }
          var lo = from, hi = sp.units - 1; // सबसे बड़ा to जिसका टुकड़ा समा जाए
          while (lo < hi) {
            final mid = (lo + hi + 1) >> 1;
            if (sp.measure(context, from, mid, width, head: true) <= avail) {
              lo = mid;
            } else {
              hi = mid - 1;
            }
          }
          // पन्ने के आख़िर में अकेली एक पंक्ति नहीं (किताब का नियम): कम से कम दो पंक्तियाँ, नहीं तो पूरा अगले पन्ने पर
          if (lo > from && sp is! WidgetSplit && cur.isNotEmpty) {
            final one = sp.measure(context, from, from + 1, width, head: true);
            if (sp.measure(context, from, lo, width, head: true) < one * 1.8) lo = from;
          }
          if (lo <= from) {
            if (cur.isEmpty) {
              // ख़ाली पन्ने पर भी एक टुकड़ा न आए (असंभव-सा): बाकी पूरा यहीं, पन्ना अंदर खिसकेगा
              put((i, from == 0 ? null : sp.build(from, sp.units, width, head: false)), restH);
              break;
            }
            flush();
            continue;
          }
          put((i, sp.build(from, lo, width, head: true)), avail);
          flush(keep: false);
          from = lo;
        }
        continue;
      }
      if (cur.isNotEmpty && h + hs[i] > pageH) flush();
      put((i, null), hOf((i, null)));
    }
    if (cur.isNotEmpty) pages.add(cur);
    // आख़िरी पन्ने पर केवल "साथ रहने वाले" हिस्से (इनाम-डिब्बा) हों तो पिछले पन्ने का आख़िरी पूरा हिस्सा भी यहाँ
    if (pages.length > 1 && pages.last.every((e) => widget.keepWithPrevious.contains(e.$1))) {
      final prevP = pages[pages.length - 2];
      var lastH = pages.last.fold(0.0, (a, e) => a + hs[e.$1]);
      while (prevP.length > 1 && prevP.last.$2 == null && lastH + hs[prevP.last.$1] <= pageH) {
        final e = prevP.removeLast();
        pages.last.insert(0, e);
        lastH += hs[e.$1];
        if (!widget.keepWithNext.contains(e.$1)) break;
      }
      if (prevP.isEmpty) pages.removeAt(pages.length - 2);
    }
    if (pages.isEmpty) pages.add(const []);
    final start = pages.length <= 1 ? 0 : (_frac * (pages.length - 1)).round();
    _pc?.dispose();
    _pc = PageController(initialPage: start);
    _sc?.dispose();
    _sc = null;
    setState(() {
      _pages = pages;
      _page = start;
    });
    widget.onPage?.call(start, pages.length);
  }

  void _schedule(double pageH, double width) {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure(pageH, width));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final pad = widget.padding;
      final w = c.maxWidth - pad.horizontal;
      // 6 px की ढील: नाप का छोटा-मोटा फ़र्क़ अगले पन्ने पर न धकेले, न काटे
      final navH = widget.footer ? PagedReader.navHeight : 0.0;
      final pageH = c.maxHeight - navH - pad.vertical - 6;
      final size = Size(c.maxWidth, c.maxHeight);
      if (_keyFor != widget.layoutKey || _sizeFor != size) {
        if (_pages != null) _invalidate();
        _keyFor = widget.layoutKey;
        _sizeFor = size;
      }
      if (_pages == null) {
        if (_keys.length != widget.items.length) _keys = List.generate(widget.items.length, (_) => GlobalKey());
        _extra = [
          for (final sp in widget.splittable.values.whereType<WidgetSplit>())
            for (final r in sp.wanted) (sp, r, GlobalKey()),
        ];
        _schedule(pageH, w);
        // छिपी परत में नाप
        return Stack(children: [
          Offstage(
            child: _Measuring(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: w,
                maxWidth: w,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, it) in widget.items.indexed) KeyedSubtree(key: _keys[i], child: it),
                  for (final (sp, (a, b), k) in _extra) KeyedSubtree(key: k, child: sp.piece(a, b)),
                ]),
              ),
            ),
          ),
        ]);
      }
      final pages = _pages!;
      if (widget.vertical) {
        // ↕ खड़ा scroll: सारे हिस्से एक के नीचे एक (टूटे टुकड़े नहीं — मूल हिस्से); कहीं भी टैप = नियंत्रण-पट्टी
        return _withLine(pages.length, [
          Expanded(
            child: OpGesture(
              key: const ValueKey('reader_vertical'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onCenterTap,
              child: Scrollbar(
                controller: _vertical(),
                child: SingleChildScrollView(
                  key: const ValueKey('reader_scroll'),
                  controller: _vertical(),
                  padding: pad,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: widget.items),
                ),
              ),
            ),
          ),
          if (widget.footer) _PageLine(page: _page, pages: pages.length, sub: widget.centerSub),
        ]);
      }
      return _withLine(pages.length, [
        Expanded(
          child: GestureDetector(
            key: const ValueKey('reader_pages'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final x = d.localPosition.dx / c.maxWidth;
              if (x < .28) {
                prev();
              } else if (x > .72) {
                next();
              } else {
                widget.onCenterTap?.call();
              }
            },
            child: PageView.builder(
              controller: _pc,
              itemCount: pages.length,
              onPageChanged: (p) {
                setState(() => _page = p);
                if (pages.length > 1) _frac = p / (pages.length - 1);
                widget.onPage?.call(p, pages.length);
              },
              itemBuilder: (context, p) {
                final kids = [for (final (i, w) in pages[p]) w ?? widget.items[i]];
                // नाप और असली पन्ने में कुछ px का फ़र्क़ (बटन की चौड़ाई, देर से आया चित्र) कभी कटे नहीं:
                // पन्ना ज़रूरत पड़ने पर ही अंदर खिसकता है; अकेला लंबा हिस्सा (बड़ी तालिका) भी ऐसे ही।
                final Widget body = SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: kids),
                );
                return Padding(key: ValueKey('reader_page_$p'), padding: pad, child: body);
              },
            ),
          ),
        ),
        if (widget.footer) _PageLine(page: _page, pages: pages.length, sub: widget.centerSub),
      ]);
    });
  }

  /// फुल-स्क्रीन (नीचे की पट्टी नहीं): सफ़ेद थीम में पढ़े हिस्से की हरी रेखा सबसे नीचे, पाठ के नाप को छुए बिना
  Widget _withLine(int pages, List<Widget> kids) {
    final col = Column(children: kids);
    if (!Plain.on || widget.footer || pages < 1) return col;
    return Stack(children: [
      Positioned.fill(child: col),
      Positioned(left: 0, right: 0, bottom: 0, child: _ReadLine((_page + 1) / pages)),
    ]);
  }
}

class _Measuring extends InheritedWidget {
  const _Measuring({required super.child});
  @override
  bool updateShouldNotify(_Measuring old) => false;
}

/// नीचे की पतली रेखा: "3 / 12 · ~9 मिनट" (बटन नहीं — आगे-पीछे स्वाइप/टैप से)
class _PageLine extends StatelessWidget {
  const _PageLine({required this.page, required this.pages, this.sub = ''});
  final int page, pages;
  final String sub;
  @override
  Widget build(BuildContext context) {
    final row = Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text('${page + 1} / $pages',
            key: const ValueKey('reader_page_no'),
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 13, color: G.hi70, height: 1)),
        if (sub.isNotEmpty) ...[
          const Text('  ·  ', style: TextStyle(fontSize: 12, color: G.hi70, height: 1)),
          Flexible(
            child: Text(sub,
                key: const ValueKey('reader_page_sub'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: Duo(0xFFCFE9D8, 0xFF306944, 0xFF157A3C), height: 1.1)),
          ),
        ],
      ]);
    return SizedBox(
      key: const ValueKey('reader_page_line'),
      height: PagedReader.navHeight,
      // सफ़ेद थीम: जितना पढ़ लिया उतनी हरी रेखा
      child: !Plain.on || pages < 1
          ? row
          : Stack(fit: StackFit.expand, children: [
              row,
              Align(alignment: Alignment.topLeft, child: _ReadLine((page + 1) / pages)),
            ]),
    );
  }
}

/// कितना पढ़ लिया: 2px की हरी रेखा (केवल सफ़ेद थीम)
class _ReadLine extends StatelessWidget {
  const _ReadLine(this.done);
  final double done;
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          height: 2,
          color: Plain.line,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: done.clamp(0, 1), child: const ColoredBox(color: Plain.green, child: SizedBox.expand())),
        ),
      );
}
