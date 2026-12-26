import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// 25 दिसं 2026 (निदेशक, v0.5.7 फ़ोन-जाँच: "भाषा बदलने पर केवल ऊपर का शीर्षक बदलता है", "A− से अक्षर छोटे नहीं होते")।
///
/// जड़: पन्ना बनते समय (initState/build के भीतर) कोई भंडार `notifyListeners()` बुला दे तो debug में साफ़ त्रुटि आती है, पर
/// release में चुपचाप AppScope "बनना बाकी" की सूची से छूट जाता है और फिर **कभी** नहीं बनता: उसके बाद भाषा, अक्षर का नाप, सिक्के
/// बदलते हैं पर कोई खुला पन्ना नहीं बदलता (केवल वह हिस्सा, जो किसी और वजह से बने)। ऐप बंद करके खोलने तक यही रहता है।
///
/// इलाज: frame बनते समय आया इशारा उसी frame के तुरंत बाद दिया जाता है (कई हों तो एक ही बार)। ऐप के हर ChangeNotifier पर लगाओ।
mixin SafeNotifier on ChangeNotifier {
  bool _queued = false;
  bool _gone = false;

  static bool get _building {
    try {
      return SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks;
    } catch (_) {
      return false; // शुद्ध-Dart टेस्ट: binding ही नहीं
    }
  }

  @override
  void notifyListeners() {
    if (!_building) return super.notifyListeners();
    if (_queued) return;
    _queued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!_gone) super.notifyListeners();
    });
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
