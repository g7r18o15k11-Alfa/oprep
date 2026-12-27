import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'paged_reader.dart' show ReaderSplittable;

/// नोट्स का सरल Markdown (शीर्षक, बिंदु, तालिका, उद्धरण, **बोल्ड**) — बिना बाहरी package।
sealed class MdBlock {}

class MdHeading extends MdBlock {
  MdHeading(this.level, this.text);
  final int level;
  final String text;
}

class MdPara extends MdBlock {
  MdPara(this.text);
  final String text;
}

class MdBullet extends MdBlock {
  MdBullet(this.text, this.indent, [this.marker]);
  final String text;
  final int indent;
  final String? marker; // "1." जैसे
}

class MdQuote extends MdBlock {
  MdQuote(this.text);
  final String text;
}

class MdTable extends MdBlock {
  MdTable(this.rows);
  final List<List<String>> rows; // पहली पंक्ति = शीर्षक
}

class MdRule extends MdBlock {}

List<MdBlock> parseMarkdown(String md) {
  final out = <MdBlock>[];
  final lines = md.replaceAll('\r', '').split('\n');
  final para = <String>[];
  void flush() {
    if (para.isNotEmpty) {
      out.add(MdPara(para.join(' ')));
      para.clear();
    }
  }

  for (var i = 0; i < lines.length; i++) {
    final raw = lines[i];
    final line = raw.trimRight();
    final t = line.trimLeft();
    if (t.isEmpty) {
      flush();
      continue;
    }
    final hm = RegExp(r'^(#{1,4})\s+(.*)$').firstMatch(t);
    if (hm != null) {
      flush();
      out.add(MdHeading(hm.group(1)!.length, hm.group(2)!));
      continue;
    }
    if (RegExp(r'^(-{3,}|\*{3,})$').hasMatch(t)) {
      flush();
      out.add(MdRule());
      continue;
    }
    if (t.startsWith('|')) {
      flush();
      final rows = <List<String>>[];
      while (i < lines.length && lines[i].trimLeft().startsWith('|')) {
        final r = lines[i].trim();
        if (!RegExp(r'^\|[\s:\-|]+\|?$').hasMatch(r)) {
          var cells = r.split('|');
          if (cells.isNotEmpty && cells.first.trim().isEmpty) cells = cells.sublist(1);
          if (cells.isNotEmpty && cells.last.trim().isEmpty) cells = cells.sublist(0, cells.length - 1);
          rows.add(cells.map((c) => c.trim()).toList());
        }
        i++;
      }
      i--;
      if (rows.isNotEmpty) out.add(MdTable(rows));
      continue;
    }
    if (t.startsWith('>')) {
      flush();
      // लगातार '>' पंक्तियाँ = एक बक्सा (शीर्षक + बिंदु); एक पंक्ति = पुराना उद्धरण
      final q = <String>[];
      while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
        q.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
        i++;
      }
      i--;
      out.add(MdQuote(q.join('\n')));
      continue;
    }
    final bm = RegExp(r'^([-*•])\s+(.*)$').firstMatch(t);
    final nm = RegExp(r'^(\d+[.)])\s+(.*)$').firstMatch(t);
    if (bm != null || nm != null) {
      flush();
      final indent = ((line.length - t.length) / 2).floor().clamp(0, 3);
      out.add(bm != null ? MdBullet(bm.group(2)!, indent) : MdBullet(nm!.group(2)!, indent, nm.group(1)));
      continue;
    }
    para.add(t);
  }
  flush();
  return out;
}

/// **बोल्ड** और *तिरछा* → TextSpan
List<InlineSpan> inlineSpans(String text, TextStyle base) {
  final spans = <InlineSpan>[];
  final re = RegExp(r'\*\*(.+?)\*\*|\*(?!\s)(.+?)\*');
  var last = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
    if (m.group(1) != null) {
      spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w800, color: Duo(0xFF9CC3FF, 0xFF3A425E, 0xFF56657A))));
    } else {
      spans.add(TextSpan(text: m.group(2), style: const TextStyle(fontStyle: FontStyle.italic, color: C.muted)));
    }
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return spans;
}

class MdBlockView extends StatelessWidget {
  const MdBlockView(this.block, {super.key, this.pictureNote, this.tableHint});
  final MdBlock block;

  /// पुराना: चित्र वाले उद्धरण की जगह लाइन। v0.3.1: null = चित्र-उद्धरण छिपा (छात्र को "PDF में देखें" नहीं)
  final String? pictureNote;

  /// 3+ स्तंभ वाली तालिका के ऊपर "← खिसकाएँ →"
  final String? tableHint;

  Widget _rich(String text, TextStyle style, {TextAlign align = TextAlign.start}) =>
      Text.rich(TextSpan(style: style, children: inlineSpans(text, style)), textAlign: align);

