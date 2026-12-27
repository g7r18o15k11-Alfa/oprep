// v0.3.6 "दोस्तों के साथ खेलें" — अपना अलग पन्ना (निदेशक: कम लिखावट, सुंदर, एक हाथ से आसान)।
// पन्ने पर सिर्फ़: आए न्योते · एक बड़ा बटन "दोस्त को चैलेंज भेजें" · हाल के नतीजे (छोटे)। हर काम popup/bottom-sheet में:
//   भेजना (दोस्त → खेल → विषय → 10/20/30 → भेजें; पिछली पसंद पहले से भरी) · इंतज़ार (2:00 घड़ी + वापस लें) ·
//   न्योता (अवतार, खेल, विषय, प्रश्न-संख्या, बड़ा "स्वीकार करें" / छोटा "अभी नहीं") · नतीजा (मैच-रूम में)।
// पुराना 48 घंटे वाला "बाद में खेलें" हटा दिया गया। सिर्फ़ आपसी मित्र; सिर्फ़ खेल के अंक; कोई सिक्का दाँव पर नहीं।
import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import '../widgets/invite_snack.dart';
import '../widgets/photo_avatar.dart' show PersonPhotoOr;
import '../cloud/cloud_service.dart';
import '../cloud/live_logic.dart';
import '../cloud/live_service.dart';
import '../cloud/notify_service.dart';
import '../cloud/together_service.dart';
import '../content/models.dart';
import '../core/app_state.dart';
import '../integrations.dart';
import '../widgets/coach_marks.dart';
import '../widgets/common.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;
import '../widgets/top_banner.dart' show errorToast;
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import 'arcade.dart' show ArcadeScreen, openArcadeGame;
import 'cloud_ui.dart' show AccountCard, levelRing;
import 'game_practice.dart';
import 'live_match.dart';

LiveService liveOf(BuildContext context) => LiveService.of(AppScope.read(context).cloud);

// ============================================================ खेल के प्रकार

IconData liveKindIcon(LiveKind k) => switch (k) {
  LiveKind.mcq => Icons.water_drop_rounded,
  LiveKind.math => Icons.calculate_rounded,
  LiveKind.grammar => Icons.spellcheck_rounded,
};
Color liveKindColor(LiveKind k) => switch (k) {
  LiveKind.mcq => C.mcq,
  LiveKind.math => C.gold,
  LiveKind.grammar => C.notes,
};

/// गणित-बारिश / शब्द-बारिश के लेवल (कुंजी = CourseLevel.id)
List<CourseLevel> liveLevels(LiveKind k, String ui) => switch (k) {
  LiveKind.math => mathRainCourse(ui).levels,
  LiveKind.grammar => [
    for (final l in wordRainCourse('en', ui).levels)
      if (!l.builder) l,
  ],
  LiveKind.mcq => const [],
};

String levelTitle(CourseLevel l, String lang) => lang == 'en' ? l.lesson.titleEn : l.lesson.titleHi;

// ============================================================ सेट बनाना (भेजने वाला)

LiveMatch _draft({
  required LiveKind kind,
  required String title,
  required int seed,
  String sub = '',
  String exam = '',
  String ref = '',
  List<String> ids = const [],
  List<LiveItem> items = const [],
}) => LiveMatch(
  id: '',
  a: '',
  b: '',
  an: '',
  bn: '',
  kind: kind,
  title: title,
  sub: sub,
  seed: seed,
  n: kind == LiveKind.mcq ? ids.length : items.length,
  exam: exam,
  ref: ref,
  att: 'lv-$seed',
  ids: ids,
  items: items,
);

/// MCQ: विषय (या उसका एक टॉपिक) के प्रश्नों में से seed से [n]
Future<LiveMatch?> mcqLiveDraft(AppState st, String exam, Subject sub, Topic? t, int n, int seed) async {
  // महीने के बाद (ProAccess.strict) पूरे विषय का चैलेंज केवल उसके खुले टॉपिक से; बंद टॉपिक का रास्ता ensureLiveOpen रोकता है
  final qs = t != null
      ? await st.repo.topicQuestions(exam, t)
      : ProAccess.strict && !ProAccess.subjectOpen(sub)
          ? [for (final x in sub.topics.where(ProAccess.topicOpen)) ...await st.repo.topicQuestions(exam, x)]
          : await st.repo.subjectQuestions(exam, sub);
  final ok = [
    for (final q in qs)
      if (q.options(st.mcqLangFor(exam)).length >= 2 && q.answer >= 0) '${q.subject}|${q.id}',
  ];
  final ids = pickIds(ok, seed, n);
  if (ids.length < 5) return null;
  return _draft(
    kind: LiveKind.mcq,
    title: t == null ? sub.name(st.lang) : t.name(st.lang),
    sub: t == null ? '' : sub.name(st.lang),
    seed: seed,
    exam: exam,
    ref: t?.id ?? sub.id,
    ids: ids,
  );
}

