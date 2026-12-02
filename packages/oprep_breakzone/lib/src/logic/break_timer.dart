/// ब्रेक की उलटी गिनती — दीवार-घड़ी (wall clock) पर आधारित, ताकि फ़ोन धीमा हो या
/// ऐप कुछ देर पीछे चला जाए तब भी 5 मिनट ठीक 5 मिनट रहें।
class BreakCountdown {
  BreakCountdown({required this.total, required this.startedAt});

  final Duration total;
  final DateTime startedAt;

  Duration elapsed(DateTime now) {
    final e = now.difference(startedAt);
    if (e.isNegative) return Duration.zero;
    return e > total ? total : e;
  }

  Duration remaining(DateTime now) => total - elapsed(now);

  bool isDone(DateTime now) => remaining(now) == Duration.zero;

  /// 0.0 (शुरू) से 1.0 (पूरा)।
  double progress(DateTime now) =>
      total.inMilliseconds == 0 ? 1 : elapsed(now).inMilliseconds / total.inMilliseconds;

  /// "04:59" — बचे सेकंड ऊपर की ओर गोल (ताकि 0:00 सिर्फ़ अंत में दिखे)।
  static String format(Duration d) {
    final secs = (d.inMilliseconds / 1000).ceil().clamp(0, 359999);
    final m = secs ~/ 60;
    final s = secs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
