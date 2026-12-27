// AI टीचर — असली डाउट-पन्ना (दौर 8)। रिले का अनुबंध: oprep_redesign/ai_teacher/relay_api.md;
// रूप: ai_teacher/v3 (HUD पट्टी, सुनहरी नाम-पट्टी, काली स्लेट #0E1116, कटे कोनों के बटन)।
// - दो असली टीचर: सर ('r', डिफ़ॉल्ट) और मैम ('rf'); चुनाव याद (AitKeys.teacher)।
// - अवतार: छात्र लिख रहा हो → सुनने वाला लूप (मैम: स्थिर चेहरा, उनकी क्लिप आने तक); टीचर बोल रहे हों → बोलने वाला लूप;
//   वरना स्थिर चेहरा और हर 14 से. पर एक बार हाथ हिलाकर हाय। कम-एनिमेशन (GfxScope.still) में हमेशा स्थिर चेहरा।
// - आवाज़: फ़ोन TTS (सर = पुरुष hi-IN, मैम = महिला hi-IN); pitch/गति से छेड़छाड़ नहीं। तय वाक्य बोले नहीं जाते (वे AI Awaaz के होंगे)।
//   उस लिंग की आवाज़ फ़ोन में न हो तो डिफ़ॉल्ट आवाज़ नहीं — टीचर की आवाज़ बंद और एक पंक्ति (दौर 9, समीक्षा 11)।
// - v1.2 (L_ai_gate, नमूना v4_app.js): कदमों पर कलम के निशान (steps[].marks → PenLine), पूरा हल लिखने के बाद गेट
//   "समझ आया" / "फिर से समझाओ"; "फिर से" = follow {again, depth 1..3, prev} → नया पन्ना, और सरल कदम।
//   depth 3 के बाद "फिर से" नहीं — सीधे "और पूछें" वाली पंक्ति। पुराना रिले (v1.1) marks/again नहीं जानता: निशान नहीं,
//   "फिर से" पर साफ़ पंक्ति (और उसका छोटा follow-जवाब बोर्ड पर)।
// - 25 दिसं (निदेशक, v0.5.7 फ़ोन-जाँच): डाउट के जवाब में भी पाठ v2.5 वाले चार नियंत्रण (बोलने की गति − / +, "धीरे पढ़ाएँ" / "तेज़ पढ़ाएँ");
//   "अगला" → "अगला स्टेप", एक बार में एक ही कदम; कलम हर फ़ोन पर चलती है (lite/बैटरी-सेवर में भी, लिखावट सजावट नहीं, पढ़ाई है);
//   अभ्यास पर "स्किप करें" / "आप समझाइए"। ये सब follow/again से।
// - 27 दिसं (निदेशक): AI से नया जवाब मँगाने वाला हर टैप = 1 डाउट (रिले v1.4, quota.per_tap)। ऐसे हर बटन पर ⚡ और ऊपर एक पंक्ति
//   "⚡ = 1 डाउट · N बचे"; 0 बचे हों तो बटन रिचार्ज पर ले जाए, चल रहा हल वहीं रहे। अगला स्टेप, गति, सहेजा हल: कुछ नहीं कटता।
// - 27 दिसं (निदेशक): लिखने का खाना हर हालत में दिखता है; हल के बीच लिखा सवाल इसी डाउट पर जाता है और हल वहीं से आगे चलता है।
//   कदम पूरा होते ही "अगला स्टेप" चमकता है (LoopBtn), लिखते/बोलते समय शांत। शुरू का पन्ना: किसी भी विषय का डाउट।
// - गिनती केवल रिले पर (रोज़ 5 मुफ़्त); HUD "5 में से N बचे" /quota और हर उत्तर के quota से।
import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../content/models.dart' show Question;
import '../core/ai_teacher_api.dart';
import '../core/flavor.dart';
import '../core/l10n.dart';
import '../core/premium.dart';
import '../core/tts.dart';
import '../widgets/ai_report.dart';
import '../widgets/attract.dart' show LoopBtn;
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/topic_picker.dart' show openStudyKind;
import 'ai_lesson.dart';
import 'ai_teacher_recharge.dart';

/// AI टीचर का चेहरा (assets/ai_teacher/) — सर; मैम के लिए [aitFace]
const aiTeacherFace = 'assets/ai_teacher/avatar_128.png';

/// स्लेट और पन्ने के रंग (v3 नाप: स्लेट पर हर स्याही ≥ 8:1)
/// v1.2 का "समझ आया?" गेट + "फिर से समझाओ" — चालू (निदेशक, 20 दिसं: v2.5 पाठ के साथ गेट भी चालू)।
/// एक ही स्विच: false करने पर डाउट-पन्ना हल के बाद सीधे अभ्यास/"और पूछें" दिखाता है।
bool kAitGateEnabled = true;

class AitColors {
  static const slate = Duo(0xFF0E1116, 0xFFFFFDF6, 0xFFFFFFFF);
  static const slateEdge = Duo(0xFF2A3350, 0xFFCDBF95, 0xFFD5DCE6);
  static const hint = Duo(0xFFFFE27A, 0xFF725A03, 0xFF1457B8);
  static const step = Duo(0xFF9CD3FF, 0xFF3A425E, 0xFF56657A);
  static const answer = Duo(0xFF4ADE80, 0xFF146C34, 0xFF0F7036);
  static const wrong = Duo(0xFFFF8A8A, 0xFFBD0505, 0xFFC02020);
  static const follow = Duo(0xFFD9B8FF, 0xFF6B06E0, 0xFF1457B8);
  static const hud1 = Duo(0xFF161C38, 0xFFF4EBD3, 0xFFF3F6FA);
  static const hud2 = Duo(0xFF0C1022, 0xFFFFFDF6, 0xFFFFFFFF);

  /// कलम के निशान (घेरा/रेखा/तीर/★) — नमूने जैसी लाल स्याही; डिब्बा/✓ = [answer] हरा
  static const pen = Duo(0xFFFF6B6B, 0xFFBD0505, 0xFFC02020);
}

/// अवतार की अवस्था → कौन-सी फ़ाइल (मैम की 'सुनते हुए' क्लिप अभी नहीं — तब स्थिर चेहरा)
enum AitAv { still, wave, talk, listen }

const _hasListen = {'r': true, 'rf': false};

String aitFace(String teacher) => teacher == 'rf' ? 'assets/ai_teacher/avatar_128_f.png' : aiTeacherFace;

String aitClip(String teacher, AitAv a) {
  final f = teacher == 'rf' ? '_f' : '';
  return switch (a) {
    AitAv.talk => 'assets/ai_teacher/avatar_talk_128$f.webp',
    AitAv.wave => 'assets/ai_teacher/avatar_wave_128$f.webp',
    AitAv.listen => _hasListen[teacher] == true ? 'assets/ai_teacher/avatar_listen_128.webp' : aitFace(teacher),
    AitAv.still => aitFace(teacher),
  };
}

/// बोल रहे हों तो talk; लिख रहे हों तो listen; हाय चल रहा हो तो wave; वरना still
AitAv aitAvState({required bool talking, required bool typing, required bool waving}) =>
    talking ? AitAv.talk : (typing ? AitAv.listen : (waving ? AitAv.wave : AitAv.still));

enum _Phase { loading, soon, ready }

enum _St { ready, think, talk, you, off }

enum _K { hint, step, answer, follow, practice, msg, clarify, right, wrong, rest, head }

class _Item {
  _Item(this.kind, {this.lines = const [], this.n = 0, this.text = '', this.options = const [], this.marks = const []});
  final _K kind;
  final List<String> lines;

  /// कलम के निशान (v1.2) — पुराने रिले पर ख़ाली
  final List<AitMark> marks;
  final int n;
  final String text;
  final List<String> options;

  /// अभी जुड़ा — कलम से लिखा जाए (एक ही बार)
  bool fresh = true;

  /// कलम को इस टुकड़े की सारी पंक्तियाँ लिखने का समय (आवाज़ के हिसाब से); 0 = अक्षरों से
  int writeMs = 0;
}

/// बोलने/लिखने का एक टुकड़ा
class _Play {
  const _Play(this.item, this.say);
  final _Item item;
  final String say;
}

/// "AI टीचर से समझें" (निदेशक, 27 दिसं): प्रश्न, विकल्प, सही उत्तर, छात्र का उत्तर और हमारी व्याख्या पहले से भरी।
/// रिले `q` के पहले 600 अक्षर ही लेता है, इसलिए सबसे ज़रूरी बातें आगे; व्याख्या बची जगह में। कुंजी हमेशा हमारी।
class AitQuestion {
  const AitQuestion({required this.key, required this.ask, required this.right, required this.options, required this.answer});

  /// पहला उत्तर इसी पर सहेजा: प्रश्न + चुना विकल्प + भाषा
  final String key;
  final String ask;

  /// "C) 1857"
  final String right;
  final List<String> options;
  final int answer;

  static const maxAsk = 590;
  static AitQuestion of(Question q, {required String lang, required List<String> options, required int answer, String? chosen}) {
    String one(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
    String opt(int i) => '${String.fromCharCode(65 + i)}) ${one(options[i])}';
    final right = answer < options.length ? opt(answer) : '';
    final c = chosen == null ? -1 : options.indexOf(chosen);
    final en = lang == 'en';
    final head = en
        ? 'MCQ. Correct answer: $right.${c >= 0 && c != answer ? ' I chose ${opt(c)}; first tell me why it is wrong.' : ''} Explain why the right one is right, step by step, and end with one line to remember. '
        : 'MCQ। सही उत्तर: $right।${c >= 0 && c != answer ? ' मैंने ${opt(c)} चुना; पहले बताइए वह ग़लत क्यों है।' : ''} फिर सही उत्तर क्यों सही है, कदम-कदम समझाइए, और अंत में याद रखने की एक पंक्ति। ';
    var body = '${en ? 'Question' : 'प्रश्न'}: ${one(q.text(lang))} ${[for (var i = 0; i < options.length; i++) opt(i)].join(' ')}';
    final x = one(q.explanation(lang) ?? '');
    if (x.isNotEmpty) body += ' ${en ? 'Our explanation' : 'हमारी व्याख्या'}: $x';
    body += ' ';
    final tag = '[${q.id}]';
    final room = maxAsk - head.length - tag.length;
    return AitQuestion(
      key: '${q.id}|${c < 0 ? '-' : c}|$lang',
      ask: '$head${body.length > room ? body.substring(0, room) : body}$tag',
      right: right,
      options: options,
      answer: answer,
    );
  }

  /// AI का अंतिम उत्तर साफ़-साफ़ किसी दूसरे विकल्प का है? (पक्का न हो तो false; शक पर छात्र को नहीं उलझाते)
  bool differs(String ans) {
    String n(String s) => s.toLowerCase().replaceAll(RegExp(r'[\s.,;:।()\[\]]+'), ' ').trim();
    final a = n(ans);
    if (a.isEmpty || answer >= options.length) return false;
    final m = RegExp(r'^(?:option |विकल्प )?([a-e])(?: |$)').firstMatch(a);
    if (m != null) return m[1]!.codeUnitAt(0) - 97 != answer && m[1]!.codeUnitAt(0) - 97 < options.length;
    final r = n(options[answer]);
    if (r.isEmpty || a.contains(r) || r.contains(a)) return false;
    return [for (var i = 0; i < options.length; i++) if (i != answer) n(options[i])].any((o) => o == a);
  }
}

class AiTeacherScreen extends StatefulWidget {
  const AiTeacherScreen({super.key, this.http, this.appId, this.question});

  /// भरा हुआ प्रश्न: पन्ना खुलते ही पूछा जाता है (पहला उत्तर फ़ोन में सहेजा हो तो वही, गिनती नहीं कटती)
  final AitQuestion? question;

  /// टेस्ट: नक़ली HTTP परत
  final AitHttp? http;

  /// टेस्ट: ऐप-ID (वरना Premium.instance.appId)
  final String? appId;

  @override
  State<AiTeacherScreen> createState() => AiTeacherScreenState();
}

class AiTeacherScreenState extends State<AiTeacherScreen> {
  late AitApi _api;
  bool _inited = false;
  _Phase _phase = _Phase.loading;
  String teacher = 'r';
  String? mode;
  bool sound = true;
  AitQuota? _quota;

  /// फ़ोन में टीचर के लिंग की हिंदी आवाज़ है? ('m'/'f' → true/false; अभी नहीं जाँचा तो नहीं)
  final Map<String, bool> _voiceOk = {};
  String get _gender => teacher == 'rf' ? 'f' : 'm';

  /// test: इस टीचर की आवाज़ फ़ोन में नहीं मिली (आवाज़ बंद, पंक्ति दिखती है)
  @visibleForTesting
  bool get noTeacherVoice => _voiceOk[_gender] == false;

  final List<_Item> _items = [];
  String _line = '';
  _St _st = _St.ready;
  bool _busy = false;

  /// रिले का आख़िरी जवाब अब भी देवनागरी में है? (English UI में "Hindi only" तभी)
  bool _relayHindi = false;

  // चालू डाउट
  String _q = '';
  String? _doubtId;
  bool _checked = false;
  final Map<String, String?> _ctx = {};
  int _clarifies = 0;
  final List<List<_Play>> _groups = [];

  /// चालू टुकड़े का वह हिस्सा जो अभी बोर्ड पर नहीं आया (बीच में रुके तो यहीं से आगे)
  List<_Play> _cur = [];
  bool _playing = false;
  int _stepShown = 0;
  AitPractice? _practice;
  bool _doubtDone = false;

  bool _follow = false;
  bool _practicing = false;

  // v1.2 गेट / "फिर से समझाओ"
  /// कितनी बार "फिर से" (0..3)
  int _depth = 0;

  /// पूरा हल/उत्तर लिखा जा चुका — "समझ आया" / "फिर से समझाओ" दिख रहे हैं
  bool _gate = false;

  /// इस डाउट का हल (कदम/उत्तर) बोर्ड पर चल रहा है — ख़त्म होने पर गेट
  bool _solving = false;

  /// रिले "फिर से" नहीं जानता (v1.1) — इस डाउट में बटन बंद
  bool _againOff = false;

