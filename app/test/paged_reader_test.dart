// निदेशक (19 दिसं): नोट्स पन्नों में — स्वाइप, बाएँ/दाएँ टैप; ऊपर प्रगति; जगह याद; A+ पर फिर से नाप।
// दौर 2: नीचे के "पिछला/अगला" बटन हटे (बस पतली पन्ना-रेखा) — आगे-पीछे स्वाइप और टैप-ज़ोन (<28% / >72%) से।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/widgets/paged_reader.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'v038_test.dart' show phone;

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (w, h) in [(320.0, 640.0), (360.0, 800.0)]) {
    testWidgets('${w.toInt()}×${h.toInt()}: स्वाइप, टैप से पन्ने (बटन नहीं); प्रगति; जगह याद; नाप बदलने पर फिर से पन्ने', (t) async {
      phone(t, w: w, h: h);
      final st = await seeded(t);
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await _wait(t);
      PagedReaderState rd() => t.state<PagedReaderState>(find.byType(PagedReader));
      final ns = t.state<NotesScreenState>(find.byType(NotesScreen));
      expect(rd().ready, isTrue);
      final n = rd().pages;
      expect(n, greaterThan(2), reason: 'लंबा नोट कई पन्नों में');
      expect(rd().page, 0);
      expect(find.byType(ListView), findsNothing, reason: 'ऊपर-नीचे वाली लंबी सूची नहीं');
      expect(find.text('1 / $n'), findsOneWidget);
      // दौर 2: नीचे पिछला/अगला बटन नहीं, पतली पन्ना-रेखा है
      expect(find.byKey(const ValueKey('reader_next')), findsNothing);
      expect(find.byKey(const ValueKey('reader_prev')), findsNothing);
      expect(find.byKey(const ValueKey('reader_page_line')), findsOneWidget);
      expect(t.getSize(find.byKey(const ValueKey('reader_page_line'))).height, lessThanOrEqualTo(PagedReader.navHeight));
      // स्वाइप → आगे
      await t.fling(find.byKey(const ValueKey('reader_pages')), const Offset(-300, 0), 1200);
      await settle(t);
      expect(rd().page, 1);
      expect(ns.scrolled, closeTo(1 / (n - 1), 1e-6));
      // दाएँ हिस्से पर टैप → आगे, बाएँ → पीछे (बीच में "रफ़ / नोट्स" का हत्था है)
      final r = t.getRect(find.byKey(const ValueKey('reader_pages')));
      await t.tapAt(Offset(r.right - 12, r.top + r.height * .25));
      await settle(t);
      expect(rd().page, 2);
      await t.tapAt(Offset(r.left + 12, r.center.dy));
      await settle(t);
      expect(rd().page, 1);
      // स्वाइप
      await t.fling(find.byKey(const ValueKey('reader_pages')), const Offset(-300, 0), 1200);
      await settle(t);
      expect(rd().page, 2);
      expect(t.takeException(), isNull);
      // नाप बड़ा → पन्ने बढ़ें, जगह लगभग वही
      await t.tap(find.byKey(const ValueKey('read_bigger')));
      await _wait(t);
      expect(rd().pages, greaterThanOrEqualTo(n));
      expect(rd().page, greaterThan(0), reason: 'शुरू पर न लौटे');
      expect(t.takeException(), isNull);
      // आख़िरी पन्ना = 100%
      rd().goTo(rd().pages - 1, animate: false);
      await settle(t);
      expect(ns.scrolled, 1.0);
      // आख़िरी पन्ने पर दाएँ टैप — कुछ नहीं टूटता; बाएँ स्वाइप से पीछे
      final r2 = t.getRect(find.byKey(const ValueKey('reader_pages')));
      await t.tapAt(Offset(r2.right - 12, r2.top + r2.height * .25));
      await settle(t);
      expect(rd().page, rd().pages - 1);
      await t.fling(find.byKey(const ValueKey('reader_pages')), const Offset(300, 0), 1200);
      await settle(t);
      expect(rd().page, rd().pages - 2);
      await teardown(t);
    });
  }

  testWidgets('दोबारा खोलने पर वहीं से', (t) async {
    phone(t, w: 360, h: 800);
    final st = await seeded(t);
    final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
    await _wait(t);
    t.state<PagedReaderState>(find.byType(PagedReader)).goTo(2, animate: false);
    await settle(t);
    await t.pumpWidget(const SizedBox());
    await settle(t);
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
    await _wait(t);
    expect(t.state<PagedReaderState>(find.byType(PagedReader)).page, 2);
    await teardown(t);
  });
}
