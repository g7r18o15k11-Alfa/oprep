// खंड G (फ़ोन-जाँच 3, निदेशक 20 दिसं): "MY PROFILE" का रूप-सज्जा (customization) + अपनी फ़ोटो।
//
// निजता / नाबालिग-सुरक्षा (बाध्यकारी फ़ैसला):
// • अपनी फ़ोटो केवल इसी फ़ोन में (Store key [ProfileLook.photoKey]) — कहीं upload नहीं, Google-backup में भी नहीं।
//   दिखती है सिर्फ़ अपने पन्नों पर (PlayerBar, साइड पैनल, MY PROFILE, अपना प्रोफ़ाइल पन्ना)। दूसरों को हमेशा
//   कार्टून-योद्धा अवतार। (दोस्तों को फ़ोटो दिखाने का पुराना v0.3.7 रास्ता: widgets/photo_avatar.dart → PhotoPolicy)
// • सज्जा (फ़्रेम, बैनर, कार्ड-रंग, उपाधि, पसंदीदा विषय, परीक्षा दिखाना) भी केवल इसी फ़ोन में। सार्वजनिक प्रोफ़ाइल
//   (users/{uid}) में कुछ नहीं जाता — firestore.rules की profileShapeOk() इन खानों को मना करती है; उपाधि खुला पाठ है
//   (moderation नहीं), इसलिए वह कभी सार्वजनिक नहीं होगी। आगे के लिए नियम-प्रस्ताव: केवल तय सूची वाले id।
// • खुलना: लेवल (रैंक) से या बचे सिक्कों से (CoinLedger.spendFor('profile_look') — रैंक नहीं घटती), दुकान जैसा।
import 'package:oprep_style/plain.dart';
import 'safe_notifier.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'app_state.dart';

/// सज्जा का एक विकल्प: [minLevel] = लेवल-तालिका index (0 = ब्रॉन्ज़) · [price] = सिक्के (0 = मुफ़्त/लेवल से)
class LookOption {
  const LookOption(this.id, {this.colors = const [], this.minLevel = 0, this.price = 0, this.icon});
  final String id;
  final List<Color> colors;
  final int minLevel, price;
  final IconData? icon;

  /// strings: `gp_o_<id>`
  String get nameKey => 'gp_o_$id';
}

/// सज्जा के समूह
enum LookGroup { frame, hexStyle, banner, card, subject }

class LookCatalog {
  /// षट्कोण फ़्रेम का रंग ('tier' = रैंक का रंग, डिफ़ॉल्ट)
  static const frames = [
    LookOption('fr_tier'),
    LookOption('fr_gold', colors: [Duo(0xFFFFF1B8, 0xFFFFF1B8, 0xFF1457B8), Duo(0xFFFFC233, 0xFFFFC233, 0xFF1457B8), Duo(0xFF9A6A00, 0xFF9A6A00, 0xFF1457B8)], price: 100),
    LookOption('fr_sky', colors: [Duo(0xFFD6F4FF, 0xFFD6F4FF, 0xFFFFFFFF), Duo(0xFF38BDF8, 0xFF38BDF8, 0xFF1457B8), Duo(0xFF0B5E8A, 0xFF0B5E8A, 0xFF1457B8)], price: 150),
    LookOption('fr_emerald', colors: [Duo(0xFFCFFFE6, 0xFFCFFFE6, 0xFFFFFFFF), Duo(0xFF22C55E, 0xFF22C55E, 0xFF157A3C), Duo(0xFF0B6B33, 0xFF0B6B33, 0xFF0F7036)], minLevel: 1, price: 250),
    LookOption('fr_tiranga', colors: [Duo(0xFFFF9933, 0xFFFF9933, 0xFF1457B8), Color(0xFFFFFFFF), Duo(0xFF138808, 0xFF138808, 0xFF0F7036)], minLevel: 1, price: 300),
    LookOption('fr_neon', colors: [Duo(0xFFFBCFE8, 0xFFFBCFE8, 0xFFFFFFFF), Duo(0xFFD946EF, 0xFFD946EF, 0xFF1457B8), Duo(0xFF6D28D9, 0xFF6D28D9, 0xFF1457B8)], minLevel: 2, price: 500),
    LookOption('fr_ruby', colors: [Duo(0xFFFFD1D1, 0xFFFFD1D1, 0xFFFFFFFF), Duo(0xFFEF4444, 0xFFEF4444, 0xFFC62828), Duo(0xFF7F1D1D, 0xFFF2C5C5, 0xFFFDEBEA)], minLevel: 3, price: 800),
    LookOption('fr_legend', colors: [Duo(0xFFF7FF9E, 0xFFF7FF9E, 0xFF1457B8), Duo(0xFFB7F02B, 0xFFB7F02B, 0xFF1457B8), Duo(0xFF2F7A12, 0xFF2F7A12, 0xFF0F7036)], minLevel: 7),
  ];

