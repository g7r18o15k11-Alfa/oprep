import '../core/progress.dart';

/// 27 दिसं 2026 (निदेशक): MCQ का समय और संगीत, विषय के हिसाब से याद। `ArcadeProgress.best` में ही रहते हैं
/// (FallRules की रफ़्तार की तरह), इसलिए अलग भंडार नहीं।
class McqPrefs {
  McqPrefs._();

  /// चुनने लायक समय (सेकंड); 0 = बिना घड़ी
  static const times = [30, 45, 60, 90, 0];

  /// गणित और तर्कशक्ति: सोचकर लिखने वाले विषय (समय ज़्यादा, संगीत पहले से बंद)
  static bool calc(String subject) => const {'maths', 'math', 'reasoning'}.contains(subject.toLowerCase());

  /// विषय का मानक समय: गणित/तर्कशक्ति 60, बाकी 30 (नतीजे में "ज़्यादा समय" इसी से)
  static int standard(String subject) => calc(subject) ? 60 : 30;

  static String _t(String key) => 'mcqt.$key';
  static String _m(String subject) => 'mcqm.$subject';

  /// मिले-जुले सेट की चाबी
  static const mix = '*';

  /// इस विषय में छात्र का चुना समय (0 = बिना घड़ी); null = अभी नहीं चुना
  static int? saved(ArcadeProgress p, String key) {
    final v = p.best[_t(key)];
    if (v == null) return null;
    return v < 0 ? 0 : (times.contains(v) ? v : null);
  }

  static void save(ArcadeProgress p, String key, int? seconds) {
    if (seconds == null) {
      p.best.remove(_t(key));
    } else {
      p.best[_t(key)] = seconds <= 0 ? -1 : seconds;
    }
  }

  static int secondsFor(ArcadeProgress p, String subject) => saved(p, subject) ?? standard(subject);

  /// [quiet] = पूरा सेट गणित/तर्कशक्ति का (विषय-id); तब संगीत पहले से बंद, और वहाँ की पसंद अलग याद
  static bool musicOn(ArcadeProgress p, String? quiet) => quiet == null ? p.studyMusicOn : p.best[_m(quiet)] == 1;

  static void setMusic(ArcadeProgress p, String? quiet, bool on) {
    if (quiet == null) {
      p.studyMusicOn = on;
    } else if (on) {
      p.best[_m(quiet)] = 1;
    } else {
      p.best.remove(_m(quiet));
    }
  }
}
