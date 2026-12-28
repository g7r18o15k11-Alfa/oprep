import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../content/label_en.dart';
import '../content/models.dart';
import '../core/app_state.dart' show AppState;
import '../core/coins.dart';
import '../core/l10n.dart' show S;
import '../core/secure_screen.dart';
import '../core/storage.dart' show dayKey;
import '../core/listen_bridge.dart';
import '../core/read_spots.dart';
import '../core/tts.dart';
import '../engine/builder.dart';
import '../engine/study_pick.dart';
import '../media/topic_media.dart';
import '../widgets/q_tools.dart';
import '../widgets/diary_edge.dart';
import '../widgets/common.dart';
import '../widgets/en_missing.dart';
import '../widgets/mcq_result_box.dart' show SlimBtn;
import '../widgets/page_kit.dart';
import '../widgets/gfx/game.dart';
import '../widgets/rewards.dart';
import '../widgets/study_zone.dart';
import '../widgets/topic_media_bar.dart';
import '../widgets/topic_picker.dart';
import 'home.dart' show LangDropChip;
import 'notes.dart';

/// वन-लाइनर — पूरा अध्याय एक लगातार सूची (निदेशक, 28 दिसं 2026: "10-20 का सिस्टम खत्म"; ऊपर कुल संख्या और बढ़ती प्रगति-पट्टी)।
/// कौन-सी पंक्ति "पढ़ी": जितनी देर वह सच में पर्दे पर रही ([OneLinerPagerState.tick]) — तेज़ खिसकाने से कुछ नहीं गिनता।
/// छूने पर जुड़े तथ्य · हर 25 पर शाबाशी (उसी पल के सिक्के) · अंत में "पूरा किया" → popup + अगला क़दम।
/// दौर 2 (निदेशक): हर बॉक्स से क्रम-संख्या और 🔊 हटे (पाठ को पूरी चौड़ाई), अलग-अलग पंक्ति बोलना और "सब सुनें" (फ़ोन की
/// मशीनी आवाज़) नहीं — सुनना हो तो पूरे टॉपिक का रिकॉर्ड किया ऑडियो, एक ही बटन "ऑडियो नोट्स"।
/// निदेशक (24 दिसं 2026, छात्र की शिकायत): रिकॉर्ड ऑडियो गिने-चुने टॉपिक का ही है, इसलिए बाक़ी सब में सुनना ही बंद हो गया
/// था। अब जहाँ रिकॉर्ड ऑडियो नहीं, वहाँ फ़ोन की अपनी आवाज़ से वही एक बटन: "ऑडियो सुनिए" — पूरा टॉपिक क्रम से
/// (हर पंक्ति पर बटन नहीं)।
class OneLinersScreen extends StatelessWidget {
  const OneLinersScreen({super.key, required this.exam, required this.subject, this.topic, this.chapter});
  final String exam;
  final Subject subject;
  final Topic? topic;

  /// "पूरा भाग" के वन-लाइनर
  final Chapter? chapter;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final title = topic?.name(st.lang) ?? chapter?.name(st.lang) ?? subject.name(st.lang);
    // दौर 2 (जाँच-रिपोर्ट #2, oneliners.dart:35): पहले `!hasData → Scaffold(Loading)` बिना त्रुटि-शाखा — फ़ाइल न खुले तो
    // अनंत चक्र, और future हर rebuild पर दोबारा। अब AsyncBody: लोडिंग / त्रुटि + दोबारा कोशिश / ख़ाली (+ वापस)
    return AsyncBody<List<OneLiner>>(
      id: 'ol_topic',
      load: () => st.repo.oneliners(exam, subject.id),
      frame: (context, child) => Scaffold(appBar: GoldTitleBar(title: title), body: child),
      onBack: () => Navigator.maybePop(context),
      isEmpty: (all) => _filter(all).isEmpty,
      emptyText: st.s.t('pz_ol_empty'),
      emptyIcon: Icons.format_list_bulleted_rounded,
      builder: (context, all) => OneLinerPager(
        exam: exam,
        title: title,
        items: [for (final o in _filter(all)) OneLinerItem.ol(o)],
        topic: topic,
        scope: topic != null
            ? ReadSpots.topic(exam, topic!.id)
            : chapter != null
                ? ReadSpots.chapter(exam, chapter!.id)
                : ReadSpots.subject(exam, subject.id),
      ),
    );
  }

  List<OneLiner> _filter(List<OneLiner> all) {
    var list = all;
    if (topic != null) list = list.where((o) => o.topic == topic!.id).toList();
    if (chapter != null) list = list.where((o) => o.chapter == chapter!.id).toList();
    return list;
  }
}

/// आज के 50 वन-लाइनर: पहले आपके ग़लत प्रश्न, फिर कमज़ोर टॉपिक, फिर सिलेबस-अनुपात से मिक्स
/// 19 दिसं 2026 (निदेशक: "आज के 50 वन-लाइनर" खुला पर सब ख़ाली, लोडिंग चलती रही): पहले FutureBuilder सिर्फ़ `hasData`
/// देखता था — सामग्री न खुले (सीधे APK में दरोगा की फ़ाइलें नहीं थीं) तो त्रुटि पर हमेशा "लोडिंग"। अब future एक ही
/// बार बनता है (हर rebuild पर दोबारा नहीं), त्रुटि/ख़ाली पर साफ़ संदेश + "दोबारा कोशिश"/"वापस", और 20 s की सीमा।
class DailyOneLinersScreen extends StatefulWidget {
  const DailyOneLinersScreen({super.key, required this.exam});
  final String exam;

  /// इतनी देर में न खुले तो त्रुटि (सामग्री फ़ोन में है, इसलिए सामान्य हालत में पल भर लगता है)
  static const loadLimit = Duration(seconds: 20);

  @override
  State<DailyOneLinersScreen> createState() => _DailyOneLinersScreenState();
}

class _DailyOneLinersScreenState extends State<DailyOneLinersScreen> {
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    // दौर 2: वही साझा AsyncBody (कुंजियाँ पहले जैसी: ol_daily_error / _retry / _empty / _back) — future एक ही बार बनता है
    return AsyncBody<List<OneLinerItem>>(
      id: 'ol_daily',
      load: () => st.builder.dailyOneLinerList(widget.exam, st.now, st.lang),
      timeout: DailyOneLinersScreen.loadLimit,
      frame: (context, child) => Scaffold(appBar: GoldTitleBar(title: s.t('m_ol')), body: child),
      onBack: () => Navigator.maybePop(context),
      errorText: s.t('aaj_ol_fail'),
      isEmpty: (items) => items.isEmpty,
      emptyText: s.t('aaj_ol_empty'),
      emptyIcon: Icons.format_list_bulleted_rounded,
      builder: (context, items) => OneLinerPager(exam: widget.exam, title: s.t('m_ol'), items: items, daily: true, scope: '${widget.exam}|daily', stamp: dayKey(st.now)),
    );
  }
}