  /// अभी बोर्ड पर चल रही समझाइश की पंक्तियाँ (again के prev के लिए)
  List<String> _lastBoard = const [];

  /// पूरी (धीमी) समझाइश के टुकड़े — "तेज़" के बाद "धीरे" दबाने पर बिना नए अनुरोध के वही फिर से
  List<_Play> _full = const [];

  /// "तेज़ पढ़ाएँ" का मिला हुआ छोटा तरीका (दोबारा दबाने पर नया अनुरोध नहीं)
  List<_Play>? _short;

  /// अभी बोर्ड पर छोटा तरीका है
  bool _shortOn = false;

  /// इस डाउट पर बटनों से बनवाए नए जवाब (फिर से / तेज़ / आप समझाइए): हर एक Gemini का ख़र्च है, इसलिए सीमा
  int _extras = 0;
  static const maxExtras = 8;

  bool get _perTap => _quota?.perTap ?? false;

  /// "फिर से" / "तेज़" / "आप समझाइए" से पहले: डाउट बचा है? 0 हो तो (ताज़ा गिनती देखकर) रिचार्ज; जुड़ गए तो वही काम आगे।
  /// चल रहा हल छेड़ा नहीं जाता।
  Future<bool> _afford() async {
    if (!_perTap || _quota!.left > 0) return true;
    final r = await _api.quota();
    if (!mounted) return false;
    if (r.ok) setState(() => _quota = AitQuota.from(r.json) ?? _quota);
    if (_quota!.left > 0) return true;
    await _handleError(AitResult(402, {'quota': r.json}));
    return mounted && _quota!.left > 0;
  }

  /// सीमा पूरी हो तो साफ़ वाक्य, और अनुरोध नहीं
  bool _overLimit() {
    if (_extras < maxExtras || _perTap) return false;
    setState(() => _line = _s.t('aitx_max'));
    return true;
  }

  /// चालू हल का उत्तर (छोटे तरीके से मिलाने के लिए)
  String _ans = '';

  /// "आप समझाइए": अभी इसी अभ्यास-सवाल का हल चल रहा है (तब "फिर से"/"तेज़" भी इसी सवाल पर)
  String? _solveQ;

  /// बोलने की गति (1.0 = फ़ोन की सामान्य); pitch कभी नहीं
  double speed = 1;
  int _rateGen = 0;
  static const speeds = [.7, .85, 1.0, 1.15, 1.3, 1.5];

  @visibleForTesting
  int get againDepth => _depth;
  @visibleForTesting
  bool get gateOpen => _gate;
  int _tries = 0;
  String _pad = '';

  bool _talking = false;
  bool _waving = false;
  Timer? _waveTimer, _waveEnd;
  int _run = 0;

  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _input.addListener(_onType);
    _focus.addListener(_onType);
  }

  bool _typingNow = false;
  double _inset = 0;
  void _onType() {
    final t = _focus.hasFocus && _input.text.isNotEmpty;
    if (t != _typingNow && mounted) setState(() => _typingNow = t);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _relabel();
    if (_inited) return;
    _inited = true;
    final st = AppScope.read(context);
    st.guru.touchFeature('aiteacher');
    final prefs = st.store.prefs;
    _api = AitApi(prefs: prefs, appId: widget.appId ?? Premium.instance.appId, http: widget.http);
    teacher = prefs.getString(AitKeys.teacher) == 'rf' ? 'rf' : 'r';
    final m = prefs.getString(AitKeys.mode);
    mode = (m == 'fast' || m == 'slow') ? m : null;
    sound = prefs.getBool(AitKeys.sound) ?? true;
    final sp = prefs.getDouble(AitKeys.speed) ?? 1;
    speed = speeds.contains(sp) ? sp : 1;
    _line = st.s.t('ait_hello');
    if (!GfxScope.calm(context)) {
      _waveTimer = Timer.periodic(const Duration(seconds: 14), (_) => _wave());
      Timer(const Duration(milliseconds: 600), _wave);
    }
    unawaited(_start());
    unawaited(_checkVoice());
  }

  Future<void> _checkVoice() async {
    final g = _gender;
    final ok = await Speaker.instance.hasVoice('hi', g);
    if (mounted && _voiceOk[g] != ok) setState(() => _voiceOk[g] = ok);
  }

  @override
  void dispose() {
    _run++;
    _waveTimer?.cancel();
    _waveEnd?.cancel();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    unawaited(Speaker.instance.stop());
    super.dispose();
  }

  /// भाषा बदली: टीचर की तय पंक्ति (नमस्ते, जल्द चालू…) भी उसी समय नई भाषा में। जवाब की भाषा सवाल वाली ही रहती है।
  String? _lineLang;
  void _relabel() {
    final now = AppScope.of(context).s, old = _lineLang;
    _lineLang = now.lang;
    if (old == null || old == now.lang) return;
    final was = S(old);
    for (final k in const ['ait_hello', 'ait_soon', 'aitx_max', 'ait_done_line', 'ait_done_line_np', 'ait_next_step_line', 'ait_next_line', 'aitg_gate_line']) {
      if (_line == was.t(k)) {
        _line = now.t(k);
        return;
      }
    }
  }

  S get _s => AppScope.read(context).s;
  String get _lang => AppScope.read(context).lang;

  void _wave() {
    if (!mounted || _talking || _typingNow || _busy || _waving) return;
    setState(() => _waving = true);
    _waveEnd?.cancel();
    // क्लिप दो बार (web जैसा): सर 2.33 से., मैम 2.83 से.
    _waveEnd = Timer(Duration(milliseconds: teacher == 'rf' ? 5666 : 4666), () {
      if (mounted) setState(() => _waving = false);
    });
  }

  // ------------------------------------------------------------------ जुड़ना

  /// सहेजे पहले उत्तर: {कुंजी: रिले का JSON}, आख़िरी 60
  static const cacheKey = 'oprep_ait_answers_v1';

  Future<void> _start() async {
    final q = widget.question;
    if (q == null) return _connect();
    final st = AppScope.read(context);
    final hit = st.store.read(cacheKey)?[q.key];
    if (hit is Map) {
      mode ??= 'slow';
      setState(() {
        _phase = _Phase.ready;
        _q = q.ask;
      });
      _newRun();
      _startAnswer(AitReply(hit), _run);
      await _api.resolveBase();
      final r = await _api.quota();
      if (mounted && r.ok) setState(() => _quota = AitQuota.from(r.json) ?? _quota);
      return;
    }
    await _connect();
    if (mounted && _phase == _Phase.ready) {
      _ctx.clear();
      _clarifies = 0;
      await _ask(q.ask);
    }
  }

  void _keep(Map j) {
    final q = widget.question;
    if (q == null || _q != q.ask) return;
    final store = AppScope.read(context).store;
    final m = Map<String, dynamic>.of(store.read(cacheKey) ?? const {})..remove(q.key);
    while (m.length >= 60) {
      m.remove(m.keys.first);
    }
    m[q.key] = {for (final e in j.entries) if (e.key != 'quota') '${e.key}': e.value};
    store.write(cacheKey, m);
  }

  Future<void> _connect() async {
    setState(() {
      _phase = _Phase.loading;
      _st = _St.ready;
    });
    final b = await _api.resolveBase();
    if (!mounted) return;
    if (b == null) {
      _goSoon();
      return;
    }
    setState(() {
      _phase = _Phase.ready;
      _line = _s.t('ait_hello');
    });
    final q = await _api.quota();
    if (!mounted) return;
    if (q.off) {
      _goSoon();
    } else if (q.ok) {
      setState(() => _quota = AitQuota.from(q.json) ?? _quota);
    }
  }

  void _goSoon() {
    setState(() {
      _phase = _Phase.soon;
      _st = _St.off;
      _line = _s.t('ait_soon');
    });
  }

  // ------------------------------------------------------------------ बोलना / लिखना

  Future<void> _say(String text, int run) async {
    if (text.trim().isEmpty || !sound || noTeacherVoice || run != _run) return;
    final g = _gender;
    setState(() {
      _talking = true;
      _waving = false;
      _st = _St.talk;
    });
    SpeakResult r;
    int gen;
    do {
      // बोलते-बोलते गति बदली → वही वाक्य नई गति से
      gen = _rateGen;
      r = await Speaker.instance.speak(text, 'hi', voice: g, speed: speed);
      if (!mounted) return;
    } while (gen != _rateGen && run == _run && sound);
    if (r == SpeakResult.noVoice) {
      // उस लिंग की आवाज़ नहीं मिली — डिफ़ॉल्ट से नहीं बोलते; आगे के बोल भी बंद
      setState(() {
        _voiceOk[g] = false;
        _talking = false;
      });
    } else if (run == _run) {
      setState(() => _talking = false);
    }
  }

  void _add(_Item it) {
    setState(() => _items.add(it));
    _toEnd();
  }

