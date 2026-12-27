import 'package:oprep_style/plain.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import 'theme.dart';

/// 27 दिसं 2026 (निदेशक): हर प्रश्न का अपना रफ़ पन्ना। रेखाएँ (चित्र नहीं) और टाइप किया पाठ; भंडार host का, फ़ोन में ही।
abstract class RoughStore {
  /// इस प्रश्न का सहेजा पन्ना (JSON) या null
  String? read(String id);

  /// null = पन्ना मिटा। [meta]: पन्ना किसका है (विषय, टॉपिक, प्रश्न-id…); आगे "मेरी डायरी" इसी भंडार से बनेगी
  void write(String id, String? data, {Map<String, String> meta = const {}});
}

class MemoryRoughStore implements RoughStore {
  final Map<String, String> pages = {};
  @override
  String? read(String id) => pages[id];
  @override
  void write(String id, String? data, {Map<String, String> meta = const {}}) => data == null ? pages.remove(id) : pages[id] = data;
}

/// एक रेखा: रंग-क्रमांक और बिंदु (पन्ने की चौड़ाई = 1000)
class RoughStroke {
  RoughStroke(this.color, this.pts);
  final int color;
  final List<int> pts;
}

class RoughPage {
  RoughPage({List<RoughStroke>? strokes, this.text = ''}) : strokes = strokes ?? [];
  final List<RoughStroke> strokes;
  String text;
  bool get isEmpty => strokes.isEmpty && text.trim().isEmpty;

  String? encode() => isEmpty
      ? null
      : jsonEncode({
          if (strokes.isNotEmpty) 's': [for (final s in strokes) [s.color, ...s.pts]],
          if (text.trim().isNotEmpty) 't': text,
        });

  static RoughPage decode(String? data) {
    if (data == null) return RoughPage();
    try {
      final j = jsonDecode(data) as Map;
      return RoughPage(
        strokes: [
          for (final s in (j['s'] as List?) ?? const [])
            if (s is List && s.length >= 3) RoughStroke((s.first as num).toInt(), [for (final v in s.skip(1)) (v as num).toInt()]),
        ],
        text: j['t'] as String? ?? '',
      );
    } catch (_) {
      return RoughPage();
    }
  }
}

const _inks = [Duo(0xFFFFE27A, 0xFF1D3A8A, 0xFF1457B8), Duo(0xFF7CE7FF, 0xFF0B6B52, 0xFF1457B8), Duo(0xFFFF9A9A, 0xFFBD0505, 0xFFC02020)];

class RoughPainter extends CustomPainter {
  RoughPainter(this.page, this.version, {this.fit = false});
  final RoughPage page;
  final int version;

  /// true = छोटा दृश्य ("मेरा नोट"): सारी रेखाएँ समा जाएँ
  final bool fit;

  static double extent(RoughPage p) {
    var m = 0;
    for (final s in p.strokes) {
      for (var i = 1; i < s.pts.length; i += 2) {
        m = math.max(m, s.pts[i]);
      }
    }
    return m / 1000;
  }