/// गणित/व्याकरण: उसी seed से items (सिर्फ़ साधारण विकल्प वाले — सुमेलन/वाक्य-क्रम नहीं); doc में जमा होते हैं
Future<LiveMatch?> levelLiveDraft(AppState st, LiveKind kind, String levelId, int n, int seed) async {
  final l = liveLevels(kind, st.lang).where((x) => x.id == levelId).firstOrNull;
  if (l == null) return null;
  final got = await l.source(false).items(count: n * 3, lang: st.lang, rnd: Random(seed), tier: 2);
  final items = <LiveItem>[];
  final seen = <String>{};
  for (final it in got) {
    if (it.match != null || it.order != null || it.options.length < 2 || it.correctIndex < 0 || it.correctIndex >= it.options.length) continue;
    if (!seen.add(it.prompt)) continue;
    items.add(LiveItem(prompt: it.prompt, options: it.options, answer: it.correctIndex, explanation: it.explanation, subject: it.subject));
    if (items.length == n) break;
  }
  if (items.length < 5) return null;
  return _draft(kind: kind, title: levelTitle(l, st.lang), seed: seed, ref: levelId, items: items);
}

// ============================================================ भेजना: शुरू से अंत तक

/// "दोस्त को चैलेंज भेजें" — [friend] दिया हो तो वही (मित्र-सूची, प्रोफ़ाइल, नतीजे से); [choice] = पहले से भरी पसंद
Future<void> startLiveChallenge(BuildContext context, {FriendRow? friend, LiveChoice? choice}) async {
  final st = AppScope.read(context);
  final s = st.s;
  if (!st.cloud.signedIn) {
    toast(context, s.t('lv_need_login'));
    return;
  }
  if (friend != null && friend.status != 'ok') {
    toast(context, s.t('lv_friends_only'));
    return;
  }
  final svc = LiveService.of(st.cloud);
  final pick = await showCommSheet<LiveSendPick>(
    context,
    builder: (c) => LiveSendSheet(friend: friend, initial: choice ?? svc.lastChoice),
  );
  if (pick == null || !context.mounted) return;
  await _sendAndWait(context, pick);
}

Future<void> _sendAndWait(BuildContext context, LiveSendPick pick) async {
  final st = AppScope.read(context);
  final svc = LiveService.of(st.cloud);
  final e = await svc.send(f: pick.friend, draft: pick.draft);
  if (!context.mounted) return;
  if (e != null) {
    // v0.3.7: छात्र को सादा संदेश + हमारे लिए असली कारण (कौन-सा पढ़ना/लिखना, कौन-सा path)
    errorToast(context, st.s.t(e), detail: svc.lastErrorDetail);
    return;
  }
  svc.rememberChoice(pick.choice);
  final go = await showCommSheet<String>(
    context,
    dismissible: false,
    builder: (c) => LiveWaitSheet(friend: pick.friend),
  );
  if (!context.mounted) return;
  if (go == 'go') {
    await Navigator.push(context, page(LiveMatchScreen(matchId: liveId(st.cloud.uid ?? '', pick.friend.uid))));
  } else if (go == 'again') {
    // फिर से भेजें — वही पसंद, नया सेट
    if (!await ensureLiveOpen(context, st, pick.choice)) return;
    final d = await buildLiveDraft(st, pick.choice, svc.seed());
    if (d != null && context.mounted) await _sendAndWait(context, LiveSendPick(pick.friend, d, pick.choice));
  } else {
    await svc.close();
  }
  if (context.mounted) await askNotifyPermission(context);
}

/// महीने के बाद बंद टॉपिक का चैलेंज भेजना = ताले-पन्ना (आया हुआ चैलेंज हमेशा खेल सकते हैं)
Future<bool> ensureLiveOpen(BuildContext context, AppState st, LiveChoice c) async {
  if (!ProAccess.strict || c.kind != LiveKind.mcq || c.topic == null) return true;
  final t = (await st.repo.manifest(st.exam)).topicById[c.topic];
  if (t == null || ProAccess.topicOpen(t)) return true;
  return context.mounted && await ensurePremium(context, what: t.name);
}

/// पसंद → सेट (null = पूरे प्रश्न नहीं)
Future<LiveMatch?> buildLiveDraft(AppState st, LiveChoice c, int seed) async {
  if (c.kind == LiveKind.mcq) {
    final man = await st.repo.manifest(st.exam);
    final sub = man.subjects.where((x) => x.id == c.subject).firstOrNull;
    if (sub == null) return null;
    final t = c.topic == null ? null : man.topicById[c.topic];
    return mcqLiveDraft(st, st.exam, sub, t, c.n, seed);
  }
  if (c.level == null) return null;
  return levelLiveDraft(st, c.kind, c.level!, c.n, seed);
}

