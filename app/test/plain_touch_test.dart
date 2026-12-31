// लाइट के पतले बटन (28–36) छूने में 44 के हों, और बगल की चीज़ का हक़ न छिने; डार्क में कुछ न बदले।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

void main() {
  setUp(() => Duo.light = Duo.simple = true);
  tearDown(() => Duo.light = Duo.simple = false);

  final hits = <String>[];
  Widget btn(String n, {double h = 30, double w = 100}) =>
      GestureDetector(key: ValueKey(n), behavior: HitTestBehavior.opaque, onTap: () => hits.add(n), child: SizedBox(height: h, width: w));
  Future<void> show(WidgetTester t, Widget child) async {
    hits.clear();
    await t.pumpWidget(MaterialApp(builder: (_, c) => TouchReach(child: c), home: Scaffold(body: Center(child: child))));
  }

  Future<List<String>> tap(WidgetTester t, Offset at) async {
    hits.clear();
    await t.tapAt(at);
    await t.pump(const Duration(milliseconds: 400));
    return [...hits];
  }

  testWidgets('अपनी ही ऊँचाई की पंक्ति में भी ऊपर-नीचे 7 तक दबे, उससे आगे नहीं', (t) async {
    await show(t, Row(mainAxisSize: MainAxisSize.min, children: [btn('a')]));
    final r = t.getRect(find.byKey(const ValueKey('a')));
    expect(await tap(t, r.topCenter - const Offset(0, 6)), ['a']);
    expect(await tap(t, r.bottomCenter + const Offset(0, 6)), ['a']);
    expect(await tap(t, r.topCenter - const Offset(0, 9)), isEmpty);
    expect(await tap(t, r.bottomCenter + const Offset(0, 9)), isEmpty);
  });

  testWidgets('InkWell वाला बटन भी', (t) async {
    await show(t, Row(mainAxisSize: MainAxisSize.min, children: [InkWell(key: const ValueKey('i'), onTap: () => hits.add('i'), child: const SizedBox(height: 32, width: 90))]));
    expect(await tap(t, t.getRect(find.byKey(const ValueKey('i'))).bottomCenter + const Offset(0, 4)), ['i']);
  });

  testWidgets('सीधी छूअन अपनी चीज़ की; बीच में पास वाला', (t) async {
    await show(t, Column(mainAxisSize: MainAxisSize.min, children: [btn('a'), const SizedBox(height: 8), btn('b'), btn('c')]));
    final a = t.getRect(find.byKey(const ValueKey('a'))), b = t.getRect(find.byKey(const ValueKey('b')));
    expect(await tap(t, a.bottomCenter - const Offset(0, 1)), ['a']);
    expect(await tap(t, a.bottomCenter + const Offset(0, 2)), ['a']);
    expect(await tap(t, b.topCenter - const Offset(0, 2)), ['b']);
    expect(await tap(t, b.bottomCenter + const Offset(0, 1)), ['c']);
  });

  testWidgets('कार्ड के अंदर का बटन कार्ड से पहले; 44 वाला बटन नहीं फैलता', (t) async {
    await show(t, GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => hits.add('card'), child: Padding(padding: const EdgeInsets.all(30), child: btn('in'))));
    final r = t.getRect(find.byKey(const ValueKey('in')));
    expect(await tap(t, r.topCenter - const Offset(0, 5)), ['in']);
    expect(await tap(t, r.topCenter - const Offset(0, 15)), ['card']);
    await show(t, btn('big', h: 44));
    expect(await tap(t, t.getRect(find.byKey(const ValueKey('big'))).topCenter - const Offset(0, 2)), isEmpty);
  });

  testWidgets('सूची बटन के ऊपर-नीचे से भी खिसके; लिखने का पन्ना अपना काम करे', (t) async {
    final sc = ScrollController();
    addTearDown(sc.dispose);
    await show(t, ListView(controller: sc, children: [const SizedBox(height: 200), Center(child: btn('a')), const SizedBox(height: 2000)]));
    await t.dragFrom(t.getRect(find.byKey(const ValueKey('a'))).bottomCenter + const Offset(0, 4), const Offset(0, -120));
    await t.pump();
    expect(sc.offset, greaterThan(50));
    expect(hits, isEmpty);
    var pan = 0;
    await show(t, Column(mainAxisSize: MainAxisSize.min, children: [btn('a'), GestureDetector(key: const ValueKey('pad'), behavior: HitTestBehavior.opaque, onPanStart: (_) => pan++, child: const SizedBox(height: 200, width: 200))]));
    await t.dragFrom(t.getRect(find.byKey(const ValueKey('pad'))).topCenter + const Offset(0, 3), const Offset(0, 60));
    expect(pan, 1);
    expect(hits, isEmpty);
  });

  testWidgets('डायलॉग के पीछे का बटन न दबे', (t) async {
    await show(t, Builder(builder: (c) => GestureDetector(key: const ValueKey('open'), onTap: () => showDialog<void>(context: c, builder: (_) => const Center(child: Material(child: SizedBox(key: ValueKey('dlg'), width: 200, height: 100)))), child: SizedBox(height: 130, width: 200, child: Column(children: [btn('behind'), const Text('खोलो')])))));
    await t.tap(find.text('खोलो'));
    await t.pumpAndSettle();
    final d = t.getRect(find.byKey(const ValueKey('dlg')));
    expect(await tap(t, d.topCenter + const Offset(0, 2)), isEmpty);
  });

  testWidgets('डार्क में भी वही (निदेशक, 28 दिसं 2026: ऊपर के बटन हर थीम में कम ऊँचे)', (t) async {
    Duo.light = false;
    await show(t, Row(mainAxisSize: MainAxisSize.min, children: [btn('a')]));
    expect(await tap(t, t.getRect(find.byKey(const ValueKey('a'))).topCenter - const Offset(0, 4)), ['a']);
  });
}