  @override
  void paint(Canvas canvas, Size size) {
    var k = size.width / 1000;
    if (fit) {
      final e = extent(page);
      if (e > 0) k = math.min(k, (size.height - 4) / (e * 1000));
    }
    for (final s in page.strokes) {
      final paint = Paint()
        ..color = _inks[s.color.clamp(0, _inks.length - 1)]
        ..strokeWidth = fit ? 1.6 : 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final p = s.pts;
      if (p.length < 4) {
        canvas.drawCircle(Offset(p[0] * k, p[1] * k), fit ? 1 : 1.6, paint..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(p[0] * k, p[1] * k);
      for (var i = 2; i + 1 < p.length; i += 2) {
        path.lineTo(p[i] * k, p[i + 1] * k);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(RoughPainter old) => old.version != version || old.page != page || old.fit != fit;
}

/// दाएँ किनारे का पतला हत्था: खड़ी लिखावट "रफ़ / नोट्स" (पूरी पंक्ति 90° घूमी, मात्राएँ साबुत); बिंदु = इस प्रश्न पर नोट है।
/// छूने या बाईं ओर खींचने पर पैनल खुलता है।
class RoughHandle extends StatelessWidget {
  const RoughHandle({super.key, required this.label, required this.saved, required this.onOpen, this.slim = false});
  final String label;

  /// पढ़ने के पन्ने: हाशिये (18 dp) में समाए, पाठ न ढके; छूने की जगह वही
  final bool slim;
  final bool saved;
  final VoidCallback onOpen;
  static const width = 24.0, slimWidth = 17.0, height = 112.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      key: const ValueKey('rough_handle'),
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      onHorizontalDragUpdate: (d) {
        if (d.delta.dx < -1) onOpen();
      },
      child: Container(
        width: slim ? slimWidth : width,
        height: height,
        decoration: const BoxDecoration(
          color: Duo(0xFF2A3550, 0xFFF4EBD3, 0xFFF3F6FA),
          borderRadius: BorderRadius.horizontal(left: Radius.circular(5)),
          border: Border(left: BorderSide(color: AC.gold, width: 1.5), top: BorderSide(color: AC.gold, width: 1.5), bottom: BorderSide(color: AC.gold, width: 1.5)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 4),
            SizedBox(
              height: 8,
              child: saved
                  ? const DecoratedBox(key: ValueKey('rough_dot'), decoration: ShapeDecoration(shape: ChamferShape(cut: 3), color: AC.orange), child: SizedBox(width: 8, height: 8))
                  : null,
            ),
            Expanded(
              child: RotatedBox(
                quarterTurns: 3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: small.copyWith(color: AC.gold, fontWeight: FontWeight.w900, height: 1.1))),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// रफ़ पैनल: नोटबुक (उँगली/पेन, रबर, वापस, सब मिटाएँ, टाइप) और (मना न हो तो) कैलकुलेटर।
/// पीछे का प्रश्न दिखता रहे, इसलिए host इसे ऊपर के हिस्से में रखता है और पृष्ठभूमि हल्की पारदर्शी है।
class RoughPanel extends StatefulWidget {
  const RoughPanel({super.key, required this.id, required this.store, required this.lang, required this.onClose, this.calculator = true, this.head, this.hint, this.maxText = 2000, this.startTyping = false, this.meta = const {}});
  final Map<String, String> meta;
  final String id;
  final RoughStore store;
  final String lang;
  final VoidCallback onClose;
  final bool calculator;

  /// host की अपनी पंक्ति (विषय, "मेरी डायरी" बटन…); null = नहीं
  final Widget? head;

  /// ख़ाली पन्ने की पंक्ति; null = "इस प्रश्न का पन्ना…"
  final String? hint;
  final int maxText;
  final bool startTyping;
  @override
  State<RoughPanel> createState() => _RoughPanelState();
}

class _RoughPanelState extends State<RoughPanel> {
  late RoughPage _page = RoughPage.decode(widget.store.read(widget.id));
  late final _text = TextEditingController(text: _page.text);
  late int _tab = widget.startTyping ? 1 : 0; // 0 लिखें · 1 टाइप · 2 कैलकुलेटर
  int _ink = 0;
  bool _erase = false;
  int _v = 0;
  final List<List<RoughStroke>> _undo = [];
  RoughStroke? _cur;
  int? _pointer;
  bool _askClear = false;

  ArcadeStrings get s => ArcadeStrings(widget.lang);

  @override
  void didUpdateWidget(RoughPanel old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      _page = RoughPage.decode(widget.store.read(widget.id));
      _text.text = _page.text;
      _undo.clear();
      _cur = null;
      _askClear = false;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() => widget.store.write(widget.id, _page.encode(), meta: widget.meta);

  void _snap() {
    _undo.add([..._page.strokes]);
    if (_undo.length > 40) _undo.removeAt(0);
  }

  void _down(PointerDownEvent e, double w) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    _snap();
    final p = _at(e.localPosition, w);
    setState(() {
      _v++;
      _askClear = false;
      if (_erase) {
        _rub(p);
      } else {
        _page.strokes.add(_cur = RoughStroke(_ink, [p.$1, p.$2]));
      }
    });
  }

  (int, int) _at(Offset o, double w) => ((o.dx / w * 1000).round().clamp(0, 1000), math.max(0, (o.dy / w * 1000).round()));

  void _move(PointerMoveEvent e, double w) {
    if (e.pointer != _pointer) return;
    final p = _at(e.localPosition, w);
    setState(() {
      _v++;
      if (_erase) {
        _rub(p);
      } else {
        final c = _cur!.pts;
        if ((c[c.length - 2] - p.$1).abs() + (c.last - p.$2).abs() >= 4) c.addAll([p.$1, p.$2]);
      }
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _cur = null;
    _save();
  }

  void _rub((int, int) p) => _page.strokes.removeWhere((st) {
    for (var i = 0; i + 1 < st.pts.length; i += 2) {
      final dx = st.pts[i] - p.$1, dy = st.pts[i + 1] - p.$2;
      if (dx * dx + dy * dy < 900) return true;
    }
    return false;
  });

  void _doUndo() {
    if (_undo.isEmpty) return;
    setState(() {
      _v++;
      _page.strokes
        ..clear()
        ..addAll(_undo.removeLast());
    });
    _save();
  }

  void _clear() {
    if (!_askClear) return setState(() => _askClear = true);
    _snap();
    setState(() {
      _v++;
      _askClear = false;
      _page.strokes.clear();
      _page.text = '';
      _text.clear();
    });
    _save();
  }

  Widget _tool(Key key, IconData icon, String label, VoidCallback? onTap, {bool on = false, Color? color}) => Semantics(
    button: true,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      child: InkWell(
        key: key,
        customBorder: const SlantBorder(slant: 6),
        onTap: onTap,
        child: Container(
          width: 38,
          height: Plain.h(38),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: on ? AC.gold : Colors.transparent, width: 1.6))),
          child: Icon(icon, size: 20, color: onTap == null ? AC.faint : (color ?? AC.text)),
        ),
      ),
    ),
  );

  Widget _tabBtn(int k, String label, IconData icon) {
    final on = _tab == k;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('rough_tab_$k'),
          customBorder: const SlantBorder(slant: 6),
          onTap: () => setState(() => _tab = k),
          child: Container(
            height: Plain.h(36),
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: ShapeDecoration(
              color: on ? const Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8) : const Duo(0xFF1C2536, 0xFFF4EBD3, 0xFFF3F6FA),
              shape: const SlantBorder(slant: 6, side: BorderSide(color: AC.gold)),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                Icon(icon, size: 16, color: on ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text),
                const SizedBox(width: 4),
                Text(label, style: small.copyWith(color: on ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text, fontWeight: FontWeight.w800, height: 1.1)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('rough_panel'),
    color: const Duo(0xE6121826, 0xFFFFFDF6, 0xEBFFFFFF),
    shape: const RoundedRectangleBorder(side: BorderSide(color: AC.gold, width: 1.5), borderRadius: BorderRadius.horizontal(left: Radius.circular(6))),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 0, 0),
          child: Row(
            children: [
              _tabBtn(0, s.t('rgh.draw'), Icons.draw_rounded),
              _tabBtn(1, s.t('rgh.type'), Icons.keyboard_rounded),
              if (widget.calculator) _tabBtn(2, s.t('rgh.calc'), Icons.calculate_rounded),
              _tool(const ValueKey('rough_close'), Icons.close_rounded, s.t('rgh.close'), widget.onClose),
            ],
          ),
        ),
        ?widget.head,
        if (_tab == 0) Expanded(child: _draw()),
        if (_tab == 1)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: TextField(
                key: const ValueKey('rough_text'),
                controller: _text,
                expands: true,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                style: body.copyWith(fontSize: 15.5),
                decoration: InputDecoration(hintText: s.t('rgh.hint'), hintStyle: small, border: InputBorder.none, isDense: true),
                onChanged: (t) {
                  _page.text = t.length > widget.maxText ? t.substring(0, widget.maxText) : t;
                  _save();
                },
              ),
            ),
          ),
        if (_tab == 2) Expanded(child: Calculator(lang: widget.lang)),
      ],
    ),
  );

  Widget _draw() => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (_, c) => RawGestureDetector(
            // लिखते समय उँगली की हर हलचल यहीं रहे (सरकाने से पैनल या पन्ना न हिले)
            gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
            child: Listener(
              key: const ValueKey('rough_canvas'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => _down(e, c.maxWidth),
              onPointerMove: (e) => _move(e, c.maxWidth),
              onPointerUp: _up,
              onPointerCancel: _up,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: RoughPainter(_page, _v)),
                  if (_page.isEmpty) Center(child: Text(widget.hint ?? s.t('rgh.drawHint'), textAlign: TextAlign.center, style: small.copyWith(color: AC.faint))),
                ],
              ),
            ),
          ),
        ),
      ),
      Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AC.line))),
        child: _askClear
            ? Row(
                children: [
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.t('rgh.clearQ'), style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800))),
                  TextButton(key: const ValueKey('rough_clear_yes'), onPressed: _clear, child: Text(s.t('rgh.clearYes'), style: small.copyWith(color: AC.red, fontWeight: FontWeight.w900))),
                  TextButton(onPressed: () => setState(() => _askClear = false), child: Text(s.t('rgh.no'), style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800))),
                ],
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    for (var i = 0; i < _inks.length; i++)
                      _tool(ValueKey('rough_ink_$i'), Icons.edit_rounded, '${s.t('rgh.pen')} ${i + 1}', () => setState(() {
                        _ink = i;
                        _erase = false;
                      }), on: !_erase && _ink == i, color: _inks[i]),
                    _tool(const ValueKey('rough_erase'), Icons.auto_fix_normal_rounded, s.t('rgh.erase'), () => setState(() => _erase = !_erase), on: _erase),
                    _tool(const ValueKey('rough_undo'), Icons.undo_rounded, s.t('rgh.undo'), _undo.isEmpty ? null : _doUndo),
                    _tool(const ValueKey('rough_clear'), Icons.delete_outline_rounded, s.t('rgh.clear'), _page.isEmpty ? null : _clear, color: AC.redText),
                  ],
                ),
              ),
      ),
    ],
  );
}