/// Android 13+: पहले चैलेंज के बाद, पूरे वाक्य के कारण के साथ (एक ही बार)
Future<void> askNotifyPermission(BuildContext context) async {
  final st = AppScope.read(context);
  final n = NotifyService.of(st);
  if (!await n.shouldAsk() || !context.mounted) return;
  final yes = await showCommSheet<bool>(
    context,
    builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
      child: Padding(
        key: const ValueKey('nt_ask'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle(s.t('nt_ask_t'), icon: Icons.notifications_active_rounded, color: CommPalette.of().accent),
          CommHint(s.t('cx_nt_1'), icon: Icons.sports_kabaddi_rounded),
          CommHint(s.t('cx_nt_2'), icon: Icons.android_rounded, color: G.green),
          CommHint(s.t('cx_nt_3'), icon: Icons.tune_rounded, color: G.muted),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: GameBtn(label: s.t('nt_ask_later'), kind: GameBtnKind.dark, color: G.muted, height: 42, onTap: () => Navigator.pop(c, false))),
            const SizedBox(width: 8),
            Expanded(child: GameBtn(key: const ValueKey('nt_ask_yes'), label: s.t('nt_ask_yes'), icon: Icons.notifications_rounded, height: 42, onTap: () => Navigator.pop(c, true))),
          ]),
        ]),
      ),
    );
    },
  );
  if (yes == true) {
    await n.request();
  } else {
    n.markAsked();
  }
}

/// भेजने की sheet का नतीजा
class LiveSendPick {
  const LiveSendPick(this.friend, this.draft, this.choice);
  final FriendRow friend;
  final LiveMatch draft;
  final LiveChoice choice;
}

// ============================================================ भेजने की sheet (क़दम-दर-क़दम)

class LiveSendSheet extends StatefulWidget {
  const LiveSendSheet({super.key, this.friend, this.initial = const LiveChoice(), this.friends, this.manifest});
  final FriendRow? friend;
  final LiveChoice initial;

  /// टेस्ट/golden: नेटवर्क की जगह
  final List<FriendRow>? friends;
  final Manifest? manifest;
  @override
  State<LiveSendSheet> createState() => LiveSendSheetState();
}