class OneLinerPager extends StatefulWidget {
  const OneLinerPager({super.key, required this.exam, required this.title, required this.items, this.topic, this.scope, this.stamp, this.daily = false});
  final String exam, title;
  final List<OneLinerItem> items;
  final Topic? topic;
  final bool daily;

  /// "जहाँ छोड़ा था वहीं से" का दायरा ([ReadSpots]): हर रास्ते से एक ही; null = केवल [topic] से
  final String? scope;

  /// सूची की पहचान, जहाँ सूची बदलती रहती है (आज के 50 = तारीख़, PRAHAR = ताज़ा अंक)
  final String? stamp;
  @override
  State<OneLinerPager> createState() => OneLinerPagerState();
}

class OneLinerPagerState extends State<OneLinerPager> with WidgetsBindingObserver {
  final _scroll = ScrollController();

  /// सूची इसी पंक्ति से टिकी है (offset 0 = यह पंक्ति सबसे ऊपर)। हर पंक्ति की ऊँचाई अलग है, इसलिए "वहीं से खुलना" और "नंबर पर
  /// जाएँ" पिक्सेल पर नहीं, क्रम पर: 1000वीं पंक्ति भी बिना बीच की पंक्तियाँ बनाए तुरंत खुलती है।
  int _anchor = 0;
  final _center = GlobalKey();
  final _footKey = GlobalKey();

  /// इस टॉपिक का रिकॉर्ड किया ऑडियो/वीडियो (catalog में हो तो); न हो तो कोई सुनने का बटन नहीं
  TopicMediaEntry? _media;

  /// 🎧 "ऑडियो सुनिए": पूरे सेट में कौन-सी पंक्ति ([widget.items] का index); null = शुरू नहीं
  int? _line;
  bool _playing = false;
  int _gen = 0;

  // ---------------------------------------------------------------- जहाँ छोड़ा था वहीं से (निदेशक, 27 दिसं 2026)
  /// अभी कौन-सी पंक्ति पर हैं (पढ़ते समय सूची की सबसे ऊपर दिखती पंक्ति; सुनते समय बोली जा रही)। हर बदलाव तुरंत सहेजा जाता है।
  final _cur = ValueNotifier<int>(0);
  int get currentLine => _cur.value;

  /// खुलते ही जिस पंक्ति पर लौटे, उसकी हल्की सुनहरी किनार (पहली बार ख़ुद खिसकाने तक)
  int? _back;
  bool _byHand = false;
  final _listKey = GlobalKey();

  /// अभी बनी हुई पंक्तियाँ (दिखती + थोड़ी ऊपर-नीचे)
  final Map<int, BuildContext> _rows = {};

  late final ReadSpots _spots = AppScope.read(context).spots;
  late final String? _scope = widget.scope ?? (widget.topic == null ? null : ReadSpots.topic(widget.exam, widget.topic!.id));
  static String idOf(OneLinerItem o) => o.oneLiner?.id ?? 'q:${o.question!.id}';

  /// पाठ्यक्रम की सूची (विषय / भाग / टॉपिक) है? "आज के 50" और PRAHAR में टॉपिक की क्रम-संख्या का मतलब नहीं
  bool get _syllabus => !_w.daily && _w.stamp == null && _scope != null;

  /// पन्ना बंद होने के अगले पल भी चाहिए (आख़िरी गिनती), तब `widget` नहीं रहता
  late final OneLinerPager _w = widget;

  /// पंक्ति → अपने टॉपिक और भाग में उसका क्रम, और उनकी कुल पंक्तियाँ
  late final List<({int t, int c})> _in = _count();
  final Map<String, int> _tLen = {}, _cLen = {};
  List<({int t, int c})> _count() {
    final out = <({int t, int c})>[];
    for (final o in widget.items) {
      final t = o.topic ?? '', c = o.oneLiner?.chapter ?? '';
      out.add((t: _tLen[t] ?? 0, c: _cLen[c] ?? 0));
      _tLen[t] = (_tLen[t] ?? 0) + 1;
      _cLen[c] = (_cLen[c] ?? 0) + 1;
    }
    return out;
  }

  /// खुलने की पंक्ति: सहेजी जगह; न हो तो 0.6.2 तक की गिनती से (टॉपिक में देखी पंक्तियों के बाद; विषय/भाग में पहली
  /// पंक्ति जो अभी देखी नहीं)। सब देखी हों तो शुरू से।
  int _startLine() {
    final scope = _scope;
    if (scope == null || widget.items.isEmpty) return 0;
    final at = _spots.indexIn(scope, [for (final o in widget.items) idOf(o)], stamp: widget.stamp);
    if (at != null) return at;
    if (!_syllabus) return 0;
    final p = AppScope.read(context).progress;
    for (var i = 0; i < widget.items.length; i++) {
      final t = widget.items[i].topic;
      if (t == null || _in[i].t >= p.olSeenFor(widget.exam, t)) return i;
    }
    return 0;
  }

  /// [i] पर पहुँचे → तुरंत सहेजें; विषय/भाग पढ़ते समय उस भाग और टॉपिक की अपनी जगह भी साथ आगे बढ़े (पीछे नहीं)
  void _at(int i) {
    _cur.value = i;
    _saved = i;
    _savedAt.reset();
    _save(i);
  }

  /// तेज़ खिसकाते समय हर पंक्ति पर फ़ाइल न लिखी जाए (सूची अटके नहीं): चौथाई सेकंड में एक बार, और रुकते ही
  int _saved = -1;
  final Stopwatch _savedAt = Stopwatch()..start();
  void _keep({bool now = false}) {
    if (_saved != _cur.value && (now || _savedAt.elapsedMilliseconds >= 250)) _at(_cur.value);
  }

  void _save(int i) {
    final scope = _scope;
    if (scope == null || _w.items.isEmpty) return;
    final o = _w.items[i];
    final id = idOf(o);
    final out = {scope: (id: id, i: i, n: _w.items.length)};
    if (_syllabus) {
      void child(String? key, int at, int n) {
        if (key == null || key == scope) return;
        final was = _spots.read(key)?.i ?? -1;
        if (at > was) out[key] = (id: id, i: at, n: n);
      }

      final t = o.topic, c = o.oneLiner?.chapter;
      if (_w.topic == null && t != null) {
        // पुराने संस्करण में इससे आगे तक देख चुके हों (जगह सहेजी नहीं थी) तो वह पीछे न जाए
        final seen = _st.progress.olSeenFor(_w.exam, t);
        if (_spots.read(ReadSpots.topic(_w.exam, t)) != null || _in[i].t >= seen) {
          child(ReadSpots.topic(_w.exam, t), _in[i].t, _tLen[t]!);
        }
      }
      if (_w.topic == null && c != null && scope == ReadSpots.subject(_w.exam, o.subject)) {
        child(ReadSpots.chapter(_w.exam, c), _in[i].c, _cLen[c]!);
      }
    }
    _spots.putAll(out, stamp: _w.stamp);
  }

