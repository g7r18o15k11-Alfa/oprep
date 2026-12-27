// "आज का समाचार" (निदेशक, 27 दिसं 2026): दिन में एक बार popup (ऊपर ✕, अंदर सारी ख़बरें खिसकाकर), फिर वही पन्ना साइड पैनल,
// पढ़ाई और आज के मिशन से; पुराने दिन तारीख़ से। "सुनिए", स्रोत का नाम, और आख़िर में 3 प्रश्न (साझा MCQ खेल)।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../content/models.dart' show Question;
import '../core/app_state.dart';
import '../core/news_store.dart';
import '../core/recorder.dart' show RecordingController;
import '../core/tts.dart';
import '../widgets/attention_popup.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/rewards.dart' show EmptyState;
import 'game_practice.dart';
import 'test_runner.dart' show TestSpec;

Future<void> openNews(BuildContext context) => Navigator.push<void>(context, page(const NewsScreen()));

const _popupId = 'news:today';

/// घर वाला पन्ना सामने हो तभी (MCQ, मॉक, पढ़ाई या रिकॉर्डिंग के बीच कभी नहीं); दिन में एक बार
void maybeShowNews(BuildContext context) {
  final st = AppScope.read(context);
  final i = st.news.today;
  if (i == null || !st.news.popupDue || !st.onboarded || RecordingController.instance.busy) return;
  if (st.profile.createdAt == st.today) return; // पहला दिन: पहले ऐप देखने दें
  if (AttentionQueue.instance.contains(_popupId)) return;
  st.news.popupShown();
  AttentionQueue.instance.show(
    AttentionItem(
      id: _popupId,
      title: st.s.t('nw_title'),
      primaryLabel: st.s.t('nw_quiz'),
      onPrimary: (c) => startNewsQuiz(c, i),
      content: (c, close) => _NewsPopup(issue: i, close: close),
    ),
  );
}

List<Question> newsQuestions(NewsIssue i) => [
  for (final m in i.mcq)
    Question(id: 'nw-${m.id}', subject: 'current_affairs', qHi: m.qHi, oHi: m.oHi, xHi: m.xHi, qEn: m.qEn, oEn: m.oEn, xEn: m.xEn, answer: m.answer, origin: 'ca'),
];

Future<void> startNewsQuiz(BuildContext context, NewsIssue i) async {
  final st = AppScope.read(context);
  final qs = newsQuestions(i);
  if (qs.isEmpty) return;
  // track: false — ये प्रश्न सामग्री-पैक में नहीं; सिक्के हर प्रश्न पर एक ही बार (NewsStore.payOnce)
  await openGamePractice(context, TestSpec(kind: 'news_quiz', exam: st.exam, title: '${st.s.t('nw_title')} · ${newsDate(st, i.date)}', pageTitle: st.s.t('nw_title'), questions: qs, count: qs.length, track: false));
}

String newsDate(AppState st, DateTime d) => '${d.day} ${st.s.t('mo_${d.month}')}';

const _catColor = {
  'scheme': G.notes,
  'appoint': G.cyan,
  'award': G.gold2,
  'sport': G.oneLiner,
  'defence': G.green,
  'science': G.special2,
  'economy': G.blue,
  'bihar': G.gold2,
  'world': G.ca,
  'nation': G.pyq,
};