/// "मेरा नोट" का छोटा दृश्य (नतीजे की सूची, पसंदीदा); नोट न हो तो कुछ नहीं
class RoughPreview extends StatelessWidget {
  const RoughPreview({super.key, required this.data, required this.label, this.onTap});
  final String? data;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = RoughPage.decode(data);
    if (p.isEmpty) return const SizedBox.shrink();
    return OpGesture(
      key: const ValueKey('rough_preview'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(6),
        decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.gold.withValues(alpha: 0.7))), color: AC.gold.withValues(alpha: 0.08)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.edit_note_rounded, size: 17, color: AC.gold),
              const SizedBox(width: 4),
              Expanded(child: Text(label, style: tiny.copyWith(color: AC.gold, fontWeight: FontWeight.w900))),
            ]),
            if (p.text.trim().isNotEmpty) Text(p.text.trim(), style: small.copyWith(color: AC.text, fontWeight: FontWeight.w600)),
            if (p.strokes.isNotEmpty) SizedBox(height: 90, child: ClipRect(child: CustomPaint(painter: RoughPainter(p, 0, fit: true)))),
          ],
        ),
      ),
    );
  }
}

/// + − × ÷ % √ का गणित (गुणा-भाग पहले)। ग़लत हिसाब (शून्य से भाग) = null
class CalcLogic {
  CalcLogic._();
  static double? eval(List<Object> tokens) {
    final nums = <double>[], ops = <String>[];
    bool apply() {
      if (nums.length < 2 || ops.isEmpty) return false;
      final b = nums.removeLast(), a = nums.removeLast();
      switch (ops.removeLast()) {
        case '+':
          nums.add(a + b);
        case '−':
          nums.add(a - b);
        case '×':
          nums.add(a * b);
        case '÷':
          if (b == 0) return false;
          nums.add(a / b);
      }
      return true;
    }

    int rank(String o) => o == '×' || o == '÷' ? 2 : 1;
    for (final t in tokens) {
      if (t is double) {
        nums.add(t);
      } else if (t is String) {
        while (ops.isNotEmpty && rank(ops.last) >= rank(t)) {
          if (!apply()) return null;
        }
        ops.add(t);
      }
    }
    while (ops.isNotEmpty) {
      if (!apply()) return null;
    }
    return nums.length == 1 && nums.single.isFinite ? nums.single : null;
  }

