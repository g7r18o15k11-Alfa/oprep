// v0.3.6 मैच-रूम — दोनों फ़ोन पर एक ही प्रश्न एक ही पल में (सर्वर-समय + घड़ी-मिलान; live_logic.dart)।
// कमरा (दोनों अवतार, "दोस्त जुड़ गया ✓", कैसे खेलें) → 3-2-1 → हर प्रश्न 20 s → 2 s सही उत्तर → अगला → नतीजा।
// ऊपर अंक-पट्टी "आप 40 : 30 @दोस्त"; दोस्त ने उत्तर दिया तो सिर्फ़ "✓" (उसका विकल्प नहीं)।
import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cloud/cloud_service.dart';
import '../cloud/live_logic.dart';
import '../cloud/live_service.dart';
import '../content/models.dart';
import '../core/recorder.dart' show RecordingController;
import '../core/app_state.dart';
import '../widgets/common.dart';
import 'challenges.dart';
import 'test_runner.dart' show QuestionView;

class LiveMatchScreen extends StatefulWidget {
  const LiveMatchScreen({super.key, required this.matchId, this.looks = const {}});
  final String matchId;

  /// टेस्ट/golden: अवतार (लेवल, सामान) बिना नेटवर्क
  final Map<String, (int, List<String>)> looks;
  @override
  State<LiveMatchScreen> createState() => LiveMatchScreenState();
}

class LiveMatchScreenState extends State<LiveMatchScreen> {
  late final LiveService svc = liveOf(context);
  Timer? _t;
  bool _celebrated = false;

