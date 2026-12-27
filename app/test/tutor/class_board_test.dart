import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/tutor/class_board.dart';
import 'package:oprep/tutor/class_room.dart';

void main() {
  Object? wire(Map<String, Object?> m) => ClassBoard.decode(ClassBoard.encode(m));

  test('शिक्षक का पन्ना और रेखा छात्र तक हूबहू', () {
    final t = ClassBoard(pages: 5), s = ClassBoard(pages: 5);
    void tell(Map<String, Object> m) {
      expect(t.apply(m), true);
      expect(s.apply(wire(m)), true);
    }

    tell(t.show(page: 2));
    final l = InkLine('a', 0xFFFFD54A, 12);
    tell(t.stroke(l, [4, 8, 12, 16]));
    tell(t.stroke(l, [20, 24]));
    expect(s.page, 2);
    expect(s.lines.single.pts, [4, 8, 12, 16, 20, 24]);
    tell(t.show(rough: true));
    expect(s.lines, isEmpty); // रफ़ पन्ना अलग
    tell(t.show(rough: false));
    expect(s.lines.length, 1);
    tell(t.undo());
    expect(s.lines, isEmpty);
  });

  test('चेहरे का आकार और सरकाना साथ चले; नया पन्ना ऊपर से खुले', () {
    final t = ClassBoard(pages: 3), s = ClassBoard(pages: 3);
    for (final m in [() => t.show(face: Face.half, span: 260), () => t.show(top: 120)]) {
      t.apply(m());
      expect(s.apply(wire(t.show())), true);
    }
    expect((s.face, s.top, s.span), (Face.half, 120, 260));
    t.apply(t.show(page: 1));
    s.apply(wire(t.show()));
    expect((s.page, s.top, s.face), (1, 0, Face.half));
    expect(s.apply({...t.show(), 'y': 9999}), false);
    expect(s.apply({...t.show(), 'f': 9}), false);
  });

  test('देर से आने वाले को पूरा हाल, लंबी रेखा टुकड़ों में', () {
    final t = ClassBoard(pages: 3);
    t.apply(t.show(page: 1));
    final l = InkLine('a', 1, 12);
    t.apply(t.stroke(l, List.generate(2400, (i) => i)));
    final late = ClassBoard(pages: 3);
    var biggest = 0;
    for (final m in t.snapshot()) {
      final e = ClassBoard.encode(m);
      if (e.length > biggest) biggest = e.length;
      expect(late.apply(ClassBoard.decode(e)), true);
    }
    expect(late.page, 1);
    expect(late.lines.single.pts, t.lines.single.pts);
    expect(biggest, lessThan(15000));
  });

  test('टूटा या शरारती संदेश ऐप नहीं गिराता', () {
    final b = ClassBoard(pages: 3);
    for (final m in [
      null, 'x', {'t': 'show', 'p': 9}, {'t': 'show', 'p': -1}, {'t': 'show'}, {'t': 'ink', 'k': 0, 'i': 'a', 'c': 1, 'w': 1, 'p': [1]},
      {'t': 'ink', 'k': 7, 'i': 'a', 'c': 1, 'w': 1, 'p': [1, 2]}, {'t': 'ink', 'k': 0, 'i': 'a', 'c': 1, 'w': 1, 'p': [1, 99999]}, {'t': 'undo', 'k': 0},
    ]) {
      expect(b.apply(m), false, reason: '$m');
    }
    expect(ClassBoard.decode([255, 0]), null);
    expect(b.page, 0);
  });

  test('नोट के पन्ने: कुछ छूटता नहीं, क्रम वही', () {
    final md = ['# शीर्षक', for (var i = 0; i < 40; i++) '- बिंदु $i ${'क' * 60}'].join('\n');
    final p = classPages(md);
    expect(p.length, greaterThan(3));
    expect(p.expand((x) => x).length, 41);
  });
}