  /// बोर्ड का आख़िरी हिस्सा सामने रहे
  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final p = _scroll.position;
      if (GfxScope.calm(context)) {
        p.jumpTo(p.maxScrollExtent);
      } else {
        unawaited(_scroll.animateTo(p.maxScrollExtent, duration: const Duration(milliseconds: 350), curve: Curves.easeOut));
      }
    });
  }

  /// इस टुकड़े को लिखने का समय — आवाज़ के साथ-साथ: न इतना तेज़ कि छपा लगे, न इतना धीमा कि ऊब हो
  int _writeMs(_Play p) {
    final it = p.item;
    final chars = it.lines.isEmpty ? it.text.length : it.lines.fold<int>(0, (a, l) => a + l.length);
    final voiced = sound && !noTeacherVoice && p.say.trim().isNotEmpty;
    final ms = voiced ? (p.say.length * 60).clamp(chars * 60, chars * 130) : chars * 75;
    return (ms / speed).round().clamp(500, 9000);
  }

  Future<void> _playGroup(List<_Play> g, int run) async {
    _playing = true;
    _cur = [...g];
    while (_cur.isNotEmpty) {
      if (run != _run || !mounted) return;
      final p = _cur.removeAt(0);
      final ms = p.item.writeMs = _writeMs(p);
      _add(p.item);
      if (p.item.kind == _K.step) _stepShown = p.item.n;
      if (p.say.trim().isNotEmpty) setState(() => _line = p.say);
      await Future.wait([_say(p.say, run), if (!PenLine.instant) Future<void>.delayed(Duration(milliseconds: ms + PenLine.marksMs(p.item.marks.length) + 250))]);
    }
    if (run != _run || !mounted) return;
    setState(() {
      _playing = false;
      _st = _St.you;
      if (_groups.isEmpty) {
        _doubtDone = true;
        _line = _s.t(_practice != null ? 'ait_done_line' : 'ait_done_line_np');
        if (kAitGateEnabled && _solving && _doubtId != null) {
          // नमूने का gate(): पूरा हल लिखने के बाद "समझ आया?" — depth 3 / पुराना रिले हो तो सीधे "और पूछें" की ओर
          _solving = false;
          if (_depth >= 3 || _againOff) {
            _line = _s.t(_depth >= 3 ? 'aitg_max' : 'aitg_old');
          } else {
            _gate = true;
            _line = _s.t('aitg_gate_line');
          }
        }
      } else {
        _line = _s.t(_nextLine);
      }
    });
  }

  /// संकेत पर "ख़ुद सोचिए", कदम पर "समझ आ जाए तो अगला स्टेप"
  String get _nextLine => _items.isNotEmpty && const {_K.step, _K.follow}.contains(_items.last.kind) ? 'ait_next_step_line' : 'ait_next_line';

  /// बीच में रोको: आवाज़ चुप, और जो अभी नहीं लिखा वह "अगला स्टेप" के लिए बचा रहे
  void _hold() {
    _newRun();
    if (_cur.isNotEmpty) _groups.insert(0, _cur);
    _cur = [];
    _playing = false;
  }

  /// "अगला स्टेप": चल रहे कदम पर भी दब सकता है — बोलना वहीं रुकता है, उसका बाकी तुरंत बोर्ड पर, और अगला कदम शुरू
  void _nextStep() {
    if (_playing) {
      _newRun();
      for (final p in _cur) {
        _add(p.item..fresh = false);
        if (p.item.kind == _K.step) _stepShown = p.item.n;
      }
      _cur = [];
      _playing = false;
    }
    _nextGroup();
  }

  void _nextGroup() {
    if (_groups.isEmpty || _playing) return;
    final g = _groups.removeAt(0);
    unawaited(_playGroup(g, _run));
  }

  // ------------------------------------------------------------------ अनुरोध

  void _newRun() {
    _run++;
    unawaited(Speaker.instance.stop());
    _talking = false;
  }

  /// केवल आवाज़ रोको; चल रहा हल या आने वाला जवाब नहीं (टीचर बदला, आवाज़ बंद की)
  void _hush() {
    unawaited(Speaker.instance.stop());
    _talking = false;
  }

  void _clearDoubt() {
    _items.clear();
    _groups.clear();
    _doubtId = null;
    _checked = false;
    _practice = null;
    _practicing = false;
    _doubtDone = false;
    _follow = false;
    _stepShown = 0;
    _tries = 0;
    _pad = '';
    _depth = 0;
    _gate = false;
    _solving = false;
    _againOff = false;
    _lastBoard = const [];
    _cur = [];
    _playing = false;
    _full = const [];
    _short = null;
    _shortOn = false;
    _ans = '';
    _solveQ = null;
    _extras = 0;
  }

  /// नीचे का खाना अभी चल रहे डाउट पर पूछता है? हल या "समझ आया?" के बीच और अभ्यास पर हमेशा; हल पूरा होने पर "और पूछें" दबाने से
  /// (वरना नया सवाल)। चल रहा हल नहीं मिटता, जवाब के बाद "अगला स्टेप" वहीं से (निदेशक, 27 दिसं)।
  bool get _asksHere => _doubtId != null && (_follow || _practicing || _gate || !_doubtDone);

  Future<void> send([String? text]) async {
    final q = (text ?? _input.text).trim();
    if (q.length < 2 || _busy || _phase != _Phase.ready) return;
    _input.clear();
    if (_asksHere) {
      await _sendFollow(q);
      return;
    }
    _ctx.clear();
    _clarifies = 0;
    await _ask(q);
  }

  Future<void> _ask(String q) async {
    final st = AppScope.read(context);
    if (mode == null) {
      mode = 'slow';
      await st.store.prefs.setString(AitKeys.mode, 'slow');
    }
    unawaited(st.store.prefs.setString(AitKeys.lastQ, q));
    _newRun();
    final run = _run;
    setState(() {
      _clearDoubt();
      _q = q;
      _busy = true;
      _waving = false;
      _st = _St.think;
      _line = '${_s.t('ait_st_think_$teacher')}…';
    });
    final r = await _api.ask(q: q, mode: mode!, teacher: teacher, ctx: _ctx, lang: _lang);
    if (!mounted || run != _run) return;
    setState(() => _busy = false);
    if (!await _handleError(r, q: q)) return;
    final rep = AitReply(r.json);
    _relayHindi = aitHasDevanagari(r.json);
    setState(() => _quota = rep.quota ?? _quota);
    switch (rep.kind) {
      case 'clarify':
        setState(() {
          _st = _St.you;
          _line = rep.ask;
        });
        _add(_Item(_K.clarify, text: rep.ask, options: rep.options));
        unawaited(_say(rep.ask, run));
      case 'offtopic':
        final h = rep.hints;
        final say = h.isNotEmpty && h.first.say.trim().isNotEmpty ? h.first.say : _s.t('ait_offtopic');
        setState(() {
          _st = _St.you;
          _line = say;
          _doubtDone = true;
        });
        _add(_Item(_K.msg, text: say));
        unawaited(_say(say, run));
      default:
        if (rep.kind == 'answer') _keep(r.json);
        _startAnswer(rep, run);
    }
  }

  void _startAnswer(AitReply rep, int run) {
    _doubtId = rep.doubtId;
    _checked = rep.checked;
    _practice = rep.practice;
    final hints = rep.hints, steps = rep.steps;
    final hintPlays = [
      for (var i = 0; i < hints.length; i++)
        _Play(_Item(_K.hint, lines: hints[i].board, n: i + 1, text: hints[i].board.isEmpty ? hints[i].say : ''), hints[i].say),
    ];
    final stepPlays = _stepPlays(steps);
    final ans = rep.answer.trim().isEmpty ? <_Play>[] : [_Play(_Item(_K.answer, text: rep.answer), rep.answerSay)];
    _lastBoard = [for (final st in steps) ...st.board];
    _solving = stepPlays.isNotEmpty || ans.isNotEmpty;
    _ans = rep.answer.trim();
    // प्रश्न से आए हों: हमारी कुंजी हमेशा बोर्ड पर; AI का उत्तर अलग निकले तो साफ़ बात
    if (widget.question case final wq? when _q == wq.ask) {
      ans.add(_Play(_Item(_K.msg, text: _s.f('ax_key', {'a': wq.right})), ''));
      if (wq.differs(rep.answer)) ans.add(_Play(_Item(_K.msg, text: _s.t('ax_diff')), ''));
    }
    _full = [...stepPlays, ...ans];
    _groups.clear();
    if (mode == 'slow') {
      // धीरे: संकेत 1 → संकेत 2 → कदम 1 → कदम 2 … → आख़िरी कदम + उत्तर, हर एक "अगला स्टेप" से
      for (final h in hintPlays) {
        _groups.add([h]);
      }
      _groups.addAll(_oneByOne(_full));
    } else {
      _groups.add([...hintPlays, ..._full]);
    }
    if (_groups.isEmpty) _groups.add([]);
    _nextGroup();
  }

  /// हर कदम अलग टुकड़ा; शीर्ष अपने पहले कदम के साथ, उत्तर आख़िरी कदम के साथ
  static List<List<_Play>> _oneByOne(List<_Play> plays) {
    final out = <List<_Play>>[];
    var open = false;
    for (final p in plays) {
      if (out.isNotEmpty && (open || p.item.kind == _K.answer)) {
        out.last.add(p);
      } else {
        out.add([p]);
      }
      open = p.item.kind == _K.head || p.item.kind == _K.practice;
    }
    return out;
  }

  /// बोर्ड साफ़ करके नई समझाइश ("फिर से", "तेज़", "आप समझाइए") — धीमे स्तर पर एक-एक कदम
  void _showPlays(List<_Play> plays) {
    setState(() {
      _items.clear();
      _groups.clear();
      _cur = [];
      _playing = false;
      _gate = false;
      _doubtDone = false;
      _practicing = false;
      _follow = false;
      _stepShown = 0;
      _solving = true;
      for (final p in plays) {
        p.item.fresh = true;
      }
      _groups.addAll(mode == 'slow' && !_shortOn ? _oneByOne(plays) : [plays]);
    });
    _nextGroup();
  }

  List<_Play> _stepPlays(List<AitStep> steps) => [
    for (var i = 0; i < steps.length; i++)
      _Play(_Item(_K.step, lines: steps[i].board, n: i + 1, text: steps[i].board.isEmpty ? steps[i].say : '', marks: steps[i].marks), steps[i].say),
  ];

  /// गेट: "समझ आया" → अभ्यास / और पूछें / नया सवाल
  void _gateOk() {
    if (!_gate) return;
    setState(() {
      _gate = false;
      _line = _s.t(_practice != null ? 'aitg_ok_line' : 'aitg_ok_line_np');
    });
    _toEnd(); // लिखने का खाना लौटने से बोर्ड छोटा हुआ: उत्तर छिपे नहीं
  }

  /// गेट: "फिर से समझाओ" (relay v1.2: follow {again, depth, prev}; v1.4 से 1 डाउट)।
  /// सफल → बोर्ड साफ़, "फिर से, आसान तरीके से" + नए कदम (कलम-निशान सहित) + उत्तर, फिर गेट (depth 3 के बाद नहीं)।
  Future<void> again() async {
    final id = _doubtId;
    if (id == null || _busy || _practicing || _depth >= 3 || _againOff || _overLimit()) return;
    if (!await _afford()) return;
    if (_busy || _doubtId != id) return;
    final s = _s;
    final depth = _depth + 1;
    final wasGate = _gate;
    _hold();
    final run = _run;
    setState(() {
      _gate = false;
      _follow = false;
      _busy = true;
      _st = _St.think;
      _line = s.t('aitg_think_$depth');
    });
    _extras++;
    final r = await _api.again(
      doubtId: id,
      depth: depth,
      prev: '${_solveQ == null ? '' : '${_solveAsk(_solveQ!)} पिछला हल: '}${_lastBoard.join(' ; ')}',
      q: s.t('aitg_req'),
      mode: mode ?? 'slow',
      teacher: teacher,
      lang: _lang,
    );
    if (!mounted || run != _run) return;
    setState(() => _busy = false);
    void back(String line) => setState(() {
      // वही हल बना रहे, गेट फिर से (दोबारा दबा सकते हैं); बीच में दबाया था तो "अगला स्टेप" वहीं से
      _gate = wasGate;
      _st = _St.you;
      _line = line;
    });
    if (!r.ok) {
      if (r.off || const {0, 402, 429, 503}.contains(r.status)) {
        await _handleError(r);
        if (mounted && _phase == _Phase.ready) setState(() => _gate = wasGate);
      } else {
        // 404/500…: साफ़ पंक्ति
        back(s.t('aitg_fail'));
      }
      return;
    }
    final rep = AitReply(r.json);
    if (rep.quota != null) setState(() => _quota = rep.quota);
    if (rep.kind != 'again') {
      // पुराना रिले (v1.1): again नहीं समझता, साधारण follow लौटाता है — उसका छोटा जवाब दिखे, बटन बंद
      setState(() {
        _againOff = true;
        _st = _St.you;
        _line = s.t('aitg_old');
      });
      if (rep.say.trim().isNotEmpty || rep.board.isNotEmpty) {
        _relayHindi = aitHasDevanagari(r.json);
        _add(_Item(_K.follow, text: s.t('aitg_req'), lines: [if (rep.say.trim().isNotEmpty && rep.board.isEmpty) rep.say, ...rep.board]));
        await _say(rep.say, run);
        if (mounted && run == _run) setState(() => _line = s.t('aitg_old'));
      }
      return;
    }
    final steps = rep.steps.take(7).toList();
    if (steps.isEmpty) {
      back(s.t('aitg_fail'));
      return;
    }
    _relayHindi = aitHasDevanagari(r.json);
    final d = rep.depth >= 1 && rep.depth <= 3 ? rep.depth : depth;
    final ans = rep.answer.trim().isEmpty ? <_Play>[] : [_Play(_Item(_K.answer, text: rep.answer), rep.answerSay)];
    setState(() {
      _depth = d;
      _checked = rep.checked;
      if (rep.practice != null) _practice = rep.practice;
      _lastBoard = [for (final st in steps) ...st.board];
      _ans = rep.answer.trim();
      _short = null;
      _shortOn = false;
      _full = [_Play(_Item(_K.head, text: s.t('aitg_head')), ''), ..._stepPlays(steps), ...ans];
    });
    _showPlays(_full);
  }

  // ------------------------------------------------------------------ चार नियंत्रण: गति और स्तर

  /// बोलने की गति एक पायदान कम/ज़्यादा; बोल रहे हों तो वही वाक्य नई गति से
  Future<void> bumpSpeed(int d) async {
    final i = (speeds.indexOf(speed) + d).clamp(0, speeds.length - 1);
    if (speeds[i] == speed) return;
    setState(() => speed = speeds[i]);
    if (_talking) {
      _rateGen++;
      unawaited(Speaker.instance.stop());
    }
    await AppScope.read(context).store.prefs.setDouble(AitKeys.speed, speed);
  }

  /// "धीरे पढ़ाएँ": छोटा तरीका चल रहा हो तो पूरी समझाइश लौटे; वरना और सरल, और छोटे कदम (again)
  Future<void> teachSlower() async {
    if (_doubtId == null || _busy) return;
    final wasFast = mode != 'slow';
    await setMode('slow');
    if (!mounted) return;
    if (_shortOn && _full.isNotEmpty) {
      _newRun();
      _shortOn = false;
      _showPlays(_full);
    } else if (_depth >= 3 || _againOff) {
      setState(() => _line = _s.t(_depth >= 3 ? 'aitg_max' : 'aitg_old'));
    } else if (wasFast && _full.length > 2 && (_playing || _groups.isNotEmpty)) {
      // तेज़ वाला हल अभी चल ही रहा था: वही हल, अब एक-एक कदम
      _newRun();
      _showPlays(_full);
    } else {
      await again();
    }
  }

  /// "तेज़ पढ़ाएँ": इसी सवाल का सबसे छोटा तरीका (follow, 1 डाउट); एक डाउट-हल पर एक ही अनुरोध
  Future<void> teachFaster() async {
    final id = _doubtId;
    if (id == null || _busy) return;
    final s = _s;
    await setMode('fast');
    if (!mounted) return;
    if (_shortOn) {
      setState(() => _line = s.t('aitf_max'));
      return;
    }
    final had = _short;
    if (had != null) {
      _newRun();
      _shortOn = true;
      _showPlays(had);
      return;
    }
    if (_overLimit() || !await _afford()) return;
    if (_busy || _doubtId != id) return;
    final wasGate = _gate;
    _hold();
    final run = _run;
    setState(() {
      _gate = false;
      _follow = false;
      _busy = true;
      _st = _St.think;
      _line = s.t('aitf_think');
    });
    _extras++;
    final r = await _api.follow(doubtId: id, step: _stepShown, q: _shortAsk(), mode: 'fast', teacher: teacher, lang: _lang, expect: _ans);
    if (!mounted || run != _run) return;
    setState(() => _busy = false);
    final rep = AitReply(r.json);
    final ok = r.ok && (rep.say.trim().isNotEmpty || rep.board.isNotEmpty) && _agrees(rep.board);
    if (!ok) {
      if (r.off || const {0, 402, 429, 503}.contains(r.status)) await _handleError(r);
      if (!mounted || _phase != _Phase.ready) return;
      setState(() {
        _gate = wasGate;
        if (r.ok || !const {0, 402, 429, 503}.contains(r.status)) {
          _st = _St.you;
          _line = s.t('aitf_fail');
        }
      });
      return;
    }
    _relayHindi = aitHasDevanagari(r.json);
    final plays = [
      _Play(_Item(_K.head, text: s.t('aitf_head')), ''),
      _Play(_Item(_K.step, n: 1, lines: rep.board, text: rep.board.isEmpty ? rep.say : ''), rep.say),
      if (_ans.isNotEmpty) _Play(_Item(_K.answer, text: _ans), ''),
    ];
    if (rep.quota != null) _quota = rep.quota;
    _short = plays;
    _shortOn = true;
    _showPlays(plays);
  }

  String _shortAsk() => 'पूरा हल एक बार में, सबसे छोटे (शॉर्टकट) तरीके से बताइए, उत्तर सहित'
      '${_solveQ == null ? '' : '। मूल डाउट का नहीं, इस सवाल का: ${_solveQ!}'}';

  /// छोटे तरीके का आख़िरी नतीजा पहले वाले उत्तर से मिलता है? (दोनों सीधी संख्या हों तभी जाँच; ग़लत शॉर्टकट न दिखे)
  bool _agrees(List<String> board) {
    final a = aitNum(_ans);
    final line = board.lastWhere((l) => l.contains('='), orElse: () => '');
    final b = line.isEmpty ? null : aitNum(line.split('=').last);
    return a == null || b == null || (a - b).abs() < .01 * (a.abs() > 1 ? a.abs() : 1);
  }

  Future<void> _sendFollow(String q) async {
    if (!await _afford() || _doubtId == null) {
      if (mounted) _input.text = q; // लिखा सवाल न खोए
      return;
    }
    final wasGate = _gate;
    // अभ्यास पर (या उसके हल पर) पूछा: रिले मूल डाउट ही जानता है, इसलिए वह सवाल साथ जाता है
    final about = _practicing ? _practice?.q : _solveQ;
    _hold();
    final run = _run;
    setState(() {
      _follow = false;
      _busy = true;
      _st = _St.think;
      _line = '${_s.t('ait_st_think_$teacher')}…';
    });
    final r = await _api.follow(doubtId: _doubtId!, step: _stepShown, q: about == null ? q : '$q (इस सवाल पर: $about)', mode: mode ?? 'slow', teacher: teacher, lang: _lang);
    if (!mounted || run != _run) return;
    setState(() => _busy = false);
    if (!await _handleError(r)) {
      if (mounted && _phase == _Phase.ready) {
        setState(() => _gate = wasGate);
        if (_input.text.isEmpty) _input.text = q; // लिखा सवाल न खोए
      }
      return;
    }
    final rep = AitReply(r.json);
    _relayHindi = aitHasDevanagari(r.json);
    setState(() {
      _quota = rep.quota ?? _quota;
      _line = rep.say;
    });
    _add(_Item(_K.follow, text: q, lines: [if (rep.say.trim().isNotEmpty && rep.board.isEmpty) rep.say, ...rep.board]));
    await _say(rep.say, run);
    if (!mounted || run != _run) return;
    setState(() {
      _st = _St.you;
      _gate = wasGate;
      if (_groups.isNotEmpty) _line = _s.t(_nextLine);
    });
  }

  /// true = आगे बढ़ो (200)। बाक़ी सब यहीं: रिले बंद, 402 रिचार्ज, 429, 503, नेटवर्क।
  Future<bool> _handleError(AitResult r, {String? q}) async {
    if (r.ok) return true;
    final s = _s;
    if (r.off) {
      _goSoon();
      return false;
    }
    if (r.status == 402) {
      setState(() {
        _quota = AitQuota.from(r.json['quota']) ?? _quota;
        _st = _St.you;
        _line = s.t(Flavor.isDirect ? 'ait_refill_line' : 'ait_free_done');
      });
      // Play वाले build में UPI/कोड से रिचार्ज नहीं (Play की भुगतान-नीति): केवल "कल फिर" की पंक्ति
      if (!Flavor.isDirect) {
        _add(_Item(_K.msg, text: s.t('ait_free_done')));
        return false;
      }
      _add(_Item(_K.msg, text: s.t('ait_refill_line')));
      final added = await Navigator.push<int>(context, page(AitRechargeScreen(api: _api, appId: _api.appId)));
      if (!mounted) return false;
      if (added != null && added > 0) {
        setState(() => _line = s.f('ait_added', {'n': added}));
        final qq = await _api.quota();
        if (mounted && qq.ok) setState(() => _quota = AitQuota.from(qq.json) ?? _quota);
        if (q != null && mounted) unawaited(_ask(q));
      }
      return false;
    }
    final key = switch (r.status) {
      // रिले की छात्र-वार सीमा (relay_limits): 1 मिनट रुकने से नहीं खुलती, इसलिए अलग वाक्य
      429 => r.json['error'] == 'extra_limit' ? 'aitx_max' : 'ait_e429',
      // मुफ़्त हिस्सा पूरा (सबका मिलाकर), ख़रीदे डाउट तब भी चलते हैं; Play वाले build में ख़रीद की बात नहीं
      503 => r.json['error'] == 'busy' && _perTap && Flavor.isDirect && (AitQuota.from(r.json['quota'])?.paidLeft ?? 1) == 0 ? 'ait_free_busy' : 'ait_e503',
      0 => 'ait_enet',
      _ => 'ait_eother',
    };
    // पूरा वाक्य टीचर की पंक्ति में (बोर्ड पर दोबारा नहीं); 503 पर बोर्ड में "तब तक MCQ खेलें"
    setState(() {
      _st = r.status == 503 ? _St.off : _St.you;
      _line = s.t(key);
    });
    if (r.status == 503) _add(_Item(_K.rest));
    return false;
  }

  void _pickOption(String o) {
    // रिले यह नहीं बताता कि विकल्प किस खाने का है — पहले विषय, फिर टॉपिक, फिर स्तर
    const keys = ['subject', 'topic', 'level'];
    _ctx[keys[_clarifies.clamp(0, 2)]] = o;
    _clarifies++;
    unawaited(_ask(_q));
  }

  // ------------------------------------------------------------------ अभ्यास

  void _startPractice() {
    final p = _practice;
    if (p == null) return;
    _newRun();
    final run = _run;
    setState(() {
      _practicing = true;
      _follow = false;
      _tries = 0;
      _pad = '';
      _st = _St.you;
      _line = p.say.trim().isNotEmpty ? p.say : p.q;
    });
    _add(_Item(_K.practice, text: p.q));
    unawaited(_say(p.say, run));
  }

  /// अभ्यास का सवाल बोर्ड से उतारो (स्किप / "आप समझाइए") — ग़लत नहीं गिना जाता
  void _dropPractice() {
    _practicing = false;
    _tries = 0;
    _pad = '';
  }

  /// "स्किप करें": सवाल छोड़ो; "अभ्यास" बटन रहता है, मन हो तो लौट आए
  void skipPractice() {
    if (!_practicing) return;
    _newRun();
    setState(() {
      _dropPractice();
      _items.removeWhere((i) => i.kind == _K.practice);
      _st = _St.you;
      _line = _s.t('aitp_skip_line');
    });
  }

  static String _solveAsk(String q) =>
      'यह समझाइश समझ में आ गई थी; छात्र उसी तरह के इस अभ्यास सवाल पर अटका है: "$q"। नमूना उदाहरण नहीं, ठीक यही सवाल इन्हीं संख्याओं से '
      'शुरू से उत्तर तक हल करके समझाना है; "answer" में इसी सवाल का उत्तर।';

  /// "आप समझाइए": टीचर यही अभ्यास-सवाल कदम-दर-कदम हल करें (again, 1 डाउट)। जवाब न मिले तो संकेत और उत्तर तो फ़ोन में ही हैं —
  /// छात्र कभी ख़ाली हाथ नहीं लौटता।
  Future<void> explainPractice() async {
    final p = _practice, id = _doubtId;
    if (p == null || id == null || !_practicing || _busy) return;
    if (!await _afford()) return;
    if (_busy || !_practicing || _doubtId != id) return;
    final s = _s;
    _newRun();
    final run = _run;
    setState(() {
      _dropPractice();
      _follow = false;
      _busy = true;
      _st = _St.think;
      _line = s.t('aitp_think_$teacher');
    });
    // सीमा पूरी हो तो अनुरोध नहीं: नीचे फ़ोन में रखा संकेत और उत्तर दिखता है
    final r = _extras >= maxExtras && !_perTap ? const AitResult(429) : await _api.again(doubtId: id, depth: 1, prev: _solveAsk(p.q), q: '${s.t('aitp_req')}: ${p.q}', mode: mode ?? 'slow', teacher: teacher, lang: _lang, expect: p.ans);
    if (!mounted || run != _run) return;
    _extras++;
    final rep = AitReply(r.json);
    var steps = r.ok ? rep.steps.take(7).toList() : const <AitStep>[];
    var ans = rep.answer.trim(), ansSay = rep.answerSay;
    // उत्तर अभ्यास के उत्तर से न मिले और रिले ने हिसाब भी न जाँचा हो → वह हल नहीं दिखाते
    final a = aitNum(ans);
    if (steps.isNotEmpty && !rep.checked && a != null && aitNum(p.ans) != null && !p.check('$a')) steps = const [];
    final own = steps.isEmpty;
    if (own) {
      steps = [if (p.hint.trim().isNotEmpty) AitStep(p.hint, [p.hint])];
      ans = p.ans;
      ansSay = '';
    } else {
      _relayHindi = aitHasDevanagari(r.json);
    }
    setState(() {
      _busy = false;
      if (rep.quota != null) _quota = rep.quota;
      _solveQ = p.q;
      _depth = 0;
      _checked = !own && rep.checked;
      _practice = own ? null : rep.practice;
      _lastBoard = [for (final st in steps) ...st.board];
      _ans = ans;
      _short = null;
      _shortOn = false;
      _full = [
        _Play(_Item(_K.practice, text: p.q), ''),
        ..._stepPlays(steps),
        if (ans.isNotEmpty) _Play(_Item(_K.answer, text: ans), ansSay),
      ];
    });
    _showPlays(_full);
  }

  void _checkPractice() {
    final p = _practice;
    if (p == null || _pad.isEmpty) return;
    final s = _s;
    final given = _pad;
    _newRun();
    final run = _run;
    if (p.check(given)) {
      setState(() {
        _practicing = false;
        _practice = null;
        _line = s.t('ait_right');
      });
      _add(_Item(_K.right, text: '${s.t('ait_your_ans')}: $given', lines: [s.t('ait_right')]));
      return;
    }
    _tries++;
    if (_tries == 1) {
      final h = p.hint.trim().isEmpty ? s.t('ait_wrong_again') : s.f('ait_wrong_hint', {'h': p.hint});
      setState(() {
        _pad = '';
        _line = h;
      });
      _add(_Item(_K.wrong, text: '${s.t('ait_your_ans')}: $given', lines: [h]));
      unawaited(_say(p.hint, run));
    } else {
      final a = s.f('ait_wrong_ans', {'a': p.ans});
      setState(() {
        _practicing = false;
        _practice = null;
        _line = a;
      });
      _add(_Item(_K.wrong, text: '${s.t('ait_your_ans')}: $given', lines: [a]));
    }
  }

  // ------------------------------------------------------------------ टीचर / गति / ध्वनि

  Future<void> setTeacher(String t) async {
    if (t != 'r' && t != 'rf') return;
    _hush();
    setState(() {
      teacher = t;
      _waving = false;
      if (_st == _St.talk) _st = _St.you;
    });
    unawaited(_checkVoice());
    await AppScope.read(context).store.prefs.setString(AitKeys.teacher, t);
  }

  Future<void> _pickTeacher() async {
    final t = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AitColors.hud2,
      shape: const ChamferShape(cut: 14),
      builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.t('ait_pick_t'),
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 17, color: Plain.title(G.gold1)),
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: GameBtn(
                      key: const ValueKey('ait_pick_close'),
                      label: s.t('ait_close'),
                      kind: GameBtnKind.dark,
                      height: Plain.h(40),
                      onTap: () => Navigator.pop(c),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final id in const ['r', 'rf']) ...[
                    if (id == 'rf') const SizedBox(width: 10),
                    Expanded(
                      child: OpGesture(
                        key: ValueKey('ait_pick_$id'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.pop(c, id),
                        child: GameCard(
                          border: id == teacher ? G.gold2 : G.line,
                          pad: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              ClipPath(
                                clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 10)),
                                child: Image.asset(aitFace(id), width: 96, height: 96, fit: BoxFit.cover),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.t('ait_name_$id'),
                                maxLines: 1,
                                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: G.text, height: 1.2),
                              ),
                              SizedBox(
                                height: 18,
                                child: id == teacher
                                    ? Text(
                                        s.t('ait_chosen'),
                                        style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: Plain.on ? Plain.green : G.gold2),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
    );
    if (t != null && mounted) await setTeacher(t);
  }

  Future<void> setMode(String m) async {
    setState(() => mode = m);
    await AppScope.read(context).store.prefs.setString(AitKeys.mode, m);
  }

  Future<void> _toggleSound() async {
    if (noTeacherVoice) {
      // आवाज़ फ़ोन में ही नहीं — बटन बताता है क्यों बंद है
      toast(context, _s.t('ait_novoice_why_$_gender'));
      unawaited(_checkVoice());
      return;
    }
    final v = !sound;
    if (!v) _hush();
    setState(() {
      sound = v;
      _talking = false;
    });
    await AppScope.read(context).store.prefs.setBool(AitKeys.sound, v);
  }

  // ------------------------------------------------------------------ रूप

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final still = GfxScope.calm(context);
    final inset = MediaQuery.viewInsetsOf(context).bottom, kb = inset > 0;
    // कीबोर्ड ने बोर्ड छोटा किया: आख़िरी लिखी पंक्ति सामने रहे
    if (inset > _inset) _toEnd();
    _inset = inset;
    return Scaffold(
      key: const ValueKey('ai_teacher_screen'),
      backgroundColor: G.page,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final h = box.maxHeight;
            final compact = h < 540;
            final tiny = h < 430;
            final av = still ? AitAv.still : aitAvState(talking: _talking, typing: _typingNow, waving: _waving);
            return Column(
              children: [
                _hud(s),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  child: _TeacherRow(
                    teacher: teacher,
                    av: av,
                    compact: compact,
                    name: s.t('ait_name_$teacher'),
                    status: _statusText(s),
                    statusColor: _statusColor(),
                    // कीबोर्ड खुलने पर एक ही पंक्ति की जगह: पूरा वाक्य कटने की जगह छोटी बात
                    line: compact && kb && _st == _St.you && _asksHere ? s.t('aitn_kb') : _line,
                    switchLabel: s.t('ait_switch'),
                    onSwitch: _pickTeacher,
                  ),
                ),
                if (sound && noTeacherVoice) _noVoiceLine(s),
                // खंड V25: निदेशक-मंज़ूर पाठ v2.5 ("प्रतिशत") — कोई डाउट न चल रहा हो तब (रिले बंद हो तब भी; पाठ ऑफ़लाइन है)
                if (_q.isEmpty && _items.isEmpty && !_busy && !tiny) _lessonStrip(s),
                if (_q.isNotEmpty && _phase == _Phase.ready && !tiny) _mission(s),
                Expanded(
                  child: Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 0), child: _board(s, compact)),
                ),
                _dock(s, compact, kb),
              ],
            );
          },
        ),
      ),
    );
  }

  String _statusText(S s) => switch (_st) {
    _St.ready => s.t('ait_st_ready'),
    _St.think => s.t('ait_st_think_$teacher'),
    _St.talk => _talking ? s.t('ait_st_talk_$teacher') : s.t('ait_st_you'),
    _St.you => s.t('ait_st_you'),
    _St.off => s.t('ait_st_off'),
  };

  Color _statusColor() => switch (_st) {
    _St.ready => G.green,
    _St.think => G.cyan,
    _St.talk => G.gold2,
    _St.you => Plain.on ? Plain.green : G.gold1,
    _St.off => Plain.on ? Plain.red : G.muted, // सफ़ेद में लाल = बंद
  };

  Widget _hud(S s) {
    final q = _quota;
    final free = q?.freeLeft ?? 0;
    final on = _phase == _Phase.ready;
    return Container(
      key: const ValueKey('ait_hud'),
      height: 52,
      decoration: const BoxDecoration(
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AitColors.hud1, AitColors.hud2]),
        border: Border(bottom: BorderSide(color: G.gold2, width: 2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          // पूरे ऐप जैसा केवल तीर (शब्द नहीं); TalkBack के लिए "वापस"
          _HudBox(
            key: const ValueKey('ait_back'),
            icon: Icons.arrow_back_rounded,
            label: s.t('ait_back'),
            iconOnly: true,
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 4),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ALFA',
                style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 2.5, color: G.gold2, height: 1),
              ),
              Text(
                s.t('ait_title'),
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 16, color: G.text, height: 1.15),
              ),
            ],
          ),
          const SizedBox(width: 8),
          // रिले बंद ("जल्द चालू") में ऊर्जा का "⚡ —" अर्थहीन — छिपा
          if (_phase == _Phase.soon)
            const Spacer()
          else
            Expanded(
              child: Column(
                key: const ValueKey('ait_energy'),
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bolt_rounded, size: 15, color: q != null && q.left <= 1 ? G.red : G.gold2),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            q == null || !on ? '—' : free == 0 && q.paidLeft > 0 ? s.f('ait_left_paid', {'n': q.paidLeft}) : s.f('ait_left', {'t': AitQuota.freePerDay, 'n': free}),
                            key: const ValueKey('ait_left'),
                            maxLines: 1,
                            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: G.text, height: 1.1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      for (var i = 0; i < AitQuota.freePerDay; i++) ...[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: ShapeDecoration(
                              shape: const SlantBorder(slant: 2),
                              color: q != null && on && i < free ? (free <= 1 ? G.red : const Duo(0xFFFFB300, 0xFFFFB300, 0xFF157A3C)) : const Duo(0xFF2A3150, 0xFFCDBF95, 0xFFD5DCE6),
                            ),
                          ),
                        ),
                      ],
                      if (q != null && q.paidLeft > 0 && free > 0 && on) ...[
                        const SizedBox(width: 4),
                        Text(
                          s.f('ait_paid', {'n': q.paidLeft}),
                          key: const ValueKey('ait_paid'),
                          style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.gold1, height: 1),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(width: 4),
          _HudBox(
            key: const ValueKey('ait_speed'),
            icon: mode == 'fast' ? Icons.bolt_rounded : Icons.stairs_rounded,
            label: mode == null ? s.t('ait_speed') : s.t(mode == 'fast' ? 'ait_fast' : 'ait_slow'),
            onTap: () => setMode(mode == 'fast' ? 'slow' : 'fast'),
          ),
          _HudBox(
            key: const ValueKey('ait_sound'),
            icon: sound && !noTeacherVoice ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            label: s.t('ait_sound'),
            onTap: _toggleSound,
            dim: !sound || noTeacherVoice,
          ),
        ],
      ),
    );
  }

  /// "पाठ सुनो: प्रतिशत" — AI टीचर पाठ v2.5 (WebView, [AiLessonScreen])
  Widget _lessonStrip(S s) {
    const shape = SlantBorder(slant: 8, both: false, side: BorderSide(color: G.gold2, width: 1.2));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: Semantics(
        button: true,
        label: '${s.t('ail_strip')} — ${s.t('ail_strip_s')}',
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('ait_lesson'),
            customBorder: shape,
            onTap: openLesson,
            child: Container(
              constraints: BoxConstraints(minHeight: Plain.h(48)),
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
              decoration: const ShapeDecoration(
                shape: shape,
                gradient: OpLinear(colors: [Duo(0xFF1E2A12, 0xFFEDF4E6, 0xFFE6EEFA), Duo(0xFF141B0C, 0xFFEEF4E6, 0xFFE6EEFA), AitColors.hud2], stops: [0, .55, 1]),
              ),
              child: Row(
                children: [
                  const Icon(Icons.play_lesson_rounded, size: 26, color: Duo(0xFFC9F24D, 0xFF4D6407, 0xFF1457B8)),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('ail_strip'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: G.text, height: 1.15),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            s.t('ail_strip_s'),
                            maxLines: 1,
                            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11.5, color: G.gold1, height: 1.2),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  StripGo(color: const Duo(0xFFC9F24D, 0xFF4D6407, 0xFF1457B8), label: s.t('ail_go')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// पाठ खोलो (डाउट-पन्ने की आवाज़ पहले रुके)
  Future<void> openLesson() async {
    _newRun();
    setState(() => _waving = false);
    await Navigator.push(context, page(AiLessonScreen(http: widget.http, appId: widget.appId)));
    if (!mounted) return;
    // पाठ में डाउट पूछे गए हों तो HUD की गिनती ताज़ा
    final q = await _api.quota();
    if (mounted && q.ok) setState(() => _quota = AitQuota.from(q.json) ?? _quota);
  }

  Widget _noVoiceLine(S s) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
    child: Row(
      key: const ValueKey('ait_novoice'),
      children: [
        Icon(Icons.volume_off_rounded, size: 15, color: G.muted.pg),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            s.t('ait_novoice_$_gender'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: G.muted, height: 1.25).pg,
          ),
        ),
      ],
    ),
  );

  Widget _mission(S s) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
    child: Container(
      key: const ValueKey('ait_mission'),
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 8, side: BorderSide(color: Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFD5DCE6))),
        gradient: OpLinear(colors: [Duo(0xFF18203F, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF10152B, 0xFFFFFDF6, 0xFFFFFFFF)]),
      ),
      child: Row(
        children: [
          Container(width: 3, height: 24, color: G.cyan),
          const SizedBox(width: 6),
          GoldTag(s.t('ait_mission'), size: 12, colors: const [G.cyan, Duo(0xFF1593B5, 0xFF1593B5, 0xFF1457B8)]),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _q,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 14, color: G.text, height: 1.2),
            ),
          ),
          if (_depth > 0) ...[
            const SizedBox(width: 4),
            Container(
              key: const ValueKey('aitg_tag'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: const ShapeDecoration(shape: SlantBorder(slant: 4), color: Duo(0xFF1C2A44, 0xFFF4EBD3, 0xFFF3F6FA)),
              child: Text(
                s.f('aitg_tag', {'n': _depth}),
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.cyan, height: 1.2),
              ),
            ),
          ] else if (_checked && _doubtDone) ...[
            const SizedBox(width: 4),
            Container(
              key: const ValueKey('ait_checked'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: const ShapeDecoration(shape: SlantBorder(slant: 4), color: Duo(0xFF0F2A1A, 0xFFE5F6EC, 0xFFE6F4EB)),
              child: Text(
                s.t('ait_checked'),
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: AitColors.answer, height: 1.2),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _board(S s, bool compact) {
    final Widget content;
    if (_phase == _Phase.loading) {
      content = Center(
        child: Text(
          s.t('ait_connecting'),
          style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: G.muted),
        ),
      );
    } else if (_phase == _Phase.soon) {
      content = _soonBoard(s);
    } else if (_items.isEmpty && !_busy) {
      content = mode == null ? _speedBoard(s) : _emptyBoard(s, compact);
    } else {
      content = ListView.builder(
        key: const ValueKey('ait_board_list'),
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        itemCount: _items.length + 1,
        itemBuilder: (c, i) => i < _items.length ? _itemView(s, _items[i]) : (_busy ? _thinking() : (_doubtId == null ? const SizedBox.shrink() : aiReportLink(c, _reportAnswer))),
      );
    }
    // English UI: रिले का आख़िरी जवाब अब भी देवनागरी में हो (रिले अभी `lang` नहीं समझता) तभी बोर्ड के सिर पर "Hindi only"
    final en = AppScope.of(context).lang == 'en';
    final body = !en || !_relayHindi || _phase == _Phase.loading
        ? content
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 6, 10, 0),
                child: Align(alignment: Alignment.centerRight, child: HindiOnlyTag()),
              ),
              Expanded(child: content),
            ],
          );
    return Container(
      key: const ValueKey('ait_board'),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 12, side: BorderSide(color: AitColors.slateEdge, width: 1.5)),
        color: AitColors.slate,
      ),
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 12)),
        child: body,
      ),
    );
  }

  void _reportAnswer() => reportAiAnswer(
        context,
        ask: _q,
        answer: [for (final i in _items) ...[i.text, ...i.lines]].where((x) => x.trim().isNotEmpty).join(' · '),
        id: _doubtId,
      );

  Widget _thinking() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 10),
    child: Text(
      '· · ·',
      key: ValueKey('ait_thinking'),
      style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 22, color: G.cyan, fontWeight: FontWeight.w700),
    ),
  );

  Widget _soonBoard(S s) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GoldTag(s.t('ait_soon'), key: const ValueKey('ait_soon'), size: 14, colors: const [G.special1, G.special2]),
          const SizedBox(height: 8),
          Text(
            s.t('ait_soon_s'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: 'Mukta', fontSize: 14.5, color: G.muted, height: 1.35),
          ),
          const SizedBox(height: 12),
          GameBtn(
            key: const ValueKey('ai_soon_mcq'),
            label: s.t('ai_soon_btn'),
            kind: GameBtnKind.gold,
            height: Plain.h(44),
            onTap: () {
              Navigator.pop(context);
              openStudyKind(context, 2);
            },
          ),
          const SizedBox(height: 4),
          GameBtn(key: const ValueKey('ait_retry'), label: s.t('ait_retry'), icon: Icons.refresh_rounded, kind: GameBtnKind.dark, height: 40, onTap: _connect),
        ],
      ),
    ),
  );

  Widget _speedBoard(S s) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _anySubject(s),
          const SizedBox(height: 14),
          Text(
            s.t('ait_speed_q'),
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 16, color: Plain.title(G.gold1)),
          ),
          const SizedBox(height: 10),
          GameBtn(
            key: const ValueKey('ait_mode_fast'),
            label: s.t('ait_speed_fast'),
            icon: Icons.bolt_rounded,
            kind: GameBtnKind.dark,
            height: Plain.h(44),
            onTap: () => setMode('fast'),
          ),
          const SizedBox(height: 6),
          GameBtn(key: const ValueKey('ait_mode_slow'), label: s.t('ait_speed_slow'), icon: Icons.stairs_rounded, height: 44, onTap: () => setMode('slow')),
        ],
      ),
    ),
  );

  /// शुरू में ही साफ़: यह केवल गणित के लिए नहीं (निदेशक, 27 दिसं)
  Widget _anySubject(S s) {
    const ink = [G.cyan, G.gold1, G.green, G.violet];
    final names = s.t('aitn_subjects').split('|');
    return Semantics(
      label: '${s.t('aitn_any')}: ${names.join(', ')}',
      excludeSemantics: true,
      child: Column(
        key: const ValueKey('ait_any'),
        children: [
          Text(
            s.t('aitn_any'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: aitHandFont, fontSize: 21, color: G.text, height: 1.3),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              for (final (i, n) in names.indexed)
                Text(n, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 14, color: ink[i % ink.length], height: 1.35)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyBoard(S s, bool compact) {
    final last = AppScope.read(context).store.prefs.getString(AitKeys.lastQ);
    final cards = <(String, String, String)>[
      if (last != null && last.trim().isNotEmpty) ('ait_card_last', s.t('ait_last'), last),
      for (var i = 1; i <= 4; i++) ('ait_card_$i', s.t('aitn_ex${i}_t'), s.t('aitn_ex$i')),
    ];
    final google = Text(
      s.t('ait_google'),
      key: const ValueKey('ait_google'),
      textAlign: TextAlign.center,
      style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 12.5, color: G.muted, height: 1.35),
    );
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      children: [
        _anySubject(s),
        SizedBox(height: compact ? 6 : 12),
        for (final (k, tag, q) in cards)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: OpGesture(
              key: ValueKey(k),
              behavior: HitTestBehavior.opaque,
              onTap: () => send(q),
              child: Container(
                constraints: BoxConstraints(minHeight: Plain.h(48)),
                padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
                decoration: const ShapeDecoration(
                  shape: ChamferShape(cut: 8, side: BorderSide(color: Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFD5DCE6))),
                  gradient: OpLinear(colors: [Duo(0xFF161D3A, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF10152B, 0xFFFFFDF6, 0xFFFFFFFF)]),
                ),
                child: Row(
                  children: [
                    Container(width: 3, height: 30, color: G.cyan),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tag,
                            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.gold2, height: 1.2),
                          ),
                          Text(
                            q,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 14.5, color: G.text, height: 1.25),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (compact) google,
      ],
    );
    // पूछने से पहले दिखे: बड़ी स्क्रीन पर हमेशा नीचे टिकी; कीबोर्ड खुला हो तो सूची के अंत में
    return compact ? list : Column(children: [Expanded(child: list), Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 8), child: google)]);
  }

  /// एक कलम, एक समय में एक पंक्ति: (कब शुरू, कितनी देर) — समय अक्षरों के अनुपात में बँटता है
  static List<(int, int)> _lineTimes(_Item it, List<String> ls) {
    final chars = ls.fold<int>(0, (a, l) => a + l.length);
    final total = it.writeMs > 0 ? it.writeMs : chars * 75;
    final out = <(int, int)>[];
    var at = 0;
    for (var i = 0; i < ls.length; i++) {
      final ms = chars == 0 ? 0 : (total * ls[i].length / chars).round();
      out.add((at, ms));
      at += ms + PenLine.marksMs(it.marks.where((m) => m.line.clamp(0, ls.length - 1) == i).length);
    }
    return out;
  }

  Widget _itemView(S s, _Item it) {
    final fresh = it.fresh;
    it.fresh = false;
    Widget lines(Color c, {double size = 20}) {
      final ls = it.lines.isEmpty && it.text.isNotEmpty ? [it.text] : it.lines;
      final t = _lineTimes(it, ls);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < ls.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: PenLine(
                ls[i],
                color: c,
                size: size,
                animate: fresh,
                delayMs: t[i].$1,
                writeMs: t[i].$2,
                // निशान की पंक्ति सीमा से बाहर हो तो पास वाली (नमूने जैसा clamp)
                marks: [
                  for (final m in it.marks)
                    if (m.line.clamp(0, ls.length - 1) == i) m,
                ],
              ),
            ),
        ],
      );
    }

    Widget lead(Widget w) => SizedBox(
      width: 30,
      child: Padding(padding: const EdgeInsets.only(top: 6), child: w),
    );
    final Widget body = switch (it.kind) {
      _K.head => Padding(
        key: const ValueKey('aitg_head'),
        padding: const EdgeInsets.only(left: 4, bottom: 2),
        child: PenLine(it.text, color: G.text, size: 19, animate: fresh),
      ),
      _K.hint => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          lead(const Icon(Icons.lightbulb_outline_rounded, size: 20, color: AitColors.hint)),
          Expanded(child: lines(AitColors.hint)),
        ],
      ),
      _K.step => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          lead(
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle, // oval-ok: सूची-क्रमांक का गोला (बटन नहीं)
                border: Border.all(color: G.text, width: 1.3),
              ),
              child: Text(
                '${it.n}',
                style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12.5, color: G.text, height: 1),
              ),
            ),
          ),
          Expanded(child: lines(AitColors.step)),
        ],
      ),
      _K.answer => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          lead(const Icon(Icons.check_rounded, size: 22, color: AitColors.answer)),
          Flexible(
            child: Container(
              key: const ValueKey('ait_answer'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(border: Border.all(color: AitColors.answer, width: 2)),
              child: PenLine('${s.t('ait_answer')} = ${it.text}', color: AitColors.answer, size: 21, animate: fresh),
            ),
          ),
        ],
      ),
      _K.follow => Container(
        key: const ValueKey('ait_follow_card'),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: const ShapeDecoration(
          shape: ChamferShape(cut: 8, side: BorderSide(color: Duo(0xFF7B4DD6, 0xFF7B4DD6, 0xFF1457B8))),
          color: Duo(0xFF1C1433, 0xFFF4EBD3, 0xFFF3F6FA),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${s.t('ait_you_asked')}: ${it.text}',
              style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13, color: G.violet, height: 1.25),
            ),
            for (final (i, l) in it.lines.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: PenLine(l, color: AitColors.follow, size: 18, animate: fresh, delayMs: _lineTimes(it, it.lines)[i].$1, writeMs: _lineTimes(it, it.lines)[i].$2),
              ),
          ],
        ),
      ),
      _K.practice => Container(
        key: const ValueKey('ait_practice_q'),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: const ShapeDecoration(
          shape: ChamferShape(cut: 8, side: BorderSide(color: G.gold2)),
          color: Duo(0xFF221A08, 0xFFF8F1E2, 0xFFF3F6FA),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GoldTag(s.t('ait_practice'), size: 12),
            const SizedBox(height: 4),
            PenLine(it.text, color: G.text, size: 19, animate: fresh),
          ],
        ),
      ),
      _K.right || _K.wrong => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          lead(
            Icon(
              it.kind == _K.right ? Icons.check_circle_rounded : Icons.close_rounded,
              size: 20,
              color: it.kind == _K.right ? AitColors.answer : AitColors.wrong,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  it.text,
                  style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 13.5, color: G.muted, height: 1.3),
                ),
                for (final l in it.lines) PenLine(l, color: it.kind == _K.right ? AitColors.answer : AitColors.wrong, size: 17.5, animate: fresh),
              ],
            ),
          ),
        ],
      ),
      _K.msg => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: PenLine(it.text, key: const ValueKey('ait_msg'), color: G.gold1, size: 18, animate: fresh),
      ),
      _K.rest => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: GameBtn(
            key: const ValueKey('ait_rest_mcq'),
            label: s.t('ai_soon_btn'),
            kind: GameBtnKind.gold,
            height: Plain.h(44),
            onTap: () {
              Navigator.pop(context);
              openStudyKind(context, 2);
            },
          ),
        ),
      ),
      _K.clarify => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PenLine(it.text, key: const ValueKey('ait_clarify'), color: G.gold1, size: 18.5, animate: fresh),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (var i = 0; i < it.options.length; i++)
                IntrinsicWidth(
                  child: GameBtn(
                    key: ValueKey('ait_opt_$i'),
                    label: it.options[i],
                    kind: GameBtnKind.dark,
                    color: G.cyan,
                    height: Plain.h(40),
                    expand: false,
                    onTap: _busy || it != _items.last ? null : () => _pickOption(it.options[i]),
                  ),
                ),
            ],
          ),
        ],
      ),
    };
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: body);
  }

  Widget _dock(S s, bool compact, bool kb) {
    final ready = _phase == _Phase.ready;
    final acts = <(Widget, int)>[];
    // तीन बटन हों तो तंग: अभ्यास/नया सवाल बिना चिह्न, "और पूछें" (अकेली चमक) को थोड़ी ज़्यादा जगह
    final three = _doubtDone && _practice != null && _doubtId != null;
    if (ready && _gate && !_busy && !_playing) {
      // नमूने का dGate: पूरा हल लिखने के बाद केवल दो बटन
      acts.add((GameBtn(key: const ValueKey('aitg_ok'), label: s.t('aitg_ok'), icon: Icons.check_rounded, height: 44, onTap: _gateOk), 1));
      acts.add((
        _cost(
          GameBtn(
            key: const ValueKey('aitg_again'),
            label: s.t('aitg_again'),
            icon: Icons.lightbulb_outline_rounded,
            kind: GameBtnKind.dark,
            height: Plain.h(44),
            fontSize: 13.5,
            onTap: _depth >= 3 || _againOff ? null : again,
          ),
        ),
        1,
      ));
    } else if (ready && !_practicing && _items.isNotEmpty && !_busy) {
      if (_groups.isNotEmpty) {
        acts.add((
          // टीचर लिख/बोल चुके और छात्र नहीं लिख रहा: अब इसी को दबाना है, इसलिए लगातार चमक और उछाल
          _playing || _talking || _typingNow
              ? GameBtn(key: const ValueKey('ait_next'), label: s.t('ait_next'), icon: Icons.touch_app_rounded, height: 44, fontSize: 17, onTap: _nextStep)
              : LoopBtn(key: const ValueKey('ait_next'), label: s.t('ait_next'), icon: Icons.touch_app_rounded, height: 44, fontSize: 17, onTap: _nextStep),
          4,
        ));
      }
      if (_doubtDone && _practice != null) {
        acts.add((
          GameBtn(
            key: const ValueKey('ait_practice'),
            label: s.t('ait_practice_btn'),
            icon: three ? null : Icons.edit_rounded,
            height: Plain.h(44),
            fontSize: 13.5,
            onTap: _startPractice,
          ),
          4,
        ));
      }
      // हल के बीच यह बटन नहीं: नीचे का खाना ख़ुद इसी डाउट पर पूछता है
      if (_doubtId != null && _doubtDone) {
        acts.add((
          _cost(GameBtn(
            key: const ValueKey('ait_more'),
            label: s.t('ait_more'),
            icon: Icons.back_hand_rounded,
            kind: GameBtnKind.dark,
            color: _follow ? G.gold2 : G.violet,
            height: Plain.h(44),
            fontSize: 13.5,
            loop: !_follow,
            onTap: () {
              setState(() => _follow = !_follow);
              if (_follow) _focus.requestFocus();
            },
          )),
          5,
        ));
      }
      if (_doubtDone || _groups.isEmpty && !_playing) {
        acts.add((
          GameBtn(
            key: const ValueKey('ait_new'),
            label: s.t('ait_new'),
            icon: three ? null : Icons.add_rounded,
            kind: GameBtnKind.dark,
            height: Plain.h(44),
            fontSize: 13.5,
            onTap: () {
              _newRun();
              setState(() {
                _clearDoubt();
                _q = '';
                _st = _St.ready;
                _line = s.t('ait_hello');
              });
              _focus.requestFocus();
            },
          ),
          4,
        ));
      }
    }
    return Container(
      padding: EdgeInsets.fromLTRB(8, 6, 8, compact ? 4 : 8),
      decoration: const BoxDecoration(
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AitColors.hud2, Duo(0xFF080B18, 0xFFFFFDF6, 0xFFFFFFFF)]),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ready && _perTap && !_busy && _doubtId != null && _items.isNotEmpty && !_typingNow) _costLine(s),
          if (acts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: [
                  for (var i = 0; i < acts.length; i++) ...[if (i > 0) const SizedBox(width: 6), Expanded(flex: acts[i].$2, child: acts[i].$1)],
                ],
              ),
            ),
          if (_levels(ready) && !kb) _controls(s),
          if (_practicing && !_busy && !kb) _numPad(s),
          // लिखने का खाना हमेशा, हर हालत में (निदेशक, 27 दिसं: "वो छुप जाता है तो समझ में नहीं आता कहाँ टाइप करूँ")
          _inputRow(s, ready),
        ],
      ),
    );
  }

  /// इस बटन से नया जवाब आएगा (1 डाउट): कोने में ⚡; अर्थ ऊपर की पंक्ति ([_costLine]) में
  Widget _cost(Widget child, {bool on = true, Color color = G.gold2}) => !_perTap || !on
      ? child
      : Stack(
          children: [
            child,
            Positioned(top: 5, right: 7, child: ExcludeSemantics(child: Icon(Icons.bolt_rounded, key: const ValueKey('ait_bolt'), size: 13, color: color))),
          ],
        );

  Widget _costLine(S s) {
    final n = _quota!.left;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bolt_rounded, size: 15, color: n == 0 ? G.red : G.gold2),
          const SizedBox(width: 2),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                s.f(n > 0 ? 'ait_tap_cost' : (Flavor.isDirect ? 'ait_tap_zero' : 'ait_tap_zero_p'), {'n': n}),
                key: const ValueKey('ait_cost_line'),
                maxLines: 1,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13, color: n == 0 ? G.red : G.text, height: 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "धीरे" से नया जवाब बनेगा? (सहेजा पूरा हल लौटना या चलते हल को कदमों में करना मुफ़्त है)
  bool get _slowerCosts => !(_shortOn && _full.isNotEmpty) && _depth < 3 && !_againOff && !(mode != 'slow' && _full.length > 2 && (_playing || _groups.isNotEmpty));

  /// चार नियंत्रण कब: कोई डाउट बोर्ड पर हो, और छात्र न लिख रहा हो, न अभ्यास कर रहा हो
  bool _levels(bool ready) => ready && !_practicing && _doubtId != null && _items.isNotEmpty && !_typingNow;

  /// बोलने की गति (− 1.0× +) और समझाने का स्तर (धीरे / तेज़) — पाठ v2.5 की पट्टी जैसा, हल के दौरान हर समय
  Widget _controls(S s) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Row(
      key: const ValueKey('ait_controls'),
      children: [
        SizedBox(
          width: 38,
          child: _PadKey(key: const ValueKey('ait_spd_dn'), label: '−', say: s.t('aitc_spd_dn'), height: Plain.h(38), onTap: speed <= speeds.first ? null : () => bumpSpeed(-1)),
        ),
        SizedBox(
          width: 50,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.t('aitc_spd'),
                maxLines: 1,
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: G.muted, height: 1.15),
              ),
              Text(
                '${speed == speed.roundToDouble() ? speed.toStringAsFixed(1) : '$speed'}×',
                key: const ValueKey('ait_spd_v'),
                maxLines: 1,
                style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 14.5, color: G.gold1, height: 1.15),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 38,
          child: _PadKey(key: const ValueKey('ait_spd_up'), label: '+', say: s.t('aitc_spd_up'), height: Plain.h(38), onTap: speed >= speeds.last ? null : () => bumpSpeed(1)),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _cost(on: _slowerCosts, _PadKey(
            key: const ValueKey('ait_slower'),
            label: '▼ ${s.t('aitc_slow')}',
            say: s.t('aitc_slow_say'),
            height: Plain.h(38),
            size: 14,
            on: mode == 'slow',
            onTap: _busy ? null : teachSlower,
          )),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: _cost(on: !_shortOn && _short == null, _PadKey(
            key: const ValueKey('ait_faster'),
            label: '▲ ${s.t('aitc_fast')}',
            say: s.t('aitc_fast_say'),
            height: Plain.h(38),
            size: 14,
            on: mode == 'fast',
            onTap: _busy ? null : teachFaster,
          )),
        ),
      ],
    ),
  );

  Widget _inputRow(S s, bool ready) {
    final here = _asksHere;
    final hint = switch (_phase) {
      _Phase.soon => s.t('ait_soon'),
      _Phase.loading => s.t('ait_connecting'),
      _Phase.ready => here ? s.t('aitn_here') : (_items.isEmpty ? s.t('ait_input') : s.t('ait_input_new')),
    };
    final can = ready && !_busy;
    return Row(
      children: [
        Expanded(
          child: Container(
            height: Plain.h(46),
            padding: const EdgeInsets.only(left: 10, right: 4),
            decoration: ShapeDecoration(
              shape: ChamferShape(
                cut: 8,
                side: BorderSide(color: here ? G.gold2 : const Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFD5DCE6), width: here ? 1.6 : 1.2),
              ),
              color: const Duo(0xFF0B0F20, 0xFFFFFDF6, 0xFFFFFFFF),
            ),
            child: Row(
              children: [
                Container(width: 3, height: 26, color: here ? G.gold2 : G.cyan),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('ait_input'),
                    controller: _input,
                    focusNode: _focus,
                    enabled: ready, // टीचर सोच रहे हों तब भी लिखा जा सकता है; भेजना जवाब आने पर
                    minLines: 1,
                    maxLines: 1,
                    maxLength: 400,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => send(),
                    style: const TextStyle(fontFamily: 'Mukta', fontSize: 15.5, color: G.text, height: 1.3),
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      hintText: hint,
                      hintMaxLines: 1,
                      hintStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 14.5, color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A), overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 56,
          child: _cost(
            on: _doubtId != null,
            color: G.onGold,
            _PadKey(key: const ValueKey('ait_send'), label: '', icon: Icons.send_rounded, gold: true, height: Plain.h(44), onTap: can ? () => send() : null),
          ),
        ),
      ],
    );
  }

  Widget _numPad(S s) {
    Widget key(String k, {IconData? icon}) => Expanded(
      child: _PadKey(
        key: ValueKey('ait_pad_$k'),
        label: k,
        icon: icon,
        onTap: () => setState(() {
          if (k == 'del') {
            if (_pad.isNotEmpty) _pad = _pad.substring(0, _pad.length - 1);
          } else if (_pad.length < 10 && !(k == '.' && _pad.contains('.'))) {
            _pad += k;
          }
        }),
      ),
    );
    return Column(
      key: const ValueKey('ait_pad'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // हल न हो रहा हो तो ग़लत उत्तर टाइप करने की मजबूरी नहीं (निदेशक, 25 दिसं)
        Row(
          children: [
            Expanded(
              flex: 5,
              child: _cost(GameBtn(
                key: const ValueKey('ait_explain'),
                label: s.t('aitp_explain'),
                icon: Icons.co_present_rounded,
                kind: GameBtnKind.dark,
                color: G.gold2,
                height: Plain.h(42),
                onTap: explainPractice,
              )),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 4,
              child: GameBtn(key: const ValueKey('ait_skip'), label: s.t('aitp_skip'), icon: Icons.skip_next_rounded, kind: GameBtnKind.dark, height: 42, onTap: skipPractice),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Container(
                key: const ValueKey('ait_pad_value'),
                height: Plain.h(42),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: const ShapeDecoration(
                  shape: ChamferShape(cut: 7, side: BorderSide(color: G.gold2)),
                  color: Duo(0xFF0B0F20, 0xFFFFFDF6, 0xFFFFFFFF),
                ),
                child: Text(
                  _pad.isEmpty ? s.t('ait_your_ans') : _pad,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: _pad.isEmpty ? 'Mukta' : 'SpaceGrotesk',
                    fontWeight: FontWeight.w700,
                    fontSize: _pad.isEmpty ? 14.5 : 20,
                    color: _pad.isEmpty ? G.faint : G.text,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 104,
              child: GameBtn(
                key: const ValueKey('ait_pad_check'),
                label: s.t('ait_check'),
                icon: Icons.check_rounded,
                height: Plain.h(42),
                onTap: _pad.isEmpty ? null : _checkPractice,
              ),
            ),
          ],
        ),
        Row(
          children: [
            for (final k in ['1', '2', '3', '4', '5']) key(k),
            key('del', icon: Icons.backspace_outlined),
          ],
        ),
        Row(
          children: [
            for (final k in ['6', '7', '8', '9', '0', '.']) key(k),
          ],
        ),
      ],
    );
  }
}

/// अंक-पट की कुंजी / भेजें: कटे कोने, नीचे होंठ — केवल चिह्न या एक अक्षर (तंग जगह के लिए GameBtn से पतली)
class _PadKey extends StatelessWidget {
  const _PadKey({super.key, required this.label, this.icon, this.onTap, this.gold = false, this.height = 40, this.say, this.size = 19, this.on = false});
  final String label;

  /// TalkBack का नाम ("−" जैसे चिह्न के लिए)
  final String? say;
  final double size;

  /// चुना हुआ (सुनहरी किनार)
  final bool on;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool gold;
  final double height;
  @override
  Widget build(BuildContext context) {
    final live = onTap != null;
    final fg = gold ? G.onGold : const Duo(0xFFDFE5FF, 0xFF3A425E, 0xFF56657A);
    return Semantics(
      button: true,
      enabled: live,
      selected: on,
      label: say ?? (label.isEmpty ? 'send' : label),
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: live ? 1 : .45,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
            child: Container(
              height: height,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 6, side: gold ? BorderSide.none : BorderSide(color: on ? G.gold2 : const Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6), width: on ? 1.6 : 1.2)),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gold ? G.goldGrad : const [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), G.s2]),
                shadows: [OpGlow(color: gold ? G.goldLip : const Duo(0xFF0B0F22, 0xFFFFFDF6, 0xFFFFFFFF), offset: const Offset(0, 3))],
              ),
              child: icon != null
                  ? Icon(icon, size: 20, color: fg)
                  // बड़े अक्षर: छोटा हो, कटे नहीं
                  : Padding(
                      padding: EdgeInsets.symmetric(horizontal: size < 19 ? 9 : 0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontFamily: size < 19 ? 'Mukta' : 'SpaceGrotesk', fontWeight: size < 19 ? FontWeight.w800 : FontWeight.w700, fontSize: size, color: on ? G.gold1 : fg, height: 1),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// HUD का छोटा खाना (चिह्न + नाम), छूने का क्षेत्र 48dp
class _HudBox extends StatelessWidget {
  const _HudBox({super.key, required this.icon, required this.label, required this.onTap, this.dim = false, this.iconOnly = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dim;

  /// केवल चिह्न (वापस का तीर) — नाम सिर्फ़ TalkBack के लिए
  final bool iconOnly;
  /// लाइट की पतली पट्टी में बड़े अक्षर (1.3) पर भी चिह्न + नाम पूरा समाए
  static Widget _fit(Widget w) => Plain.on ? FittedBox(fit: BoxFit.scaleDown, child: w) : w;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: OpGesture(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 46,
        height: Plain.h(48),
        child: Center(
          child: Container(
            width: 44,
            height: Plain.h(42),
            decoration: const ShapeDecoration(
              shape: SlantBorder(slant: 6, side: BorderSide(color: Duo(0xFF34406E, 0xFFCDBF95, 0xFFD5DCE6))),
              gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF151B36, 0xFFF4EBD3, 0xFFF3F6FA)]),
            ),
            child: _fit(Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: Plain.on ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Icon(icon, size: iconOnly ? 24 : 18, color: dim ? G.faint : G.cyan),
                if (!iconOnly)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: dim ? G.faint : G.text, height: 1.05),
                    ),
                  ),
              ],
            )),
          ),
        ),
      ),
    ),
  );
}