class LiveSendSheetState extends State<LiveSendSheet> {
  int step = 0;
  FriendRow? friend;
  late LiveKind kind = widget.initial.kind;
  String? subject, topic, level;
  late int n = widget.initial.n;
  List<FriendRow>? friends;
  Manifest? man;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    friend = widget.friend;
    subject = widget.initial.subject;
    topic = widget.initial.topic;
    level = widget.initial.level;
    // पिछली बार वाला दोस्त अब भी मित्र हो तो वही
    friends = widget.friends;
    man = widget.manifest;
    if (friends == null) {
      st.cloud.friends().then(
        (l) {
          final bl = TogetherService.of(st.cloud).blocked;
          if (mounted) {
            setState(
              () => friends = [
                for (final f in l)
                  if (f.status == 'ok' && !bl.contains(f.uid)) f,
              ],
            );
          }
        },
        onError: (_) {
          if (mounted) setState(() => friends = const []);
        },
      );
    }
    if (man == null) {
      st.repo.manifest(st.exam).then((m) {
        if (mounted) setState(() => man = m);
      }, onError: (_) {});
    }
    // पसंद पूरी हो तो सीधे आख़िरी क़दम (एक छुअन में भेजें)
    step = friend == null ? 0 : (_choiceComplete ? 3 : 1);
  }

  bool get _choiceComplete => kind == LiveKind.mcq ? subject != null : level != null;

  List<Subject> get _subjects => [
    for (final x in man?.subjects ?? const <Subject>[])
      if (x.q >= 10) x,
  ];

  /// चुने विषय/टॉपिक में कितने प्रश्न
  int get _pool {
    if (kind != LiveKind.mcq) return 30;
    final m = man;
    if (m == null || subject == null) return 0;
    if (topic != null) return m.topicById[topic]?.q ?? 0;
    return m.subject(subject!)?.q ?? 0;
  }

  void _go(int s) => setState(() => step = s);

  Future<void> _send() async {
    final st = AppScope.read(context);
    final f = friend;
    if (f == null || busy) return;
    setState(() => busy = true);
    final c = LiveChoice(kind: kind, subject: subject, topic: topic, level: level, n: n, friend: f.uid, friendName: f.username);
    if (!await ensureLiveOpen(context, st, c)) {
      if (mounted) setState(() => busy = false);
      return;
    }
    final d = await buildLiveDraft(st, c, LiveService.of(st.cloud).seed());
    if (!mounted) return;
    setState(() => busy = false);
    if (d == null) {
      toast(context, st.s.t('lv_few_q'));
      return;
    }
    Navigator.pop(context, LiveSendPick(f, d, c));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final h = MediaQuery.of(context).size.height;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: h * .82),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          child: Column(
            key: const ValueKey('lv_send_sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommSheetTitle(s.t('lv_send_t'), icon: Icons.sports_kabaddi_rounded),
              _crumbs(st),
              const SizedBox(height: 8),
              Flexible(
                child: switch (step) {
                  0 => _friends(st),
                  1 => _kinds(st),
                  2 => _subjectsStep(st),
                  _ => _count(st),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ऊपर की चुनी हुई चीज़ें (छूकर उस क़दम पर लौटें)
  Widget _crumbs(AppState st) {
    final s = st.s;
    Widget chip(int i, String label, IconData icon, Color color) {
      final active = step == i;
      final can = i <= step || (i == 3 && _choiceComplete && friend != null);
      return Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: Opacity(
          opacity: can || active ? 1 : .55,
          child: CommPick(key: ValueKey('lv_crumb_$i'), label: label, icon: icon, color: color, selected: active, onTap: can ? () => _go(i) : null),
        ),
      );
    }

    String subj() {
      if (kind != LiveKind.mcq) {
        final l = level == null ? null : liveLevels(kind, st.lang).where((x) => x.id == level).firstOrNull;
        return l == null ? s.t('lv_step_subject') : levelTitle(l, st.lang);
      }
      final m = man;
      final t = topic == null ? null : m?.topicById[topic];
      final sb = subject == null ? null : m?.subject(subject!);
      return t?.name(st.lang) ?? sb?.name(st.lang) ?? s.t('lv_step_subject');
    }

    return Wrap(
      children: [
        chip(0, friend == null ? s.t('lv_step_friend') : '@${friend!.username}', Icons.person_rounded, C.notes),
        chip(1, s.t('lv_kind_${kind.name}'), liveKindIcon(kind), liveKindColor(kind)),
        chip(2, subj(), Icons.menu_book_rounded, C.ol),
        chip(3, s.f('lv_n_q', {'n': n}), Icons.format_list_numbered_rounded, C.gold),
      ],
    );
  }

  Widget _friends(AppState st) {
    final s = st.s;
    final l = friends;
    if (l == null) return const SizedBox(height: 160, child: Loading());
    if (l.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: EmptyNote(s.t('lv_no_friends'), icon: Icons.people_outline_rounded),
      );
    }
    return ListView(
      shrinkWrap: true,
      children: [
        for (final f in l)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: CommStrip(
              key: ValueKey('lv_friend_${f.uid}'),
              color: commColorFor(f.username),
              hot: friend?.uid == f.uid,
              height: Plain.h(46),
              lead: HexAvatar(size: 30, ring: commColorFor(f.username), glow: false, child: PersonPhotoOr(uid: f.uid, size: 60, fallback: LetterFace(f.username, color: commColorFor(f.username)))),
              title: '@${f.username}',
              trailing: StripGo(color: commColorFor(f.username)),
              onTap: () => setState(() {
                friend = f;
                step = _choiceComplete ? 3 : 1;
              }),
            ),
          ),
      ],
    );
  }

  Widget _kinds(AppState st) {
    final s = st.s;
    Widget tile(LiveKind k) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: CommStrip(
        key: ValueKey('lv_kind_${k.name}'),
        color: liveKindColor(k),
        hot: k == kind,
        height: Plain.h(48),
        lead: CommHexIcon(liveKindIcon(k), color: liveKindColor(k), size: 30),
        title: s.t('lv_kind_${k.name}'),
        trailing: StripGo(color: liveKindColor(k)),
        onTap: () => setState(() {
          if (k != kind) {
            kind = k;
            level = null;
          }
          step = 2;
        }),
      ),
    );
    return ListView(shrinkWrap: true, children: [for (final k in LiveKind.values) tile(k)]);
  }

  Widget _subjectsStep(AppState st) {
    final s = st.s;
    if (kind != LiveKind.mcq) {
      final levels = liveLevels(kind, st.lang);
      return ListView(
        shrinkWrap: true,
        children: [
          for (final l in levels)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: CommStrip(
                key: ValueKey('lv_level_${l.id}'),
                color: liveKindColor(kind),
                hot: level == l.id,
                height: Plain.h(42),
                title: levelTitle(l, st.lang),
                trailing: StripGo(color: liveKindColor(kind)),
                onTap: () => setState(() {
                  level = l.id;
                  step = 3;
                }),
              ),
            ),
        ],
      );
    }
    final m = man;
    if (m == null) return const SizedBox(height: 160, child: Loading());
    final subs = _subjects;
    final sb = subject == null ? null : m.subject(subject!);
    return ListView(
      shrinkWrap: true,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final x in subs)
              CommPick(
                key: ValueKey('lv_subj_${x.id}'),
                label: x.name(st.lang),
                selected: x.id == subject,
                color: G.cyan,
                onTap: () => setState(() {
                  subject = x.id;
                  topic = null;
                }),
              ),
          ],
        ),
        if (sb != null) ...[
          const SizedBox(height: 12),
          // पूरा विषय (डिफ़ॉल्ट) या एक टॉपिक (वैकल्पिक)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: CommStrip(
              key: const ValueKey('lv_whole_subject'),
              color: G.green,
              height: Plain.h(44),
              lead: const Icon(Icons.select_all_rounded, color: G.green, size: 20),
              title: s.f('lv_whole', {'s': sb.name(st.lang)}),
              trailing: const StripGo(color: G.green),
              onTap: () => setState(() {
                topic = null;
                step = 3;
              }),
            ),
          ),
          for (final t in sb.topics)
            if (t.q >= 10)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: CommStrip(
                  key: ValueKey('lv_topic_${t.id}'),
                  color: G.cyan,
                  height: Plain.h(40),
                  title: t.name(st.lang),
                  trailing: const StripGo(color: G.cyan),
                  onTap: () => setState(() {
                    topic = t.id;
                    step = 3;
                  }),
                ),
              ),
        ],
      ],
    );
  }

  Widget _count(AppState st) {
    final s = st.s;
    final pool = _pool;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final c in liveCounts) ...[
              Expanded(
                child: _CountBtn(
                  key: ValueKey('lv_count_$c'),
                  n: c,
                  selected: n == c,
                  enabled: kind != LiveKind.mcq || pool >= c || c == liveCounts.first,
                  onTap: () => setState(() => n = c),
                  label: s.f('lv_n_q', {'n': c}),
                ),
              ),
              if (c != liveCounts.last) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 12),
        GameBtn(
          key: const ValueKey('lv_send'),
          label: s.t('lv_send_btn'),
          icon: Icons.send_rounded,
          height: Plain.h(42),
          loop: true,
          onTap: friend == null || !_choiceComplete || busy ? null : _send,
        ),
      ],
    );
  }
}