  @override
  void initState() {
    super.initState();
    RecordingController.instance.holdShare(); // मैच के बीच शेयर-पन्ना ऊपर न खुले
    if (svc.curId != widget.matchId) unawaited(svc.open(widget.matchId));
    svc.addListener(_changed);
    // घड़ी-पट्टी और 3-2-1 के लिए बार-बार (असली पल-बदलाव service के timer से)
    if (LiveService.autoTimers) {
      _t = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  void _changed() {
    if (!mounted) return;
    final r = svc.result;
    if (r != null && !_celebrated) {
      _celebrated = true;
      final st = AppScope.read(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (r.outcome == LiveOutcome.win) {
          st.fb.levelUp();
        } else if (r.outcome == LiveOutcome.tie) {
          st.fb.complete();
        } else {
          st.fb.wrong();
        }
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    _t?.cancel();
    RecordingController.instance.releaseShare();
    svc.removeListener(_changed);
    if (svc.curId == widget.matchId && _over) unawaited(svc.close());
    super.dispose();
  }

  bool get _over => svc.cur == null || svc.cur!.closed || svc.result != null;

  Future<bool> _confirmLeave() async {
    if (_over) return true;
    final s = AppScope.read(context).s;
    final ok = await confirm(context, s.t('lv_leave_q'), s.t('lv_leave_b'), s.t('lv_leave'));
    if (ok) {
      await svc.resign();
      await svc.close();
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final m = svc.cur;
    return PopScope(
      canPop: _over,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(body: SafeArea(child: m == null || m.id != widget.matchId ? const Loading() : _body(st, m))),
    );
  }

  Widget _body(AppState st, LiveMatch m) {
    final s = st.s;
    final me = st.cloud.uid ?? '';
    final r = svc.result;
    if (r != null) return _result(st, m, r);
    if (svc.loadError != null) return _message(st, s.t(svc.loadError!), icon: Icons.system_update_rounded);
    if (m.closed && !m.started) {
      // शुरू होने से पहले ही बंद (दोस्त जुड़ नहीं पाया / मना / वापस)
      return _message(st, s.t(m.state == 'done' && m.gone == me ? 'lv_you_left' : 'lv_not_started'), icon: Icons.wifi_off_rounded);
    }
    final mo = svc.moment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _topBar(st, m, mo),
        Expanded(
          child: switch (mo.phase) {
            LivePhase.room => _room(st, m),
            LivePhase.countdown => _countdown(st, m, mo),
            LivePhase.question || LivePhase.reveal => _question(st, m, mo),
            LivePhase.done => const Loading(),
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------- ऊपर: अंक-पट्टी
  Widget _topBar(AppState st, LiveMatch m, LiveMoment mo) {
    final s = st.s;
    final me = st.cloud.uid ?? '';
    final other = m.other(me);
    final mine = svc.totals(me), theirs = svc.totals(other);
    final inGame = mo.phase == LivePhase.question || mo.phase == LivePhase.reveal;
    final answered = mo.phase == LivePhase.question && svc.otherAnswered(mo.i);
    return Container(
      color: C.card2,
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('lv_leave_btn'),
            onPressed: () async {
              if (await _confirmLeave() && mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.close_rounded, color: C.muted),
          ),
          Expanded(
            child: Row(
              key: const ValueKey('lv_score'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    s.t('fs_you'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(14, w: FontWeight.w800, c: C.ol),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${mine.score}', style: numStyle(24, color: C.ol)),
                Text('  :  ', style: numStyle(20, color: C.muted)),
                Text('${theirs.score}', style: numStyle(24, color: C.mock)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '@${m.otherName(me)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(14, w: FontWeight.w800, c: C.mock),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 44,
            child: inGame
                ? AnimatedOpacity(
                    opacity: answered ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      key: const ValueKey('lv_other_answered'),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: C.tint(C.mock, .2),
                        border: Border.all(color: C.mock),
                      ),
                      child: const Icon(Icons.check_rounded, size: 18, color: C.mock),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- कमरा
  Widget _room(AppState st, LiveMatch m) {
    final s = st.s;
    final me = st.cloud.uid ?? '';
    final other = m.other(me);
    final here = svc.otherHere;
    Widget player(String uid, String name, String label, Color color, {bool ok = true}) => Column(
      children: [
        PlayerAvatar(uid: uid, name: name, size: 84, look: widget.looks[uid]),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ts(15, w: FontWeight.w800, c: color),
        ),
      ],
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        InfoBox(
          tone: here ? C.green : null,
          padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: player(me, st.cloud.username ?? '', s.t('fs_you'), C.ol)),
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: Text('VS', style: numStyle(26, color: C.gold)),
                  ),
                  Expanded(child: player(other, m.otherName(me), '@${m.otherName(me)}', C.mock)),
                ],
              ),
              const SizedBox(height: 14),
              Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: here
                      ? Row(
                          key: const ValueKey('lv_joined'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_rounded, color: C.green, size: 22),
                            const SizedBox(width: 6),
                            Text(
                              s.t('lv_joined'),
                              style: ts(16, w: FontWeight.w800, c: C.greenText),
                            ),
                          ],
                        )
                      : Row(
                          key: const ValueKey('lv_joining'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: C.muted)),
                            const SizedBox(width: 8),
                            Text(s.t('lv_joining'), style: ts(15, c: C.muted)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                s.f('lv_room_set', {'t': m.title, 'n': m.n}),
                textAlign: TextAlign.center,
                style: ts(14, w: FontWeight.w700, c: C.muted),
              ),
            ],
          ),
        ),
        SectionBox(
          key: const ValueKey('lv_howto'),
          title: s.t('lv_howto_t'),
          icon: liveKindIcon(m.kind),
          tone: liveKindColor(m.kind),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final k in ['lv_how_${m.kind.name}', 'lv_how_2', 'lv_how_3', 'lv_how_4'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(color: liveKindColor(m.kind), shape: BoxShape.circle),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.t(k), style: ts(14, h: 1.4))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- 3-2-1
  Widget _countdown(AppState st, LiveMatch m, LiveMoment mo) {
    final s = st.s;
    final n = (mo.left / 1000).ceil();
    return Center(
      child: InfoBox(
        tone: C.gold,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
        child: Column(
          key: const ValueKey('lv_countdown'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.t('lv_ready'),
              style: ts(20, w: FontWeight.w800, c: C.muted),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (w, a) => ScaleTransition(
                scale: Tween(begin: 1.5, end: 1.0).animate(a),
                child: FadeTransition(opacity: a, child: w),
              ),
              child: Text(
                n > 3 ? '3' : '$n',
                key: ValueKey(n.clamp(1, 3)),
                style: numStyle(110, color: C.gold),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              m.title,
              textAlign: TextAlign.center,
              style: ts(15, w: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- प्रश्न / सही उत्तर
  Widget _question(AppState st, LiveMatch m, LiveMoment mo) {
    final s = st.s;
    final qs = svc.questions;
    if (qs == null || mo.i < 0 || mo.i >= qs.length) return const Loading();
    final Question q = qs[mo.i];
    final reveal = mo.phase == LivePhase.reveal;
    final pick = svc.myPick(mo.i);
    final me = st.cloud.uid ?? '';
    final other = m.other(me);
    // खेल वाले सवाल (गणित/व्याकरण) एक ही भाषा के — "हिंदी उपलब्ध नहीं" जैसा टैग नहीं
    final lang = m.kind == LiveKind.mcq ? st.mcqLangFor(m.exam) : q.showLang(st.lang);
    final frac = (mo.left / liveQuestionMs).clamp(0.0, 1.0);
    final secs = (mo.left / 1000).ceil().clamp(0, 20);
    Widget? footer;
    if (reveal) {
      final slot = mo.slot!;
      final theirs = slot.of(other, m.a);
      final ok = theirs != null && theirs.c == q.answer;
      footer = Row(
        key: const ValueKey('lv_other_result'),
        children: [
          Icon(
            theirs == null ? Icons.remove_circle_outline_rounded : (ok ? Icons.check_circle_rounded : Icons.cancel_rounded),
            color: theirs == null ? C.muted : (ok ? C.green : C.red),
            size: 20,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              s.f(theirs == null ? 'lv_they_none' : (ok ? 'lv_they_right' : 'lv_they_wrong'), {'u': m.otherName(me)}),
              style: ts(14.5, w: FontWeight.w700),
            ),
          ),
        ],
      );
    } else if (pick != null) {
      footer = Row(
        key: const ValueKey('lv_wait_other'),
        children: [
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: C.muted)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(s.t(svc.otherAnswered(mo.i) ? 'lv_both_done' : 'lv_wait_other'), style: ts(14, c: C.muted)),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
          child: Row(
            children: [
              Text(
                s.f('lv_q_of', {'i': mo.i + 1, 'n': m.n}),
                key: const ValueKey('lv_q_index'),
                style: ts(14.5, w: FontWeight.w800).pg,
              ),
              const Spacer(),
              if (!reveal) ...[
                Icon(Icons.timer_rounded, size: 18, color: (secs <= 5 ? C.red : C.muted).pg),
                const SizedBox(width: 4),
                Text('$secs', style: numStyle(17, color: (secs <= 5 ? C.red : C.text).pg)),
              ] else
                Text(
                  s.t('lv_answer_is'),
                  style: ts(13.5, w: FontWeight.w800, c: C.greenText.pg),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: ClipRRect(
            borderRadius: opRadius(4),
            child: LinearProgressIndicator(value: reveal ? 0 : frac, minHeight: 6, color: secs <= 5 ? C.red : C.lime, backgroundColor: C.card2),
          ),
        ),
        Expanded(
          child: ListView(
            key: ValueKey('lv_q_${mo.i}_${reveal ? 'r' : 'q'}'),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            children: [
              InfoBox(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: QuestionView(
                  q: q,
                  lang: lang,
                  reveal: reveal,
                  selected: reveal ? (pick ?? -1) : pick,
                  onSelect: reveal || pick != null ? null : (c) => svc.answer(mo.i, c),
                ),
              ),
              if (footer != null) InfoBox(tone: reveal ? C.mock : null, margin: const EdgeInsets.only(top: 10), child: footer),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- नतीजा
  Widget _result(AppState st, LiveMatch m, LiveResult r) {
    final s = st.s;
    final me = st.cloud.uid ?? '';
    final other = m.otherName(me);
    final win = r.outcome == LiveOutcome.win;
    final color = switch (r.outcome) {
      LiveOutcome.win => C.gold,
      LiveOutcome.lose => C.orange,
      LiveOutcome.tie => C.ol,
    };
    final bonus = win && svc.bonusFor(m);
    final head = switch (r.outcome) {
      LiveOutcome.win => s.t(r.forfeit ? 'lv_won_forfeit' : 'lv_won'),
      LiveOutcome.lose => s.f(r.forfeit ? 'lv_lost_forfeit' : 'lv_lost', {'u': other}),
      LiveOutcome.tie => s.f('lv_tie', {'u': other}),
    };
    return ListView(
      key: const ValueKey('lv_result'),
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 28),
      children: [
        Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (win)
              Positioned(
                top: -20,
                child: IgnorePointer(
                  child: Sparkles(color: C.gold, size: 220, count: 22, t: LiveService.autoTimers ? null : .5),
                ),
              ),
            Glass(
              accent: color,
              glow: win,
              fill: C.tint(color, .10),
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 18),
              child: Column(
                children: [
                  Icon(
                    switch (r.outcome) {
                      LiveOutcome.win => Icons.emoji_events_rounded,
                      LiveOutcome.lose => Icons.trending_up_rounded,
                      _ => Icons.handshake_rounded,
                    },
                    size: 56,
                    color: color,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    head,
                    key: const ValueKey('lv_result_head'),
                    textAlign: TextAlign.center,
                    style: ts(21, w: FontWeight.w800, c: Plain.title(color, bad: r.outcome == LiveOutcome.lose), h: 1.3),
                  ),
                  if (r.forfeit) ...[
                    const SizedBox(height: 6),
                    Text(
                      s.f(r.outcome == LiveOutcome.win ? 'lv_forfeit_b' : 'lv_forfeit_me', {'u': other}),
                      textAlign: TextAlign.center,
                      style: ts(14, c: C.muted, h: 1.4),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Column(
                        children: [
                          Text('${r.mine.score}', style: numStyle(40, color: C.ol)),
                          Text(
                            s.t('fs_you'),
                            style: ts(13, w: FontWeight.w700, c: C.ol),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Text(':', style: numStyle(34, color: C.muted)),
                      ),
                      Column(
                        children: [
                          Text('${r.theirs.score}', style: numStyle(40, color: C.mock)),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 120),
                            child: Text(
                              '@$other',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(13, w: FontWeight.w700, c: C.mock),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.f('lv_correct_line', {'a': r.mine.correct, 'b': r.theirs.correct, 'n': m.n}),
                    textAlign: TextAlign.center,
                    style: ts(13.5, c: C.muted),
                  ),
                  if (bonus) ...[
                    const SizedBox(height: 10),
                    Text(
                      s.f('lv_bonus', {'n': liveWinCoins}),
                      key: const ValueKey('lv_bonus'),
                      style: ts(15.5, w: FontWeight.w800, c: C.gold),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryBtn(
          s.t('lv_rematch'),
          key: const ValueKey('lv_rematch'),
          icon: Icons.replay_rounded,
          color: C.lime,
          onPressed: () async {
            final f = FriendRow(uid: m.other(me), username: other, status: 'ok');
            final nav = Navigator.of(context);
            await svc.close();
            nav.pop();
            final c = navigatorKey.currentContext;
            if (c != null && c.mounted) unawaited(startLiveChallenge(c, friend: f));
          },
        ),
        const SizedBox(height: 10),
        TonalBtn(s.t('close'), key: const ValueKey('lv_close'), color: C.muted, onPressed: () => Navigator.of(context).maybePop()),
      ],
    );
  }

  Widget _message(AppState st, String text, {IconData icon = Icons.info_outline_rounded}) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
    children: [
      InfoBox(
        tone: C.orange,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(
          children: [
            Icon(icon, size: 56, color: C.orange),
            const SizedBox(height: 14),
            Text(
              text,
              key: const ValueKey('lv_msg'),
              textAlign: TextAlign.center,
              style: ts(17, w: FontWeight.w700, h: 1.45),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      TonalBtn(st.s.t('close'), color: C.muted, onPressed: () => Navigator.of(context).maybePop()),
    ],
  );
}