  /// [from]–[to) पंक्तियाँ देखीं → हर टॉपिक की "देखे" गिनती (बिना सिक्के; सिक्के/आज की गिनती [_flush] से)
  void _saw(int from, int to) {
    if (!_syllabus || to <= from) return;
    final m = _st.repo.manifestIfLoaded(_w.exam);
    var i = from;
    while (i < to) {
      final t = _w.items[i].topic;
      var j = i + 1;
      while (j < to && _w.items[j].topic == t) {
        j++;
      }
      final topic = _w.topic ?? (t == null ? null : m?.topicById[t]);
      if (t != null && topic != null) {
        final n = _spots.markSeen(ReadSpots.topic(_w.exam, t), _in[i].t, _in[j - 1].t + 1, before: _st.progress.olSeenFor(_w.exam, t));
        if (n > _st.progress.olSeenFor(_w.exam, t)) _st.progress.markOneLiners(0, exam: _w.exam, topic: topic, highWater: n);
      }
      i = j;
    }
  }

  /// हाथ से खिसकाना: सबसे ऊपर दिखती पंक्ति ही "अभी की पंक्ति"
  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification) _byHand = n.dragDetails != null;
    if (!_byHand) return false;
    if (n is ScrollUpdateNotification) _syncTop();
    // रुकने पर पंक्तियाँ अपनी आख़िरी जगह ले लें, तब एक बार और
    if (n is ScrollEndNotification) WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncTop();
        if (mounted) _keep(now: true);
      });
    return false;
  }

  void _syncTop() {
    if (!mounted || _playing) return;
    _beat();
    final i = _topRow();
    if (i == null) return;
    if (i != _cur.value) {
      for (var k = _cur.value; k <= i; k++) {
        _met.add(k);
      }
      _cur.value = i;
      if (_line != null || _back != null) {
        setState(() {
          _line = null;
          _back = null;
        });
      }
    }
    _keep();
  }

  RenderBox? get _view {
    final b = _listKey.currentContext?.findRenderObject() as RenderBox?;
    return b == null || !b.hasSize ? null : b;
  }

  /// [i] का डिब्बा सूची के भीतर कहाँ है (ऊपर, नीचे)
  (double, double)? _span(int i, RenderBox view) {
    final c = _rows[i];
    final b = c == null || !c.mounted ? null : c.findRenderObject() as RenderBox?;
    if (b == null || !b.attached || !b.hasSize) return null;
    final y = b.localToGlobal(Offset.zero, ancestor: view).dy;
    return (y, y + b.size.height);
  }

  /// पहली पंक्ति जो [y] से नीचे तक जाती है
  int? _rowAt(double y) {
    final view = _view;
    if (view == null) return null;
    int? best;
    for (final i in _rows.keys) {
      if (best != null && i > best) continue;
      final s = _span(i, view);
      if (s != null && s.$2 > y) best = i;
    }
    return best;
  }

  /// "अभी की पंक्ति" = सबसे ऊपर दिखती। सूची के अंत में आख़िरी पंक्तियाँ ऊपर तक आ ही नहीं सकतीं, इसलिए आख़िरी पर्दे भर में नज़र
  /// धीरे-धीरे ऊपर से नीचे सरकती है: अंत पर पहुँचते ही गिनती और पट्टी पूरी।
  int? _topRow() {
    final view = _view;
    if (view == null || !_scroll.hasClients) return null;
    final p = _scroll.position, h = view.size.height;
    final all = p.maxScrollExtent - p.minScrollExtent;
    if (all <= 1) return null; // पूरी सूची एक पर्दे में: गिनती पढ़ने के समय से ([_beat])
    if (p.extentAfter <= 1) return widget.items.length - 1;
    final t = (1 - p.extentAfter / (all < h ? all : h)).clamp(0.0, 1.0);
    return _rowAt(28 + t * (h - 28));
  }

  /// पंक्ति [i] पर जाएँ (वह पंक्ति सबसे ऊपर आए)। गिनती नहीं बदलती।
  void goToLine(int i) {
    final to = i.clamp(0, widget.items.length - 1);
    _beat();
    if (to == 0) _got.clear(); // "शुरू से" = दोबारा पढ़ना: फिर से गिने (समय का नियम वही)
    setState(() {
      _line = null;
      _back = to == 0 ? null : to;
    });
    _byHand = false;
    _pin(to);
    _at(to);
    if (_playing) _relisten(to);
  }

  /// सूची को [i] पर टिकाएँ
  void _pin(int i) {
    setState(() => _anchor = i);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _fillEnd();
  }

  /// आख़िरी पंक्तियों पर उतरे तो नीचे ख़ाली जगह न रहे: सूची नीचे तक भरी दिखे
  void _fillEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final view = _view, foot = _footKey.currentContext?.findRenderObject() as RenderBox?;
        if (!mounted || view == null || foot == null || !foot.attached || !foot.hasSize || !_scroll.hasClients) return;
        final gap = view.size.height - foot.localToGlobal(Offset(0, foot.size.height), ancestor: view).dy;
        final p = _scroll.position;
        if (gap > 1 && p.pixels > p.minScrollExtent) p.jumpTo((p.pixels - gap).clamp(p.minScrollExtent, p.maxScrollExtent));
      });

  Future<void> askLine() async {
    final was = _playing;
    pauseListen();
    final n = await showLineJump(context, total: widget.items.length, now: _cur.value + 1);
    if (!mounted) return;
    if (n != null) goToLine(n - 1);
    if (was) resumeListen();
  }

  bool get listening => _playing;

  /// पूरी स्क्रीन (निदेशक, 25 दिसं 2026: नोट्स जैसी): ऊपर एक पतली पंक्ति (बाहर · गिनती · ऑडियो · भाषा · अक्षर),
  /// नीचे केवल सूची। फ़ोन का बैक पहले पूरी स्क्रीन बंद करता है।
  bool fullscreen = false;
  void setFullscreen(bool v) {
    if (v == fullscreen || !mounted) return;
    setState(() => fullscreen = v);
    applyReaderSystemUi(v);
  }

  int? get listenLine => _line;

  Future<void> toggleListen() async {
    if (_playing) return pauseListen();
    await _listenFrom(_resumeAt);
  }

  /// सुनना कहाँ से: रुकी हुई पंक्ति, नहीं तो अभी की पंक्ति
  int get _resumeAt => _line ?? _cur.value;

  /// ऐप सामने है? (पीछे/स्क्रीन बंद हो तो रुकने पर भी सूचना बनी रहे, ताकि वहीं से फिर चला सकें)
  bool _front = true;

  /// [keep]: सूचना के बटन से रुका → सूचना बनी रहे (वहीं से फिर "चलाएँ")
  void pauseListen({bool keep = false}) {
    if (_front && !keep) ListenBridge.stop();
    if (!_playing) return;
    _gen++;
    KeepAwake.set(false);
    ListenBridge.paused();
    unawaited(Speaker.instance.stop());
    if (mounted) setState(() => _playing = false);
  }

  void resumeListen() {
    if (!_playing) unawaited(_listenFrom(_resumeAt));
  }

  /// सूचना / ब्लूटूथ / फ़ोन-कॉल का आदेश
  void onListenCmd(String cmd) {
    if (!mounted) return;
    switch (cmd) {
      case 'play':
        resumeListen();
      case 'pause':
        pauseListen(keep: true);
      case 'next':
        final n = _resumeAt + 1;
        if (n < widget.items.length) unawaited(_listenFrom(n));
      case 'stop':
        pauseListen();
        ListenBridge.stop();
    }
  }

  Future<void> _listenFrom(int from) async {
    final gen = ++_gen;
    bool live() => mounted && gen == _gen;
    KeepAwake.set(true);
    _beat();
    setState(() => _playing = true);
    var i = from;
    while (i < widget.items.length) {
      setState(() {
        _line = i;
        _back = null;
      });
      _at(i); // हर पंक्ति पर तुरंत: कॉल आए, ऐप या फ़ोन बंद हो, जगह नहीं जाती
      _showLine();
      if (!mounted) return;
      final st = AppScope.read(context);
      final text = widget.items[i].text(st.lang);
      final s = st.s;
      ListenBridge.start(
        title: widget.topic?.name(st.lang) ?? widget.title,
        text: '${s.t('ola_listen')} · ${i + 1}/${widget.items.length}',
        labels: {'play': s.t('ola_n_play'), 'pause': s.t('ola_n_pause'), 'next': s.t('ola_n_next'), 'stop': s.t('ola_n_stop')},
        onCmd: onListenCmd,
      );
      final lang = st.lang == 'en' && !RegExp('[\u0900-\u097F]').hasMatch(text.split('★').first) ? 'en' : 'hi';
      final cut = Speaker.hushes;
      final spoke = Stopwatch()..start();
      final r = await Speaker.instance.speak(text, lang);
      if (!live() || !mounted) return;
      if (r != SpeakResult.ok) {
        _gen++;
        KeepAwake.set(false);
        ListenBridge.stop();
        setState(() => _playing = false);
        if (r == SpeakResult.noVoice) {
          unawaited(infoSheet(context, st.s.t('ola_no_voice_t'), st.s.t('ola_no_voice')));
        } else {
          toast(context, st.s.t('tts_fail'));
        }
        return;
      }
      // ऊपर दूसरा पन्ना/शीट खुला → रुकें (पीछे-पीछे न बोले); पॉपअप बंद होने से पंक्ति बीच में कटी → वही पंक्ति फिर
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return pauseListen();
      if (Speaker.hushes == cut) {
        _saw(i, i + 1); // पूरी सुनी
        _credit(i, spoke.elapsedMilliseconds / 1000);
        if (_newSeen.length >= 5) _flush();
        i++;
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!live()) return;
    }
    KeepAwake.set(false);
    ListenBridge.stop();
    _flush();
    setState(() {
      _playing = false;
      _line = null;
    });
    _at(0); // आख़िर तक सुन लिया: अगली बार शुरू से
    _pin(0);
  }

  /// पन्ना/आकार/भाषा बदली और सुनना चालू है → नई जगह से
  void _relisten(int from) {
    if (_playing) unawaited(_listenFrom(from));
  }

  /// बोली जा रही पंक्ति दिखती रहे (छात्र हाथ से दूर चला गया हो तो सूची वहीं टिके)
  void _showLine() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final l = _line;
        if (!mounted || l == null) return;
        final c = _rows[l];
        if (c == null || !c.mounted) return _pin(l);
        Scrollable.ensureVisible(c, alignment: .25, duration: GfxScope.calm(c) ? Duration.zero : const Duration(milliseconds: 250));
      });

  String? _lang;
  double? _scale;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = AppScope.of(context), l = st.lang;
    // भाषा या अक्षर का नाप बदला = हर डिब्बे की ऊँचाई बदली: जो पंक्ति ऊपर थी वही ऊपर रहे
    if (_lang != null && (l != _lang || st.oneLinerScale != _scale)) {
      final top = _rowAt(1);
      if (top != null && _scroll.hasClients) {
        _anchor = top;
        _scroll.position.correctPixels(0);
        _fillEnd();
      }
    }
    if (_lang != null && l != _lang && _playing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _relisten(_resumeAt);
      });
    }
    _lang = l;
    _scale = st.oneLinerScale;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 25 दिसं (निदेशक): स्क्रीन बंद/ऐप पीछे होने पर भी आवाज़ चलती रहे — कान में ब्लूटूथ लगाकर पढ़ाई
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_front) {
        _beat();
        _keep(now: true);
        _flush();
      }
      _front = false;
    }
    if (state == AppLifecycleState.resumed) {
      _front = true;
      _since.reset(); // पीछे रहने का समय पढ़ाई नहीं
      if (!_playing) ListenBridge.stop();
    }
  }

  late final AppState _st; // पन्ना बंद होने के बाद भी चाहिए (बची गिनती लिखने को)
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _st = AppScope.read(context);
    WidgetsBinding.instance.addObserver(this);
    final at = _w.items.isEmpty ? 0 : _startLine();
    _anchor = at;
    _cur.value = at;
    _saved = at;
    if (at > 0) {
      _back = at;
      _fillEnd();
    }
    _since.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _beat());
    final t = widget.topic;
    if (t != null) {
      TopicMedia.instance.entry(widget.exam, t.id).then((e) {
        if (mounted && e != null) setState(() => _media = e);
      });
    }
  }

  // ---------------------------------------------------------------- कितना सच में पढ़ा
  /// पंक्ति → उस पर बीते सेकंड (इस बार)
  final Map<int, double> _got = {};

  /// जिन पंक्तियों से होकर गुज़रे (अंत में "इतने बहुत जल्दी पलटे" बताने को)
  final Set<int> _met = {};
  final List<int> _newSeen = [];
  int _newPaid = 0, _paid = 0;
  final Stopwatch _since = Stopwatch();

  /// इस बार आज के मिशन में गिनी पंक्तियाँ
  int counted = 0;

  /// इस बार गुज़रीं पर बहुत जल्दी पलटीं
  int get uncounted => _met.where((i) => (_got[i] ?? 0) < CoinRules.olCountSecPerLine).length;

  /// पिछली बार से अब तक का समय दिखती पंक्तियों में बाँटें
  void _beat() {
    final dt = _since.elapsed;
    _since.reset();
    if (!mounted || !_front || _playing || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    tick(dt);
  }

  /// [dt] तक यही पंक्तियाँ सामने रहीं: समय ऊपर से नीचे एक-एक पंक्ति को — पहले सबको "गिना गया" जितना
  /// ([CoinRules.olCountSecPerLine]), फिर बचा समय सिक्के जितना ([CoinRules.olReadSecPerLine])। दर पुराने पन्ने वाली ही है।
  @visibleForTesting
  void tick(Duration dt) {
    final view = _view;
    if (view == null || dt <= Duration.zero) return;
    final h = view.size.height;
    final see = [
      for (final i in _rows.keys)
        if (_span(i, view) case (final a, final b) when a + b > 0 && a + b < 2 * h) i,
    ]..sort();
    var left = dt.inMicroseconds / 1e6;
    for (final need in const [CoinRules.olCountSecPerLine, CoinRules.olReadSecPerLine]) {
      for (final i in see) {
        if (left <= 0) break;
        final give = (need - (_got[i] ?? 0)).clamp(0.0, left);
        if (give <= 0) continue;
        left -= give;
        _credit(i, give);
      }
    }
    // पूरी सूची एक ही पर्दे में आ जाए (खिसकाने को कुछ नहीं): गिनती पढ़ने के साथ बढ़े
    if (_scroll.hasClients && _scroll.position.maxScrollExtent - _scroll.position.minScrollExtent <= 1) {
      var at = _cur.value;
      while (at + 1 < widget.items.length && (_got[at] ?? 0) >= CoinRules.olCountSecPerLine) {
        at++;
      }
      if (at != _cur.value) _at(at);
    }
    if (_newSeen.length >= 5) _flush();
  }

  void _credit(int i, double sec) {
    const e = 1e-6;
    final was = _got[i] ?? 0, now = was + sec;
    _got[i] = now;
    if (was < CoinRules.olCountSecPerLine - e && now >= CoinRules.olCountSecPerLine - e) _newSeen.add(i);
    if (was < CoinRules.olReadSecPerLine - e && now >= CoinRules.olReadSecPerLine - e) _newPaid++;
  }

  /// गिनी पंक्तियाँ प्रगति में लिखें (आज का मिशन, सिक्के, टॉपिक की "देखे" गिनती)
  void _flush({bool quiet = false}) {
    if (_newSeen.isEmpty && _newPaid == 0) return;
    final seen = _newSeen.toList()..sort();
    _newSeen.clear();
    counted += seen.length;
    // सिक्का उसी पंक्ति का जो गिनी जा चुकी; गिनती पहले हो चुकी हो और पढ़ने का समय अब पूरा हुआ हो तो केवल सिक्का
    _st.progress.markOneLiners(seen.length, paidLines: _newPaid);
    final before = _paid;
    _paid += _newPaid;
    _newPaid = 0;
    for (var a = 0; a < seen.length;) {
      var b = a + 1;
      while (b < seen.length && seen[b] == seen[b - 1] + 1) {
        b++;
      }
      _saw(seen[a], seen[b - 1] + 1);
      a = b;
    }
    _st.settle();
    if (!quiet && mounted && !_playing && _paid ~/ 25 > before ~/ 25) {
      _st.fb.coin();
      showMilestone(context, _st.s.f('ol_milestone', {'n': _paid ~/ 25 * 25}));
    }
  }

  /// अंत का "पूरा किया": शाबाशी, आज की गिनती और अगला क़दम।
  /// 20 दिसं 2026 (निदेशक: "50 वन-लाइनर दोहराए, पुष्टि आई, पर आज पर ✔ नहीं"): पुष्टि में हमेशा सच्ची गिनती।
  Future<void> finish() async {
    pauseListen();
    _beat();
    _flush(quiet: true);
    _at(0); // पूरा हुआ: अगली बार शुरू से (देखी हुई की गिनती वैसी ही रहती है)
    _st.fb.complete();
    await showSetComplete(context, exam: widget.exam, topic: widget.topic, count: counted, uncounted: uncounted);
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _gen++;
    _timer?.cancel();
    // पन्ना हटते समय (पेड़ बंद) किसी को सूचना नहीं जा सकती: जगह और बची गिनती अगले पल लिखें
    final at = _cur.value, late = _saved != at;
    scheduleMicrotask(() {
      if (late) _save(at);
      _flush(quiet: true);
    });
    ListenBridge.stop();
    WidgetsBinding.instance.removeObserver(this);
    if (_playing) {
      KeepAwake.set(false);
      unawaited(Speaker.instance.stop());
    }
    if (fullscreen) applyReaderSystemUi(false);
    _scroll.dispose();
    _cur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (widget.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(widget.title)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyState(illo: 'empty', text: s.t('ol_not_yet')),
        ),
      );
    }
    final items = widget.items;
    // समीक्षा 10 (#1): English में जिन वन-लाइनर का अनुवाद नहीं, वे हिंदी में दिखते हैं — यह साफ़ बताना (नोट्स के टैग जैसा)।
    // सब हिंदी → "Hindi only"; कुछ ही → "Partly in Hindi"। हिंदी में कुछ नहीं दिखता।
    // फ़ोन-जाँच 20 दिसं (D2, निदेशक: "English चुनने पर भी हिंदी"): जड़-कारण डेटा — सिपाही/दरोगा के pack में किसी भी
    // वन-लाइनर का English पाठ (`xe`) नहीं है (स्रोत oneliners.jsonl का text_en ख़ाली)। छोटा "Hindi only" टैग नज़र से छूट
    // जाता था, इसलिए अब सूची के ऊपर साफ़ पट्टी "English जल्द — अभी हिंदी में" (OlEnglishSoon); हिंदी चुपचाप नहीं।
    final noEn = st.lang != 'en' ? 0 : items.where((it) => it.oneLiner != null && it.oneLiner!.en == null).length;
    final Widget? langTag = noEn == 0
        ? null
        : noEn == items.length
            ? const OlEnglishSoon()
            : Align(
                alignment: Alignment.centerLeft,
                child: Tag(s.t('ol_part_hindi'), key: const ValueKey('ol_part_hindi'), color: C.notes, bg: C.tint(C.notes, .16), icon: Icons.translate_rounded),
              );
    final tagTop = langTag != null && _anchor == 0;
    // पूरे सेट में एक भी English नहीं → EN बटन धुंधला ("English उपलब्ध नहीं")
    final enMissing = widget.items.every((it) => it.oneLiner != null && it.oneLiner!.en == null);
    final hasRecorded = _media?.audio != null;
    final full = fullscreen;
    return EnMissing(
      missing: enMissing,
      child: PopScope(
      canPop: !full,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && fullscreen) setFullscreen(false);
      },
      child: DiaryEdge(
      target: widget.topic != null
          ? DiaryTarget.topic(widget.exam, widget.topic!, st.lang)
          : DiaryTarget('s:${widget.exam}|${widget.title}', {'kind': 'ol', 'exam': widget.exam, 'topicName': widget.title}),
      child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: full ? null : AppBar(
        toolbarHeight: 44,
        titleSpacing: 4,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(widget.topic == null ? widget.title : s.t('tab_study'), maxLines: 1),
        ),
        actions: [const OlLangChip(), const ReadSizeButtons(compact: true), const SizedBox(width: 6)],
      ),
      body: StudyZone(
        kind: 'oneliners',
        topic: widget.topic == null ? null : '${widget.exam}|${widget.topic!.id}',
        child: Column(
          children: [
            if (full) _fullBar(s, listen: !hasRecorded),
            if (!full && widget.topic != null) TopicReaderHeader(exam: widget.exam, topic: widget.topic!, tab: 1),
            if (_media != null && (!full || hasRecorded)) TopicMediaBar(entry: _media!, topicRef: widget.topic == null ? null : '${widget.exam}|${widget.topic!.id}'),
            // एक ही सुनने का बटन: रिकॉर्ड ऑडियो हो तो वह (ऊपर), नहीं तो फ़ोन की आवाज़
            if (!full)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
                child: _spotStrip(s, listen: !hasRecorded),
              ),
            Expanded(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.oneLinerScale)),
                child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  key: _listKey,
                  controller: _scroll,
                  center: _center,
                  slivers: [
                    SliverPadding(
                      padding: _side,
                      sliver: SliverList.builder(
                        itemCount: _anchor == 0 ? 0 : _anchor + (langTag == null ? 0 : 1),
                        itemBuilder: (_, j) => j == _anchor ? _tagRow(langTag!) : _row(_anchor - 1 - j),
                      ),
                    ),
                    SliverPadding(
                      key: _center,
                      padding: _side + EdgeInsets.only(top: _anchor == 0 ? 5 : 0, bottom: 14 + MediaQuery.paddingOf(context).bottom),
                      sliver: SliverList.builder(
                        itemCount: items.length - _anchor + 1 + (tagTop ? 1 : 0),
                        itemBuilder: (_, j) {
                          if (tagTop && j == 0) return _tagRow(langTag);
                          final i = _anchor + j - (tagTop ? 1 : 0);
                          return i == items.length ? _endRow(s) : _row(i);
                        },
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
      ),
      ),
    );
  }

  /// डिब्बे दाएँ इतने भीतर रहें कि "रफ़ / नोट्स" का हत्था किसी डिब्बे या ⭐ को न ढके
  static const _side = EdgeInsets.fromLTRB(6, 0, 19, 0);
  static const _gap = EdgeInsets.only(bottom: 7);

  Widget _tagRow(Widget tag) => Padding(padding: _gap, child: tag);

  Widget _row(int i) => _Row(
        key: ValueKey('row_$i'),
        at: i,
        rows: _rows,
        child: Padding(
          padding: _gap,
          child: OneLinerCard(
            key: ValueKey('ol_$i'),
            item: widget.items[i],
            exam: widget.exam,
            active: _playing && _line == i,
            back: _back == i,
            onOpen: () => _openFacts(widget.items[i]),
          ),
        ),
      );

  /// सूची का अंत: "पूरा किया" और (हो तो) इसी भाग का अगला टॉपिक
  Widget _endRow(S s) {
    final t = widget.topic, next = t == null ? null : nextTopicInChapter(t);
    return Padding(
      key: _footKey,
      padding: const EdgeInsets.only(top: 3),
      child: MediaQuery.withNoTextScaling(
        child: Row(children: [
          Expanded(child: SlimBtn(s.t('ol_finish'), key: const ValueKey('ol_finish'), icon: Icons.check_rounded, gold: true, bar: true, onTap: finish)),
          if (next != null && next.ol > 0) ...[
            const SizedBox(width: 8),
            Expanded(child: SlimBtn(s.t('rw_next_topic'), key: const ValueKey('ol_next_topic'), icon: Icons.arrow_forward_rounded, bar: true, onTap: () => _nextTopic(next))),
          ],
        ]),
      ),
    );
  }

  void _nextTopic(Topic next) {
    pauseListen();
    _beat();
    _flush(quiet: true);
    _at(0);
    openPick(context, widget.exam, StudyPick(subject: next.chapter.subject, chapter: next.chapter, topic: next, scope: PickScope.topic, tab: 1), 1, replace: true);
  }

  /// "7 / कुल 26 · शुरू से · नंबर पर जाएँ · सुनिए · पूरी स्क्रीन" एक ही पंक्ति में (बहुत छोटे फ़ोन पर दो); नीचे पतली प्रगति-रेखा
  Widget _spotStrip(S s, {required bool listen}) => LayoutBuilder(builder: (context, box) {
        const gap = SizedBox(width: 5);
        final two = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 320;
        final count = ValueListenableBuilder<int>(
          valueListenable: _cur,
          builder: (_, i, _) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${i + 1}', style: numStyle(16, color: C.ol).pg),
                TextSpan(text: ' / ${s.f('ol_total', {'n': widget.items.length})}', style: ts(13, w: FontWeight.w800, c: C.hi).pg),
              ]),
              key: const ValueKey('ol_spot'),
              maxLines: 1,
            ),
          ),
        );
        final move = [
          Expanded(flex: 11, child: SlimBtn(s.t('ol_from_start'), key: const ValueKey('ol_restart'), bar: true, onTap: () => goToLine(0))),
          gap,
          Expanded(flex: 18, child: SlimBtn(s.t('ol_goto'), key: const ValueKey('ol_goto'), bar: true, onTap: askLine)),
        ];
        final hear = Expanded(
          flex: 15,
          child: SlimBtn(s.t(_playing ? 'ola_n_pause' : 'ol_hear'),
              key: const ValueKey('ol_listen'), bar: true, icon: _playing ? Icons.pause_rounded : Icons.headphones_rounded, fill: const Duo(0xFF17A9C9, 0xFF0E86B4, 0xFF1457B8), onTap: toggleListen),
        );
        Widget whole(bool label) => ReaderFullBtn(key: const ValueKey('ol_full'), label: label, onTap: () => setFullscreen(true));
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(flex: 19, child: count),
            gap,
            ...move,
            if (!two) ...[
              if (listen) ...[gap, hear],
              gap,
              SizedBox(width: 38, child: whole(false)),
            ],
          ]),
          if (two) ...[
            const SizedBox(height: 4),
            Row(children: [if (listen) ...[hear, gap], Expanded(flex: 15, child: whole(true))]),
          ],
          const SizedBox(height: 4),
          ValueListenableBuilder<int>(
            valueListenable: _cur,
            builder: (_, i, _) => HudBar(key: const ValueKey('ol_bar'), value: (i + 1) / widget.items.length, color: C.ol, segments: 20, height: 4),
          ),
        ]);
      });

  /// पूरी स्क्रीन की पंक्ति का चौड़ा बटन (गिनती साथ में)
  Widget _listenBtn(S s, {double height = 40}) => ValueListenableBuilder<int>(
      valueListenable: _cur,
      builder: (context, _, _) => GameBtn(
        key: const ValueKey('ol_listen'),
        label: _playing || _line != null || _resumeAt != 0
            ? s.f(_playing ? 'ola_playing' : 'ola_resume', {'i': _resumeAt + 1, 'n': widget.items.length})
            : s.t('ola_listen'),
        icon: _playing ? Icons.pause_rounded : Icons.headphones_rounded,
        kind: GameBtnKind.accent,
        color: G.cyan,
        height: height,
        onTap: toggleListen,
      ));

  /// पूरी स्क्रीन की ऊपर वाली पतली पंक्ति
  Widget _fullBar(S s, {required bool listen}) => Container(
        key: const ValueKey('ol_full_bar'),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: const Duo(0xF0101524, 0xF0FFFDF6, 0xF0FFFFFF),
          border: Border(bottom: BorderSide(color: G.gold2.withValues(alpha: .6), width: 1.2)),
        ),
        child: SafeArea(
          bottom: false,
          child: Row(children: [
            Semantics(
              button: true,
              label: s.t('ns2_full_exit'),
              excludeSemantics: true,
              child: OpGesture(
                key: const ValueKey('ol_full_exit'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setFullscreen(false),
                child: const SizedBox(width: 48, height: 48, child: Icon(Icons.fullscreen_exit_rounded, size: 26, color: C.hi)),
              ),
            ),
            if (MediaQuery.sizeOf(context).width >= 350) ...[
              // गिनती छूने पर वही "नंबर पर जाएँ"
              OpGesture(
                key: const ValueKey('ol_full_goto'),
                behavior: HitTestBehavior.opaque,
                onTap: askLine,
                child: SizedBox(
                  height: Plain.h(48),
                  child: Center(
                    child: ValueListenableBuilder<int>(
                      valueListenable: _cur,
                      builder: (_, i, _) => Text('${i + 1}/${widget.items.length}', style: numStyle(13, color: C.ol)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (listen) Expanded(child: _listenBtn(s, height: Plain.h(36))) else const Spacer(),
            const OlLangChip(),
            const ReadSizeButtons(compact: true),
          ]),
        ),
      );

  /// छूने पर: जुड़े तथ्य + "नोट्स में पढ़ें"। न तथ्य हों न नोट्स — तो कुछ नहीं।
  void _openFacts(OneLinerItem item) {
    final st = AppScope.read(context);
    final m = st.repo.manifestIfLoaded(widget.exam);
    final t = item.topic == null ? null : m?.topicById[item.topic];
    final facts = item.oneLiner?.factsIn(st.lang) ?? item.question?.factsIn(st.lang) ?? const [];
    final notes = t != null && t.hasNotes;
    if (facts.isEmpty && !notes) return;
    pauseListen();
    showFactsSheet(
      context,
      text: item.text(st.lang),
      facts: facts,
      onNotes: notes ? () => Navigator.push(context, page(NotesScreen(exam: widget.exam, topic: t))) : null,
    );
  }
}

/// "नंबर पर जाएँ": छोटा डिब्बा, हद से बाहर हो तो वहीं साफ़ बात। null = रद्द
Future<int?> showLineJump(BuildContext context, {required int total, required int now}) =>
    showDialog<int>(context: context, builder: (_) => _LineJump(total: total, now: now));

class _LineJump extends StatefulWidget {
  const _LineJump({required this.total, required this.now});
  final int total, now;
  @override
  State<_LineJump> createState() => _LineJumpState();
}

class _LineJumpState extends State<_LineJump> {
  final _c = TextEditingController();
  bool _bad = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go() {
    // देवनागरी अंक (कुछ कीबोर्ड) भी
    final t = _c.text.trim().split('').map((x) {
      final d = x.codeUnitAt(0) - 0x966;
      return d >= 0 && d < 10 ? '$d' : x;
    }).join();
    final n = int.tryParse(t);
    if (n == null || n < 1 || n > widget.total) return setState(() => _bad = true);
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final range = s.f('ol_goto_range', {'n': widget.total});
    return AlertDialog(
      key: const ValueKey('ol_goto_box'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      titlePadding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
      contentPadding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
      actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      title: Text(s.t('ol_goto'), style: h2),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.f('ol_goto_now', {'i': widget.now, 'n': widget.total}), style: const TextStyle(fontSize: 14.5, color: C.muted, height: 1.35)),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('ol_goto_field'),
            controller: _c,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.go,
            maxLength: 6,
            style: numStyle(22, color: C.text),
            textAlign: TextAlign.center,
            decoration: InputDecoration(hintText: '1 – ${widget.total}', counterText: '', isDense: true),
            onChanged: (_) => _bad ? setState(() => _bad = false) : null,
            onSubmitted: (_) => _go(),
          ),
          if (_bad)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(range, key: const ValueKey('ol_goto_bad'), style: const TextStyle(fontSize: 14, color: C.redText, fontWeight: FontWeight.w800, height: 1.3)),
            ),
        ]),
      ),
      actions: [
        Row(children: [
          Expanded(child: SlimBtn(s.t('cancel'), key: const ValueKey('ol_goto_no'), onTap: () => Navigator.pop(context))),
          const SizedBox(width: 10),
          Expanded(child: SlimBtn(s.t('ol_goto_ok'), key: const ValueKey('ol_goto_ok'), gold: true, onTap: _go)),
        ]),
      ],
    );
  }
}