/// टीचर का चेहरा + सुनहरी नाम-पट्टी वाला संवाद-बॉक्स
class _TeacherRow extends StatelessWidget {
  const _TeacherRow({
    required this.teacher,
    required this.av,
    required this.compact,
    required this.name,
    required this.status,
    required this.statusColor,
    required this.line,
    required this.switchLabel,
    required this.onSwitch,
  });
  final String teacher, name, status, line, switchLabel;
  final AitAv av;
  final bool compact;
  final Color statusColor;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 46.0 : 74.0;
    final face = OpGesture(
      key: const ValueKey('ait_switch'),
      behavior: HitTestBehavior.opaque,
      onTap: onSwitch,
      child: Semantics(
        button: true,
        label: switchLabel,
        child: SizedBox(
          width: size + 4,
          // सफ़ेद में नाम फ़ोटो के नीचे (ऊपर नहीं): बड़े अक्षर में भी पूरा दिखे
          height: compact ? 48 : size + (Plain.on ? 6 + MediaQuery.textScalerOf(context).scale(12.5) * 1.25 : 14),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                key: const ValueKey('ait_face'),
                width: size + 4,
                height: size + 4,
                padding: const EdgeInsets.all(2),
                decoration: const ShapeDecoration(
                  shape: ChamferShape(cut: 10),
                  gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.goldA, G.goldB, G.goldC]),
                ),
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 9)),
                  child: Image.asset(
                    aitClip(teacher, av),
                    key: ValueKey('ait_av_${teacher}_${av.name}'),
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
              if (!compact) Positioned(left: -2, right: -2, bottom: 0, child: Center(child: GoldTag(switchLabel, size: 12))),
            ],
          ),
        ),
      ),
    );
    final box = Container(
      key: const ValueKey('ait_say_box'),
      constraints: BoxConstraints(minHeight: compact ? 46 : 78),
      padding: EdgeInsets.fromLTRB(0, 0, 8, compact ? 4 : 6),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: Duo(0xFF34406E, 0xFFCDBF95, 0xFFD5DCE6), width: 1.2)),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF1A2146, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF111631, 0xFFFFFDF6, 0xFFFFFFFF)]),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: statusColor),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(8, 2, 14, 2),
                        decoration: const ShapeDecoration(
                          shape: SlantBorder(slant: 8),
                          gradient: OpLinear(colors: G.goldGrad),
                        ),
                        child: Text(
                          name,
                          key: const ValueKey('ait_name'),
                          style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: G.onGold, height: 1.2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                Icon(Icons.circle, size: 7, color: statusColor),
                                const SizedBox(width: 4),
                                Text(
                                  status,
                                  key: const ValueKey('ait_status'),
                                  maxLines: 1,
                                  style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: statusColor, height: 1.2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 3, 0, 0),
                    child: Text(
                      line,
                      key: const ValueKey('ait_line'),
                      maxLines: compact ? 1 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 14.5, color: G.text, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        face,
        const SizedBox(width: 8),
        Expanded(child: box),
      ],
    );
  }
}

