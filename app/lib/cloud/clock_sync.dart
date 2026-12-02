// v0.3.6 घड़ी-मिलान (निदेशक: "दोनों फ़ोन पर एक ही प्रश्न एक ही पल में")।
//
// हर फ़ोन की घड़ी मिनटों आगे-पीछे हो सकती है, इसलिए लाइव मैच का हर पल (3-2-1, हर प्रश्न, उत्तर-दिखाना) सर्वर के
// समय पर तय होता है। फ़ोन अपना अंतर (offset = सर्वर − फ़ोन) NTP जैसे नापता है:
//   t0 = भेजने से पहले फ़ोन का समय, T = सर्वर ने लिखते समय जो समय डाला (serverTimestamp), t1 = सर्वर की "हाँ" आने का समय।
//   offset ≈ T − (t0 + t1) / 2, और ग़लती अधिकतम (t1 − t0) / 2।
// कई नमूने लेकर सबसे छोटे round-trip वाला चुना जाता है (उसमें जाने-आने का असमान समय सबसे कम असर करता है)।
// फ़ोन का समय "monotonic" (Stopwatch) से — फ़ोन की घड़ी बीच में बदल जाए तो भी गिनती नहीं बिगड़ती।
import 'dart:async';

/// फ़ोन का अपना (एक-सा बढ़ता) समय, ms में
typedef LocalNow = int Function();

/// एक बार की नाप
class ClockSample {
  const ClockSample(this.t0, this.t1, this.server);
  final int t0, t1, server;
  int get rtt => t1 - t0;

  /// सर्वर − फ़ोन (बीच वाले पल पर)
  int get offset => server - ((t0 + t1) ~/ 2);
}

/// नमूनों से offset — शुद्ध (टेस्ट योग्य)
class ClockSync {
  ClockSync({this.keep = 16});
  final int keep;
  final List<ClockSample> _s = [];

  List<ClockSample> get samples => List.unmodifiable(_s);
  bool get ready => _s.isNotEmpty;

  void add(ClockSample s) {
    if (s.rtt < 0 || s.rtt > 30000) return; // बेतुका (बहुत धीमा नेटवर्क) — न लें
    _s.add(s);
    if (_s.length > keep) _s.removeAt(0);
  }

  /// "मैं हूँ" जैसी दूसरी लिखावटों से मिला नमूना — पहले से भरोसेमंद अनुमान से बहुत अलग हो तो (ग़लत जोड़ी) न लें
  bool addIfPlausible(ClockSample s) {
    final b = best;
    if (b != null && (s.offset - b.offset).abs() > s.rtt + b.rtt + 1000) return false;
    add(s);
    return true;
  }

  void clear() => _s.clear();

  /// सबसे छोटे round-trip वाला नमूना (बराबर हों तो नया)
  ClockSample? get best {
    ClockSample? b;
    for (final x in _s) {
      if (b == null || x.rtt <= b.rtt) b = x;
    }
    return b;
  }

  /// सर्वर − फ़ोन (ms); नमूना न हो तो 0
  int get offsetMs => best?.offset ?? 0;

  /// अधिकतम ग़लती (ms) — round-trip का आधा
  int get errorMs => (best?.rtt ?? 0) ~/ 2;

  int serverNow(int local) => local + offsetMs;
  int localAt(int server) => server - offsetMs;
}

/// असली फ़ोन का monotonic समय (शुरुआत = उस पल की दीवार-घड़ी)
class MonoClock {
  MonoClock() : _base = DateTime.now().millisecondsSinceEpoch;
  final int _base;
  final Stopwatch _sw = Stopwatch()..start();
  int now() => _base + _sw.elapsedMilliseconds;
}

/// एक नाप: सर्वर पर serverTimestamp लिखें, "हाँ" आते ही [onAck] बुलाएँ, फिर लिखा हुआ सर्वर-समय (ms) लौटाएँ
typedef ClockProbe = Future<int> Function(void Function() onAck);

/// नापने वाला (DocStore/Firestore से जुड़ा probe ऊपर से आता है)
class ClockSyncService {
  ClockSyncService({required this.probe, required this.localNow, ClockSync? sync}) : sync = sync ?? ClockSync();
  final ClockProbe probe;
  final LocalNow localNow;
  final ClockSync sync;
  int? _lastAt;
  Future<void>? _running;

  /// [samples] नमूने (एक के बाद एक)। कोई विफल हो तो बाकी चलते हैं।
  Future<void> measure({int samples = 6}) => _running ??= _measure(samples).whenComplete(() => _running = null);

  Future<void> _measure(int samples) async {
    for (var i = 0; i < samples; i++) {
      final t0 = localNow();
      int? t1;
      try {
        final server = await probe(() => t1 = localNow());
        sync.add(ClockSample(t0, t1 ?? localNow(), server));
      } catch (_) {
        // नेटवर्क नहीं — जितने मिले उतने ही
      }
    }
    _lastAt = localNow();
  }

  /// मैच से पहले: 2 मिनट से पुराना / कोई नमूना नहीं → फिर से नापें
  Future<void> ensure({int samples = 6, Duration maxAge = const Duration(minutes: 2)}) async {
    final at = _lastAt;
    if (sync.ready && at != null && localNow() - at < maxAge.inMilliseconds) return;
    await measure(samples: samples);
  }

  int serverNow() => sync.serverNow(localNow());
  int localAt(int server) => sync.localAt(server);
}