  /// v0.3.8 (निदेशक): नोट्स के अनुच्छेद और बिंदु दोनों ओर बराबर (justify)
  static const bodyAlign = TextAlign.justify;

  @override
  Widget build(BuildContext context) {
    final b = block;
    switch (b) {
      case MdHeading():
        final style = switch (b.level) {
          1 => const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.text, height: 1.25),
          2 => TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Plain.title(C.gold), height: 1.3),
          _ => const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: C.text, height: 1.3),
        };
        final h = _rich(b.text, style);
        return Padding(
          padding: EdgeInsets.only(top: b.level <= 2 ? 18 : 12, bottom: 6),
          child: b.level == 2
              ? IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(width: 3, margin: const EdgeInsets.only(right: 8, top: 3, bottom: 3), color: Plain.title(C.gold)),
                    Expanded(child: h),
                  ]),
                )
              : h,
        );
      case MdPara():
        return Padding(padding: const EdgeInsets.only(bottom: 10), child: _rich(b.text, bodyRead, align: bodyAlign));
      case MdBullet():
        return Padding(
          padding: EdgeInsets.only(left: 4.0 + b.indent * 18, bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: b.marker == null ? 18 : 26,
              child: b.marker == null
                  ? const Padding(padding: EdgeInsets.only(top: 9), child: Icon(Icons.circle, size: 6, color: C.notes))
                  : Text(b.marker!, style: bodyRead.copyWith(color: C.notes, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: _rich(b.text, bodyRead, align: bodyAlign)),
          ]),
        );
      case MdQuote():
        // चित्र-पंक्ति केवल "[चित्र…" / "[Figure…" से शुरू होने पर (शैलचित्र, पशु-चित्र जैसे सामान्य शब्द नहीं छिपते)
        final lower = b.text.trimLeft().toLowerCase();
        final isPic = lower.startsWith('[चित्र') || lower.startsWith('[figure');
        if (isPic && pictureNote == null) return const SizedBox.shrink();
        final qLines = b.text.split('\n');
        if (!isPic && qLines.length > 1) return _box(qLines);
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: C.tint(C.notes, .12),
            borderRadius: opRadius(12),
            border: const Border(left: BorderSide(color: C.notes, width: 3)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (isPic) const Padding(padding: EdgeInsets.only(right: 8, top: 2), child: Icon(Icons.image_not_supported_outlined, size: 18, color: C.muted)),
            Expanded(child: _rich(isPic && pictureNote != null ? pictureNote! : b.text, const TextStyle(fontSize: 15.5, color: C.text, height: 1.5))),
          ]),
        );
      case MdTable():
        // दौर 2 (निदेशक, 19 दिसं रात): तालिका ज़बरदस्ती सिकोड़कर पन्ने की चौड़ाई में नहीं — हर खाना अपने स्वाभाविक नाप
        // (बहुत लंबा पाठ हो तो खाना ~220 पर मुड़ता है), और पन्ने से चौड़ी हो तो आड़ी खिसकती है। पुराना "2–3 खाने = चौड़ाई में
        // मोड़ो, 4+ = खिसकाओ" नियम रद्द। पन्ने से छोटी तालिका पूरी चौड़ाई में फैलती है।
        // संकेत ऊँचाई नहीं बदलता (पन्नों का नाप पक्का रहे): दाएँ किनारे पर धुँधली परत + "← खिसकाएँ" चिह्न, तभी जब और है।
        return Padding(padding: const EdgeInsets.only(bottom: 12), child: WideTable(rows: b.rows, hint: tableHint));
      case MdRule():
        return const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider());
    }
  }

  /// शीर्षक + बिंदु वाला रंगीन बक्सा: याद रखें = सुनहरा, ट्रिक = नींबू-हरा, भ्रम = लाल, हल किए उदाहरण = नीला
  Widget _box(List<String> lines) {
    final title = lines.first;
    final col = title.contains('याद')
        ? C.gold
        : title.contains('ट्रिक')
            ? C.lime
            : title.contains('भ्रम')
                ? C.red
                : title.contains('हल')
                    ? C.blue
                    : C.notes;
    const body = TextStyle(fontSize: 15.5, color: C.text, height: 1.5);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: C.tint(col, .12),
        borderRadius: opRadius(12),
        border: Border(left: BorderSide(color: col, width: 3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _rich(title, body.copyWith(fontWeight: FontWeight.w800)),
        for (final l in lines.skip(1))
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: RegExp(r'^[-*•]\s').hasMatch(l)
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 9, right: 8), child: Icon(Icons.circle, size: 6, color: col)),
                    Expanded(child: _rich(l.substring(2), body)),
                  ])
                : _rich(l, body),
          ),
      ]),
    );
  }

}

