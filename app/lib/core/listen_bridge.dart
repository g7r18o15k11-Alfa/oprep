import 'dart:async';

import 'package:flutter/services.dart';

/// वन-लाइनर सुनना स्क्रीन बंद होने पर भी (Android: ListenService.kt)। बोलता फ़ोन का TTS है और क्रम पन्ना चलाता है; यहाँ से केवल
/// foreground service चलती/बंद होती है और सूचना, ब्लूटूथ या फ़ोन-कॉल के आदेश ('play' | 'pause' | 'next' | 'stop') आते हैं।
class ListenBridge {
  ListenBridge._();
  static const channel = MethodChannel('oprep/listen');

  /// service चालू है (सुना जा रहा है या सूचना से रुका है) — तब ऐप पीछे जाने पर आवाज़ नहीं काटी जाती
  static bool active = false;
  static void Function(String cmd)? _onCmd;

  static Future<void> _call(String m, [Map<String, Object?>? a]) async {
    try {
      await channel.invokeMethod<bool>(m, a);
    } catch (_) {/* पुराना Android / टेस्ट: स्क्रीन चालू रहते सुनना फिर भी चलता है */}
  }

  static void start({required String title, required String text, required Map<String, String> labels, required void Function(String cmd) onCmd}) {
    _onCmd = onCmd;
    channel.setMethodCallHandler((c) async {
      if (c.method == 'cmd') _onCmd?.call('${c.arguments}');
    });
    final m = active ? 'update' : 'start';
    active = true;
    unawaited(_call(m, {'title': title, 'text': text, 'labels': labels, 'playing': true}));
  }

  static void paused() {
    if (active) unawaited(_call('update', {'playing': false}));
  }

  static void stop() {
    _onCmd = null;
    if (!active) return;
    active = false;
    unawaited(_call('stop'));
  }
}