/// बोर्ड की लिखावट: हिंदी/अक्षर Kalam, अंक/चिह्न Caveat (निदेशक, 27 दिसं: "लगे कि हाँ ये लिखा हुआ है" — पहले वाले Patrick Hand के
/// सीधे अंक छपे जैसे दिखते थे; Kalam के अपने अंक नहीं, उनमें "15%" → "IS%" पढ़ा जाता था)
const aitHandFont = 'Kalam', aitDigitFont = 'CaveatDigits';
const _aitDigitChars = '0123456789%×÷+−=-/.<>()±²³½¼¾';

/// Caveat के अंक छोटे बने हैं: Kalam के बराबर दिखें
const _aitDigitScale = 1.2;

/// पंक्ति को टुकड़ों में बाँटे: अंक/चिह्न → Caveat, बाकी (देवनागरी, अक्षर, १२३) → Kalam। बीच की ख़ाली जगह
/// पिछले टुकड़े में ही रहती है ताकि "36 + 18" एक ही लिखावट में रहे।
List<TextSpan> aitPenSpans(String text, TextStyle base) {
  final out = <TextSpan>[];
  final buf = StringBuffer();
  bool? digit;
  void flush() {
    if (buf.isEmpty) return;
    out.add(TextSpan(text: buf.toString(), style: digit == true
        ? base.copyWith(fontFamily: aitDigitFont, fontSize: (base.fontSize ?? 20) * _aitDigitScale, height: (base.height ?? 1.3) / _aitDigitScale)
        : base.copyWith(fontFamily: aitHandFont)));
    buf.clear();
  }

  for (final r in text.runes) {
    final ch = String.fromCharCode(r);
    if (ch.trim().isEmpty) {
      buf.write(ch);
      continue;
    }
    final d = _aitDigitChars.contains(ch);
    if (digit != null && d != digit) flush();
    digit = d;
    buf.write(ch);
  }
  flush();
  return out;
}

