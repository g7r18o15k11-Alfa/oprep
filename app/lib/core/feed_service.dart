import 'safe_notifier.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/ca_tagger.dart';
import '../content/feeds.dart';
import 'storage.dart';

/// URL → body (null = कोई भी गड़बड़ी)। टेस्ट में नक़ली दिया जाता है।
typedef HttpGet = Future<String?> Function(Uri uri);

const _maxBytes = 3 * 1024 * 1024;

/// छोटा timeout, सिर्फ़ HTTPS GET, 3 MB तक; कोई analytics/cookie/header नहीं।
Future<String?> defaultHttpGet(Uri uri) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..userAgent = 'OPrep';
  try {
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 8));
    final res = await req.close().timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    final bytes = <int>[];
    await for (final chunk in res.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) return null;
    }
    return utf8.decode(bytes);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// alfaacademy.in की feeds: करंट अफ़ेयर्स (PRAHAR साप्ताहिक) और नौकरी सूचना।
/// - ऑफ़लाइन पहले जैसा: APK में अंक 15 (2026-12-20), jobs और उनका English शब्दकोश; आख़िरी सफल प्रति फ़ोन में (cache)।
/// - नेटवर्क: 6 घंटे में अधिकतम एक बार, सिर्फ़ www.alfaacademy.in (और index.json में दिया usrfiles अभ्यास-URL)।
/// - हर JSON की सख़्त जाँच; कोई भी गड़बड़ी → cache/APK प्रति।
class FeedService extends ChangeNotifier with SafeNotifier {
  FeedService(this._prefs, this._clock, {HttpGet? http, AssetBundle? bundle})
      : _http = http ?? defaultHttpGet,
        _bundle = bundle ?? rootBundle;

  final SharedPreferences _prefs;
  final Clock _clock;
  final HttpGet _http;
  final AssetBundle _bundle;

  static const base = 'https://www.alfaacademy.in';
  static const host = 'www.alfaacademy.in';
  static const minInterval = Duration(hours: 6);
  static const keyCa = 'feed_ca_v1', keyJobs = 'feed_jobs_v1', keyMeta = 'feed_meta_v1';
  static const assetDir = 'assets/feeds';

  /// चालू भाषा ('hi'/'en'); AppState देता है
  String Function() lang = () => 'hi';

  (CaBundle, CaBundle?)? _ca;
  (JobsFeed, JobsFeed?)? _jobs;

  /// English मोड में वेबसाइट के शब्दकोश से बना रूप (हो तो), वरना हिंदी
  CaBundle? get ca => (lang() == 'en' ? _ca?.$2 : null) ?? _ca?.$1;
  JobsFeed? get jobs => (lang() == 'en' ? _jobs?.$2 : null) ?? _jobs?.$1;
  bool _refreshing = false;

  // ---------------------------------------------------------------- पिछले अंक (निदेशक, 25 दिसं 2026)
  /// index के सब अंक, नया पहले (वेबसाइट की सूची + APK की सूची)
  List<CaIssue> get caIssues => _caIssues;
  List<CaIssue> _caIssues = const [];
  final Map<String, (CaBundle, CaBundle?)> _old = {};
  final Map<String, Future<bool>> _oldBusy = {};
  static const oldPrefix = 'feed_ca_old_';

  void _setIssues(List<Object?> indexes) {
    final by = <String, CaIssue>{};
    for (final j in indexes) {
      for (final i in parseCaIndex(j) ?? const <CaIssue>[]) {
        by.putIfAbsent(i.id, () => i);
      }
    }
    if (_ca?.$1.issue case final i?) by.putIfAbsent(i.id, () => i);
    _caIssues = by.values.toList()..sort((a, b) => b.to.compareTo(a.to));
  }

  /// पहले से उतरा अंक (चालू भाषा में); null = अभी [loadIssue] करना है
  CaBundle? caIssue(String id) {
    final p = _ca?.$1.issue.id == id ? _ca : _old[id];
    return (lang() == 'en' ? p?.$2 : null) ?? p?.$1;
  }