  static String show(double v) {
    if (v.abs() >= 1e12 || (v != 0 && v.abs() < 1e-8)) return v.toStringAsExponential(6);
    var t = v.toStringAsFixed(8);
    t = t.replaceAll(RegExp(r'0+$'), '');
    return t.endsWith('.') ? t.substring(0, t.length - 1) : (t == '-0' ? '0' : t);
  }
}

class Calculator extends StatefulWidget {
  const Calculator({super.key, required this.lang});
  final String lang;
  @override
  State<Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends State<Calculator> {
  final List<Object> _t = [];
  String _in = '';
  String? _out;
  bool _err = false;

  static const _keys = [
    ['C', '√', '%', '÷'],
    ['7', '8', '9', '×'],
    ['4', '5', '6', '−'],
    ['1', '2', '3', '+'],
    ['0', '.', '⌫', '='],
  ];

  void _press(String k) => setState(() {
    if (_err && k != 'C') _reset();
    switch (k) {
      case 'C':
        _reset();
      case '⌫':
        if (_out != null) {
          _reset();
        } else if (_in.isNotEmpty) {
          _in = _in.substring(0, _in.length - 1);
        } else if (_t.isNotEmpty) {
          _t.removeLast(); // चिह्न हटा; पिछली संख्या फिर लिखने लायक
          if (_t.isNotEmpty && _t.last is double) _in = CalcLogic.show(_t.removeLast() as double);
        }
      case '+' || '−' || '×' || '÷':
        if (_out != null) {
          _in = _out!;
          _out = null;
        }
        if (_in.isEmpty) {
          if (_t.isEmpty) return;
          _t.last = k;
        } else {
          _t
            ..add(double.parse(_in))
            ..add(k);
          _in = '';
        }
      case '√' || '%':
        final src = _out ?? _in;
        if (src.isEmpty) return;
        final v = double.parse(src);
        if (k == '√' && v < 0) {
          _err = true;
          return;
        }
        // 200 + 10 % = 220 (आम कैलकुलेटर जैसा): जोड़/घटाव में प्रतिशत पहली संख्या का
        final base = k == '%' && _t.length >= 2 && (_t.last == '+' || _t.last == '−') ? CalcLogic.eval(_t.sublist(0, _t.length - 1)) : null;
        _in = CalcLogic.show(k == '√' ? math.sqrt(v) : (base == null ? v / 100 : base * v / 100));
        _out = null;
      case '=':
        if (_in.isEmpty || _t.isEmpty) return;
        final r = CalcLogic.eval([..._t, double.parse(_in)]);
        _t.clear();
        _in = '';
        if (r == null) {
          _err = true;
        } else {
          _out = CalcLogic.show(r);
        }
      default:
        if (_out != null) {
          _out = null;
          _in = '';
        }
        if (k == '.' && _in.contains('.')) return;
        if (_in.length >= 14) return;
        _in = _in == '0' && k != '.' ? k : (k == '.' && _in.isEmpty ? '0.' : _in + k);
    }
  });

  void _reset() {
    _t.clear();
    _in = '';
    _out = null;
    _err = false;
  }

  @override
  Widget build(BuildContext context) {
    final line = [for (final t in _t) t is double ? CalcLogic.show(t) : t, if (_in.isNotEmpty) _in].join(' ');
    return Column(
      children: [
        Container(
          height: Plain.h(42),
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(8, 6, 8, 4),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerRight,
          decoration: const ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: AC.line)), color: AC.card2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _err ? ArcadeStrings(widget.lang).t('rgh.err') : (_out != null ? '= $_out' : (line.isEmpty ? '0' : line)),
              key: const ValueKey('calc_out'),
              style: numStyle(22, color: _err ? AC.redText : (_out != null ? AC.green : AC.text)),
            ),
          ),
        ),
        for (final row in _keys)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final k in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Material(
                          color: k == '=' ? const Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8) : ('+−×÷%√'.contains(k) ? const Duo(0xFF22304C, 0xFFF4EBD3, 0xFFF3F6FA) : AC.card2),
                          shape: const SlantBorder(slant: 5, side: BorderSide(color: AC.line)),
                          child: InkWell(
                            key: ValueKey('calc_$k'),
                            customBorder: const SlantBorder(slant: 5),
                            onTap: () => _press(k),
                            child: Center(
                              child: FittedBox(
                                child: k == '⌫'
                                    ? const Icon(Icons.backspace_outlined, size: 20, color: AC.text)
                                    : Text(k, style: numStyle(20, color: k == '=' ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : (k == 'C' ? AC.redText : AC.text))),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
      ],
    );
  }
}
