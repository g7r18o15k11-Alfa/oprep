// AI टीचर रिले का ऐप-पक्ष (अनुबंध: oprep_redesign/ai_teacher/relay_api.md, v1 19 दिसं + v1.2 20 दिसं: marks, again)।
// - आधार-पता कभी code में नहीं: हर बार पन्ना खुलने पर (और नेटवर्क-फ़ेल पर) Drive की स्थिर फ़ाइल से {"base": "..."}।
//   आख़िरी अच्छा base फ़ोन में; base ख़ाली = रिले बंद → "जवाब-सेवा जल्द चालू"।
// - हेडर: X-App-Id (OPrep का 8-अक्षर ऐप-ID, बिना "-"), X-App-Ver। कोई key/secret ऐप में नहीं; गिनती केवल रिले पर।
// - HTTP बदला जा सकता है ([AitHttp]) — टेस्ट नक़ली परत देते हैं। नई dependency नहीं (dart:io)।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:shared_preferences/shared_preferences.dart';

import 'version.dart';

/// Drive की स्थिर फ़ाइल (ait_url.json) — रिले का सार्वजनिक पता यहीं लिखा जाता है
const aitBaseUrl = 'https://drive.google.com/uc?export=download&id=1tDhF_uVjeLapsO3luTqmIPKyO-n_yT6f';

/// फ़ोन में सहेजी चीज़ें (web वाले 'alfa_ai_teacher_char' जैसी keys)
class AitKeys {
  /// बोलने की गति (double)
  static const speed = 'alfa_ai_teacher_speed';
  static const teacher = 'alfa_ai_teacher_char';
  static const mode = 'alfa_ai_teacher_mode';
  static const base = 'alfa_ai_teacher_base';
  static const sound = 'alfa_ai_teacher_sound';
  static const lastQ = 'alfa_ai_teacher_lastq';
}

/// HTTP उत्तर; status 0 = नेटवर्क नहीं/समय पूरा
class AitResp {
  const AitResp(this.status, this.body);
  final int status;
  final String body;
}

typedef AitHttp = Future<AitResp> Function(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout);

const _maxBytes = 256 * 1024;

Future<AitResp> defaultAitHttp(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent = 'OPrep';
  try {
    final req = await client.openUrl(method, uri).timeout(timeout);
    headers.forEach(req.headers.set);
    if (body != null) {
      final b = utf8.encode(body);
      req.headers.contentType = ContentType.json;
      req.contentLength = b.length;
      req.add(b);
    }
    final res = await req.close().timeout(timeout);
    final bytes = <int>[];
    await for (final chunk in res.timeout(timeout)) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) return const AitResp(0, '');
    }
    return AitResp(res.statusCode, utf8.decode(bytes, allowMalformed: true));
  } catch (_) {
    return const AitResp(0, '');
  } finally {
    client.close(force: true);
  }
}

class AitQuota {
  const AitQuota({this.freeLeft = 0, this.paidLeft = 0, this.paidExpires, this.perTap = false});
  final int freeLeft, paidLeft;
  final String? paidExpires;
  static const freePerDay = 5;

  /// रिले v1.4 (निदेशक, 27 दिसं): AI से नया जवाब मँगाने वाला हर टैप = 1 डाउट। पुराना रिले यह नहीं भेजता, तब "फिर से" आदि मुफ़्त।
  final bool perTap;
  int get left => freeLeft + paidLeft;

  static AitQuota? from(Object? j) {
    if (j is! Map) return null;
    return AitQuota(freeLeft: _int(j['free_left']), paidLeft: _int(j['paid_left']), paidExpires: j['paid_expires']?.toString(), perTap: j['per_tap'] == true);
  }
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// कलम का निशान (relay_api.md v1.2): [line] पंक्ति (0 से), [type] circle|underline|box|arrow|tick|star, [text] पंक्ति का अंश।
/// पुराना रिले (v1.1) marks नहीं भेजता → ख़ाली सूची।
class AitMark {
  const AitMark(this.line, this.type, this.text);
  final int line;
  final String type, text;
  static const types = {'circle', 'underline', 'box', 'arrow', 'tick', 'star'};