/// नोट्स की तालिका: स्वाभाविक नाप + आड़ा खिसकना ([MdBlockView] से)। पहली पंक्ति = शीर्ष।
class WideTable extends StatefulWidget {
  const WideTable({super.key, required this.rows, this.hint});
  final List<List<String>> rows;

  /// "← खिसकाकर देखें" — तालिका पन्ने से चौड़ी हो तभी दिखता है
  final String? hint;

  /// एक खाने की अधिकतम चौड़ाई (इससे लंबा पाठ खाने के अंदर मुड़ता है)
  static const cellMax = 220.0;

  @override
  State<WideTable> createState() => _WideTableState();
}

class _WideTableState extends State<WideTable> {
  final _sc = ScrollController();
  bool _left = false, _right = false;

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics m) {
    final l = m.pixels > 1, r = m.pixels < m.maxScrollExtent - 1;
    if (l != _left || r != _right) {
      // नाप के बीच setState नहीं — अगले फ़्रेम में
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _left = l;
            _right = r;
          });
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final cols = rows.fold(0, (a, r) => r.length > a ? r.length : a);
    return LayoutBuilder(builder: (context, c) {
      final table = Table(
        defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
        border: TableBorder.all(color: C.line, borderRadius: opRadius(10)),
        children: [
          for (var r = 0; r < rows.length; r++)
            TableRow(
              decoration: BoxDecoration(color: r == 0 ? C.tint(C.notes, .2) : (r.isEven ? C.card : C.card2)),
              children: [
                for (var k = 0; k < cols; k++)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: WideTable.cellMax),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                      child: Text.rich(
                        TextSpan(
                          children: inlineSpans(
                              k < rows[r].length ? rows[r][k] : '',
                              TextStyle(fontSize: 14.5, height: 1.35, color: r == 0 ? const Duo(0xFF9CC3FF, 0xFF3A425E, 0xFF56657A) : C.text, fontWeight: r == 0 ? FontWeight.w800 : FontWeight.w500)),
                          style: TextStyle(fontSize: 14.5, height: 1.35, color: r == 0 ? const Duo(0xFF9CC3FF, 0xFF3A425E, 0xFF56657A) : C.text, fontWeight: r == 0 ? FontWeight.w800 : FontWeight.w500),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
      final scroller = NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _onMetrics(n.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => n.metrics.axis == Axis.horizontal ? _onMetrics(n.metrics) : false,
          child: SingleChildScrollView(
            key: const ValueKey('md_table_scroll'),
            controller: _sc,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(constraints: BoxConstraints(minWidth: c.maxWidth), child: table),
          ),
        ),
      );
      if (!_left && !_right) return scroller;
      Widget fade(bool right) => IgnorePointer(
            child: Container(
              width: 28,
              decoration: BoxDecoration(
                gradient: OpLinear(
                  begin: right ? Alignment.centerRight : Alignment.centerLeft,
                  end: right ? Alignment.centerLeft : Alignment.centerRight,
                  colors: [Duo.light ? const Duo(0x40876A2A, 0x40876A2A, 0x401457B8) : Colors.black.withValues(alpha: .55), const Color(0x00000000)],
                ),
              ),
            ),
          );
      return Stack(children: [
        scroller,
        if (_left) Positioned(left: 0, top: 0, bottom: 0, child: fade(false)),
        if (_right) Positioned(right: 0, top: 0, bottom: 0, child: fade(true)),
        if (_right && widget.hint != null)
          Positioned(
            right: 4,
            bottom: 4,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('md_table_hint'),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: const Duo(0xE61A2140, 0xFFF4EBD3, 0xE6F3F6FA), borderRadius: opRadius(6), border: Border.all(color: C.notes.withValues(alpha: .6))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.swipe_left_rounded, size: 13, color: C.notes),
                  const SizedBox(width: 3),
                  Text(widget.hint!, style: const TextStyle(fontSize: 11.5, color: C.text, fontWeight: FontWeight.w700, height: 1.1)),
                ]),
              ),
            ),
          ),
      ]);
    });
  }
}

/// लंबा अनुच्छेद पन्ने की सीमा पर शब्दों में टूटे (किताब की तरह): पन्ने के आख़िर में बची जगह ख़ाली न रहे।
/// पन्ने का आख़िरी (कटा) टुकड़ा पूरी पंक्ति तक बराबर (justify) फैला रहता है — अंत में एक अदृश्य पूरी-चौड़ाई
/// का खाली हिस्सा, ताकि उसकी आख़िरी असली पंक्ति "अनुच्छेद की आख़िरी पंक्ति" न मानी जाए।
/// **बोल्ड** बीच से कटे तो दोनों टुकड़ों में अपने-आप बंद/खुलता है।
class ParaSplit extends ReaderSplittable {
  ParaSplit(String text) : _w = text.split(' '), bullet = null;

