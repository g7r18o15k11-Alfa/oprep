import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/run_settings.dart';
import 'package:oprep_physical/src/run_sounds.dart';
import 'package:oprep_physical/src/screens/run_watch_screen.dart';

class Gps implements RunLocationSource {
  Gps([this.access = LocationAccess.granted]);
  LocationAccess access;
  LocationAccess? afterAsking;
  final ctl = StreamController<RunFix>.broadcast();
  final modes = <bool>[];
  @override
  Future<LocationAccess> check() async => access;
  @override
  Future<LocationAccess> request() async => access = afterAsking ?? access;
  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) {
    modes.add(foreground);
    return ctl.stream;
  }

  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

class Voice implements RunVoice {
  final said = <String>[];
  int stops = 0;
  @override
  Future<String> init(String lang) async => lang;
  @override
  Future<void> speak(String text) async => said.add(text);
  @override
  Future<void> stop() async => stops++;
}

class Sounds extends RunSounds {
  final played = <String>[];
  @override
  Future<void> prepare() async {}
  @override
  Future<void> play(RunSound x) async => played.add(x.name);
  @override
  Future<void> dispose() async {}
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  test('the three sounds are in the package, small and at 22 kHz', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final x in RunSound.values) {
      final d = await rootBundle.load('packages/oprep_physical/assets/sounds/${x.name}.wav');
      expect(d.lengthInBytes, inInclusiveRange(5000, 60000));
      expect(d.getUint32(24, Endian.little), 22050);
    }
  });

  for (final on in [true, false]) {
    testWidgets('voice $on: beep 3-2-1, gun, bells at the line; reset gives a watch at zero and saves nothing', (t) async {
      var ms = 0, m = 0.0;
      final gps = Gps(), voice = Voice(), sounds = Sounds(), saved = <RunSession>[];
      Future<void> fix() async {
        gps.ctl.add(RunFix(lat: 25.6 + m / 111195.0802, lon: 87.9, accuracy: 4));
        await t.pump(const Duration(milliseconds: 1));
      }

      Future<void> go(double to, double speed) async {
        while (m < to) {
          ms += 1000;
          m += speed;
          await fix();
        }
      }

      await t.pumpWidget(MaterialApp(
          home: MediaQuery(
        data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
        child: RunWatchScreen(
            exam: PetExam.sipahi,
            gender: PetGender.male,
            lang: 'hi',
            settings: RunSettings(voice: on, track: false),
            locationSource: gps,
            voice: voice,
            sounds: sounds,
            onSaved: saved.add,
            clock: () => Duration(milliseconds: ms)),
      )));
      await t.pump();
      await fix();
      await t.pump();
      Future<void> start() async {
        await t.tap(_key('rd_start'));
        await t.pump();
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(seconds: 1));
        }
      }

      await start();
      expect(sounds.played, on ? ['beep', 'beep', 'beep', 'gun'] : isEmpty);
      expect(_key('rw_exam'), findsOneWidget);
      await go(300, 5);
      await t.tap(_key('rw_reset'));
      await t.pumpAndSettle();
      expect(_key('rw_reset_ask'), findsOneWidget);
      await t.tap(find.descendant(of: _key('rw_reset_ask'), matching: find.text('रीसेट')));
      await t.pumpAndSettle();
      expect(_key('rd_start'), findsOneWidget);
      expect((saved.length, t.state<RunWatchScreenState>(find.byType(RunWatchScreen)).watch.value.sec), (0, 0.0));
      sounds.played.clear();
      m = 0;
      await fix();
      await start();
      await go(1650, 5);
      await t.pump();
      expect(sounds.played, on ? ['beep', 'beep', 'beep', 'gun', 'finish'] : isEmpty);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 100));
    });
  }
}
