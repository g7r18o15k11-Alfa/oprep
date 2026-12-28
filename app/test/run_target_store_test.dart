// रनिंग घड़ी का चुना लक्ष्य: इसी फ़ोन में सहेजा जाता है, पुराना और ख़राब डेटा भी खुलता है, और पन्ने तक पहुँचता है।
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/core/physical_store.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/integrations.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('लक्ष्य सहेजना और दोबारा पढ़ना; पुराना JSON; ख़राब मान', () async {
    SharedPreferences.setMockInitialValues({});
    final store = Store(await SharedPreferences.getInstance());
    store.write(PhysicalStore.key, {'pet': [], 'runs': [], 'weights': [], 'records': [], 'body': null, 'notif': true, 'coachName': 'मनोज'});
    final a = PhysicalStore(store)..load();
    expect(a.runTargets, isEmpty);
    a
      ..setRunTarget('sipahi_male', 320)
      ..setRunTarget('homeguard_male', 345)
      ..setRunTarget('sipahi_male', 340);
    final b = PhysicalStore(store)..load();
    expect(b.runTargets, {'sipahi_male': 340, 'homeguard_male': 345});
    expect(b.coachName, 'मनोज');
    b.reset();
    expect(b.runTargets, isEmpty);
    store.write(PhysicalStore.key, {'runTargets': {'sipahi_male': 'x', 'daroga_male': 375}});
    expect((PhysicalStore(store)..load()).runTargets, {'daroga_male': 375});
    store.write(PhysicalStore.key, {'runTargets': 5});
    expect((PhysicalStore(store)..load()).runTargets, isEmpty);
  });

  testWidgets('पन्ना लक्ष्य भेजता है और बदला हुआ सहेजता है', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => true);
    final st = await seeded(t, lang: 'hi');
    await t.pumpWidget(app(st, const PhysicalScreen()));
    await settle(t);
    PhysicalHome home() => t.widget<PhysicalHome>(find.byType(PhysicalHome));
    expect(home().runTargets, isEmpty);
    home().onRunTargetChanged!('sipahi_male', 320);
    await settle(t);
    expect(home().runTargets, {'sipahi_male': 320});
    expect(st.physical.runTargets, {'sipahi_male': 320});
    await teardown(t);
  });
}
