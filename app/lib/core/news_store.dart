// "आज का समाचार" (निदेशक, 27 दिसं 2026): रोज़ की छोटी ख़बरें Drive की एक स्थिर फ़ाइल से (करार: aaj_samachar/CONTRACT.md, v1)।
// - ऐप खुलने पर और 30 मिनट बाद फिर पढ़ता है, ताकि ग़लत ख़बर हटे तो जल्दी हटे। नेट न हो / JSON टूटा / 3 से कम ख़बरें: चुपचाप कुछ नहीं।
// - `on` छात्रों का स्विच; false हो तब केवल `preview` में लिखी छाप वाले ऐप-ID को दिखता है।
// - फ़ोन में पिछले 30 अंक (केवल पाठ, ~200 KB)। आवाज़ केवल "सुनिए" पर उतरती है।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart' show sha256;
import 'package:material_ui/material_ui.dart' show ChangeNotifier;

import 'ai_teacher_api.dart' show AitHttp, defaultAitHttp;
import 'safe_notifier.dart';
import 'storage.dart';

const kNewsUrl = 'https://drive.google.com/uc?export=download&id=10rhzV_ipL2K1mJ6lFDS7XR-pIk5DZxdF';

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
Map _m(Object? v) => v is Map ? v : const {};
bool _web(String? u) => u != null && (Uri.tryParse(u)?.isScheme('https') ?? false);

typedef NewsSource = ({String hi, String en, String url});

class NewsItem {
  NewsItem._(this.id, this.cat, this.day, this._hi, this._en, this.src);
  final String id, cat;
  final String? day;
  final (String t, String p) _hi;
  final (String t, String p)? _en;
  final List<NewsSource> src;

  /// अंग्रेज़ी न हो तो हिंदी पाठ
  (String t, String p) text(String lang) => lang == 'en' ? (_en ?? _hi) : _hi;

  static const cats = {'scheme', 'appoint', 'award', 'sport', 'defence', 'science', 'economy', 'bihar', 'world', 'nation'};

  static (String, String)? _pair(Object? v) {
    final t = _s(_m(v)['t']), p = _s(_m(v)['p']);
    return t == null || p == null ? null : (t, p);
  }

  static NewsItem? parse(Object? j) {
    final id = _s(_m(j)['id']), hi = _pair(_m(j)['hi']);
    if (id == null || hi == null) return null;
    final cat = _s(_m(j)['cat']);
    final src = <NewsSource>[];
    for (final x in _m(j)['src'] is List ? _m(j)['src'] as List : const []) {
      final n = _m(_m(x)['name']), url = _s(_m(x)['url']);
      final nh = _s(n['hi']) ?? _s(n['en']);
      if (nh != null && _web(url)) src.add((hi: nh, en: _s(n['en']) ?? nh, url: url!));
    }
    return NewsItem._(id, cats.contains(cat) ? cat! : 'nation', _s(_m(j)['day']), hi, _pair(_m(j)['en']), src);
  }
}

class NewsMcq {
  NewsMcq._(this.id, this.answer, this.qHi, this.oHi, this.xHi, this.qEn, this.oEn, this.xEn);
  final String id, qHi;
  final int answer;
  final List<String> oHi;
  final String? xHi, qEn, xEn;
  final List<String>? oEn;

  static (String, List<String>, String?)? _side(Object? v) {
    final q = _s(_m(v)['q']), o = _m(v)['o'];
    if (q == null || o is! List || o.length != 4 || o.any((x) => _s(x) == null)) return null;
    return (q, [for (final x in o) _s(x)!], _s(_m(v)['x']));
  }

  static NewsMcq? parse(Object? j) {
    final id = _s(_m(j)['id']), a = _m(j)['a'], hi = _side(_m(j)['hi']), en = _side(_m(j)['en']);
    if (id == null || a is! int || a < 0 || a > 3 || hi == null) return null;
    return NewsMcq._(id, a, hi.$1, hi.$2, hi.$3, en?.$1, en?.$2, en?.$3);
  }
}

class NewsAudio {
  NewsAudio._(this.url, this.sec, this.bytes, this.sha);
  final String url, sha;
  final int sec, bytes;
  static const maxBytes = 6 * 1024 * 1024;