/// सूची की एक पंक्ति: बनते ही [rows] में अपना पता लिखती है, हटते ही मिटाती है (किस पंक्ति पर नज़र है, यह इन्हीं से)
class _Row extends StatefulWidget {
  const _Row({super.key, required this.at, required this.rows, required this.child});
  final int at;
  final Map<int, BuildContext> rows;
  final Widget child;
  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  @override
  void initState() {
    super.initState();
    widget.rows[widget.at] = context;
  }

  @override
  void dispose() {
    if (identical(widget.rows[widget.at], context)) widget.rows.remove(widget.at);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// फ़ोन-जाँच 20 दिसं (D2): English चुनी है पर वन-लाइनर/तथ्य का English पाठ अभी बना ही नहीं — यह साफ़ बताने वाली पट्टी
/// (नीली = जानकारी, तिरछे कोने)। हिंदी UI में कुछ नहीं दिखता। मास्टर बैंक के तथ्यों पर भी यही।
class OlEnglishSoon extends StatelessWidget {
  const OlEnglishSoon({super.key, this.textKey = 'olE_en_soon'});

  /// किस बात की पट्टी: 'olE_en_soon' (वन-लाइनर) या 'mbE_facts_en_soon' (मास्टर बैंक के तथ्य)
  final String textKey;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (st.lang != 'en') return const SizedBox.shrink();
    return Container(
      key: const ValueKey('ol_en_soon'),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: ShapeDecoration(
        color: C.tint(C.notes, .16),
        shape: SlantBorder(slant: 8, side: BorderSide(color: C.notes.withValues(alpha: .75), width: 1.2)),
      ),
      child: Row(children: [
        const Icon(Icons.translate_rounded, color: C.notes, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(st.s.t(textKey), style: ts(13.5, w: FontWeight.w800, c: C.text, h: 1.3))),
      ]),
    );
  }
}

/// v0.3.9 (निदेशक): पढ़ते-पढ़ते हिंदी ⇄ English — ऐप की भाषा बदलती है, पन्ना/जगह वही रहती है
class OlLangChip extends StatelessWidget {
  const OlLangChip({super.key});
  @override
  Widget build(BuildContext context) => LangDropChip(
        key: const ValueKey('ol_lang'),
        enMissing: EnMissing.of(context),
        // बदलते समय बोलना रुकता है, फिर वहीं से नई भाषा में चले
        around: (change) async {
          final p = context.findAncestorStateOfType<OneLinerPagerState>();
          final was = p != null && p.listening;
          await change();
          if (was && p.mounted && !p.listening) p.resumeListen();
        },
      );
}

/// एक वन-लाइनर: पाठ (प्रश्न ऊपर, उत्तर अपनी पंक्ति में) · "पेपर में आया" (★ वर्ष)। छूने पर जुड़े तथ्य।
/// दौर 2 (निदेशक): क्रम-संख्या और 🔊 नहीं (बाएँ-दाएँ का हाशिया ख़त्म, पाठ पूरी चौड़ाई में); प्रश्न और उत्तर का फ़ॉन्ट-आकार,
/// प्रकार और मोटाई एक ही — केवल रंग अलग (उत्तर वन-लाइनर के फ़िरोज़ी रंग में)।
class OneLinerCard extends StatelessWidget {
  const OneLinerCard({super.key, required this.item, this.exam, this.onOpen, this.active = false, this.back = false});

