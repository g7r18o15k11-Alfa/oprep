import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
class FeedService extends ChangeNotifier {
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

  DateTime? get lastAttempt {
    final ms = _prefs.getInt(keyMeta);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// cache (अगर ठीक है) वरना APK की प्रति
  Future<void> load() async {
    _ca = _caFromCache() ?? await _caFromBundle();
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

  /// index की सबसे नई प्रविष्टि + उसके cards (+ अभ्यास)। cards ग़लत हों तो null।
  static (CaBundle, CaBundle?)? _assembleCa(Object? index, Object? cards, Object? practice, Map<String, String> dict, {required bool live, DateTime? at}) {
    final issues = parseCaIndex(index);
    final c = parseCaCards(cards);
    if (issues == null || c == null) return null;
    final id = cards is Map ? '${cards['id']}' : null;
    final issue = issues.firstWhere((i) => i.id == id, orElse: () => issues.first);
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
      for (final u in [if (old is String) old else if (old is List) ...old, '$base$p']) {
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
    final latest = issues.first;
    final cards = await _getJson(Uri.parse('$base${latest.cards}'));
    if (parseCaCards(cards) == null) return;
    Object? practice;
    final pu = latest.practice == null ? null : Uri.tryParse(latest.practice!);
    if (pu != null) {
      practice = await _getJson(pu);
      if (parseCaPractice(practice) == null) practice = null;
    }
    // नया अंक: अभ्यास न मिले तो पुराने अंक का अभ्यास नहीं जोड़ते (ग़लत मेल से बचने को)
    final at = _clock.now();
    final dict = {
      ..._savedDict(keyCa),
      ...await _dicts(await main, [dictPath(Uri.parse('$base${latest.cards}')), if (practice != null) dictPath(pu!)]),
    };
    final b = _assembleCa(index, cards, practice, dict, live: true, at: at);
    if (b == null) return;
    final used = {...feedToEnglish(cards, dict).used, ...feedToEnglish(practice, dict).used};
    await _prefs.setString(keyCa, jsonEncode({'index': index, 'cards': cards, 'practice': practice, 'dict': used, 'at': at.toIso8601String()}));
    _ca = b;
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
    for (final k in [keyCa, keyJobs, keyMeta]) {
      await _prefs.remove(k);
    }
    await load();
  }
}
