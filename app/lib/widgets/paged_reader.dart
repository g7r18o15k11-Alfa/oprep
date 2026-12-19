import 'package:material_ui/material_ui.dart';

import 'gfx/fx.dart' show GfxScope;
import 'gfx/game.dart';

/// किताब जैसा पाठक (निदेशक, 19 दिसं): नोट्स ऊपर-नीचे खिसकने वाली लंबी सूची नहीं, पन्ने।
/// आगे-पीछे: नीचे के बटन, बाएँ-दाएँ स्वाइप, या पन्ने के बाएँ/दाएँ हिस्से पर टैप।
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
    this.initialFraction = 0,
    this.onPage,
    required this.prevLabel,
    required this.nextLabel,
    this.padding = const EdgeInsets.fromLTRB(18, 10, 18, 8),
  });

  final List<Widget> items;

  /// बदलते ही फिर से नाप (नाप, फ़ॉन्ट, स्रोत…)
  final Object layoutKey;

  /// इन क्रम-संख्या वाले हिस्सों (शीर्षक) को पन्ने के आख़िर में अकेला न छोड़ें
  final Set<int> keepWithNext;

  /// खुलते समय कहाँ (0..1)
  final double initialFraction;

  /// पन्ना बदला: (अभी का पन्ना 0-से, कुल पन्ने)
  final void Function(int page, int pages)? onPage;
  final String prevLabel, nextLabel;
  final EdgeInsets padding;

  /// नाप के समय (छिपी परत में) true — भारी/आवाज़ वाले बटन तब खाली जगह भर दें
  static bool measuring(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Measuring>() != null;

  /// नीचे की बटन-पट्टी की ऊँचाई
  static const navHeight = 52.0;

  @override
  State<PagedReader> createState() => PagedReaderState();
}

class PagedReaderState extends State<PagedReader> {
  List<List<int>>? _pages;
  Object? _keyFor;
  Size? _sizeFor;
  List<GlobalKey> _keys = const [];
  PageController? _pc;
  int _page = 0;
  double _frac = 0;
  bool _scheduled = false;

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
  }

  void _invalidate() {
    if (_pages != null && _pages!.length > 1) _frac = _page / (_pages!.length - 1);
    _pages = null;
  }

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  /// पन्ने पर जाएँ (एनिमेशन के साथ, हल्के मोड में सीधे)
  void goTo(int p, {bool animate = true}) {
    final n = pages;
    if (n == 0) return;
    final to = p.clamp(0, n - 1);
    final pc = _pc;
    if (pc == null || !pc.hasClients) return;
    if (animate && !GfxScope.still(context)) {
      pc.animateToPage(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    } else {
      pc.jumpToPage(to);
    }
  }

  void next() => goTo(_page + 1);
  void prev() => goTo(_page - 1);

  void _measure(double pageH) {
    _scheduled = false;
    if (!mounted) return;
    final hs = <double>[];
    for (final k in _keys) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) {
        // अभी नाप नहीं बना — अगले फ़्रेम में फिर
        _schedule(pageH);
        return;
      }
      hs.add(box.size.height);
    }
    final pages = <List<int>>[];
    var cur = <int>[];
    var h = 0.0;
    for (var i = 0; i < hs.length; i++) {
      if (cur.isNotEmpty && h + hs[i] > pageH) {
        // अकेला शीर्षक आख़िर में न छूटे
        final moved = <int>[];
        while (cur.length > 1 && widget.keepWithNext.contains(cur.last)) {
          moved.insert(0, cur.removeLast());
        }
        pages.add(cur);
        cur = moved;
        h = moved.fold(0.0, (a, j) => a + hs[j]);
      }
      cur.add(i);
      h += hs[i];
    }
    if (cur.isNotEmpty) pages.add(cur);
    if (pages.isEmpty) pages.add(const []);
    final start = pages.length <= 1 ? 0 : (_frac * (pages.length - 1)).round();
    _pc?.dispose();
    _pc = PageController(initialPage: start);
    setState(() {
      _pages = pages;
      _page = start;
    });
    widget.onPage?.call(start, pages.length);
  }

  void _schedule(double pageH) {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure(pageH));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final pad = widget.padding;
      final w = c.maxWidth - pad.horizontal;
      // 6 px की ढील: नाप का छोटा-मोटा फ़र्क़ अगले पन्ने पर न धकेले, न काटे
      final pageH = c.maxHeight - PagedReader.navHeight - pad.vertical - 6;
      final size = Size(c.maxWidth, c.maxHeight);
      if (_keyFor != widget.layoutKey || _sizeFor != size) {
        if (_pages != null) _invalidate();
        _keyFor = widget.layoutKey;
        _sizeFor = size;
      }
      if (_pages == null) {
        if (_keys.length != widget.items.length) _keys = List.generate(widget.items.length, (_) => GlobalKey());
        _schedule(pageH);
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
                ]),
              ),
            ),
          ),
        ]);
      }
      final pages = _pages!;
      return Column(children: [
        Expanded(
          child: GestureDetector(
            key: const ValueKey('reader_pages'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final x = d.localPosition.dx / c.maxWidth;
              if (x < .28) prev();
              if (x > .72) next();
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
                final ids = pages[p];
                final kids = [for (final i in ids) widget.items[i]];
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
        _PageNav(
          page: _page,
          pages: pages.length,
          prevLabel: widget.prevLabel,
          nextLabel: widget.nextLabel,
          onPrev: _page > 0 ? prev : null,
          onNext: _page < pages.length - 1 ? next : null,
        ),
      ]);
    });
  }
}

class _Measuring extends InheritedWidget {
  const _Measuring({required super.child});
  @override
  bool updateShouldNotify(_Measuring old) => false;
}

/// नीचे: [◀ पिछला]  3 / 12  [अगला ▶]
class _PageNav extends StatelessWidget {
  const _PageNav({required this.page, required this.pages, required this.prevLabel, required this.nextLabel, this.onPrev, this.onNext});
  final int page, pages;
  final String prevLabel, nextLabel;
  final VoidCallback? onPrev, onNext;
  @override
  Widget build(BuildContext context) {
    Widget btn(String key, String label, IconData icon, VoidCallback? f, {required bool lead}) {
      final on = f != null;
      final fg = on ? G.gold1 : Colors.white24;
      final txt = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: fg, height: 1.1));
      return Expanded(
        child: Semantics(
          button: true,
          enabled: on,
          label: label,
          child: InkWell(
            key: ValueKey(key),
            onTap: f,
            child: Container(
              height: 44,
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 8, side: BorderSide(color: on ? G.gold3 : Colors.white12, width: 1.2)),
                color: const Color(0xFF151A30),
              ),
              alignment: Alignment.center,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (lead) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 4)],
                Flexible(child: txt),
                if (!lead) ...[const SizedBox(width: 4), Icon(icon, size: 18, color: fg)],
              ]),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: PagedReader.navHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Row(children: [
          btn('reader_prev', prevLabel, Icons.chevron_left_rounded, onPrev, lead: true),
          SizedBox(
            width: 76,
            child: Text('${page + 1} / $pages',
                key: const ValueKey('reader_page_no'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white)),
          ),
          btn('reader_next', nextLabel, Icons.chevron_right_rounded, onNext, lead: false),
        ]),
      ),
    );
  }
}
