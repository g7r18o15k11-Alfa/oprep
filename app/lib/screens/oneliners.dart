import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../content/label_en.dart';
import '../content/models.dart';
import '../core/coins.dart';
import '../core/l10n.dart' show S;
import '../core/secure_screen.dart';
import '../core/listen_bridge.dart';
import '../core/tts.dart';
import '../engine/builder.dart';
import '../media/topic_media.dart';
import '../widgets/common.dart';
import '../widgets/en_missing.dart';
import '../widgets/page_kit.dart';
import '../widgets/gfx/game.dart';
import '../widgets/rewards.dart';
import '../widgets/study_zone.dart';
import '../widgets/topic_media_bar.dart';
import '../widgets/topic_picker.dart';
import 'home.dart' show LangDropChip;
import 'notes.dart';

/// वन-लाइनर — 10-10 के पन्ने; "अगले 10" दबाने पर वे 10 "देखे" गिने जाते हैं (सही गिनती, बिना अंदाज़े)।
/// छूने पर जुड़े तथ्य · हर 10 पर शाबाशी · set पूरा होने पर popup + अगला क़दम।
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
        startAt: topic == null ? 0 : st.progress.olSeenFor(exam, topic!.id),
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
      builder: (context, items) => OneLinerPager(exam: widget.exam, title: s.t('m_ol'), items: items, startAt: 0, daily: true),
    );
  }
}

class OneLinerPager extends StatefulWidget {
  const OneLinerPager({super.key, required this.exam, required this.title, required this.items, this.topic, this.startAt = 0, this.daily = false});
  final String exam, title;
  final List<OneLinerItem> items;
  final Topic? topic;
  final int startAt;
  final bool daily;
  @override
  State<OneLinerPager> createState() => OneLinerPagerState();
}

class OneLinerPagerState extends State<OneLinerPager> with WidgetsBindingObserver {
  /// v0.3.9 (निदेशक): पन्ने का आकार 10 या 20 (ऊपर छोटा चुनाव, याद रहता है)
  static const sizes = [10, 20];
  static const sizePref = 'oprep_ol_page_size';
  int pageSize = 10;
  int _page = 0;
  final _scroll = ScrollController();

  /// इस पन्ने पर कितनी देर रहे (असली पढ़ाई पर ही सिक्के — CoinRules.olReadSecPerLine)
  final Stopwatch _onPage = Stopwatch();

  /// इस टॉपिक का रिकॉर्ड किया ऑडियो/वीडियो (catalog में हो तो); न हो तो कोई सुनने का बटन नहीं
  TopicMediaEntry? _media;

  /// 🎧 "ऑडियो सुनिए": पूरे सेट में कौन-सी पंक्ति ([widget.items] का index); null = शुरू नहीं
  int? _line;
  bool _playing = false;
  int _gen = 0;
  final _lineKey = GlobalKey();
  bool get listening => _playing;

  /// पूरी स्क्रीन (निदेशक, 25 दिसं 2026: नोट्स जैसी): ऊपर एक पतली पंक्ति (बाहर · गिनती · ऑडियो · भाषा · अक्षर),
  /// नीचे वही "पिछले/अगले"। फ़ोन का बैक पहले पूरी स्क्रीन बंद करता है।
  bool fullscreen = false;
  void setFullscreen(bool v) {
    if (v == fullscreen || !mounted) return;
    setState(() => fullscreen = v);
    applyReaderSystemUi(v);
  }

  int? get listenLine => _line;