  static NewsAudio? parse(Object? j) {
    final url = _s(_m(j)['url']), sha = _s(_m(j)['sha256']), b = _m(j)['bytes'], s = _m(j)['sec'];
    if (!_web(url) || sha == null || b is! num || b <= 0 || b > maxBytes) return null;
    return NewsAudio._(url!, s is num ? s.round() : 0, b.round(), sha.toLowerCase());
  }
}

class NewsIssue {
  NewsIssue._(this.raw, this.date, this._titleHi, this._titleEn, this.minutes, this.items, this.mcq, this._audio, this._say);
  final Map<String, Object?> raw;
  final DateTime date;
  final String? _titleHi, _titleEn;
  final int minutes;
  final List<NewsItem> items;
  final List<NewsMcq> mcq;
  final Map<String, NewsAudio> _audio;
  final Map<String, List<String>> _say;

  String get day => dayKey(date);
  String? title(String lang) => lang == 'en' ? (_titleEn ?? _titleHi) : _titleHi;
  NewsAudio? audio(String lang) => _audio[lang];

  /// फ़ोन की आवाज़ के लिए वाक्य; न हों तो ख़बरों का अपना पाठ
  List<String> say(String lang) => _say[lang] ?? [for (final i in items) ...[i.text(lang).$1, i.text(lang).$2]];

  static const minItems = 3;

  static NewsIssue? parse(Object? j) {
    final m = _m(j);
    final d = _s(m['date']);
    if (d == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) return null;
    final date = DateTime.tryParse(d);
    if (date == null || m['items'] is! List) return null;
    final items = [for (final x in m['items'] as List) ?NewsItem.parse(x)];
    if (items.length < minItems) return null;
    final t = _m(m['title']), au = _m(m['audio']), say = _m(m['say']);
    return NewsIssue._(
      {for (final k in const ['v', 'date', 'title', 'minutes', 'items', 'mcq', 'audio', 'say']) if (m[k] != null) k: m[k]},
      date,
      _s(t['hi']),
      _s(t['en']),
      m['minutes'] is num ? (m['minutes'] as num).round() : 2,
      items,
      [for (final x in m['mcq'] is List ? m['mcq'] as List : const []) ?NewsMcq.parse(x)],
      {for (final l in const ['hi', 'en']) l: ?NewsAudio.parse(au[l])},
      {for (final l in const ['hi', 'en']) if (say[l] is List && (say[l] as List).isNotEmpty) l: [for (final x in say[l] as List) ?_s(x)]},
    );
  }
}

class NewsStore extends ChangeNotifier with SafeNotifier {
  NewsStore(this._store, this._clock, {this.http});
  final Store _store;
  final Clock _clock;
  final AitHttp? http;

  /// टेस्ट बदल सकते हैं
  static AitHttp defaultHttp = defaultAitHttp;

  static const key = 'oprep_news_v1';
  static const keepIssues = 30, version = 1;
  static const fresh = Duration(minutes: 30);

  final Map<String, NewsIssue> _issues = {};
  final Set<String> _paid = {}; // इन प्रश्नों के सिक्के मिल चुके
  bool _on = false;
  List<String> _preview = const [];
  String? _popupDay;
  DateTime? _fetchedAt;
  bool _busy = false;

  /// इस फ़ोन का ऐप-ID (AppState देता है): on=false में केवल preview वाले देखते हैं
  String appId = '';

  /// ऐप-ID की छाप: aaj.json सबके लिए खुली है, इसलिए उसमें असली ID नहीं, यही छाप आती है
  static String previewMark(String id) =>
      'h:${sha256.convert(utf8.encode('aaj|${id.replaceAll('-', '').toUpperCase()}')).toString().substring(0, 8)}';

  /// इस फ़ोन पर समाचार दिखे?
  bool get visible => _issues.isNotEmpty && (_on || (appId.isNotEmpty && _preview.contains(previewMark(appId))));

  /// भारत का आज (फ़ोन किसी भी समय-क्षेत्र में हो)
  String get todayIst => dayKey(_clock.now().toUtc().add(const Duration(hours: 5, minutes: 30)));

  /// नए पहले
  List<NewsIssue> get issues => visible ? (_issues.values.toList()..sort((a, b) => b.date.compareTo(a.date))) : const [];
  NewsIssue? get today => visible ? _issues[todayIst] : null;

