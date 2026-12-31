// v0.3.4 रिकॉर्डिंग की पसंद, popup की गिनती, वीडियो-कैप्शन और तारीफ़ की पंक्ति — सब शुद्ध तर्क (टेस्ट: v034_test.dart)।
// सब फ़ोन में ही (LocalStore 'oprep_rec_v2'); कुछ भी upload नहीं होता।
import '../cloud/sync_logic.dart' show maskMessage;
import 'l10n.dart';

/// intro/outro के रूप (मौलिक डिज़ाइन — कोई झंडा, पुलिस-चिह्न या दूसरे खेल की कला नहीं)
enum RecTheme { gold, neon, fire, police }

/// चेहरे के खाने का आकार: छूते ही गोल → चौकोर → आयत → गोल (निदेशक, 27 दिसं 2026)
enum FaceShape { circle, square, tall }

const faceScaleMin = .7, faceScaleMax = 2.0;

/// रिकॉर्डिंग का प्रकार: खेल · ऐप-वीडियो · promo (सिर्फ़ निदेशक के खाते पर)
enum RecMode { game, app, promo }

/// गोले के घेरे के रंग (design system के अर्थ-रंग)
const ringColors = [0xFFE8B931, 0xFF22D3EE, 0xFFFF7A1A, 0xFF3B82F6, 0xFFA3E635];

/// परीक्षा के हिसाब से तैयार पंक्तियाँ (l10n keys); "दरोगा" पंक्ति सिर्फ़ दरोगा, "वर्दी" सिर्फ़ वर्दी वाली परीक्षाओं पर
List<String> introLinePresets(String exam) => [
      'rl_today',
      if (exam == 'daroga') 'rl_daroga',
      if (exam == 'sipahi' || exam == 'sscgd' || exam == 'agniveer') 'rl_uniform',
      if (exam == 'ntpc') 'rl_ntpc',
      'rl_challenge',
      'rl_record',
    ];

/// अपनी पंक्ति: अधिकतम 40 अक्षर, फ़ोन/ईमेल/लिंक/गाली छिपे (सवाल-जवाब वाला वही फ़िल्टर)
const introLineMax = 40;
String cleanIntroLine(String raw) {
  var t = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  final r = t.runes.toList();
  if (r.length > introLineMax) t = String.fromCharCodes(r.take(introLineMax)).trim();
  return maskMessage(t).text;
}

class RecordPrefs {
  RecTheme theme = RecTheme.gold;

  /// तैयार पंक्ति की key (null = अपनी पंक्ति [customLine])
  String? lineKey = 'rl_today';
  String customLine = '';
  bool showName = true;
  bool showDistrict = true;
  bool face = true;
  FaceShape faceShape = FaceShape.circle;
  double faceScale = 1;

  /// खाने की याद रखी जगह (स्क्रीन के अंश); null = ऊपर की पट्टी में
  (double, double)? facePos;
  int ring = 0;

  /// "लंबा वीडियो" (YouTube पर समझाने के लिए, समय-सीमा नहीं) या "छोटी रील"; और उसमें MCQ की घड़ी
  bool long = false;
  bool longClock = false;
  bool mic = true;
  bool gameSounds = true;
  bool music = true;

  /// ऐप-वीडियो: स्पर्श के घेरे (खेल में बंद) और नीचे की username पट्टी
  bool touches = true;
  bool strip = true;

  /// promo (सिर्फ़ allowlist वाले खाते पर दिखता है)
  bool promo = false;

  /// v0.3.7 (निदेशक): वीडियो में "मेरा username" या "मेरा नाम" (प्रोफ़ाइल वाला) — एक ही चुना रहता है
  bool showRealName = false;

  /// v0.3.7: रिकॉर्डिंग वाले खेल में कितने प्रश्न — 10 · 20 · कस्टम ([countCustom] = true तो [count] अपनी संख्या)
  int count = 10;
  bool countCustom = false;

  /// 10 / 20 वाले chip
  static const countPresets = [10, 20];

  /// इस खेल में चुनी गिनती (1…[max])
  int chosenCount(int max) => count.clamp(1, max < 1 ? 1 : max);

  /// चुनी पंक्ति का पाठ (exam-aware preset जो इस परीक्षा पर न हो → पहली)
  String line(S s, String exam) {
    if (lineKey == null) return cleanIntroLine(customLine);
    final ok = introLinePresets(exam);
    return s.t(ok.contains(lineKey) ? lineKey! : ok.first);
  }

