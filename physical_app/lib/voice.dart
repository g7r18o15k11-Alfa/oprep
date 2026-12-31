// दो आवाज़ें: फ़ोन की अपनी (flutter_tts: अभ्यास सहेजने पर नतीजे का वाक्य) और रिकॉर्ड किया हुआ मार्गदर्शन (assets/voice)।
// दोनों कभी साथ नहीं बोलतीं; पन्ना बदलते या ऐप पीछे जाते ही चुप। दौड़ के कोच की आवाज़ package की अपनी है।
// app/lib/core/tts.dart, voice_guide.dart और widgets/voice_button.dart का छोटा रूप।
import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'device.dart';
import 'ui.dart';

class Speaker {
  /// टेस्ट में बदला जा सकता है
  static Speaker instance = Speaker();
  FlutterTts? _tts;

  Future<void> speak(String text, String lang) async {
    try {
      await Guide.instance.stop();
      final t = _tts ??= FlutterTts();
      await t.stop();
      final loc = lang == 'en' ? 'en-IN' : 'hi-IN';
      if (await t.isLanguageAvailable(loc) != true) return;
      await t.setLanguage(loc);
      await t.setSpeechRate(.45);
      await t.speak(text.replaceAll('·', ', ').replaceAll('—', ', '));
    } catch (_) {/* फ़ोन में आवाज़ नहीं */}
  }

  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}

/// एक समय में एक क्लिप
class Guide extends ChangeNotifier {
  static Guide instance = Guide();

  /// अपने-आप बोलना टेस्ट में बंद
  static bool autoPlay = !Platform.environment.containsKey('FLUTTER_TEST');

  AudioPlayer? _p;
  StreamSubscription<void>? _sub;
  String? _current;
  bool isPlaying(String id) => _current == id;

  void _set(String? id) {
    if (_current == id) return;
    _current = id;
    notifyListeners();
  }

  Future<void> play(String id, String lang) async {
    await Speaker.instance.stop();
    _set(id);
    try {
      final p = _p ??= AudioPlayer(playerId: 'alfa_physical_guide');
      _sub ??= p.onPlayerComplete.listen((_) => _set(null));
      await p.stop();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(AudioContext(
        android: const AudioContextAndroid(contentType: AndroidContentType.speech, usageType: AndroidUsageType.media, audioFocus: AndroidAudioFocus.gainTransientMayDuck),
      ));
      if (_current != id) return; // इस बीच रोक दिया
      await p.play(AssetSource('voice/$lang/$id.mp3'), volume: 1);
    } catch (_) {
      _set(null);
    }
  }

  Future<void> stop() async {
    if (_current == null) return;
    _set(null);
    try {
      await _p?.stop();
    } catch (_) {}
  }
}

void hush() {
  unawaited(Speaker.instance.stop());
  unawaited(Guide.instance.stop());
}

/// नया पूरा पन्ना खुलते और कुछ भी बंद होते ही आवाज़ बंद
class HushObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && previousRoute != null) hush();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => hush();
}

/// 🔊 इस पन्ने का मार्गदर्शन; पहली बार पन्ना खुलने पर एक बार अपने-आप (आवाज़ बंद या फ़ोन silent हो तो नहीं)
class GuideButton extends StatefulWidget {
  const GuideButton(this.id, {super.key = const ValueKey('voice_replay')});
  final String id;
  @override
  State<GuideButton> createState() => _GuideButtonState();
}

class _GuideButtonState extends State<GuideButton> {
  Timer? _t;

  bool get _visible => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  void initState() {
    super.initState();
    if (!Guide.autoPlay) return;
    _t = Timer(const Duration(milliseconds: 700), () async {
      if (!_visible) return;
      final st = AppScope.read(context);
      if (!st.sound || st.heard.contains(widget.id) || await Device.silent() || !_visible) return;
      st.markHeard(widget.id);
      await Guide.instance.play(widget.id, st.lang);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return ListenableBuilder(
      listenable: Guide.instance,
      builder: (context, _) {
        final on = Guide.instance.isPlaying(widget.id);
        return Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Center(
            child: BoxIcon(
              icon: on ? Icons.stop_rounded : Icons.volume_up_rounded,
              label: on ? st.s('रोकें', 'Stop') : st.s('मार्गदर्शन सुनें', 'Hear the guide'),
              tone: on ? G.green : null,
              onTap: () => unawaited(on ? Guide.instance.stop() : Guide.instance.play(widget.id, st.lang)),
            ),
          ),
        );
      },
    );
  }
}