  /// popup दिन में एक ही बार
  bool get popupDue => today != null && _popupDay != todayIst;
  void popupShown() {
    _popupDay = todayIst;
    _save();
  }

  /// इन प्रश्नों में से कितनों के सिक्के अभी मिलने हैं (और उन्हें "मिल चुका" लिख दे)
  int payOnce(Iterable<String> ids) {
    final n = ids.where(_paid.add).length;
    if (n > 0) _save();
    return n;
  }

  void load() {
    final j = _store.read(key);
    if (j == null) return;
    for (final x in j['is'] as List? ?? const []) {
      final i = NewsIssue.parse(x);
      if (i != null) _issues[i.day] = i;
    }
    _on = j['on'] == true;
    _preview = [for (final x in j['pv'] as List? ?? const []) '$x'];
    _paid.addAll([for (final x in j['pd'] as List? ?? const []) '$x']);
    _popupDay = j['pp'] as String?;
  }

  void _save() {
    final all = _issues.values.toList()..sort((a, b) => b.date.compareTo(a.date));
    for (final x in all.skip(keepIssues)) {
      _issues.remove(x.day);
    }
    _store.write(key, {
      'is': [for (final x in all.take(keepIssues)) x.raw],
      'on': _on,
      'pv': _preview,
      'pd': _paid.toList().reversed.take(200).toList().reversed.toList(),
      if (_popupDay != null) 'pp': _popupDay,
    });
  }

  void reset() {
    _issues.clear();
    _paid.clear();
    _on = false;
    _preview = const [];
    _popupDay = null;
    _fetchedAt = null;
  }

  Future<Map?> _get(String url) async {
    final r = await (http ?? defaultHttp)('GET', Uri.parse(url), const {'Accept': 'application/json'}, null, const Duration(seconds: 12));
    if (r.status != 200) return null;
    try {
      final j = jsonDecode(r.body);
      return j is Map ? j : null;
    } catch (_) {
      return null;
    }
  }

  /// ऐप खुलने/लौटने पर; 30 मिनट के अंदर दोबारा नहीं
  Future<void> refresh({bool force = false}) async {
    final at = _fetchedAt;
    if (_busy || (!force && at != null && _clock.now().difference(at) < fresh)) return;
    _busy = true;
    try {
      var j = await _get(kNewsUrl);
      final next = _s(j?['next_url']);
      if (_web(next)) j = await _get(next!) ?? j; // एक ही छलाँग
      if (j == null) return;
      _fetchedAt = _clock.now();
      final v = j['v'];
      if (v is! int || v > version || v < 1) {
        _on = false; // नया ढाँचा: यह ऐप नहीं पढ़ सकता
        _preview = const [];
      } else {
        final i = NewsIssue.parse(j);
        _on = j['on'] == true;
        _preview = [for (final x in j['preview'] is List ? j['preview'] as List : const []) '$x'];
        if (i != null) {
          _issues[i.day] = i;
        } else if (_s(j['date']) case final d?) {
          _issues.remove(d); // ख़बरें हटा ली गईं
        }
      }
      _save();
      notifyListeners();
    } finally {
      _busy = false;
    }
  }

  /// "सुनिए": फ़ाइल उतारकर आकार और sha256 मिलाओ; कुछ भी गड़बड़ = null (तब फ़ोन की आवाज़ पढ़ती है)
  static Future<File?> audioFile(NewsAudio a, Directory dir) async {
    final f = File('${dir.path}/news_${a.sha.substring(0, a.sha.length.clamp(0, 16))}.mp3');
    if (f.existsSync() && f.lengthSync() == a.bytes) return f;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'OPrep';
    try {
      final res = await (await client.getUrl(Uri.parse(a.url)).timeout(const Duration(seconds: 12))).close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final b = BytesBuilder(copy: false);
      await for (final c in res.timeout(const Duration(seconds: 15))) {
        b.add(c);
        if (b.length > a.bytes) return null;
      }
      final d = b.takeBytes();
      if (d.length != a.bytes || sha256.convert(d).toString() != a.sha) return null;
      for (final x in dir.listSync().whereType<File>().where((x) => x.uri.pathSegments.last.startsWith('news_'))) {
        x.deleteSync();
      }
      await f.writeAsBytes(d, flush: true);
      return f;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