  Future<void> toggleListen() async {
    if (_playing) return pauseListen();
    // रुकी हुई पंक्ति इसी पन्ने पर हो तो वहीं से, नहीं तो इस पन्ने की पहली पंक्ति से
    final l = _line;
    final first = _page * pageSize;
    await _listenFrom(l != null && l ~/ pageSize == _page ? l : first);
  }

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
    if (!_playing) unawaited(_listenFrom(_line ?? _page * pageSize));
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
        final n = (_line ?? _page * pageSize) + 1;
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
    setState(() => _playing = true);
    var i = from;
    while (i < widget.items.length) {
      if (i ~/ pageSize != _page) {
        // पन्ना ख़ुद पलटे: गिनती "अगले" जैसी (असली समय के नियम से), पर बीच में कोई पुष्टि/पॉपअप नहीं
        _countPage();
        setState(() => _page = i ~/ pageSize);
        _restartClock();
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
      setState(() => _line = i);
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
      if (Speaker.hushes == cut) i++;
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!live()) return;
    }
    KeepAwake.set(false);
    ListenBridge.stop();
    setState(() {
      _playing = false;
      _line = null;
    });
  }

  /// पन्ना/आकार/भाषा बदली और सुनना चालू है → नई जगह से
  void _relisten(int from) {
    if (_playing) unawaited(_listenFrom(from));
  }

  /// बोली जा रही पंक्ति दिखती रहे
  void _showLine() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _lineKey.currentContext;
        if (c == null || !c.mounted) return;
        Scrollable.ensureVisible(c, alignment: .25, duration: GfxScope.still(c) ? Duration.zero : const Duration(milliseconds: 250));
      });

  String? _lang;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l = AppScope.of(context).lang;
    if (_lang != null && l != _lang && _playing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _relisten(_line ?? _page * pageSize);
      });
    }
    _lang = l;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 25 दिसं (निदेशक): स्क्रीन बंद/ऐप पीछे होने पर भी आवाज़ चलती रहे — कान में ब्लूटूथ लगाकर पढ़ाई
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _front = false;
    if (state == AppLifecycleState.resumed) {
      _front = true;
      if (!_playing) ListenBridge.stop();
    }
  }

  void _restartClock() => _onPage
    ..reset()
    ..start();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final want = AppScope.read(context).store.prefs.getInt(sizePref);
    if (want != null && sizes.contains(want)) pageSize = want;
    _page = widget.startAt >= widget.items.length ? 0 : widget.startAt ~/ pageSize;
    _onPage.start();
    final t = widget.topic;
    if (t != null) {
      TopicMedia.instance.entry(widget.exam, t.id).then((e) {
        if (mounted && e != null) setState(() => _media = e);
      });
    }
  }

  int get _pages => (widget.items.length / pageSize).ceil();
  int get pageIndex => _page;

  List<OneLinerItem> get slice {
    final from = _page * pageSize;
    return widget.items.sublist(from, (from + pageSize).clamp(0, widget.items.length));
  }

  Duration get _dwell => dwellOverride?.call() ?? _onPage.elapsed;

  /// इस पन्ने को सच में पढ़ा? (हर पंक्ति पर कम-से-कम [CoinRules.olReadSecPerLine] सेकंड) — सिक्कों का नियम
  bool get readEnough => _dwell.inMilliseconds >= (slice.length * CoinRules.olReadSecPerLine * 1000).round();

  /// आज के मिशन में गिना जाए? (हर पंक्ति पर कम-से-कम [CoinRules.olCountSecPerLine] सेकंड — केवल अंधाधुंध पलटना नहीं गिनता)
  bool get seenEnough => _dwell.inMilliseconds >= (slice.length * CoinRules.olCountSecPerLine * 1000).round();

  /// इस बार (पन्ना खुलने से अब तक) आज के मिशन में गिनी / बहुत जल्दी पलटने से न गिनी पंक्तियाँ — अंत की पुष्टि में सच्ची गिनती
  int counted = 0, uncounted = 0;

  /// टेस्ट: पन्ने पर बिताया समय (null = असली घड़ी)
  @visibleForTesting
  Duration Function()? dwellOverride;

  /// इस पन्ने की गिनती/सिक्के (असली समय के नियम से)
  ({bool real, bool seen}) _countPage() {
    final st = AppScope.read(context);
    final end = ((_page + 1) * pageSize).clamp(0, widget.items.length);
    final newly = end - _page * pageSize;
    final real = readEnough;
    final seen = real || seenEnough;
    if (seen) {
      counted += newly;
    } else {
      uncounted += newly;
    }
    st.progress.markOneLiners(seen ? newly : 0, paidLines: real ? newly : 0, exam: widget.exam, topic: widget.topic, highWater: widget.topic == null ? null : end);
    st.settle();
    return (real: real, seen: seen);
  }

  /// अगला पन्ना — गिनती, सिक्के, शाबाशी; आख़िरी पन्ने पर set पूरा।
  /// v0.3.9 (निदेशक: "इनाम सिर्फ़ असली पढ़ाई पर"): सिक्के वही दर: हर पंक्ति 0.2 (CoinRules.oneliners25) — केवल असली
  /// पढ़ाई ([readEnough], 10 पंक्ति ≈ 25 s) पर। 20 दिसं 2026 (निदेशक: "50 वन-लाइनर दोहराए, पुष्टि आई, पर आज पर ✔ नहीं"):
  /// जड़-कारण — आज के मिशन की गिनती भी इसी कड़े सिक्का-नियम से बँधी थी (सामान्य गति पर गिनती 0), जबकि अंत की पुष्टि हमेशा
  /// "50 वन-लाइनर दोहराए" कहती थी। अब गिनती का अपना हल्का नियम ([seenEnough]), पुष्टि में सच्ची गिनती, और न गिने पन्ने पर साफ़ बात।
  Future<void> next() async {
    final st = AppScope.read(context);
    final end = ((_page + 1) * pageSize).clamp(0, widget.items.length);
    final (:real, :seen) = _countPage();
    if (_page + 1 < _pages) {
      if (real) {
        st.fb.coin();
        showMilestone(context, st.s.f('ol_milestone', {'n': end}));
      } else {
        // गिना गया पर सिक्के नहीं / बिल्कुल नहीं गिना — दोनों अलग साफ़ वाक्य
        toast(context, st.s.t(seen ? 'ol_too_fast' : 'aaj_ol_not_counted'));
      }
      setState(() => _page++);
      _restartClock();
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _relisten(_page * pageSize);
    } else {
      pauseListen();
      st.fb.complete();
      await showSetComplete(context, exam: widget.exam, topic: widget.topic, count: counted, uncounted: uncounted);
      if (mounted) Navigator.pop(context);
    }
  }

  /// v0.3.9: पिछला पन्ना (कोई गिनती/सिक्का नहीं)
  Future<void> prev() async {
    if (_page == 0) return;
    setState(() => _page--);
    _restartClock();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _relisten(_page * pageSize);
  }

  /// v0.3.9: 10 ↔ 20 — वही पंक्ति वाला पन्ना खुला रहता है
  void setPageSize(int n) {
    if (n == pageSize || !sizes.contains(n)) return;
    final first = _page * pageSize;
    setState(() {
      pageSize = n;
      _page = first ~/ n;
    });
    AppScope.read(context).store.prefs.setInt(sizePref, n);
    _relisten(_line ?? first);
  }

  @override
  void dispose() {
    _gen++;
    ListenBridge.stop();
    WidgetsBinding.instance.removeObserver(this);
    if (_playing) {
      KeepAwake.set(false);
      unawaited(Speaker.instance.stop());
    }
    if (fullscreen) applyReaderSystemUi(false);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (widget.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyState(illo: 'empty', text: s.t('ol_not_yet')),
        ),
      );
    }
    final from = _page * pageSize;
    final items = slice;
    final done = from;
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
    final head = langTag == null ? 0 : 1;
    // पूरे सेट में एक भी English नहीं → EN बटन धुंधला ("English उपलब्ध नहीं")
    final enMissing = widget.items.every((it) => it.oneLiner != null && it.oneLiner!.en == null);
    final hasRecorded = _media?.audio != null;
    final narrow = MediaQuery.sizeOf(context).width < 360; // छोटा फ़ोन: पतले A−/A+ ताकि शीर्षक न कटे
    final full = fullscreen;
    return EnMissing(
      missing: enMissing,
      child: PopScope(
      canPop: !full,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && fullscreen) setFullscreen(false);
      },
      child: Scaffold(
      appBar: full ? null : AppBar(
        titleSpacing: narrow ? 0 : null,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(widget.topic == null ? widget.title : s.t('tab_study'), maxLines: 1),
        ),
        actions: [const OlLangChip(), ReadSizeButtons(compact: narrow)],
      ),
      body: StudyZone(
        kind: 'oneliners',
        topic: widget.topic == null ? null : '${widget.exam}|${widget.topic!.id}',
        child: Column(
          children: [
            if (full) _fullBar(s, '$done/${widget.items.length}', listen: !hasRecorded),
            if (!full && widget.topic != null) TopicReaderHeader(exam: widget.exam, topic: widget.topic!, tab: 1),
            if (!full) Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 2),
              child: Row(
                children: [
                  Text('$done/${widget.items.length}', style: numStyle(15, color: C.ol)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HudBar(value: done / widget.items.length, color: C.ol, segments: 10, height: 8),
                  ),
                  const SizedBox(width: 6),
                  _SizeChip(value: pageSize, onPick: setPageSize),
                ],
              ),
            ),
            if (_media != null && (!full || hasRecorded)) TopicMediaBar(entry: _media!, topicRef: widget.topic == null ? null : '${widget.exam}|${widget.topic!.id}'),
            // एक ही सुनने का बटन: रिकॉर्ड ऑडियो हो तो वह (ऊपर), नहीं तो फ़ोन की आवाज़; दाएँ पूरी स्क्रीन
            if (!full)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
                child: Row(children: [
                  if (hasRecorded) const Spacer(flex: 5) else Expanded(flex: 5, child: _listenBtn(s)),
                  const SizedBox(width: 8),
                  Expanded(flex: 4, child: ReaderFullBtn(key: const ValueKey('ol_full'), onTap: () => setFullscreen(true))),
                ]),
              ),
            Expanded(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(st.oneLinerScale)),
                child: ListView.separated(
                  controller: _scroll,
                  // F1 (निदेशक, फ़ोन-जाँच 3): दाएँ-बाएँ margin और कम — डिब्बे ज़्यादा चौड़े (16 → 6)
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 20),
                  itemCount: items.length + head,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, j) {
                    if (j < head) return langTag!;
                    final i = j - head;
                    final card = OneLinerCard(
                      key: ValueKey('ol_${from + i}'),
                      item: items[i],
                      active: _playing && _line == from + i,
                      onOpen: () => _openFacts(items[i]),
                    );
                    return _line == from + i ? KeyedSubtree(key: _lineKey, child: card) : card;
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          // v0.3.9 (निदेशक): "⬅ पिछले" और "अगले ➜" एक पंक्ति में
          child: Row(
            children: [
              Expanded(
                child: GameBtn(
                  key: const ValueKey('ol_prev'),
                  label: s.t('ol_prev'),
                  icon: Icons.arrow_back_rounded,
                  kind: GameBtnKind.dark,
                  color: G.oneLiner,
                  onTap: _page == 0 ? null : prev,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GameBtn(
                  key: const ValueKey('ol_next'),
                  label: _page + 1 < _pages ? s.t('ol_next_pg') : s.t('finish'),
                  icon: _page + 1 < _pages ? Icons.arrow_forward_rounded : Icons.check_rounded,
                  onTap: next,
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

  Widget _listenBtn(S s, {double height = 40}) => GameBtn(
        key: const ValueKey('ol_listen'),
        label: _playing || (_line != null && _line! ~/ pageSize == _page)
            ? s.f(_playing ? 'ola_playing' : 'ola_resume', {'i': (_line ?? _page * pageSize) + 1, 'n': widget.items.length})
            : s.t('ola_listen'),
        icon: _playing ? Icons.pause_rounded : Icons.headphones_rounded,
        kind: GameBtnKind.accent,
        color: G.cyan,
        height: height,
        onTap: toggleListen,
      );

  /// पूरी स्क्रीन की ऊपर वाली पतली पंक्ति
  Widget _fullBar(S s, String count, {required bool listen}) => Container(
        key: const ValueKey('ol_full_bar'),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: const Duo(0xF0101524, 0xF0FFFDF6),
          border: Border(bottom: BorderSide(color: G.gold2.withValues(alpha: .6), width: 1.2)),
        ),
        child: SafeArea(
          bottom: false,
          child: Row(children: [
            Semantics(
              button: true,
              label: s.t('ns2_full_exit'),
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('ol_full_exit'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setFullscreen(false),
                child: const SizedBox(width: 48, height: 48, child: Icon(Icons.fullscreen_exit_rounded, size: 26, color: C.hi)),
              ),
            ),
            if (MediaQuery.sizeOf(context).width >= 350) ...[Text(count, style: numStyle(13, color: C.ol)), const SizedBox(width: 6)],
            if (listen) Expanded(child: _listenBtn(s, height: 36)) else const Spacer(),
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

/// v0.3.9: पन्ने का आकार — छोटा "10 | 20" चुनाव
class _SizeChip extends StatelessWidget {
  const _SizeChip({required this.value, required this.onPick});
  final int value;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget seg(int n) {
      final on = n == value;
      return Semantics(
        button: true,
        selected: on,
        label: s.f('ol_per_page', {'n': n}),
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('ol_size_$n'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onPick(n),
          child: Container(
            constraints: const BoxConstraints(minHeight: 30, minWidth: 34),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // निदेशक (20 दिसं): चुना = सुनहरा, बाक़ी = डिम
            decoration: ShapeDecoration(color: on ? G.goldB : Colors.transparent, shape: const SlantBorder(slant: 5)),
            child: Text('$n', style: numStyle(13, color: on ? G.onGold : C.muted)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: ShapeDecoration(
        color: const Duo(0xFF1A2130, 0xFFF4EBD3),
        shape: SlantBorder(slant: 7, side: BorderSide(color: G.gold2.withValues(alpha: .7))),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [for (final n in OneLinerPagerState.sizes) seg(n)]),
    );
  }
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
        compact: true,
        enMissing: EnMissing.of(context),
        // सूची खुलने पर बोलना रुकता है; चुनने (या बाहर छूने) के बाद वहीं से फिर चले
        around: (open) async {
          final p = context.findAncestorStateOfType<OneLinerPagerState>();
          final was = p != null && p.listening;
          await open();
          if (was && p.mounted && !p.listening) p.resumeListen();
        },
      );
}

/// एक वन-लाइनर: पाठ (प्रश्न ऊपर, उत्तर अपनी पंक्ति में) · "पेपर में आया" (★ वर्ष)। छूने पर जुड़े तथ्य।
/// दौर 2 (निदेशक): क्रम-संख्या और 🔊 नहीं (बाएँ-दाएँ का हाशिया ख़त्म, पाठ पूरी चौड़ाई में); प्रश्न और उत्तर का फ़ॉन्ट-आकार,
/// प्रकार और मोटाई एक ही — केवल रंग अलग (उत्तर वन-लाइनर के फ़िरोज़ी रंग में)।
class OneLinerCard extends StatelessWidget {
  const OneLinerCard({super.key, required this.item, this.onOpen, this.active = false});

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
    final edge = active ? G.cyan : item.isMistake ? C.medium : C.line;
    return Material(
      color: item.isMistake ? C.tint(C.medium, .10) : const Duo(0xD9151A23, 0xD9FFFDF6),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: edge, width: active ? 2 : 1),
          ),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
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
                Text(text.substring(arrow + 1).trim(), key: const ValueKey('ol_a'), style: base.copyWith(color: C.ol)),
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
          ),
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
    backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6),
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