  /// एक पिछला अंक: याद में → APK में → फ़ोन की प्रति → वेबसाइट (एक-एक करके, फिर फ़ोन में रखा जाता है)। false = नहीं मिला।
  Future<bool> loadIssue(String id) {
    if (caIssue(id) != null) return Future.value(true);
    return _oldBusy[id] ??= _loadIssue(id).whenComplete(() {
      _oldBusy.remove(id); // ब्लॉक ज़रूरी: => ख़ुद यही Future लौटाता और इंतज़ार कभी ख़त्म न होता
    });
  }

  Future<bool> _loadIssue(String id) async {
    final issue = _caIssues.where((i) => i.id == id).firstOrNull;
    if (issue == null) return false;
    (CaBundle, CaBundle?)? take(Object? j, {bool live = false}) => j is! Map
        ? null
        : _assembleCa({'issues': [issue.json]}, j['cards'], j['practice'], _dict(j['dict']), live: live, at: DateTime.tryParse('${j['at']}'));
    (CaBundle, CaBundle?)? b;
    try {
      final d = await _bundle.load('$assetDir/old/$id.json.gz');
      b = take(jsonDecode(utf8.decode(gzip.decode(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes)))));
    } catch (_) {/* APK में यह अंक नहीं */}
    if (b == null) {
      try {
        b = take(jsonDecode(_prefs.getString('$oldPrefix$id') ?? 'null'), live: true);
      } catch (_) {}
    }
    if (b == null) {
      final got = await _fetchIssue(issue, await _getJson(Uri.parse('$base/data/i18n/en.json')), const {});
      if (got == null) return false;
      final j = {'cards': got.$1, 'practice': got.$2, 'dict': got.$3, 'at': _clock.now().toIso8601String()};
      b = take(j, live: true);
      if (b != null) await _prefs.setString('$oldPrefix$id', jsonEncode(j));
    }
    if (b == null) return false;
    _old[id] = b;
    notifyListeners();
    return true;
  }

  /// cards + practice + काम का शब्दकोश; cards न मिलें तो null
  Future<(Object, Object?, Map<String, String>)?> _fetchIssue(CaIssue i, Object? main, Map<String, String> saved) async {
    final cards = await _getJson(Uri.parse('$base${i.cards}'));
    if (cards == null || parseCaCards(cards) == null) return null;
    Object? practice;
    final pu = i.practice == null ? null : Uri.tryParse(i.practice!);
    if (pu != null) {
      practice = await _getJson(pu);
      if (parseCaPractice(practice) == null) practice = null;
    }
    // अभ्यास न मिले तो किसी और अंक का अभ्यास नहीं जोड़ते (ग़लत मेल से बचने को)
    final dict = {
      ...saved,
      ...await _dicts(main, [dictPath(Uri.parse('$base${i.cards}')), if (practice != null) dictPath(pu!)]),
    };
    return (cards, practice, {...feedToEnglish(cards, dict).used, ...feedToEnglish(practice, dict).used});
  }

  DateTime? get lastAttempt {
    final ms = _prefs.getInt(keyMeta);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// cache (अगर ठीक है) वरना APK की प्रति
  Future<void> load() async {
    final t = await _asset('ca-tags.json');
    _tags = t is Map ? _dict(t) : const {};
    _ca = _caFromCache() ?? await _caFromBundle();
    Object? cached;
    try {
      cached = (jsonDecode(_prefs.getString(keyCa) ?? '{}') as Map)['index'];
    } catch (_) {}
    _setIssues([cached, await _asset('ca-index.json')]);
    _jobs = _jobsFromCache() ?? await _jobsFromBundle();
    notifyListeners();
  }

  // ---------------------------------------------------------------- cache / bundle
  (CaBundle, CaBundle?)? _caFromCache() {
    try {
      final raw = _prefs.getString(keyCa);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return _assembleCa(j['index'], j['cards'], j['practice'], _dict(j['dict']), live: true, at: DateTime.tryParse('${j['at']}'));
    } catch (_) {
      return null;
    }
  }

  (JobsFeed, JobsFeed?)? _jobsFromCache() {
    try {
      final raw = _prefs.getString(keyJobs);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return _assembleJobs(j['feed'], _dict(j['dict']), live: true, at: DateTime.tryParse('${j['at']}'));
    } catch (_) {
      return null;
    }
  }

  Future<Object?> _asset(String name) async {
    try {
      return jsonDecode(await _bundle.loadString('$assetDir/$name'));
    } catch (_) {
      return null;
    }
  }

  Future<(CaBundle, CaBundle?)?> _caFromBundle() async =>
      _assembleCa(await _asset('ca-index.json'), await _asset('ca-cards.json'), await _asset('ca-practice.json'), parseFeedDict(await _asset('en.json')), live: false);

  Future<(JobsFeed, JobsFeed?)?> _jobsFromBundle() async => _assembleJobs(await _asset('jobs.json'), parseFeedDict(await _asset('en.json')), live: false);

  /// वन-लाइनर/MCQ के हाथ से जाँचे विषय (ca_tagger.dart)
  Map<String, String> _tags = const {};

  /// index की सबसे नई प्रविष्टि + उसके cards (+ अभ्यास)। cards ग़लत हों तो null।
  (CaBundle, CaBundle?)? _assembleCa(Object? index, Object? cards, Object? rawPractice, Map<String, String> dict, {required bool live, DateTime? at}) {
    final issues = parseCaIndex(index);
    final c = parseCaCards(cards);
    if (issues == null || c == null) return null;
    final id = cards is Map ? '${cards['id']}' : null;
    final issue = issues.firstWhere((i) => i.id == id, orElse: () => issues.first);
    final practice = withCaTags(rawPractice, c, _tags);
    final p = parseCaPractice(practice);
    final hi = CaBundle(issue, c, p, live: live, fetchedAt: at);
    final ce = feedToEnglish(cards, dict), pe = feedToEnglish(practice, dict);
    if (ce.used.isEmpty && pe.used.isEmpty) return (hi, null);
    return (hi, CaBundle(issue, parseCaCards(ce.json) ?? c, parseCaPractice(pe.json), live: live, fetchedAt: at, english: ce.share >= _mostly));
  }

  static (JobsFeed, JobsFeed?)? _assembleJobs(Object? feed, Map<String, String> dict, {required bool live, DateTime? at}) {
    final hi = parseJobs(feed, live: live, fetchedAt: at);
    if (hi == null || hi.items.isEmpty) return null;
    final en = feedToEnglish(feed, dict);
    return (hi, en.used.isEmpty ? null : parseJobs(en.json, live: live, fetchedAt: at, english: en.share >= _mostly));
  }

  /// इतना हिस्सा English में हो तो "केवल हिंदी" का निशान नहीं
  static const _mostly = .9;

  static Map<String, String> _dict(Object? v) => v is Map ? {for (final e in v.entries) '${e.key}': '${e.value}'} : const {};

  /// पिछली बार के शब्दकोश की काम वाली पंक्तियाँ (इस बार शब्दकोश न उतरे तो English न जाए)
  Map<String, String> _savedDict(String key) {
    try {
      return _dict((jsonDecode(_prefs.getString(key) ?? '{}') as Map)['dict']);
    } catch (_) {
      return const {};
    }
  }

  // ---------------------------------------------------------------- network
  static bool allowedUrl(Uri u) =>
      u.scheme == 'https' && (u.host == host || (u.host.endsWith('.usrfiles.com') && u.path.startsWith('/ugd/')));

  Future<Object?> _getJson(Uri u) async {
    if (!allowedUrl(u)) return null;
    final body = await _http(u);
    if (body == null) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  /// 6 घंटे में एक बार (force = टेस्ट/खींचकर ताज़ा)। कोई भी गड़बड़ी चुपचाप — मौजूदा डेटा बना रहता है।
  Future<void> refresh({bool force = false}) async {
    if (_refreshing) return;
    final last = lastAttempt;
    if (!force && last != null && _clock.now().difference(last) < minInterval) return;
    _refreshing = true;
    await _prefs.setInt(keyMeta, _clock.now().millisecondsSinceEpoch);
    try {
      final main = _getJson(Uri.parse('$base/data/i18n/en.json'));
      await Future.wait([_refreshCa(main), _refreshJobs(main)]);
    } finally {
      _refreshing = false;
    }
  }

  /// वेबसाइट की डेटा-फ़ाइल का शब्दकोश: /data/x.json → /data/i18n/d/x.json, usrfiles …/ugd/f.json → /data/i18n/u/f.json
  static String dictPath(Uri u) => u.host == host ? u.path.replaceFirst('/data/', '/data/i18n/d/') : '/data/i18n/u/${u.pathSegments.last}';

  /// [paths] के शब्दकोश। [main] = en.json: उसका `t` सबसे नीचे, `m` = किस शब्दकोश का पुराना हिस्सा Wix media में है।
  Future<Map<String, String>> _dicts(Object? main, List<String> paths) async {
    final m = main is Map && main['m'] is Map ? main['m'] as Map : const {};
    final out = {...parseFeedDict(main)};
    for (final p in paths) {
      final old = m[p];
      // करंट अफ़ेयर्स: "m" में हो तो केवल वही (वेबसाइट का नियम; सीधे पथ पर अंक 12 का पुराना, कम साफ़ अनुवाद पड़ा है)।
      // नौकरियाँ: "m" = पुराना हिस्सा, ऊपर से सीधे पथ का नया।
      final direct = p.endsWith('/jobs.json') || !(old is String || (old is List && old.isNotEmpty));
      for (final u in [if (old is String) old else if (old is List) ...old, if (direct) '$base$p']) {
        final uri = Uri.tryParse('$u'.startsWith('/') ? '$base$u' : '$u');
        if (uri != null) out.addAll(parseFeedDict(await _getJson(uri)));
      }
    }
    return out;
  }

  Future<void> _refreshCa(Future<Object?> main) async {
    final index = await _getJson(Uri.parse('$base/data/ca-cards/index.json'));
    final issues = parseCaIndex(index);
    if (issues == null) return;
    final got = await _fetchIssue(issues.first, await main, _savedDict(keyCa));
    if (got == null) return;
    final (cards, practice, used) = got;
    final at = _clock.now();
    final b = _assembleCa(index, cards, practice, used, live: true, at: at);
    if (b == null) return;
    await _prefs.setString(keyCa, jsonEncode({'index': index, 'cards': cards, 'practice': practice, 'dict': used, 'at': at.toIso8601String()}));
    _ca = b;
    _setIssues([index, await _asset('ca-index.json')]);
    notifyListeners();
  }

  Future<void> _refreshJobs(Future<Object?> main) async {
    final feed = await _getJson(Uri.parse('$base/data/jobs.json'));
    if (parseJobs(feed, live: true)?.items.isEmpty ?? true) return;
    final at = _clock.now();
    final dict = {..._savedDict(keyJobs), ...await _dicts(await main, const ['/data/i18n/d/jobs.json'])};
    final f = _assembleJobs(feed, dict, live: true, at: at);
    if (f == null) return;
    await _prefs.setString(keyJobs, jsonEncode({'feed': feed, 'dict': feedToEnglish(feed, dict).used, 'at': at.toIso8601String()}));
    _jobs = f;
    notifyListeners();
  }

  Future<void> clearCache() async {
    _old.clear();
    for (final k in [keyCa, keyJobs, keyMeta, ..._prefs.getKeys().where((k) => k.startsWith(oldPrefix))]) {
      await _prefs.remove(k);
    }
    await load();
  }
}