  /// षट्कोण किनारे की शैली
  static const hexStyles = [
    LookOption('hx_solid', icon: Icons.hexagon_outlined),
    LookOption('hx_double', icon: Icons.filter_none_rounded, price: 200),
    LookOption('hx_glow', icon: Icons.auto_awesome_rounded, minLevel: 1, price: 400),
  ];

  /// बैनर / पृष्ठभूमि थीम (प्रोफ़ाइल की चौड़ी पट्टी)
  static const banners = [
    LookOption('bn_night', colors: [Duo(0xFF1E2A5A, 0xFFCDBF95, 0xFFD5DCE6), Duo(0xFF10142A, 0xFFFFFDF6, 0xFFFFFFFF)]),
    LookOption('bn_sunrise', colors: [Duo(0xFFB45309, 0xFFB45309, 0xFF1457B8), Duo(0xFF3B1A05, 0xFFFBEAE0, 0xFFE6EEFA)], price: 150),
    LookOption('bn_ocean', colors: [Duo(0xFF0E7490, 0xFF0E7490, 0xFF1457B8), Duo(0xFF082032, 0xFFFFFDF6, 0xFFFFFFFF)], price: 250),
    LookOption('bn_army', colors: [Duo(0xFF4D5B23, 0xFF4D5B23, 0xFF1457B8), Duo(0xFF1A2109, 0xFFF1F7E3, 0xFFE6EEFA)], minLevel: 1, price: 250),
    LookOption('bn_tiranga', colors: [Duo(0xFFB45F12, 0xFFB45F12, 0xFF1457B8), Duo(0xFF2A2F3A, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0F5A12, 0xFFC2F5C4, 0xFFE6F4EB)], minLevel: 1, price: 400),
    LookOption('bn_royal', colors: [Duo(0xFF6D28D9, 0xFF6D28D9, 0xFF1457B8), Duo(0xFF2A0F4A, 0xFFECE1F9, 0xFFE6EEFA)], minLevel: 2, price: 600),
    LookOption('bn_fire', colors: [Duo(0xFFDC2626, 0xFFDC2626, 0xFFC62828), Duo(0xFF3A0A0A, 0xFFFAE1E1, 0xFFFDEBEA)], minLevel: 3, price: 900),
  ];