/// कलम का चित्र — नोक ठीक [tip] पर, ऊपर-दाएँ को झुकी (पाठ v2.5 वाली कलम; काली स्लेट पर दिखे इसलिए धड़ सुनहरा)
void aitDrawPen(Canvas canvas, Offset tip, double size, Color ink) {
  final k = size / 20;
  canvas
    ..save()
    ..translate(tip.dx, tip.dy)
    ..rotate(.66)
    ..scale(k);
  RRect bar(double top, double h, [double r = 2]) => RRect.fromLTRBR(-5, top, 5, top + h, Radius.circular(r));
  // हल्की छाया, ताकि कलम बोर्ड से ऊपर उठी लगे
  canvas.drawRRect(bar(-60, 48).shift(const Offset(3, 3)), Paint()..color = const Color(0x66000000));
  canvas.drawPath(Path()..addPolygon(const [Offset.zero, Offset(-5, -13), Offset(5, -13)], true), Paint()..color = const Duo(0xFFE8ECF8, 0xFF3A425E, 0xFF56657A));
  canvas.drawPath(Path()..addPolygon(const [Offset.zero, Offset(-1.7, -4.5), Offset(1.7, -4.5)], true), Paint()..color = ink);
  canvas.drawRRect(
    bar(-60, 48),
    Paint()..shader = const OpLinear(colors: [Duo(0xFFFFE48A, 0xFFFFE48A, 0xFF1457B8), Duo(0xFFFFB800, 0xFFFFB800, 0xFF1457B8), Duo(0xFFB87700, 0xFFB87700, 0xFF1457B8)]).createShader(const Rect.fromLTRB(-5, -60, 5, -12)),
  );
  canvas.drawRRect(bar(-22, 4, 0), Paint()..color = const Duo(0xFF2B2F45, 0xFFF4EBD3, 0xFFF3F6FA));
  canvas.drawRRect(bar(-60, 11), Paint()..color = const Duo(0xFFC9F24D, 0xFF4D6407, 0xFF1457B8));
  canvas.restore();
}