  /// बिंदु (•/1.) भी पन्ने की सीमा पर टूटे: चिह्न केवल पहले टुकड़े पर, आगे का टुकड़ा उसी खिसकाव पर
  ParaSplit.bullet(MdBullet b)
      : _w = b.text.split(' '),
        bullet = b;
  final List<String> _w;
  final MdBullet? bullet;

  /// टूटने लायक? (कम से कम 12 शब्द, और अकेला *तिरछा* नहीं — उसकी जोड़ी कटने का जोखिम)
  static bool ok(String text) => text.split(' ').length >= 12 && !text.replaceAll('**', '').contains('*');

  @override
  int get units => _w.length;

  String piece(int from, int to) {
    final open = '**'.allMatches(_w.take(from).join(' ')).length.isOdd;
    var t = _w.sublist(from, to).join(' ');
    if (open) t = '**$t';
    if ('**'.allMatches(t).length.isOdd) t = '$t**';
    return t;
  }

  double get _bottom => bullet == null ? 10 : 6;

  @override
  double get trailingGap => _bottom;

  bool _tight = false;

  @override
  Widget buildTight(int from, int to, double width) => (ParaSplit._copy(this).._tight = true).build(from, to, width, head: false);

  ParaSplit._copy(ParaSplit o)
      : _w = o._w,
        bullet = o.bullet;
  double get _left => bullet == null ? 0 : 4.0 + bullet!.indent * 18 + (bullet!.marker == null ? 18 : 26);

  /// पाठ की ऊँचाई (नीचे की जगह बिना)। [head] में अदृश्य हिस्से वाली आख़िरी पंक्ति नहीं गिनी जाती।
  double _textH(BuildContext context, int from, int to, double w, bool head) {
    final base = DefaultTextStyle.of(context).style.merge(bodyRead);
    final tp = TextPainter(
      text: TextSpan(style: base, children: [
        ...inlineSpans(piece(from, to), base),
        if (head) const WidgetSpan(child: SizedBox.shrink()),
      ]),
      textAlign: MdBlockView.bodyAlign,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    );
    if (head) tp.setPlaceholderDimensions([PlaceholderDimensions(size: Size(w * .98, 0), alignment: PlaceholderAlignment.bottom)]);
    tp.layout(maxWidth: w);
    var h = tp.height;
    if (head) {
      // अदृश्य हिस्सा अपनी अलग (0-ऊँची) पंक्ति में; ऊँचाई = बाकी पंक्तियों का जोड़
      final lines = tp.computeLineMetrics();
      if (lines.length > 1) h = lines.take(lines.length - 1).fold(0.0, (a, l) => a + l.height);
    }
    tp.dispose();
    return h;
  }

  @override
  double measure(BuildContext context, int from, int to, double width, {required bool head}) =>
      _textH(context, from, to, width - _left, head) + (head ? 0 : _bottom);

  @override
  Widget build(int from, int to, double width, {required bool head}) => Builder(builder: (context) {
        final w = width - _left;
        final scale = MediaQuery.textScalerOf(context).scale(bodyRead.fontSize!) / bodyRead.fontSize!;
        final text = Text.rich(
          TextSpan(style: bodyRead, children: [
            ...inlineSpans(piece(from, to), bodyRead),
            if (head) WidgetSpan(alignment: PlaceholderAlignment.bottom, child: SizedBox(width: w * .98 / scale, height: 0)),
          ]),
          textAlign: MdBlockView.bodyAlign,
        );
        // कटे टुकड़े में अदृश्य हिस्से की पंक्ति काट दी जाती है — ऊँचाई ठीक उतनी जितनी नापी
        final Widget body = head
            ? ClipRect(
                child: SizedBox(
                  height: _textH(context, from, to, w, true),
                  child: OverflowBox(alignment: Alignment.topLeft, minHeight: 0, maxHeight: double.infinity, child: text),
                ),
              )
            : text;
        final b = bullet;
        if (b == null) return Padding(padding: EdgeInsets.only(bottom: head || _tight ? 0 : _bottom), child: body);
        final mw = b.marker == null ? 18.0 : 26.0;
        return Padding(
          padding: EdgeInsets.only(left: 4.0 + b.indent * 18, bottom: head || _tight ? 0 : _bottom),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: mw,
              child: from > 0
                  ? null
                  : b.marker == null
                      ? const Padding(padding: EdgeInsets.only(top: 9), child: Icon(Icons.circle, size: 6, color: C.notes))
                      : Text(b.marker!, style: bodyRead.copyWith(color: C.notes, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: body),
          ]),
        );
      });
}