  /// ⭐ के लिए; null = ⭐ नहीं
  final String? exam;

  /// "यहीं छोड़ा था": खुलते ही जिस पंक्ति पर लौटे (हल्की सुनहरी किनार)
  final bool back;

  /// 🎧 अभी यही पंक्ति बोली जा रही है (फ़िरोज़ी किनार)
  final bool active;
  final OneLinerItem item;
  final VoidCallback? onOpen;

  /// प्रश्न और उत्तर दोनों का एक ही अक्षर-रूप
  static const textStyle = TextStyle(fontSize: 16, height: 1.45, fontWeight: FontWeight.w600, color: C.text);

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final full = item.text(st.lang);
    // "★ 2025" = किस वर्ष पेपर में आया — फ़ॉन्ट में ★ नहीं, इसलिए आइकन-टैग
    final star = full.indexOf('★');
    final text = star >= 0 ? full.substring(0, star).trimRight() : full;
    final pyqYears = star >= 0 ? full.substring(star + 1).trim() : null;
    final arrow = text.indexOf('→');
    final hasFacts = (item.oneLiner?.facts.isNotEmpty ?? false) || (item.question?.facts.isNotEmpty ?? false);
    const base = textStyle;
    final e = exam, o = item.oneLiner, q = item.question;
    final fav = e == null ? null : (o != null ? favOfOneLiner(o, e, st.lang) : (q != null ? favOfQuestion(q, exam: e, lang: st.lang) : null));
    final edge = active ? G.cyan : back ? G.gold2 : item.isMistake ? C.medium : C.line;
    return Material(
      color: item.isMistake ? C.tint(C.medium, .10) : const Duo(0xD9151A23, 0xFFFFFDF6, 0xD9FFFFFF),
      borderRadius: opRadius(14),
      child: InkWell(
        borderRadius: opRadius(14),
        onTap: onOpen,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: opRadius(14),
            border: Border.all(color: edge, width: active || back ? 2 : 1),
          ),
          // ⭐ डिब्बे की ऊँचाई नहीं बढ़ाता (निदेशक, 28 दिसं: "जितना टेक्स्ट, उतना ही ऊँचा डिब्बा")
          child: Stack(children: [Padding(padding: EdgeInsets.fromLTRB(10, 6, fav == null ? 10 : 31, 6), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.isMistake) ...[
                Tag(s.t('not_done_before'), color: C.medium, bg: C.tint(C.medium, .18), icon: Icons.history_rounded),
                const SizedBox(height: 4),
              ],
              // v0.3.8 (निदेशक): प्रश्न ऊपर, उत्तर अपनी अलग पंक्ति में — दौर 2: वही आकार/प्रकार, केवल रंग अलग
              if (arrow > 0) ...[
                Text(text.substring(0, arrow).trimRight(), key: const ValueKey('ol_q'), style: base),
                const SizedBox(height: 2),
                Text(text.substring(arrow + 1).trim(), key: const ValueKey('ol_a'), style: base.copyWith(color: const Duo(0xFF2DD4BF, 0xFF0B746A, 0xFF157A3C))),
              ] else
                Text(text, style: base),
              if ((pyqYears != null && pyqYears.isNotEmpty) || hasFacts) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (pyqYears != null && pyqYears.isNotEmpty)
                      Tag(s.f('ol_in_paper', {'y': AppScope.of(context).lang == 'en' ? paperTagEn(pyqYears) : pyqYears}), color: C.gold, bg: C.tint(C.gold, .14), icon: Icons.history_edu_rounded),
                    if (hasFacts) Tag(s.t('ol_has_facts'), color: C.ol, bg: C.tint(C.ol, .12), icon: Icons.hub_rounded),
                  ],
                ),
              ],
            ],
          )), if (fav != null) Positioned(top: 0, bottom: 0, right: 0, child: Align(alignment: Alignment.topCenter, child: FavStar(fav, width: 31, size: 21)))]),
        ),
      ),
    );
  }
}