/// स्लेट पर कलम से लिखी पंक्ति — हस्तलिपि (Kalam + Caveat), हर पंक्ति हाथ जैसी हल्की टेढ़ी; आगे-आगे असली कलम चलती है, हर दिखती पंक्ति बाएँ से दाएँ,
/// फिर कलम उठकर अगली पंक्ति पर। [delayMs] = एक ही कदम की पिछली पंक्तियाँ लिखी जाने तक रुके।
/// lite मोड और फ़ोन की "कम एनिमेशन"/बैटरी-सेवर में भी चलती है: यह सजावट नहीं, पढ़ाने का तरीका है (निदेशक, 25 दिसं) —
/// इन्हीं दो हालात में पहले सादा लिखा हुआ पाठ एक साथ आ जाता था।
/// [marks] (v1.2): पंक्ति लिख जाने के बाद कलम उसके अंश पर निशान खींचती है — घेरा/रेखा/डिब्बा/तीर/✓/★ (नमूना v4 writeLines)।
class PenLine extends StatefulWidget {
  const PenLine(this.text, {super.key, required this.color, this.size = 20, this.animate = true, this.marks = const [], this.delayMs = 0, this.writeMs = 0});
  final String text;
  final Color color;
  final double size;
  final bool animate;
  final List<AitMark> marks;

  /// कितनी देर बाद लिखना शुरू, और लिखने में कितना समय (0 = अक्षरों से)
  final int delayMs, writeMs;

  /// टेस्ट: लिखावट तुरंत पूरी
  @visibleForTesting
  static bool instant = false;

  /// [n] निशान खींचने का समय
  static int marksMs(int n) => n == 0 ? 0 : 280 + 320 * n;