class _CountBtn extends StatelessWidget {
  const _CountBtn({super.key, required this.n, required this.selected, required this.enabled, required this.onTap, required this.label});
  final int n;
  final bool selected, enabled;
  final VoidCallback onTap;
  final String label;
  @override
  Widget build(BuildContext context) {
    final k = selected ? G.gold2 : G.cyan;
    return Opacity(
      opacity: enabled ? 1 : .4,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          height: Plain.h(50),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 9, side: BorderSide(color: k.withValues(alpha: selected ? 1 : .5), width: 1.3)),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(k, selected ? .5 : .25), const Duo(0xFF0B1030, 0xFFFFFDF6, 0xFFFFFFFF)]),
            shadows: selected ? [OpGlow(color: k.withValues(alpha: .5), blurRadius: 10)] : null,
          ),
          child: Flex(direction: Plain.on ? Axis.horizontal : Axis.vertical, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$n', style: numStyle(21, color: selected ? G.gold1 : C.hi)),
            if (Plain.on) const SizedBox(width: 5),
            Text(label.replaceAll('$n', '').trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A), height: 1.1)),
          ]),
        ),
      ),
    );
  }
}

/// नाम के पहले अक्षर वाला गोला (मित्र-सूची जैसा; अवतार पढ़ने का ख़र्च नहीं)
class LetterAvatar extends StatelessWidget {
  const LetterAvatar({super.key, required this.name, this.size = 40, this.color = C.notes});
  final String name;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: C.tint(color, .25),
      border: Border.all(color: color.withValues(alpha: .6), width: 1.5),
    ),
    child: Text(
      name.isEmpty ? '?' : name[0].toUpperCase(),
      style: ts(size * .45, w: FontWeight.w800, c: color),
    ),
  );
}

/// किसी का अवतार (users/{uid} — लेवल और पहना सामान; न मिले तो अक्षर वाला गोला)
class PlayerAvatar extends StatefulWidget {
  const PlayerAvatar({super.key, required this.uid, required this.name, this.size = 56, this.look});

  /// टेस्ट/golden: तैयार (लेवल, सामान)
  final (int, List<String>)? look;
  final String uid, name;
  final double size;
  @override
  State<PlayerAvatar> createState() => _PlayerAvatarState();
}

final Map<String, (int, List<String>)> _looks = {};

class _PlayerAvatarState extends State<PlayerAvatar> {
  (int, List<String>)? look;
  @override
  void initState() {
    super.initState();
    look = widget.look ?? _looks[widget.uid];
    if (look == null) {
      final db = AppScope.read(context).cloud.store;
      db?.get('users/${widget.uid}').then((d) {
        if (d == null) return;
        final l = ((d['level'] as num? ?? 0).toInt(), [for (final x in (d['equipped'] as List? ?? const [])) '$x']);
        _looks[widget.uid] = l;
        if (mounted) setState(() => look = l);
      }, onError: (Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = look;
    if (l == null) return PersonPhotoOr(uid: widget.uid, size: widget.size, fallback: LetterAvatar(name: widget.name, size: widget.size));
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: levelRing(l.$1), width: 2),
      ),
      child: ClipOval(
        child: PersonPhotoOr(uid: widget.uid, size: widget.size - 6, fallback: Integrations.avatar(level: l.$1, size: widget.size - 6, equipped: l.$2.toSet(), animate: false, name: widget.name)),
      ),
    );
  }
}

