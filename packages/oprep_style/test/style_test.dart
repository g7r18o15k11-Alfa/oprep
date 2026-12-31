import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

void main() {
  testWidgets('OpBtn: छूने का क्षेत्र ≥ 48, दबाने पर onTap; बिना onTap धुँधला', (t) async {
    var n = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          OpBtn(label: 'चलो', onTap: () => n++),
          const OpBtn(label: 'बंद', kind: OpBtnKind.dark),
          OpChip(label: 'सभी', selected: true, onTap: () => n += 10),
          const OpCard(child: Text('कार्ड')),
          const OpTag('मुफ़्त'),
        ]),
      ),
    ));
    expect(t.getSize(find.byType(OpBtn).first).height, greaterThanOrEqualTo(48));
    expect(t.getSize(find.byType(OpChip)).height, greaterThanOrEqualTo(44));
    await t.tap(find.text('चलो'));
    await t.tap(find.text('सभी'));
    expect(n, 11);
    expect(find.byType(Opacity), findsWidgets);
  });

  test('आकार: SlantBorder/ChamferShape का path rect के अंदर', () {
    const r = Rect.fromLTWH(0, 0, 100, 40);
    for (final b in const <ShapeBorder>[SlantBorder(), ChamferShape()]) {
      final p = b.getOuterPath(r);
      expect(r.inflate(.01).contains(p.getBounds().topLeft), isTrue);
      expect(p.contains(const Offset(50, 20)), isTrue);
    }
    expect(G.strip(7), G.strips[0]);
  });
}