  @override
  State<PenLine> createState() => _PenLineState();
}

class _PenLineState extends State<PenLine> with SingleTickerProviderStateMixin {
  AnimationController? _c;
  int _writeMs = 0, _total = 1;

  @override
  void initState() {
    super.initState();
    if (!widget.animate || PenLine.instant) return;
    _writeMs = widget.writeMs > 0 ? widget.writeMs : (300 + widget.text.length * 75).clamp(400, 4000);
    _total = widget.delayMs + _writeMs + PenLine.marksMs(widget.marks.length);
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: _total), animationBehavior: AnimationBehavior.preserve)..forward();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // हस्तलिपि थोड़ी छोटी दिखती है → 8% बड़ा; अनजाना glyph हो तो Mukta पर गिरे
    final base = TextStyle(
      fontFamily: aitHandFont,
      fontFamilyFallback: const ['Mukta', 'SpaceGrotesk', 'OPrepSymbols'],
      fontWeight: FontWeight.w400,
      fontSize: widget.size * 1.08,
      color: widget.color,
      height: 1.3,
    );
    final span = TextSpan(children: aitPenSpans(widget.text, base));
    final scaler = MediaQuery.textScalerOf(context);
    // नाप उसी रूप से जो Text दिखाता है (letterSpacing सहित) — वरना घेरा/डिब्बा और कलम अक्षर से थोड़ा बाएँ पड़ते थे
    final ink = TextSpan(style: DefaultTextStyle.of(context).style, children: [span]);
    final txt = Text.rich(
      span,
      key: const ValueKey('ait_pen'),
      semanticsLabel: widget.text,
    );
    final marks = widget.marks;
    final side = marks.any((m) => m.type == 'tick' || m.type == 'star');
    // हाथ से लिखी पंक्ति बिल्कुल सीधी नहीं होती: हर पंक्ति का अपना हल्का झुकाव (−0.8° से +0.3°), वही पाठ = वही झुकाव
    final tilt = (widget.text.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0xffff) % 12 - 8.5) * .1 * math.pi / 180;
    // जगह शुरू से ही निशानों वाली, ताकि लिखते समय पंक्तियाँ खिसकें नहीं
    Widget framed(Widget w) => Transform.rotate(
      angle: tilt,
      alignment: Alignment.centerLeft,
      child: marks.isEmpty
          ? w
          : Padding(
              // ✓/★ पंक्ति के दाएँ बनते हैं — उनकी जगह
              padding: EdgeInsets.only(right: side ? widget.size * 1.3 : 0, bottom: marks.any((m) => m.type == 'arrow') ? widget.size * .5 : 0),
              child: w,
            ),
    );
    Widget marked(double p) => marks.isEmpty
        ? txt
        : CustomPaint(
            key: const ValueKey('ait_marks'),
            foregroundPainter: AitMarkPainter(span: ink, text: widget.text, marks: marks, progress: p, textScaler: scaler, size: widget.size, pen: p < 1),
            child: txt,
          );
    final c = _c;
    if (c == null) return framed(marked(1));
    return framed(
      AnimatedBuilder(
        animation: c,
        builder: (_, child) {
          final t = c.value * _total - widget.delayMs;
          final v = _writeMs == 0 ? 1.0 : (t / _writeMs).clamp(0.0, 1.0);
          if (c.value >= 1) return marked(1);
          if (v >= 1) return marked(marks.isEmpty ? 1 : ((t - _writeMs) / PenLine.marksMs(marks.length)).clamp(0.0, 1.0));
          return CustomPaint(
            key: const ValueKey('ait_writing'),
            foregroundPainter: _PenPainter(span: ink, progress: v, on: t >= 0, textScaler: scaler, size: widget.size, ink: widget.color),
            child: ClipPath(
              clipper: _InkClipper(span: ink, progress: v, textScaler: scaler),
              child: child,
            ),
          );
        },
        child: txt,
      ),
    );
  }
}

/// दिखने वाली हर पंक्ति का आयत और [progress] पर कलम कहाँ: (पंक्ति, x)
(List<Rect>, int, double) _inkAt(InlineSpan span, TextScaler scaler, double width, double progress) {
  final tp = TextPainter(text: span, textDirection: TextDirection.ltr, textScaler: scaler)..layout(maxWidth: width);
  final rows = [for (final l in tp.computeLineMetrics()) Rect.fromLTWH(l.left, l.baseline - l.ascent, l.width, l.height)];
  tp.dispose();
  if (rows.isEmpty) return (rows, 0, 0);
  var left = rows.fold<double>(0, (a, r) => a + r.width) * progress;
  for (var i = 0; i < rows.length; i++) {
    if (left <= rows[i].width || i == rows.length - 1) return (rows, i, rows[i].left + math.min(left, rows[i].width));
    left -= rows[i].width;
  }
  return (rows, 0, 0);
}

/// अब तक लिखा हिस्सा: पूरी हो चुकी पंक्तियाँ + चालू पंक्ति का x तक
class _InkClipper extends CustomClipper<Path> {
  _InkClipper({required this.span, required this.progress, required this.textScaler});
  final InlineSpan span;
  final double progress;
  final TextScaler textScaler;
  @override
  Path getClip(Size size) {
    final path = Path();
    if (progress <= 0) return path;
    final (rows, row, x) = _inkAt(span, textScaler, size.width, progress);
    for (var i = 0; i <= row && i < rows.length; i++) {
      final r = rows[i];
      // मात्राएँ पंक्ति से थोड़ा बाहर जाती हैं
      path.addRect(Rect.fromLTRB(r.left - 4, r.top - 3, i < row ? r.right + 6 : x, r.bottom + 3));
    }
    return path;
  }

  @override
  bool shouldReclip(_InkClipper old) => old.progress != progress || old.span != span;
}

/// चलती कलम: नोक लिखे हिस्से के सिरे पर, अक्षर बनाने जैसी ऊपर-नीचे चाल
class _PenPainter extends CustomPainter {
  _PenPainter({required this.span, required this.progress, required this.on, required this.textScaler, required this.size, required this.ink});
  final InlineSpan span;
  final double size, progress;
  final bool on;
  final TextScaler textScaler;
  final Color ink;
  @override
  void paint(Canvas canvas, Size box) {
    if (!on) return;
    final (rows, row, x) = _inkAt(span, textScaler, box.width, progress);
    if (rows.isEmpty) return;
    final r = rows[row];
    final y = r.top + r.height * (.56 + .2 * math.sin(x * 40 / (size * 8)));
    aitDrawPen(canvas, Offset(x, y), size, ink);
  }

  @override
  bool shouldRepaint(_PenPainter old) => old.progress != progress || old.on != on || old.span != span;
}

/// "54", "10 दिन", "₹1,000", "5 ÷ 4" में से केवल सीधी एक संख्या (इकाई चलेगी); भिन्न/सूत्र → null
double? aitNum(String t) {
  final m = RegExp(r'-?\d[\d,]*(?:\.\d+)?').allMatches(t).toList();
  if (m.length != 1 || RegExp(r'[÷×/+%^√]').hasMatch(t)) return null;
  return double.tryParse(m.single.group(0)!.replaceAll(',', ''));
}

/// निशान किस अक्षर-सीमा पर: [AitMark.text] पंक्ति में मिले तो वही अंश, वरना पूरी पंक्ति (relay_api v1.2)
/// पूरे शब्द/अंक वाला मेल पहले ("36" के लिए "360" का हिस्सा नहीं, अलग "36"); वह न हो तो पहला मेल।
(int, int) aitMarkRange(String line, AitMark m) {
  final t = m.text.trim();
  final first = t.isEmpty ? -1 : line.indexOf(t);
  if (first < 0) return (0, line.length);
  final word = RegExp(r'[0-9A-Za-z.\u0900-\u097F]');
  for (var i = first; i >= 0; i = line.indexOf(t, i + 1)) {
    final e = i + t.length;
    final before = i == 0 || !word.hasMatch(line[i - 1]) || !word.hasMatch(t[0]);
    final after = e >= line.length || !word.hasMatch(line[e]) || !word.hasMatch(t[t.length - 1]);
    if (before && after) return (i, e);
  }
  return (first, first + t.length);
}

/// कलम के निशान खींचने वाला painter — हर निशान बारी-बारी से ([progress] 0..1 सबका मिलाकर)
class AitMarkPainter extends CustomPainter {
  AitMarkPainter({required this.span, required this.text, required this.marks, required this.progress, required this.textScaler, required this.size, this.pen = false});
  final InlineSpan span;
  final String text;
  final List<AitMark> marks;
  final double progress, size;

  /// निशान खिंचते समय कलम भी दिखे
  final bool pen;
  final TextScaler textScaler;

  /// test: आख़िरी paint में हर निशान का आयत (पंक्ति के अंश का)
  @visibleForTesting
  static final List<(String, Rect)> lastRects = [];

  @override
  void paint(Canvas canvas, Size box) {
    if (text.isEmpty || marks.isEmpty) return;
    final tp = TextPainter(text: span, textDirection: TextDirection.ltr, textScaler: textScaler)..layout(maxWidth: box.width);
    final w = (size * .11).clamp(1.8, 2.6);
    final n = marks.length;
    for (var i = 0; i < n; i++) {
      final m = marks[i];
      final p = (progress * n - i).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final (a, b) = aitMarkRange(text, m);
      final boxes = tp.getBoxesForSelection(TextSelection(baseOffset: a, extentOffset: b));
      if (boxes.isEmpty) continue;
      var r = boxes.first.toRect();
      for (final x in boxes.skip(1)) {
        r = r.expandToInclude(x.toRect());
      }
      // पंक्ति-ऊँचाई (1.3) में ऊपर-नीचे की ख़ाली जगह थोड़ी कम
      r = Rect.fromLTRB(r.left, r.top + r.height * .1, r.right, r.bottom - r.height * .08);
      if (p >= 1) {
        if (lastRects.length > 63) lastRects.removeAt(0);
        lastRects.add((m.type, r));
      }
      final green = m.type == 'box' || m.type == 'tick';
      final paint = Paint()
        ..color = green ? AitColors.answer : AitColors.pen
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = _path(m.type, r, tp);
      if (m.type == 'underline') {
        // अंश दो पंक्तियों में टूटा हो: हर पंक्ति के अपने अक्षरों के नीचे रेखा, ख़ाली जगह के नीचे नहीं
        final rows = <Rect>[];
        for (final b in boxes.map((x) => x.toRect())) {
          if (rows.isNotEmpty && (rows.last.center.dy - b.center.dy).abs() < b.height / 2) {
            rows.last = rows.last.expandToInclude(b);
          } else {
            rows.add(b);
          }
        }
        if (rows.length > 1) {
          path.reset();
          for (final q in rows) {
            path.addPath(_path(m.type, Rect.fromLTRB(q.left, q.top, q.right, q.bottom - q.height * .08), tp), Offset.zero);
          }
        }
      }
      if (p >= 1) {
        canvas.drawPath(path, paint);
      } else {
        final part = _part(path, p);
        canvas.drawPath(part, paint);
        final ms = part.computeMetrics().toList();
        final tip = ms.isEmpty ? null : ms.last.getTangentForOffset(ms.last.length)?.position;
        if (pen && tip != null) aitDrawPen(canvas, tip, size, paint.color);
      }
    }
  }

  Path _path(String type, Rect r, TextPainter tp) {
    final h = r.height;
    final endX = tp.width;
    switch (type) {
      case 'circle':
        final o = Rect.fromLTRB(r.left - h * .16, r.top - h * .1, r.right + h * .16, r.bottom + h * .1);
        return Path()
          ..addArc(o, -2.2, 6.0)
          ..arcTo(o.inflate(2), 3.8, .55, false);
      case 'box':
        final o = Rect.fromLTRB(r.left - 3, r.top - 2, r.right + 4, r.bottom + 2);
        return Path()
          ..moveTo(o.left, o.top + 2)
          ..lineTo(o.right + 1, o.top)
          ..lineTo(o.right, o.bottom)
          ..lineTo(o.left - 1, o.bottom + 1)
          ..lineTo(o.left + 1, o.top - 2);
      case 'tick':
        final x = endX + size * .5, y = r.center.dy;
        return Path()
          ..moveTo(x, y)
          ..lineTo(x + size * .28, y + size * .3)
          ..lineTo(x + size * .8, y - size * .4);
      case 'star':
        final c = Offset(endX + size * .75, r.center.dy);
        final ro = size * .42, ri = ro * .45;
        final path = Path();
        for (var k = 0; k <= 10; k++) {
          final ang = -1.5708 + k * 0.6283;
          final rr = k.isEven ? ro : ri;
          final pt = c + Offset(rr * _cos(ang), rr * _sin(ang));
          k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        return path;
      case 'arrow':
        // रेखा, फिर दाएँ सिरे से नीचे अगली पंक्ति की ओर तीर
        final y = r.bottom + 1;
        final tip = Offset(r.right + size * .2, y + size * .55);
        return Path()
          ..moveTo(r.left, y)
          ..quadraticBezierTo(r.center.dx, y + 2, r.right, y)
          ..quadraticBezierTo(r.right + size * .25, y + size * .1, tip.dx, tip.dy)
          ..moveTo(tip.dx - size * .22, tip.dy - size * .14)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(tip.dx + size * .14, tip.dy - size * .2);
      default: // underline
        final y = r.bottom + 1;
        return Path()
          ..moveTo(r.left, y)
          ..quadraticBezierTo(r.center.dx, y + 3, r.right + 2, y - 1);
    }
  }

  static double _cos(double a) => math.cos(a);
  static double _sin(double a) => math.sin(a);

  /// पथ का शुरू से [p] हिस्सा (कलम चलती दिखे)
  static Path _part(Path path, double p) {
    final out = Path();
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (a, m) => a + m.length);
    var left = total * p;
    for (final m in metrics) {
      if (left <= 0) break;
      out.addPath(m.extractPath(0, left.clamp(0, m.length)), Offset.zero);
      left -= m.length;
    }
    return out;
  }

  @override
  bool shouldRepaint(AitMarkPainter old) => old.progress != progress || old.text != text || old.marks != marks || old.size != size;
}
