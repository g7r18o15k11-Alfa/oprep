/// OP Essentials — हर विषय की "Essential Kit" (सीखें तालिका → फ़्लैशकार्ड → तेज़ परीक्षा)।
/// डेटा: content/essentials/essentials.json (VALIDATE errors=0) → build.py → assets/content/EXAM/essentials.json.gz
/// (exams[] से छाँटा; बिना exam-टैग वाले डेक सब परीक्षाओं में)।
library;

import '../core/pro_access.dart';

/// किट-क्रम (निदेशक): Maths, Reasoning, English, हिंदी, Science, Polity, History, Bihar GK, Computer, GK, Geography
enum KitId { maths, reasoning, english, hindi, science, polity, history, bihar, computer, gk, geography }

enum KitLevel { beginner, intermediate, advanced }

KitLevel kitLevelFrom(String? s) => KitLevel.values.firstWhere((l) => l.name == s, orElse: () => KitLevel.beginner);

KitId? kitIdFrom(String id) => KitId.values.where((k) => k.name == id).firstOrNull;

/// सिक्कों के नियम — एक जगह (const तालिका)
class KitPrices {
  static const Map<KitLevel, int> table = {
    KitLevel.beginner: 0,
    KitLevel.intermediate: 200,
    KitLevel.advanced: 400,
  };

  /// ट्रायल संस्करण: सब मुफ़्त, पर कीमत दिखती है ("200 · अभी मुफ़्त")
  /// 25 दिसं: महीना ख़त्म होने पर (ProAccess.strict) बीच/एडवांस स्तर सिक्कों से या PRO में
  static bool get trialAllFree => !ProAccess.strict;

  /// हर कार्ड जो "पक्का" बने
  static const cardPakka = 1;

  /// पूरा डेक पक्का
  static const deckPakka = 20;

  /// Essential स्क्रीन पर पढ़ाई-समय = बाकी पढ़ाई जैसा (CoinRules.studyPerMin, StudyZone से)
  static const studyZoneKind = 'essentials';

  static int price(KitLevel l) => table[l]!;

  /// असल में कितने सिक्के कटेंगे
  static int charge(KitLevel l, {bool pro = false}) => (pro || trialAllFree) ? 0 : price(l);
}

const kitOrder = KitId.values;

/// l10n key: kit_maths …
String kitKey(KitId k) => 'kit_${k.name}';

/// परीक्षा-विषय → Kit
KitId? kitForSubject(String subject) => switch (subject) {
      'maths' || 'math' => KitId.maths,
      'reasoning' => KitId.reasoning,
      'english' => KitId.english,
      'hindi' => KitId.hindi,
      'physics' || 'chemistry' || 'bio' || 'biology' || 'general_science' || 'science' || 'environment' => KitId.science,
      'polity' => KitId.polity,
      'history' => KitId.history,
      'geography' => KitId.geography,
      'bihar_gk' => KitId.bihar,
      'computer' => KitId.computer,
      'economy' || 'gk' || 'misc' || 'current_affairs' || 'general_awareness' => KitId.gk,
      _ => null,
    };

String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;

class EssCard {
  const EssCard({required this.id, required this.f, required this.b, this.fe, this.be, this.tags = const [], this.src, this.changeable = false, this.checkedOn});
  final String id, f, b;
  final String? fe, be, src, checkedOn;
  final List<String> tags;

  /// बदल सकने वाला तथ्य (ज़िलों की संख्या, संसद की सदस्य-संख्या…) — "तारीख़ जाँचें"
  final bool changeable;

  String front(String lang) => lang == 'en' && fe != null ? fe! : f;
  String back(String lang) => lang == 'en' && be != null ? be! : b;

  static EssCard fromJson(Map<String, dynamic> j) => EssCard(
        id: j['id'] as String,
        f: j['f'] as String,
        b: j['b'] as String,
        fe: _s(j['fe']),
        be: _s(j['be']),
        tags: [for (final t in (j['t'] as List? ?? const [])) '$t'],
        src: _s(j['src']),
        changeable: j['ch'] == 1,
        checkedOn: _s(j['on']),
      );
}

class EssDeck {
  EssDeck({
    required this.id,
    required this.kit,
    required this.hi,
    this.en,
    required this.level,
    required this.mode,
    this.why,
    this.whyEn,
    this.priority = 3,
    this.src,
    this.srcEn,
    required this.cards,
  });
  final String id, kit, hi, mode;
  final String? en, why, whyEn, src, srcEn;
  final KitLevel level;
  final int priority;
  final List<EssCard> cards;

  String title(String lang) => lang == 'en' && en != null ? en! : hi;
  bool get isTable => mode == 'table';

  /// कार्ड का स्रोत (कार्ड पर अलग न हो तो डेक का)
  String? sourceOf(EssCard c) => c.src ?? src;

  /// छात्र को दिखने लायक स्रोत (समीक्षा 12 🔴1): डेवलपर-पंक्ति ("गणना: Python (tools/build_maths.py), VALIDATE.py…")
  /// कभी न दिखे → null; किताब/संस्था वाले स्रोत से URL हटाकर केवल नाम।
  String? get studentSrc => studentSource(src);
  String? studentSrcIn(String lang) => lang == 'en' && srcEn != null ? studentSource(srcEn) : studentSrc;