  /// हर कदम में अधिकतम 2; अनजाना type/बिगड़ा रूप छोड़ दिया जाता है
  static List<AitMark> list(Object? j) {
    final out = <AitMark>[];
    if (j is! List) return out;
    for (final e in j) {
      if (out.length >= 2) break;
      if (e is! Map) continue;
      final t = '${e['type'] ?? ''}'.trim();
      if (!types.contains(t)) continue;
      out.add(AitMark(_int(e['line']), t, '${e['text'] ?? ''}'));
    }
    return out;
  }
}

/// बोलने वाला एक टुकड़ा: say = आवाज़, board = स्लेट पर लिखी पंक्तियाँ, marks = कलम के निशान
class AitStep {
  const AitStep(this.say, this.board, [this.marks = const []]);
  final String say;
  final List<String> board;
  final List<AitMark> marks;
  static List<AitStep> list(Object? j) => [
    if (j is List)
      for (final e in j)
        if (e is Map)
          AitStep(
            '${e['say'] ?? ''}',
            [
              if (e['board'] is List)
                for (final l in e['board'] as List) '$l',
            ],
            AitMark.list(e['marks']),
          ),
  ];
}

class AitPractice {
  const AitPractice({required this.q, required this.say, required this.ans, required this.hint});
  final String q, say, hint;

  /// उत्तर (संख्या; रिले कभी पाठ भी भेज सकता है)
  final String ans;
  static AitPractice? from(Object? j) {
    if (j is! Map || '${j['q'] ?? ''}'.trim().isEmpty || j['ans'] == null) return null;
    return AitPractice(q: '${j['q']}', say: '${j['say'] ?? ''}', ans: '${j['ans']}', hint: '${j['hint'] ?? ''}');
  }

  /// छात्र का उत्तर सही? (संख्या हो तो संख्या से, वरना अक्षर से)
  bool check(String given) {
    final a = num.tryParse(ans.replaceAll(',', '').trim()), g = num.tryParse(given.replaceAll(',', '').trim());
    if (a != null && g != null) return (a - g).abs() < 1e-6 * (a.abs() > 1 ? a.abs() : 1);
    return given.trim().isNotEmpty && given.trim() == ans.trim();
  }
}

/// /ask का उत्तर (kind: answer | clarify | follow | offtopic | again)
class AitReply {
  AitReply(this.j);
  final Map j;
  String get kind => '${j['kind'] ?? ''}';
  String? get doubtId => j['doubt_id']?.toString();
  String get title => '${j['title'] ?? ''}';
  List<AitStep> get hints => AitStep.list(j['hints']);
  List<AitStep> get steps => AitStep.list(j['steps']);
  String get answer => '${j['answer'] ?? ''}';
  String get answerSay => '${j['answer_say'] ?? ''}';
  AitPractice? get practice => AitPractice.from(j['practice']);
  bool get checked => j['src'] is Map && (j['src'] as Map)['checked'] == true;
  String get ask => '${j['ask'] ?? ''}';
  List<String> get options => [
    if (j['options'] is List)
      for (final o in j['options'] as List) '$o',
  ];
  String get say => '${j['say'] ?? ''}';
  List<String> get board => [
    if (j['board'] is List)
      for (final l in j['board'] as List) '$l',
  ];
  AitQuota? get quota => AitQuota.from(j['quota']);

  /// kind "again" (v1.2): कौन-सी गहराई (1..3) का उत्तर
  int get depth => _int(j['depth']);
}

/// जवाब के किसी भी पाठ में देवनागरी अक्षर?
bool aitHasDevanagari(Object? v) {
  if (v is String) return RegExp(r'[\u0900-\u097F]').hasMatch(v);
  if (v is List) return v.any(aitHasDevanagari);
  if (v is Map) return v.values.any(aitHasDevanagari);
  return false;
}

/// अनुरोध का नतीजा: [status] HTTP (0 = नेटवर्क/समय, -1 = रिले बंद/पता नहीं), [json] उत्तर
class AitResult {
  const AitResult(this.status, [this.json = const {}]);
  final int status;
  final Map json;
  bool get ok => status == 200;
  bool get off => status == -1;
}

class AitApi {
  AitApi({required this.prefs, required this.appId, AitHttp? http}) : _http = http ?? defaultHttp;
  final SharedPreferences prefs;
  final String appId;
  final AitHttp _http;

  /// पूरे ऐप का डिफ़ॉल्ट (टेस्ट बदल सकते हैं)
  static AitHttp defaultHttp = defaultAitHttp;

  String? base;

  /// Drive की पता-फ़ाइल पिछली बार पहुँची? (नेट बंद और रिले बंद में फ़र्क)
  bool netOk = true;

  Map<String, String> get _headers => {'X-App-Id': appId.replaceAll('-', ''), 'X-App-Ver': appVersion, 'Accept': 'application/json'};

