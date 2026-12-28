import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/oneliners.dart';

/// वन-लाइनर की लगातार सूची शुरू (या अभी की जगह) से आख़िर तक पढ़ें: हर नई पंक्ति पर [sec] सेकंड की दर से खिसकाते हुए
Future<void> readOneLiners(WidgetTester t, {double sec = 1.2, int screens = 400, bool finish = true}) async {
  final p = t.state<OneLinerPagerState>(find.byType(OneLinerPager));
  final list = find.descendant(of: find.byType(OneLinerPager), matching: find.byType(CustomScrollView));
  void read(int lines) => p.tick(Duration(milliseconds: (sec * 1000 * lines).round()));
  for (var i = 0; i < screens; i++) {
    if (p.currentLine == p.widget.items.length - 1 && find.byKey(const ValueKey('ol_finish')).hitTestable().evaluate().isNotEmpty) break;
    final was = p.currentLine;
    if (i == 0) read(6); // पहले पढ़ा, फिर खिसकाया
    await t.drag(list, const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    read(p.currentLine - was);
  }
  if (!finish) return;
  await t.tap(find.byKey(const ValueKey('ol_finish')));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}