  /// प्रोफ़ाइल कार्ड (आँकड़े/पट्टियाँ) का रंग
  static const cards = [
    LookOption('cd_navy', colors: [Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)]),
    LookOption('cd_slate', colors: [Duo(0xFF2A3142, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF141821, 0xFFFFFDF6, 0xFFFFFFFF)]),
    LookOption('cd_teal', colors: [Duo(0xFF0F4C4C, 0xFFE1F9F9, 0xFFE6EEFA), Duo(0xFF0A1F22, 0xFFE3F4F7, 0xFFE6EEFA)], price: 100),
    LookOption('cd_maroon', colors: [Duo(0xFF5A1A2A, 0xFFEFC8D1, 0xFFE6EEFA), Duo(0xFF1E0A10, 0xFFF6E4EA, 0xFFE6EEFA)], price: 100),
    LookOption('cd_violet', colors: [Duo(0xFF3B1F66, 0xFFD7C8EE, 0xFFE6EEFA), Duo(0xFF150B26, 0xFFEBE3F7, 0xFFE6EEFA)], price: 200),
    LookOption('cd_gold', colors: [Duo(0xFF5A4410, 0xFFF4E5C2, 0xFFF3F6FA), Duo(0xFF1E1606, 0xFFF9F1E1, 0xFFF3F6FA)], minLevel: 2, price: 400),
  ];

  /// पसंदीदा विषय-बैज (सब मुफ़्त)
  static const subjects = [
    LookOption('sj_none', icon: Icons.block_rounded),
    LookOption('sj_history', colors: [Duo(0xFFF59E0B, 0xFFF59E0B, 0xFF1457B8)], icon: Icons.history_edu_rounded),
    LookOption('sj_geography', colors: [Duo(0xFF10B981, 0xFF10B981, 0xFF1457B8)], icon: Icons.public_rounded),
    LookOption('sj_polity', colors: [Duo(0xFF6366F1, 0xFF6366F1, 0xFF1457B8)], icon: Icons.account_balance_rounded),
    LookOption('sj_economy', colors: [Duo(0xFF14B8A6, 0xFF14B8A6, 0xFF1457B8)], icon: Icons.currency_rupee_rounded),
    LookOption('sj_science', colors: [Duo(0xFF22D3EE, 0xFF22D3EE, 0xFF1457B8)], icon: Icons.science_rounded),
    LookOption('sj_maths', colors: [Duo(0xFFF97316, 0xFFF97316, 0xFF1457B8)], icon: Icons.calculate_rounded),
    LookOption('sj_reasoning', colors: [Duo(0xFFA855F7, 0xFFA855F7, 0xFF1457B8)], icon: Icons.extension_rounded),
    LookOption('sj_hindi', colors: [Duo(0xFFEF4444, 0xFFEF4444, 0xFFC62828)], icon: Icons.translate_rounded),
    LookOption('sj_english', colors: [Duo(0xFF3B82F6, 0xFF3B82F6, 0xFF1457B8)], icon: Icons.abc_rounded),
    LookOption('sj_gk', colors: [Duo(0xFFEAB308, 0xFFEAB308, 0xFF1457B8)], icon: Icons.lightbulb_rounded),
    LookOption('sj_computer', colors: [Duo(0xFF64748B, 0xFF64748B, 0xFF56657A)], icon: Icons.computer_rounded),
    LookOption('sj_physical', colors: [Duo(0xFF84CC16, 0xFF84CC16, 0xFF1457B8)], icon: Icons.directions_run_rounded),
  ];

  /// उपाधि के तैयार सुझाव (strings: gp_tag_p1…)
  static const taglinePresets = ['gp_tag_p1', 'gp_tag_p2', 'gp_tag_p3', 'gp_tag_p4'];

  static List<LookOption> of(LookGroup g) => switch (g) {
        LookGroup.frame => frames,
        LookGroup.hexStyle => hexStyles,
        LookGroup.banner => banners,
        LookGroup.card => cards,
        LookGroup.subject => subjects,
      };

  static LookOption? find(String id) {
    for (final g in LookGroup.values) {
      for (final o in of(g)) {
        if (o.id == id) return o;
      }
    }
    return null;
  }

  static LookGroup? groupOf(String id) {
    for (final g in LookGroup.values) {
      if (of(g).any((o) => o.id == id)) return g;
    }
    return null;
  }
}

/// विकल्प की हालत
enum LookState { active, unlocked, buy, needLevel }

final _looks = Expando<ProfileLook>();

/// अपनी प्रोफ़ाइल की सज्जा + अपनी फ़ोटो — सब इसी फ़ोन में ([lookKey], [photoKey])
class ProfileLook extends ChangeNotifier with SafeNotifier {
  ProfileLook._(this.st) {
    _load();
  }
  static ProfileLook of(AppState st) => _looks[st] ??= ProfileLook._(st);
  final AppState st;

