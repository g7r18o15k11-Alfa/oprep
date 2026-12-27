// रनिंग कोच का नाम: इसी फ़ोन में सहेजा जाता है, पुराना डेटा भी खुलता है, और पन्ना सही नाम भेजता है।
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/physical_store.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/integrations.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('नाम सहेजना और दोबारा पढ़ना; पुराना JSON; backup में नहीं', () async {
    SharedPreferences.setMockInitialValues({});
    final store = Store(await SharedPreferences.getInstance());
    // नाम से पहले का सहेजा डेटा
    store.write(PhysicalStore.key, {'pet': [], 'runs': [], 'weights': [], 'records': [], 'body': null, 'notif': true, 'petExam': 'daroga'});
    final a = PhysicalStore(store)..load();
    expect(a.coachName, isNull);
    expect(a.petExam, 'daroga');
    a.setCoachName('मनोज');
    final b = PhysicalStore(store)..load();
    expect(b.coachName, 'मनोज');
    expect(b.petExam, 'daroga');
    expect(b.notifAsked, isTrue);
    b.setCoachName(''); // जान-बूझकर ख़ाली: बिना नाम
    expect((PhysicalStore(store)..load()).coachName, '');
    b.reset();
    expect(b.coachName, isNull);
    expect(Store.backupKeys, isNot(contains(PhysicalStore.key)));
  });

  testWidgets('पन्ना: प्रोफ़ाइल के नाम का पहला शब्द, फिर छात्र का बदला हुआ', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => true);
    final st = await seeded(t, lang: 'hi');
    st.profile.name = '  मनोज कुमार ';
    await t.pumpWidget(app(st, const PhysicalScreen()));
    await settle(t);
    PhysicalHome home() => t.widget<PhysicalHome>(find.byType(PhysicalHome));
    expect(home().coachName, 'मनोज');
    home().onCoachNameChanged!('रानी');
    await settle(t);
    expect(home().coachName, 'रानी');
    expect(st.physical.coachName, 'रानी');
    expect(st.profile.name, '  मनोज कुमार ', reason: 'प्रोफ़ाइल का नाम नहीं बदलता');
    st.physical.reset();
    st.profile.name = ' ';
    await t.pumpWidget(app(st, const PhysicalScreen(key: ValueKey('again'))));
    await settle(t);
    expect(home().coachName, isNull);
    await teardown(t);
  });
}