/// जुड़े तथ्य की शीट — नीचे "नोट्स में पढ़ें"। तथ्य कभी गढ़े नहीं जाते (pack से ही)। दौर 2: पंक्ति-वार 🔊 नहीं।
Future<void> showFactsSheet(BuildContext context, {required String text, required List<String> facts, VoidCallback? onNotes}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
    builder: (c) {
      final s = AppScope.of(c).s;
      return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(text.replaceAll(RegExp(r'\s*★.*$'), ''), style: ts(17, w: FontWeight.w800, h: 1.4)),
            ),
            if (facts.isNotEmpty) ...[
              GoldHeading(s.t('related_facts'), icon: Icons.hub_rounded, size: 16, padding: const EdgeInsets.only(top: 10, bottom: 4)),
              for (final f in facts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 12, right: 10),
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(color: C.ol, shape: BoxShape.circle), // oval-ok: सूचक-बिंदु
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(f, style: ts(15, w: FontWeight.w600, h: 1.45)),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (onNotes != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.zero,
                child: TonalBtn(
                  s.t('ol_read_notes'),
                  key: const ValueKey('facts_notes'),
                  color: C.notes,
                  icon: Icons.menu_book_rounded,
                  onPressed: () {
                    Navigator.pop(c);
                    onNotes();
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
    },
  );
}
