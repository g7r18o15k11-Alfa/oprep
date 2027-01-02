import 'dart:io';

import 'package:alfa_physical/version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kAppVersion = pubspec.yaml का version', () {
    final v = RegExp(r'^version:\s*([^\s+]+)\+\d+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(kAppVersion, v);
  });

  test('manifest: केवल ज़रूरी अनुमतियाँ, इंटरनेट नहीं', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final all = RegExp(r'<uses-permission android:name="([^"]+)"([^>]*)/>').allMatches(m);
    final asked = {for (final x in all) if (!x.group(2)!.contains('remove')) x.group(1)!.split('.').last};
    expect(asked, {'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_LOCATION', 'WAKE_LOCK', 'POST_NOTIFICATIONS', 'REQUEST_IGNORE_BATTERY_OPTIMIZATIONS'});
    final removed = {for (final x in all) if (x.group(2)!.contains('remove')) x.group(1)!.split('.').last};
    expect(removed, contains('INTERNET'));
  });
}