  /// Drive से आधार-पता। Drive न मिले → आख़िरी अच्छा base; Drive पर base ख़ाली → null (रिले बंद)।
  Future<String?> resolveBase() async {
    final r = await _http('GET', Uri.parse(aitBaseUrl), const {'Accept': 'application/json'}, null, const Duration(seconds: 12));
    netOk = r.status != 0;
    if (r.status == 200) {
      try {
        final j = jsonDecode(r.body);
        if (j is Map) {
          final b = '${j['base'] ?? ''}'.trim();
          if (b.isEmpty || !b.startsWith('https://')) {
            base = null;
            return null;
          }
          base = b.endsWith('/') ? b.substring(0, b.length - 1) : b;
          await prefs.setString(AitKeys.base, base!);
          return base;
        }
      } catch (_) {}
    }
    final saved = prefs.getString(AitKeys.base);
    base = (saved == null || saved.isEmpty) ? null : saved;
    return base;
  }

  Future<AitResult> _call(String method, String path, [Map<String, Object?>? body, Duration timeout = const Duration(seconds: 60)]) async {
    if (base == null) {
      await resolveBase();
      if (base == null) return const AitResult(-1);
    }
    var r = await _send(method, path, body, timeout);
    if (r.status == 0) {
      // नेटवर्क-फ़ेल/समय पूरा: पता बदला हो सकता है — Drive फिर पढ़कर एक बार और
      await resolveBase();
      if (base == null) return const AitResult(-1);
      r = await _send(method, path, body, timeout);
    }
    return r;
  }

  Future<AitResult> _send(String method, String path, Map<String, Object?>? body, Duration timeout) async {
    final r = await _http(method, Uri.parse('$base$path'), _headers, body == null ? null : jsonEncode(body), timeout);
    if (r.status == 0) return const AitResult(0);
    Map j = const {};
    try {
      final d = jsonDecode(r.body);
      if (d is Map) j = d;
    } catch (_) {}
    return AitResult(r.status, j);
  }

  static final _rnd = Random();

  /// हर अनुरोध की पहचान: नेट टूटने पर [_call] वही दोबारा भेजे तो रिले वही जवाब लौटाए और डाउट एक ही बार कटे
  static String _rid() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(1 << 30).toRadixString(36)}';

  Future<AitResult> quota() => _call('GET', '/quota', null, const Duration(seconds: 15));

  /// नया डाउट; [ctx] clarify के बाद भरा जाता है
  Future<AitResult> ask({required String q, required String mode, required String teacher, Map<String, String?>? ctx, String lang = 'hi'}) => _call('POST', '/ask', {
    'rid': _rid(),
    'q': q,
    'lang': lang,
    'mode': mode,
    'teacher': teacher,
    'ctx': {'subject': ctx?['subject'], 'topic': ctx?['topic'], 'level': ctx?['level']},
    'follow': null,
  });

  /// उसी डाउट के बीच "और पूछें"; [expect] = इसी सवाल का पहले बताया उत्तर (जवाब उससे न मिले तो ऐप दिखाता नहीं, रिले काटती नहीं)
  Future<AitResult> follow({required String doubtId, required int step, required String q, required String mode, required String teacher, String lang = 'hi', String expect = ''}) =>
      _call('POST', '/ask', {
        'rid': _rid(),
        'q': q,
        'lang': lang,
        'mode': mode,
        'teacher': teacher,
        'ctx': {'subject': null, 'topic': null, 'level': null},
        'follow': {'doubt_id': doubtId, 'step': step, 'q': q, if (expect.isNotEmpty) 'expect': expect},
      });

  /// "फिर से समझाओ" (v1.2): और सरल नए कदम, [depth] 1..3, [prev] पिछली board-पंक्तियाँ ' ; ' से जुड़ी।
  /// रिले v1.4 पर 1 डाउट। q भी भेजा जाता है ताकि पुराना रिले (v1.1) इसे साधारण follow माने, टूटे नहीं।
  Future<AitResult> again({required String doubtId, required int depth, required String prev, required String q, required String mode, required String teacher, String lang = 'hi', String expect = ''}) =>
      _call('POST', '/ask', {
        'rid': _rid(),
        'q': q,
        'lang': lang,
        'mode': mode,
        'teacher': teacher,
        'ctx': {'subject': null, 'topic': null, 'level': null},
        'follow': {'doubt_id': doubtId, 'again': true, 'depth': depth.clamp(1, 3), 'prev': prev.length > 900 ? prev.substring(0, 900) : prev, 'q': q, if (expect.isNotEmpty) 'expect': expect},
      });

  /// यह फ़ोन [what] की परख में पहली बार कब दिखा → {first: ms} (रिले v1.4; पुराना रिले 404)
  Future<AitResult> trial(String what, Map<String, Object?> phone) => _call('POST', '/trial', {'what': what, ...phone}, const Duration(seconds: 15));

  Future<AitResult> redeem(String code) => _call('POST', '/redeem', {'code': code.trim()}, const Duration(seconds: 20));
}
