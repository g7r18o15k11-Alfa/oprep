// v0.4 (निदेशक): नोट्स-पाठक के ऊपर [ALFA स्टडी नोट्स] [NCERT नोट्स] — 320 dp पर पूरा लेबल, चुनाव याद, ग़ैर-मौजूद स्रोत पर toast।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/notes.dart';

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
  for (final lang in ['hi', 'en']) {
    testWidgets('$lang 320×640: दोनों बटन पूरे, NCERT चुनना याद रहे', (t) async {
      phone(t, w: 320, h: 640);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: m.topicById['history-1-1']!)));
      await _wait(t);
      expect(find.byKey(const ValueKey('note_src_alfa')), findsOneWidget);
      expect(find.byKey(const ValueKey('note_src_ncert')), findsOneWidget);
      // 24 दिसं: 320 पर वही पूरा लेबल दो पंक्तियों में ("ALFA / स्टडी नोट्स"), ताकि अक्षर पढ़े जाएँ
      Finder label(String k) => find.byWidgetPredicate((w) => w is Text && w.data?.replaceAll('\n', ' ') == st.s.t(k));
      expect(label('ns_alfa'), findsWidgets);
      expect(label('ns_ncert'), findsOneWidget);
      expect(st.noteSource, 'alfa');
      final state = t.state<NotesScreenState>(find.byType(NotesScreen));
      expect(state.ncertRefs, isNotEmpty, reason: 'history-1-1 → HIS-ANC-03 का NCERT नोट');
      await t.tap(find.byKey(const ValueKey('note_src_ncert')));
      await _wait(t);
      expect(st.noteSource, 'ncert');
      expect(state.source, 'ncert');
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('note_src_alfa')));
      await _wait(t);
      expect(st.noteSource, 'alfa');
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }

  testWidgets('NCERT नोट न हो: बटन धुँधला "उपलब्ध नहीं", छूने पर toast, ALFA बना रहे', (t) async {
    phone(t, w: 320, h: 640);
    final st = await seeded(t);
    final m = st.repo.manifestIfLoaded('sipahi')!;
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: m.topicById['misc-4-5']!)));
    await _wait(t);
    expect(find.text(st.s.t('ns_na')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('note_src_ncert')));
    await t.pump();
    expect(find.text(st.s.t('ns_no_ncert')), findsOneWidget);
    expect(st.noteSource, 'alfa');
    expect(t.takeException(), isNull);
    await teardown(t);
  });
}