  Map<String, Object?> toJson() => {
        'th': theme.name,
        'lk': lineKey,
        'cl': customLine,
        'nm': showName,
        'ds': showDistrict,
        'fc': face,
        'fs': faceShape.name,
        'fz': faceScale,
        if (facePos != null) 'fp': [facePos!.$1, facePos!.$2],
        'lg': long,
        'lc': longClock,
        'rg': ring,
        'mi': mic,
        'gs': gameSounds,
        'mu': music,
        'tc': touches,
        'sp': strip,
        'pr': promo,
        'rn': showRealName,
        'qc': count,
        'qx': countCustom,
      };

  static RecordPrefs fromJson(Map<String, dynamic>? j) {
    final p = RecordPrefs();
    if (j == null) return p;
    p.theme = RecTheme.values.where((x) => x.name == j['th']).firstOrNull ?? RecTheme.gold;
    p.lineKey = j.containsKey('lk') ? j['lk'] as String? : 'rl_today';
    p.customLine = cleanIntroLine('${j['cl'] ?? ''}');
    p.showName = j['nm'] != false;
    p.showDistrict = j['ds'] != false;
    p.face = j['fc'] != false;
    p.faceShape = FaceShape.values.where((x) => x.name == j['fs']).firstOrNull ?? FaceShape.circle;
    p.faceScale = ((j['fz'] as num?)?.toDouble() ?? 1).clamp(faceScaleMin, faceScaleMax);
    final fp = j['fp'];
    if (fp is List && fp.length == 2 && fp.every((x) => x is num)) p.facePos = ((fp[0] as num).toDouble().clamp(.05, .95), (fp[1] as num).toDouble().clamp(.05, .95));
    p.long = j['lg'] == true;
    p.longClock = j['lc'] == true;
    p.ring = ((j['rg'] as num?)?.toInt() ?? 0).clamp(0, ringColors.length - 1);
    p.mic = j['mi'] != false;
    p.gameSounds = j['gs'] != false;
    p.music = j['mu'] != false;
    p.touches = j['tc'] != false;
    p.strip = j['sp'] != false;
    p.promo = j['pr'] == true;
    p.showRealName = j['rn'] == true;
    p.count = ((j['qc'] as num?)?.toInt() ?? 10).clamp(1, 999);
    p.countCustom = j['qx'] == true;
    return p;
  }
}

/// popup कब: पहले 3 खेल-शुरुआत, या बड़ी उपलब्धि (नया रिकॉर्ड, 10 लगातार, चुनौती-जीत, लेवल-अप) के ठीक बाद वाला खेल।
/// "दोबारा न दिखाएँ" = कभी नहीं।
enum PopupKind { none, first, big }

class PopupGate {
  int starts = 0;
  bool bigPending = false;
  bool never = false;
  static const firstStarts = 3;

  PopupKind next() {
    if (never) return PopupKind.none;
    if (bigPending) return PopupKind.big;
    if (starts < firstStarts) return PopupKind.first;
    return PopupKind.none;
  }

  /// एक खेल शुरू हुआ (popup दिखा हो या नहीं)
  void noteStart(PopupKind shown) {
    starts++;
    if (shown == PopupKind.big) bigPending = false;
  }

  /// बड़ी उपलब्धि जो रिकॉर्ड नहीं हो रही थी
  void noteBig() {
    if (!never) bigPending = true;
  }

  Map<String, Object?> toJson() => {'st': starts, 'bp': bigPending, 'nv': never};
  static PopupGate fromJson(Map<String, dynamic>? j) => PopupGate()
    ..starts = (j?['st'] as num?)?.toInt() ?? 0
    ..bigPending = j?['bp'] == true
    ..never = j?['nv'] == true;
}

/// तारीफ़ — कमाई हुई (सटीकता से), झूठी नहीं: ≥90 / ≥70 / ≥50 / बाक़ी
String praiseKey(double accuracy) {
  if (accuracy >= 0.9) return 'ro_praise_90';
  if (accuracy >= 0.7) return 'ro_praise_70';
  if (accuracy >= 0.5) return 'ro_praise_50';
  return 'ro_praise_0';
}