// ============================================================ इंतज़ार (भेजने वाला)

class LiveWaitSheet extends StatefulWidget {
  const LiveWaitSheet({super.key, required this.friend});
  final FriendRow friend;
  @override
  State<LiveWaitSheet> createState() => _LiveWaitSheetState();
}

class _LiveWaitSheetState extends State<LiveWaitSheet> {
  Timer? _t;
  late final LiveService svc = liveOf(context);
  bool _left = false;

  @override
  void initState() {
    super.initState();
    svc.addListener(_changed);
    _t = Timer.periodic(const Duration(milliseconds: 500), (_) {
      svc.tick();
      if (mounted) setState(() {});
    });
  }

  void _changed() {
    final m = svc.cur;
    if (!mounted || _left || m == null) return;
    if (m.state == 'accepted' || m.state == 'live') {
      _left = true;
      closeOwnPage(context, 'go');
    } else if (m.state == 'cancelled') {
      _left = true;
      closeOwnPage(context, 'close');
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    svc.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final m = svc.cur;
    final left = m?.inviteLeft(svc.serverNow()) ?? 0;
    final expired = m == null || m.state == 'expired' || (m.state == 'invite' && left <= 0);
    final declined = m?.state == 'declined';
    final f = widget.friend;
    final secs = (left / 1000).ceil();
    final bad = declined || expired;
    final k = bad ? G.orange : CommPalette.of().accent;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Column(
          key: const ValueKey('lv_wait'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CommSheetTitle(s.t('lv_wait_t'), icon: Icons.send_rounded),
            CommCard(
              color: k,
              pad: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: HexAvatar(size: 64, ring: commColorFor(f.username), child: PlayerAvatar(uid: f.uid, name: f.username, size: 72))),
                const SizedBox(height: 6),
                Text('@${f.username}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 17, color: C.hi, height: 1.1)),
                const SizedBox(height: 8),
                if (bad)
                  Text(s.t(declined ? 'lv_declined' : 'lv_unavailable'),
                      key: const ValueKey('lv_wait_msg'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 15, color: Duo(0xFFFFC48A, 0xFF904904, 0xFF1457B8), height: 1.3))
                else ...[
                  Text(s.t('lv_waiting'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 13.5, color: Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A))),
                  Text('${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
                      key: const ValueKey('lv_wait_clock'), textAlign: TextAlign.center, style: numStyle(40, color: G.lift(k, .3))),
                  CommTimeBar(value: left / liveInviteMs),
                ],
              ]),
            ),
            const SizedBox(height: 10),
            if (bad) ...[
              GameBtn(key: const ValueKey('lv_again'), label: s.t('lv_again'), icon: Icons.replay_rounded, height: 42, onTap: () => Navigator.pop(context, 'again')),
              const SizedBox(height: 6),
              GameBtn(label: s.t('close'), kind: GameBtnKind.dark, height: 40, onTap: () => Navigator.pop(context, 'close')),
            ] else
              GameBtn(
                key: const ValueKey('lv_cancel'),
                label: s.t('lv_cancel'),
                icon: Icons.close_rounded,
                kind: GameBtnKind.dark,
                height: Plain.h(40),
                onTap: () async {
                  await svc.cancel();
                  if (context.mounted && !_left) {
                    _left = true;
                    closeOwnPage(context, 'close');
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================ न्योता (पाने वाला) — पन्ने पर और ऊपर के पत्ते में एक जैसा

/// "स्वीकार करें" → मैच-रूम
Future<void> acceptLive(BuildContext context, LiveMatch m) async {
  final st = AppScope.read(context);
  final svc = LiveService.of(st.cloud);
  final e = await svc.accept(m);
  if (!context.mounted) return;
  if (e != null) {
    errorToast(context, st.s.t(e), detail: svc.lastErrorDetail);
    return;
  }
  await Navigator.push(context, page(LiveMatchScreen(matchId: m.id)));
}

class LiveInviteCard extends StatelessWidget {
  const LiveInviteCard({super.key, required this.m, required this.onAccept, required this.onLater, this.look, this.compact = false});
  final LiveMatch m;
  final VoidCallback onAccept, onLater;
  final (int, List<String>)? look;

  /// ऊपर का पत्ता (थोड़ा छोटा)
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final svc = LiveService.of(st.cloud);
    final left = m.inviteLeft(svc.serverNow());
    final color = liveKindColor(m.kind);
    return CommCard(
      key: ValueKey('lv_inv_${m.id}'),
      color: G.green,
      pad: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HexAvatar(size: compact ? 44 : 50, ring: G.green, child: PlayerAvatar(uid: m.a, name: m.an, size: 60, look: look)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.f('lv_inv_from', {'u': m.an}), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi, height: 1.2)),
                    const SizedBox(height: 3),
                    Row(children: [
                      Icon(liveKindIcon(m.kind), size: 15, color: color),
                      const SizedBox(width: 4),
                      Flexible(child: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: G.lift(color, .2), height: 1.15))),
                    ]),
                    Text(s.f('lv_inv_meta', {'k': s.t('lv_kind_${m.kind.name}'), 'n': m.n}), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A), height: 1.2)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CommTimeBar(value: left / liveInviteMs, label: fmtClock((left / 1000).ceil())),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: GameBtn(key: ValueKey('lv_accept_${m.id}'), label: s.t('lv_accept'), icon: Icons.check_rounded, kind: GameBtnKind.accent, color: const Duo(0xFF16A34A, 0xFF16A34A, 0xFF157A3C), height: 40, pulse: true, onTap: onAccept),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: GameBtn(key: ValueKey('lv_later_${m.id}'), label: s.t('lv_later'), kind: GameBtnKind.dark, height: 40, fontSize: 13.5, onTap: onLater),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================ पन्ना

Future<void> openChallenges(BuildContext context) => Navigator.push(context, page(const PlayFriendsScreen()));

/// गिनती का बिल्ला (खुले न्योते; 0 = कुछ नहीं)
class ChallengeBadge extends StatelessWidget {
  const ChallengeBadge({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final svc = LiveService.of(st.cloud);
    return ListenableBuilder(
      listenable: svc,
      builder: (c, _) {
        final n = st.cloud.signedIn ? svc.badge : 0;
        return Badge(
          isLabelVisible: n > 0,
          label: Text('$n', key: const ValueKey('ch_badge')),
          backgroundColor: C.green,
          child: child,
        );
      },
    );
  }
}

class PlayFriendsScreen extends StatefulWidget {
  const PlayFriendsScreen({super.key});
  @override
  State<PlayFriendsScreen> createState() => _PlayFriendsScreenState();
}

class _PlayFriendsScreenState extends State<PlayFriendsScreen> {
  @override
  void initState() {
    super.initState();
    maybeShowTour(context, 'challenges');
    unawaited(liveOf(context).warmUp());
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final svc = LiveService.of(st.cloud);
    final pal = CommPalette.of();
    if (!st.cloud.signedIn) {
      // बिना login: क्या मिलेगा (3 छोटी पट्टियाँ) + Google से जुड़ें (या "अभी बंद" एक पंक्ति) + तब तक OP आर्केड
      return CommPage(
        key: const ValueKey('ch_need_login'),
        title: s.t('ch_title'),
        icon: Icons.sports_kabaddi_rounded,
        voiceId: 'live',
        voiceIntro: true,
        toolsLeft: !st.cloud.available ? OpTag(s.t('soon'), key: const ValueKey('ch_out_soon'), fg: G.special2) : null,
        children: [
          for (final (i, k) in ['ch_out_1', 'ch_out_2', 'ch_out_3'].indexed) CommHint(s.t(k), step: '${i + 1}', color: pal.strips[1]),
          const SizedBox(height: 6),
          if (st.cloud.available)
            const AccountCard(compact: true)
          else
            CommHint(s.t('ch_out_off'), key: const ValueKey('ch_offline'), icon: Icons.cloud_off_rounded, color: G.muted),
          const SizedBox(height: 10),
          GameBtn(
            key: const ValueKey('ch_out_arcade'),
            label: s.t('ch_out_arcade'),
            icon: Icons.sports_esports_rounded,
            kind: GameBtnKind.dark,
            color: G.violet,
            height: Plain.h(42),
            onTap: () => Navigator.pushReplacement(context, page(const ArcadeScreen())),
          ),
          CommSection(s.t('ch_out_try'), color: G.violet),
          for (final (id, icon) in const [
            (ArcadeGames.mathRain, Icons.calculate_rounded),
            (ArcadeGames.fastFire, Icons.bolt_rounded),
            (ArcadeGames.monsterBattle, Icons.shield_rounded),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: CommStrip(
                key: ValueKey('ch_out_game_$id'),
                color: G.violet,
                height: Plain.h(42),
                lead: CommHexIcon(icon, color: G.violet, size: 26),
                title: ArcadeStrings(st.lang == 'en' ? 'en' : 'hi').t('g.$id'),
                trailing: const StripGo(color: G.violet),
                onTap: () => openArcadeGame(context, id),
              ),
            ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: svc,
      builder: (c, _) {
        final inv = svc.invites;
        final hist = svc.history;
        return CommPage(
          key: const ValueKey('ch_page'),
          title: s.t('ch_title'),
          icon: Icons.sports_kabaddi_rounded,
          voiceId: 'live',
        voiceIntro: true,
          bottom: GameBtn(key: const ValueKey('ch_new'), label: s.t('lv_send_big'), icon: Icons.sports_kabaddi_rounded, height: 42, loop: true, onTap: () => startLiveChallenge(context)),
          children: [
            CommHint(s.t('cx_ch_h1'), icon: Icons.bolt_rounded, color: pal.strips[1]),
            CommHint(s.t('cx_ch_h2'), icon: Icons.emoji_events_rounded, color: G.gold2),
            if (inv.isNotEmpty) ...[
              CommSection(s.t('lv_invites'), color: G.green, count: inv.length),
              for (final m in inv) Padding(padding: const EdgeInsets.only(bottom: 8), child: LiveInviteCard(m: m, onAccept: () => acceptLive(context, m), onLater: () => svc.decline(m))),
            ],
            if (hist.isNotEmpty) ...[
              CommSection(s.t('lv_recent'), color: pal.accent, count: hist.length > 10 ? 10 : hist.length),
              for (final h in hist.take(10)) _ResultRow(h: h),
            ] else if (inv.isEmpty) ...[
              const SizedBox(height: 22),
              Center(child: CommHexIcon(Icons.sports_kabaddi_rounded, color: pal.strips[1], size: 56)),
              const SizedBox(height: 8),
              Text(s.t('cx_ch_none'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi)),
            ],
          ],
        );
      },
    );
  }
}

/// हाल का एक मैच: तिरछी पट्टी, रंग = नतीजा (जीत सुनहरा, हार नारंगी, बराबर नीला) · @नाम · विषय · स्कोर। छूने पर दोबारा चैलेंज।
class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.h});
  final LiveHistory h;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final (icon, color, word) = switch (h.outcome) {
      LiveOutcome.win => (Icons.emoji_events_rounded, G.gold2, s.t('lv_res_win')),
      LiveOutcome.lose => (Icons.trending_up_rounded, G.orange, s.t('lv_res_lose')),
      LiveOutcome.tie => (Icons.handshake_rounded, G.cyan, s.t('lv_res_tie')),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: CommStrip(
        key: ValueKey('lv_hist_${h.id}'),
        color: color,
        height: Plain.h(50),
        lead: CommHexIcon(icon, color: color, size: 28),
        title: '@${h.otherName}',
        sub: h.title,
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${h.mine} : ${h.theirs}', style: numStyle(16, color: G.lift(color, .2))),
          Text(word, style: TextStyle(fontFamily: 'Mukta', fontSize: 11.5, fontWeight: FontWeight.w800, color: color, height: 1.1)),
        ]),
        onTap: () => startLiveChallenge(context, friend: FriendRow(uid: h.other, username: h.otherName, status: 'ok')),
      ),
    );
  }
}

/// खेल के बाद: "किसी दोस्त को चैलेंज दें" (login, कम-से-कम 3 उत्तर) — वही विषय/टॉपिक पहले से भरा
void offerChallengeAfterGame(BuildContext context, GamePractice session) {
  final st = AppScope.read(context);
  if (!st.cloud.signedIn || !session.spec.track || session.first.length < 3 || session.outcome == null) return;
  final spec = session.spec;
  String? subject, topic;
  if (spec.kind == 'topic' && spec.ref != null) {
    topic = spec.ref;
    subject = st.repo.manifestIfLoaded(spec.exam)?.topicById[spec.ref]?.chapter.subject.id;
  } else if (spec.questions.isNotEmpty) {
    subject = spec.questions.first.subject;
  }
  InviteSnack.show(
    context,
    SnackBar(
      key: const ValueKey('ch_after_game'),
      duration: const Duration(seconds: 7),
      content: Text(st.s.t('lv_after_game')),
      action: SnackBarAction(
        label: st.s.t('lv_after_game_btn'),
        onPressed: () => startLiveChallenge(
          navigatorKey.currentContext ?? context,
          choice: subject == null ? null : LiveChoice(kind: LiveKind.mcq, subject: subject, topic: topic, n: LiveService.of(st.cloud).lastChoice.n),
        ),
      ),
    ),
  );
}

/// सूचना के "स्वीकार करें" / सूचना छूने से ऐप खुला (MainActivity → oprep/device "launch")
Future<void> handleLiveLaunch(String matchId, {required bool accept}) async {
  final c = navigatorKey.currentContext;
  if (c == null) return;
  final st = AppScope.read(c);
  final svc = LiveService.of(st.cloud);
  if (!st.cloud.signedIn) return;
  if (!accept) {
    await Navigator.push(c, page(const PlayFriendsScreen()));
    return;
  }
  final e = await svc.acceptById(matchId);
  final c2 = navigatorKey.currentContext;
  if (c2 == null || !c2.mounted) return;
  if (e != null) {
    errorToast(c2, st.s.t(e), detail: svc.lastErrorDetail);
    await Navigator.push(c2, page(const PlayFriendsScreen()));
    return;
  }
  await Navigator.push(c2, page(LiveMatchScreen(matchId: matchId)));
}
