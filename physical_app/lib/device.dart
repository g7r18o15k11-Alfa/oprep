import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter/services.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'store.dart';

/// Android की वे दो बातें जो किसी plugin में नहीं (MainActivity.kt)। टेस्ट/पुराने फ़ोन पर चुपचाप कुछ नहीं।
abstract final class Device {
  static const channel = MethodChannel('alfa_physical/device');

  static Future<void> requestNotifications() async {
    try {
      await channel.invokeMethod<bool>('requestNotifications');
    } catch (_) {}
  }

  /// WhatsApp, ब्राउज़र या डायलर खोलना। false = फ़ोन में खोलने वाला ऐप नहीं।
  static Future<bool> open(String uri) async {
    try {
      return await channel.invokeMethod<bool>('open', uri) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> silent() async {
    try {
      return await channel.invokeMethod<bool>('silent') ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// दौड़ के समय फ़ोन से मदद: Volume बटन से फ़िनिश, बैटरी की छूट, और चलती दौड़ की प्रति (MainActivity.kt, FinishKeys.kt)
class AppPhone extends RunPhone {
  AppPhone(this.store) {
    Device.channel.setMethodCallHandler((c) async {
      if (c.method == 'finishKey') _onFinish?.call();
    });
  }
  final Store store;
  VoidCallback? _onFinish;

  @override
  bool get volumeFinish => true;

  @override
  void armFinish(VoidCallback? onPress) {
    _onFinish = onPress;
    Device.channel.invokeMethod<bool>('armFinish', onPress != null).then((_) {}, onError: (_) {});
  }

  /// एक ही बार पूछना है
  @override
  Future<bool> batteryFree() async {
    if (store.prefs.getBool(Store.batteryKey) ?? false) return true;
    try {
      return await Device.channel.invokeMethod<bool>('batteryFree') ?? true;
    } catch (_) {
      return true;
    } finally {
      unawaited(store.prefs.setBool(Store.batteryKey, true));
    }
  }

  @override
  Future<void> askBattery() async {
    try {
      await Device.channel.invokeMethod<bool>('askBattery');
    } catch (_) {}
  }

  @override
  void keep(RunSession? run) => unawaited(run == null ? store.remove(Store.liveKey) : store.write(Store.liveKey, run.toJson()));
}
