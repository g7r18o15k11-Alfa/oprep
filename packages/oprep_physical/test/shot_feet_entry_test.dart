// Boss, 1 Jan 2027: shot put in feet only, 20 = 20+ = 25 marks; digits typed on in the minutes go to the seconds.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

void main() {
  test('सिपाही गोला: 20 डालने पर 25 अंक', () {
    final r = PetEngine.rules(PetExam.sipahi, PetGender.male).rule(PetEvent.shotPut)!;
    expect([for (final ft in [15, 16, 17, 18, 19, 20, 21]) PetEngine.scoreEvent(r, ft * 12).marks], [0, 9, 13, 17, 21, 25, 25]);
  });

  testWidgets('मिनट के खाने से बचे अंक सेकंड में जाते हैं; 59 से ऊपर सेकंड नहीं', (t) async {
    t.view.physicalSize = const Size(390, 1500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    PetTestEntry? saved;
    await t.pumpWidget(MaterialApp(
        theme: physicalTheme(),
        home: PetEntryScreen(exam: PetExam.sipahi, gender: PetGender.male, lang: 'hi', date: DateTime(2027, 1, 1), onSave: (e) => saved = e)));
    final f = find.byType(TextField);
    String at(int i) => t.widget<TextField>(f.at(i)).controller!.text;
    for (final (typed, min, sec) in [('520', '5', '20'), ('5', '5', ''), ('545', '5', '45'), ('5:07', '5', '07')]) {
      await t.enterText(f.at(0), '');
      await t.enterText(f.at(1), '');
      await t.enterText(f.at(0), typed);
      await t.pump();
      expect((at(0), at(1)), (min, sec), reason: typed);
    }
    // अंक-दर-अंक: 5 के बाद कर्सर अपने-आप सेकंड पर
    await t.enterText(f.at(1), '');
    await t.enterText(f.at(0), '');
    await t.showKeyboard(f.at(0));
    await t.enterText(f.at(0), '5');
    await t.pump();
    expect(t.widget<TextField>(f.at(1)).focusNode!.hasFocus, isTrue);
    await t.enterText(f.at(1), '59');
    expect(at(1), '59');
    await t.enterText(f.at(1), '75');
    expect(int.tryParse(at(1)) ?? 0, lessThan(60));
    await t.enterText(f.at(1), '20');
    await t.enterText(f.last, '20');
    await t.pump();
    await t.tap(find.text('सहेजें'));
    await t.pump();
    expect((saved!.results.runSeconds, saved!.results.shotPutInches), (320, 240));
  });
}