/// परीक्षा के hashtags (असली नाम कभी नहीं)
List<String> examHashtags(String exam) => switch (exam) {
      'sipahi' => const ['#OPrep', '#BiharPolice', '#पढ़ाईचैलेंज'],
      'daroga' => const ['#OPrep', '#BiharDaroga', '#पढ़ाईचैलेंज'],
      'ssc_chsl' => const ['#OPrep', '#SSCCHSL', '#पढ़ाईचैलेंज'],
      'rpf' => const ['#OPrep', '#RPF', '#पढ़ाईचैलेंज'],
      'alp' => const ['#OPrep', '#RRBALP', '#पढ़ाईचैलेंज'],
      'rrb_groupd' => const ['#OPrep', '#RRBGroupD', '#पढ़ाईचैलेंज'],
      'ntpc_cbt2' => const ['#OPrep', '#RRBNTPC', '#पढ़ाईचैलेंज'],
      'ssc_cpo' => const ['#OPrep', '#SSCCPO', '#पढ़ाईचैलेंज'],
      'bpsc' || 'bpsc_ldc' || 'bpsc_aedo' => const ['#OPrep', '#BPSC', '#पढ़ाईचैलेंज'],
      'bihar_civil_court' => const ['#OPrep', '#BiharCivilCourt', '#पढ़ाईचैलेंज'],
      'nda' => const ['#OPrep', '#NDA', '#पढ़ाईचैलेंज'],
      'cds' => const ['#OPrep', '#CDS', '#पढ़ाईचैलेंज'],
      'upsc_prelims' => const ['#OPrep', '#UPSC', '#पढ़ाईचैलेंज'],
      'vidhan_parishad' => const ['#OPrep', '#BiharVidhanParishad', '#पढ़ाईचैलेंज'],
      'patna_high_court' => const ['#OPrep', '#PatnaHighCourt', '#पढ़ाईचैलेंज'],
      'bihar_fireman_homeguard' => const ['#OPrep', '#BiharPolice', '#पढ़ाईचैलेंज'],
      'ssc_steno' => const ['#OPrep', '#SSCSteno', '#पढ़ाईचैलेंज'],
      'ssc_matric' => const ['#OPrep', '#SSCSelectionPost', '#पढ़ाईचैलेंज'],
      'ssc_mts' => const ['#OPrep', '#SSCMTS', '#पढ़ाईचैलेंज'],
      'ssc_cgl' => const ['#OPrep', '#SSCCGL', '#पढ़ाईचैलेंज'],
      'capf' => const ['#OPrep', '#UPSCCAPF', '#पढ़ाईचैलेंज'],
      'bssc' || 'bssc_office_attendant' || 'bssc_field_assistant' || 'bssc_ldc_welfare' => const ['#OPrep', '#BSSC', '#पढ़ाईचैलेंज'],
      'ntpc' => const ['#OPrep', '#RRBNTPC', '#पढ़ाईचैलेंज'],
      'sscgd' => const ['#OPrep', '#SSCGD', '#पढ़ाईचैलेंज'],
      'agniveer' => const ['#OPrep', '#Agniveer', '#पढ़ाईचैलेंज'],
      _ => const ['#OPrep', '#पढ़ाईचैलेंज'],
    };

/// कैप्शन: "मैंने 48 सेकंड में 9/10 सही किए! क्या आप मुझे हरा सकते हैं? #OPrep #BiharPolice #पढ़ाईचैलेंज oprep.in"
/// [correct]/[total] null = ऐप-वीडियो (स्कोर नहीं)।
String buildCaption(S s, {required String exam, int? correct, int? total, int seconds = 0}) {
  final tags = examHashtags(exam).join(' ');
  if (correct == null || total == null || total == 0) return '${s.t('cap_app')} $tags oprep.in';
  return '${s.f('cap_game', {'t': seconds, 'c': correct, 'n': total})} $tags oprep.in';
}

/// वीडियो में दिखने वाली पहचान: नाम चुना हो और प्रोफ़ाइल में भरा हो तो नाम, वरना @username ('' = कुछ नहीं)
String recIdentity({required bool realName, required String name, required String username}) {
  final n = name.trim();
  if (realName && n.isNotEmpty) return n;
  return username.isEmpty ? '' : '@$username';
}

/// मुख्य-ब्रांडिंग (निदेशक): "ALFA" बड़े अक्षर; नंबर दोनों भाषाओं में एक जैसा
const alfaPowered = 'Powered by ALFA Academy';
const alfaEnquiryNumber = '9955150786';
const alfaEnquiry = 'Enquiry: $alfaEnquiryNumber';
const alfaLine = '$alfaPowered · $alfaEnquiry';
