import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/master/master_models.dart';

void main() {
  test('MasterNote: अंग्रेज़ी प्रति हो तो mdEn, वरना null', () {
    final a = MasterNote.fromJson({'id': 'ncert-X', 'kind': 'ncert', 'title': 't', 'md': 'हिं', 'md_en': 'Eng'});
    final b = MasterNote.fromJson({'id': 'ncert-Y', 'kind': 'ncert', 'title': 't', 'md': 'हिं'});
    expect(a.mdEn, 'Eng');
    expect(b.mdEn, isNull);
  });
}
