// v0.3.4 (निदेशक): वन-लाइनर/प्रश्न की आवाज़ अगला प्रश्न आने, स्क्रीन या टैब बदलने पर बंद हो।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/tts.dart';

void main() {
  late FakeSpeaker fake;
  setUp(() {
    fake = FakeSpeaker();
    Speaker.instance = fake;
  });

  testWidgets('नई स्क्रीन खुलने और बंद होने पर आवाज़ रुकती है; शीट खुलने पर नहीं', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        navigatorObservers: [SpeechStopObserver()],
        home: const Scaffold(body: Text('home')),
      ),
    );
    final before = fake.stops;

    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('screen 2'))));
    await t.pumpAndSettle();
    expect(fake.stops, before + 1, reason: 'नई पूरी स्क्रीन');

    showModalBottomSheet<void>(context: nav.currentContext!, builder: (_) => const Text('sheet'));
    await t.pumpAndSettle();
    expect(fake.stops, before + 1, reason: 'शीट खुलने पर नहीं');

    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(fake.stops, before + 2, reason: 'शीट बंद होने पर');

    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(fake.stops, before + 3, reason: 'स्क्रीन से वापस आने पर');
  });
}