  static const lookKey = 'oprep_profile_look_v1';
  static const photoKey = 'oprep_my_photo_v1';
  static const maxTagline = 30;

  /// समूह → चुना id
  final Map<LookGroup, String> _sel = {};
  final Set<String> owned = {};
  String tagline = '';
  bool showExam = true;
  Uint8List? _photo;

  /// अपनी फ़ोटो (256×256 JPEG) — null = कार्टून-योद्धा
  Uint8List? get photo => _photo;

  String selected(LookGroup g) => _sel[g] ?? LookCatalog.of(g).first.id;
  LookOption option(LookGroup g) => LookCatalog.of(g).firstWhere((o) => o.id == selected(g), orElse: () => LookCatalog.of(g).first);

  /// डिफ़ॉल्ट फ़्रेम (रैंक-रंग) = null
  List<Color>? get frameColors => selected(LookGroup.frame) == 'fr_tier' ? null : option(LookGroup.frame).colors;
  String get hexStyle => selected(LookGroup.hexStyle);
  List<Color> get bannerColors => option(LookGroup.banner).colors;
  List<Color> get cardColors => option(LookGroup.card).colors;
  LookOption? get subject => selected(LookGroup.subject) == 'sj_none' ? null : option(LookGroup.subject);

  int get _level => st.coins.levelIndex;

  bool isUnlocked(LookOption o) => o.minLevel <= _level && (o.price == 0 || owned.contains(o.id));

  LookState stateOf(LookGroup g, LookOption o) {
    if (selected(g) == o.id) return LookState.active;
    if (o.minLevel > _level) return LookState.needLevel;
    if (o.price > 0 && !owned.contains(o.id)) return LookState.buy;
    return LookState.unlocked;
  }

  /// चुनें (खुला हो तभी)। true = बदला।
  bool pick(LookGroup g, String id) {
    final o = LookCatalog.of(g).where((x) => x.id == id).firstOrNull;
    if (o == null || !isUnlocked(o)) return false;
    _sel[g] = id;
    _save();
    return true;
  }

  /// सिक्कों से ख़रीदें और पहन लें। null = ठीक; वरना l10n key।
  String? buy(LookGroup g, String id) {
    final o = LookCatalog.of(g).where((x) => x.id == id).firstOrNull;
    if (o == null) return 'gp_err';
    if (o.minLevel > _level) return 'gp_need_level';
    if (o.price > 0 && !owned.contains(id)) {
      if (!st.coins.spendFor('profile_look', o.price, ref: id)) return 'gp_need_coins';
      owned.add(id);
    }
    _sel[g] = id;
    _save();
    return null;
  }

  /// उपाधि: एक पंक्ति, ≤ 30 अक्षर (grapheme), फ़ालतू खाली जगह हटी
  void setTagline(String v) {
    tagline = cleanTagline(v);
    _save();
  }

  static String cleanTagline(String v) {
    final one = v.replaceAll(RegExp(r'[\r\n\t]+'), ' ').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    final ch = one.characters;
    return ch.length <= maxTagline ? one : ch.take(maxTagline).toString().trim();
  }

  void setShowExam(bool v) {
    showExam = v;
    _save();
  }

  /// सब डिफ़ॉल्ट (ख़रीदा हुआ बना रहता है)
  void resetLook() {
    _sel.clear();
    tagline = '';
    showExam = true;
    _save();
  }

  void setPhoto(Uint8List jpg) {
    _photo = jpg;
    st.store.write(photoKey, {'b': base64Encode(jpg), 'at': st.now.millisecondsSinceEpoch});
    notifyListeners();
  }

  void removePhoto() {
    _photo = null;
    st.store.prefs.remove(photoKey);
    notifyListeners();
  }