class _NewsPopup extends StatelessWidget {
  const _NewsPopup({required this.issue, required this.close});
  final NewsIssue issue;
  final void Function(String) close;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final h = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical - 40;
    return Container(
      key: const ValueKey('news_popup'),
      height: h.clamp(200, 760).toDouble(),
      clipBehavior: Clip.antiAlias,
      decoration: const ShapeDecoration(color: Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF), shape: ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.6))),
      child: Column(children: [
        Container(
          height: Plain.h(48),
          padding: const EdgeInsets.only(left: 16),
          decoration: const BoxDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)),
          child: Row(children: [
            const Icon(Icons.campaign_rounded, color: G.onGold, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('${st.s.t('nw_title')} · ${newsDate(st, issue.date)}', maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 19, color: G.onGold, height: 1.1)),
              ),
            ),
            IconButton(
              key: const ValueKey('news_close'),
              tooltip: st.s.t('close'),
              constraints: BoxConstraints(minWidth: 48, minHeight: Plain.h(48)),
              onPressed: () => close('close'),
              icon: const Icon(Icons.close_rounded, color: G.onGold, size: 27),
            ),
          ]),
        ),
        Expanded(child: NewsBody(issue: issue, onQuiz: () => close('primary'))),
      ]),
    );
  }
}

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});
  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  String? _day;

  @override
  void initState() {
    super.initState();
    unawaited(AppScope.read(context).news.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final list = st.news.issues;
    final cur = list.where((x) => x.day == _day).firstOrNull ?? list.firstOrNull;
    return Scaffold(
      key: const ValueKey('news_screen'),
      appBar: GoldTitleBar(title: st.s.t(cur != null && cur.day != st.news.todayIst ? 'nw_page' : 'nw_title')),
      body: SafeArea(
        child: cur == null
            ? ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 16), children: [EmptyState(text: st.s.t('nw_none'))])
            : Column(children: [
                if (list.length > 1)
                  SizedBox(
                    height: Plain.h(48),
                    child: ListView.separated(
                      key: const ValueKey('news_days'),
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 4),
                      itemBuilder: (c, i) {
                        final x = list[i], on = x.day == cur.day;
                        return Semantics(
                          button: true,
                          selected: on,
                          child: OpGesture(
                            key: ValueKey('news_day_${x.day}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _day = x.day),
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: ShapeDecoration(color: on ? G.goldB : C.card, shape: SlantBorder(slant: 7, side: BorderSide(color: on ? G.gold2 : C.line))),
                              child: Text(newsDate(st, x.date), style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: on ? G.onGold : C.text, height: 1.1)),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                Expanded(child: NewsBody(key: ValueKey('news_body_${cur.day}'), issue: cur, onPage: true, onQuiz: () => startNewsQuiz(context, cur))),
              ]),
      ),
    );
  }
}

/// ख़बरें + "सुनिए" + प्रश्नों का बटन। आख़िर तक पढ़ने या पूरा सुनने पर आज का मिशन पूरा।
class NewsBody extends StatefulWidget {
  const NewsBody({super.key, required this.issue, required this.onQuiz, this.onPage = false});
  final NewsIssue issue;
  final VoidCallback onQuiz;

  /// पूरे पन्ने पर (popup में नहीं): लाइट थीम में पृष्ठभूमि गहरी है
  final bool onPage;
  @override
  State<NewsBody> createState() => _NewsBodyState();
}

class _NewsBodyState extends State<NewsBody> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  AudioPlayer? _player;
  bool _on = false, _wait = false;
  int _run = 0; // नई सुनवाई/रोक = पुरानी कड़ी अपने-आप रुके

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_check);
    // छोटी सूची पूरी एक साथ दिखे तो भी, पर खुलते ही नहीं
    _short = Timer(const Duration(seconds: 8), _check);
  }

  /// ऐप पीछे गया, कॉल आई या स्रोत का लिंक खुला: आवाज़ वहीं रुके
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && (_on || _wait)) unawaited(_stop());
  }

  Timer? _short;

  void _check() {
    if (!mounted || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 60) _read();
  }

  void _read() {
    final st = AppScope.read(context);
    if (widget.issue.day != st.news.todayIst || st.progress.doneToday('news')) return;
    if (st.progress.markTask('news')) st.settle();
  }

  Future<void> _stop() async {
    _run++;
    if (mounted) setState(() => _on = _wait = false);
    await _player?.stop();
    await Speaker.instance.stop();
  }

  Future<void> _listen() async {
    if (_on || _wait) return _stop();
    final run = ++_run;
    final lang = AppScope.read(context).lang;
    setState(() => _wait = true);
    final a = widget.issue.audio(lang);
    if (a != null) {
      try {
        final f = await NewsStore.audioFile(a, await getTemporaryDirectory());
        if (run != _run || !mounted) return;
        if (f != null) {
          final p = _player ??= AudioPlayer(playerId: 'oprep_news');
          await p.setReleaseMode(ReleaseMode.stop);
          final done = p.onPlayerComplete.first;
          await p.play(DeviceFileSource(f.path));
          // बजना शुरू होते-होते "रोकें" दबा या पन्ना बंद हुआ: तभी चुप
          if (run != _run || !mounted) return unawaited(p.stop());
          setState(() {
            _wait = false;
            _on = true;
          });
          await done;
          if (run != _run || !mounted) return;
          _read();
          setState(() => _on = false);
          return;
        }
      } catch (_) {/* नीचे फ़ोन की आवाज़ */}
    }
    if (run != _run || !mounted) return;
    setState(() {
      _wait = false;
      _on = true;
    });
    for (final x in widget.issue.say(lang)) {
      final r = await Speaker.instance.speak(x, lang);
      if (run != _run || !mounted) return;
      if (r != SpeakResult.ok) {
        setState(() => _on = false);
        toast(context, AppScope.read(context).s.t('nw_no_voice'));
        return;
      }
    }
    _read();
    setState(() => _on = false);
  }

  @override
  void dispose() {
    _run++;
    WidgetsBinding.instance.removeObserver(this);
    _short?.cancel();
    _scroll.dispose();
    unawaited(_player?.dispose());
    if (_on) unawaited(Speaker.instance.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final i = widget.issue;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
        child: Row(children: [
          Expanded(child: Text(s.f('nw_count', {'n': i.items.length, 'm': i.minutes}), style: ts(13, c: widget.onPage ? G.muted.pg : G.muted, w: FontWeight.w600, h: 1.2))),
          GameBtn(
            key: const ValueKey('news_listen'),
            label: s.t(_wait ? 'nw_wait' : (_on ? 'nw_stop' : 'nw_listen')),
            icon: _on || _wait ? Icons.stop_rounded : Icons.volume_up_rounded,
            kind: _on ? GameBtnKind.danger : GameBtnKind.gold,
            height: Plain.h(38),
            fontSize: 14.5,
            expand: false,
            onTap: _listen,
          ),
        ]),
      ),
      Expanded(
        child: ListView(
          key: const ValueKey('news_list'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
          children: [
            for (final (n, x) in i.items.indexed) _card(st, n + 1, x),
            if (i.mcq.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: GameBtn(key: const ValueKey('news_quiz'), label: s.f('nw_quiz_n', {'n': i.mcq.length}), icon: Icons.quiz_rounded, height: 38, loop: true, onTap: () {
                  _read();
                  if (_on || _wait) unawaited(_stop());
                  widget.onQuiz();
                }),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _card(AppState st, int n, NewsItem x) {
    final (t, p) = x.text(st.lang);
    final c = Plain.id(_catColor[x.cat] ?? G.pyq);
    return Container(
      key: ValueKey('news_item_$n'),
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: ShapeDecoration(color: C.card, shape: ChamferShape(cut: 9, side: BorderSide(color: c.withValues(alpha: .65)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: ShapeDecoration(color: c, shape: const SlantBorder(slant: 5)),
            child: Text(st.s.t('nw_c_${x.cat}'), style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12, color: G.onFill(c), height: 1.15)),
          ),
          const Spacer(),
          Text('$n', style: numStyle(14, color: G.readable(c))),
        ]),
        const SizedBox(height: 5),
        Text(t, style: ts(16, w: FontWeight.w800, h: 1.3)),
        const SizedBox(height: 3),
        Text(p, style: ts(14.5, h: 1.45)),
        for (final q in x.src)
          Semantics(
            link: true,
            child: OpGesture(
              key: ValueKey('news_src_${n}_${x.src.indexOf(q)}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => openLink(context, q.url),
              child: Container(
                constraints: BoxConstraints(minHeight: Plain.h(40)),
                alignment: Alignment.centerLeft,
                child: Row(children: [
                  Icon(Plain.on ? Icons.verified_rounded : Icons.link_rounded, size: 15, color: Plain.on ? Plain.green : G.readable(G.cyan)),
                  const SizedBox(width: 4),
                  Expanded(child: Text(st.s.f('nw_src', {'s': st.lang == 'en' ? q.en : q.hi}), style: ts(12, c: Plain.on ? Plain.greenInk : G.readable(G.cyan), w: FontWeight.w600, h: 1.25))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
