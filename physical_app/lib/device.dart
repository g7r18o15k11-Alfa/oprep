import 'package:flutter/services.dart';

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