  /// प्रोफ़ाइल कितनी पूरी (0–1) + बाक़ी काम की l10n keys
  (double, List<String>) completeness() {
    final p = st.profile;
    final checks = <String, bool>{
      'gp_c_photo': _photo != null || st.coins.equippedSet.isNotEmpty,
      'gp_c_name': p.name.trim().isNotEmpty,
      'gp_c_district': (p.district ?? '').isNotEmpty,
      'gp_c_username': st.cloud.signedIn && (st.cloud.username ?? '').isNotEmpty,
      'gp_c_tagline': tagline.isNotEmpty,
      'gp_c_subject': subject != null,
      'gp_c_look': _sel.entries.any((e) => e.key != LookGroup.subject && e.value != LookCatalog.of(e.key).first.id),
    };
    final done = checks.values.where((x) => x).length;
    return (done / checks.length, [for (final e in checks.entries) if (!e.value) e.key]);
  }

  void _load() {
    final j = st.store.read(lookKey) ?? const {};
    final sel = j['sel'];
    if (sel is Map) {
      for (final g in LookGroup.values) {
        final v = sel[g.name];
        if (v is String && LookCatalog.of(g).any((o) => o.id == v)) _sel[g] = v;
      }
    }
    owned
      ..clear()
      ..addAll([for (final x in (j['owned'] as List? ?? const [])) '$x']);
    tagline = cleanTagline('${j['tag'] ?? ''}');
    showExam = j['exam'] != false;
    final ph = st.store.read(photoKey)?['b'];
    try {
      _photo = ph is String ? base64Decode(ph) : null;
    } catch (_) {
      _photo = null;
    }
  }

  void _save() {
    st.store.write(lookKey, {
      'sel': {for (final e in _sel.entries) e.key.name: e.value},
      'owned': owned.toList(),
      'tag': tagline,
      'exam': showExam,
    });
    notifyListeners();
  }
}

/// फ़ोटो काटने का काम (isolate में): [left]/[top]/[side] = मूल (orientation-ठीक) चित्र के pixel
class CropJob {
  const CropJob(this.bytes, {this.left, this.top, this.side});
  final Uint8List bytes;
  final int? left, top, side;
}

/// चित्र पढ़कर orientation ठीक + ≤ 1024 px; (JPEG bytes, चौड़ाई, ऊँचाई) — null = पढ़ा नहीं गया
(Uint8List, int, int)? prepareForCrop(Uint8List input) {
  img.Image? src;
  try {
    src = img.decodeImage(input);
  } catch (_) {
    src = null;
  }
  if (src == null) return null;
  src = img.bakeOrientation(src);
  final big = src.width > src.height ? src.width : src.height;
  if (big > 1024) src = img.copyResize(src, width: src.width * 1024 ~/ big, height: src.height * 1024 ~/ big, interpolation: img.Interpolation.average);
  return (Uint8List.fromList(img.encodeJpg(src, quality: 90)), src.width, src.height);
}

/// चुना चौकोर हिस्सा → 256×256, ≤ 60 KB JPEG (षट्कोण में दिखता है; null = चित्र पढ़ा नहीं गया)।
/// [CropJob.side] न हो तो बीच से चौकोर।
Uint8List? cropAvatarSquare(CropJob job) {
  img.Image? src;
  try {
    src = img.decodeImage(job.bytes);
  } catch (_) {
    src = null;
  }
  if (src == null) return null;
  src = img.bakeOrientation(src);
  final m = src.width < src.height ? src.width : src.height;
  final side = (job.side ?? m).clamp(16, m);
  final left = (job.left ?? (src.width - side) ~/ 2).clamp(0, src.width - side);
  final top = (job.top ?? (src.height - side) ~/ 2).clamp(0, src.height - side);
  final sq = img.copyResize(img.copyCrop(src, x: left, y: top, width: side, height: side), width: 256, height: 256, interpolation: img.Interpolation.average);
  for (final q in const [85, 75, 65, 55, 45]) {
    final out = img.encodeJpg(sq, quality: q);
    if (out.length <= 61440) return Uint8List.fromList(out);
  }
  return null;
}
