// Platform services behind small interfaces so screens can be tested with fakes.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';

import 'models.dart';
import 'run_tracker.dart';

enum LocationAccess { granted, denied, deniedForever, serviceOff, unsupported }

/// Supplies GPS fixes for the running watch.
abstract class RunLocationSource {
  /// Current state without showing a prompt.
  Future<LocationAccess> check();

  /// Shows the system "while using the app" prompt if needed.
  Future<LocationAccess> request();

  /// GPS fixes. With [foreground] = true (during a run) Android shows a foreground-service
  /// notification so tracking keeps going with the screen off.
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName});

  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}

/// Real implementation using package:geolocator (foreground location only; no background permission).
class GeolocatorRunSource implements RunLocationSource {
  const GeolocatorRunSource();

  @override
  Future<LocationAccess> check() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
      return _map(await Geolocator.checkPermission());
    } catch (_) {
      return LocationAccess.unsupported;
    }
  }

  @override
  Future<LocationAccess> request() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      return _map(p);
    } catch (_) {
      return LocationAccess.unsupported;
    }
  }

  LocationAccess _map(LocationPermission p) => switch (p) {
        LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        LocationPermission.denied => LocationAccess.denied,
        LocationPermission.unableToDetermine => LocationAccess.unsupported,
      };

  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) {
    final LocationSettings settings;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: foreground
            ? ForegroundNotificationConfig(
                notificationTitle: notificationTitle,
                notificationText: notificationText,
                notificationChannelName: channelName,
                enableWakeLock: true,
                setOngoing: true,
              )
            : null,
      );
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.best,
        activityType: ActivityType.fitness,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: foreground,
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0);
    }
    return Geolocator.getPositionStream(locationSettings: settings)
        .map((p) => RunFix(lat: p.latitude, lon: p.longitude, accuracy: p.accuracy));
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }

  @override
  Future<void> openLocationSettings() async {
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {}
  }
}

/// What only the phone itself can do for a run; the host brings it. Every part may be missing.
class RunPhone {
  const RunPhone();

  /// Two presses of a volume button finish the run, also with the screen off.
  bool get volumeFinish => false;

  /// From now on two presses call [onPress]; null = the buttons are only for the volume again.
  void armFinish(VoidCallback? onPress) {}

  /// false = Android may stop the run in the pocket to save battery, and the runner was not asked yet.
  Future<bool> batteryFree() async => true;

  /// Android's own yes/no window for it.
  Future<void> askBattery() async {}

  /// The run so far, every few seconds: if the app is killed in the middle, it is not lost. null = the run is over.
  void keep(RunSession? run) {}
}

/// Speaks run updates.
abstract class RunVoice {
  /// Prepares the engine; returns the language actually used ('hi' or 'en').
  Future<String> init(String lang);
  Future<void> speak(String text);
  Future<void> stop();
}

/// A voice that knows how long it needs for a line.
abstract interface class TimedRunVoice implements RunVoice {
  /// null = not known (the phone's own voice): the coach estimates it.
  int? lineMs(String text);
}

/// flutter_tts implementation. Falls back to English if the phone has no Hindi voice. Never throws.
class TtsRunVoice implements RunVoice {
  TtsRunVoice();
  final FlutterTts _tts = FlutterTts();
  bool _ok = false;

  @override
  Future<String> init(String lang) async {
    try {
      var use = lang;
      if (lang == 'hi') {
        final avail = await _tts.isLanguageAvailable('hi-IN');
        if (avail != true) use = 'en';
      }
      await _tts.setLanguage(use == 'hi' ? 'hi-IN' : 'en-IN');
      await _tts.setSpeechRate(0.5);
      _ok = true;
      return use;
    } catch (_) {
      _ok = false;
      return lang;
    }
  }

  @override
  Future<void> speak(String text) async {
    if (!_ok) return;
    try {
      await _tts.speak(text, focus: true); // music gets quieter, it does not stop
    } catch (_) {}
  }

  /// Says [text] (the runner's name before a recorded line) and returns when it is over, at the latest after [max].
  Future<void> speakAndWait(String text, {Duration max = const Duration(milliseconds: 2200)}) async {
    if (!_ok) return;
    final done = Completer<void>(), clock = Stopwatch()..start();
    void end() => done.isCompleted ? null : done.complete();
    try {
      _tts.setCompletionHandler(end);
      _tts.setCancelHandler(end);
      _tts.setErrorHandler((_) => end());
      await _tts.speak(text, focus: true).timeout(max);
      // a host that set awaitSpeakCompletion (the plugin has one switch for the whole app) has waited already
      if (clock.elapsedMilliseconds > 350) return;
      await done.future.timeout(max - clock.elapsed);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Silent voice (tests or when the user switches voice off).
class SilentRunVoice implements RunVoice {
  const SilentRunVoice();
  @override
  Future<String> init(String lang) async => lang;
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stop() async {}
}