  /// स्रोत हमारी अपनी गणना/जाँच है (डेवलपर-पंक्ति) → छात्र को केवल "✔ ALFA द्वारा जाँचा गया"
  bool get alfaChecked => src != null && isDevSource(src!);

  /// सबसे नई जाँच-तारीख़ (बदलने वाले तथ्यों के लिए)
  String? get checkedOn {
    final ds = cards.map((c) => c.checkedOn).whereType<String>().toList()..sort();
    return ds.isEmpty ? null : ds.last;
  }

  bool get hasChangeable => cards.any((c) => c.changeable);

  static EssDeck fromJson(Map<String, dynamic> j) => EssDeck(
        id: j['id'] as String,
        kit: j['kit'] as String,
        hi: (j['hi'] as String?) ?? j['id'] as String,
        en: _s(j['en']),
        level: kitLevelFrom(j['level'] as String?),
        mode: (j['mode'] as String?) ?? 'flash',
        why: _s(j['why']),
        whyEn: _s(j['why_en']),
        priority: (j['priority'] as num?)?.toInt() ?? 3,
        src: _s(j['src']),
        srcEn: _s(j['src_en']),
        cards: [for (final c in (j['cards'] as List? ?? const [])) EssCard.fromJson((c as Map).cast<String, dynamic>())],
      );
}

class EssKit {
  const EssKit({required this.id, required this.hi, required this.en, required this.deckIds});
  final String id, hi, en;
  final List<String> deckIds;
  String name(String lang) => lang == 'en' ? en : hi;
  KitId? get kitId => kitIdFrom(id);
}

class EssPlanStep {
  const EssPlanStep(this.days, this.deckIds);
  final String days; // "1-3"
  final List<String> deckIds;
}

/// एक परीक्षा का bundled essentials (हो तो)
class EssentialsCatalog {
  EssentialsCatalog(this.kits, this.decks, {this.plan = const []});
  final List<EssKit> kits;
  final Map<String, EssDeck> decks;
  final List<EssPlanStep> plan;
  bool get ready => decks.isNotEmpty;

  static EssentialsCatalog empty = EssentialsCatalog(const [], const {});

  EssDeck? deck(String id) => decks[id];
  EssKit? kit(String id) => kits.where((k) => k.id == id).firstOrNull;
  List<EssDeck> decksOf(String kitId) => [for (final k in kits.where((k) => k.id == kitId)) for (final id in k.deckIds) ?decks[id]];

  /// repo का JSON; अमान्य/ख़ाली हो तो empty ("जल्द")
  static EssentialsCatalog fromJson(Object? j) {
    if (j is! Map) return empty;
    final ds = j['decks'];
    if (ds is! List) return empty;
    final decks = <String, EssDeck>{};
    for (final d in ds) {
      if (d is! Map) continue;
      try {
        final deck = EssDeck.fromJson(d.cast<String, dynamic>());
        decks[deck.id] = deck;
      } catch (_) {/* ख़राब डेक छोड़ें */}
    }
    final kits = <EssKit>[
      for (final k in (j['kits'] as List? ?? const []))
        if (k is Map)
          EssKit(
            id: k['id'] as String,
            hi: (k['hi'] as String?) ?? k['id'] as String,
            en: (k['en'] as String?) ?? k['id'] as String,
            deckIds: [for (final x in (k['decks'] as List? ?? const [])) if (decks.containsKey(x)) '$x'],
          ),
    ];
    // kits[] न हो तो डेकों से
    if (kits.isEmpty && decks.isNotEmpty) {
      final byKit = <String, List<String>>{};
      for (final d in decks.values) {
        byKit.putIfAbsent(d.kit, () => []).add(d.id);
      }
      kits.addAll([for (final e in byKit.entries) EssKit(id: e.key, hi: e.key, en: e.key, deckIds: e.value)]);
    }
    final plan = <EssPlanStep>[
      for (final p in (j['plan'] as List? ?? const []))
        if (p is Map) EssPlanStep('${p['days']}', [for (final x in (p['decks'] as List? ?? const [])) if (decks.containsKey(x)) '$x']),
    ];
    return EssentialsCatalog(kits, decks, plan: plan);
  }
}

/// डेवलपर/पाइपलाइन वाले चिह्न — ये छात्र-दृश्य पाठ में कभी नहीं जाने चाहिए
final RegExp _devMarks = RegExp(r'\.py\b|tools/|VALIDATE|Python|python|\bpackage\b|पैकेज|\bAPI\b');

bool isDevSource(String s) => _devMarks.hasMatch(s);

/// स्रोत को छात्र-दृश्य रूप में: डेवलपर-पंक्ति → null; " — https://…" / खुला URL हटाया
String? studentSource(String? s) {
  if (s == null || s.trim().isEmpty || isDevSource(s)) return null;
  var t = s.replaceAll(RegExp(r'\s*[—–-]?\s*https?://\S+'), '').trim();
  t = t.replaceAll(RegExp(r'[\s;,:—–-]+$'), '').trim();
  return t.isEmpty ? null : t;
}
