// v0.3.6 "दोस्तों के साथ खेलें" — अपना अलग पन्ना (निदेशक: कम लिखावट, सुंदर, एक हाथ से आसान)।
// पन्ने पर सिर्फ़: आए न्योते · एक बड़ा बटन "दोस्त को चैलेंज भेजें" · हाल के नतीजे (छोटे)। हर काम popup/bottom-sheet में:
//   भेजना (दोस्त → खेल → विषय → 10/20/30 → भेजें; पिछली पसंद पहले से भरी) · इंतज़ार (2:00 घड़ी + वापस लें) ·
//   न्योता (अवतार, खेल, विषय, प्रश्न-संख्या, बड़ा "स्वीकार करें" / छोटा "अभी नहीं") · नतीजा (मैच-रूम में)।
// पुराना 48 घंटे वाला "बाद में खेलें" हटा दिया गया। सिर्फ़ आपसी मित्र; सिर्फ़ खेल के अंक; कोई सिक्का दाँव पर नहीं।
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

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
import '../widgets/top_banner.dart' show errorToast;
import '../widgets/gfx/game.dart';
import 'arcade.dart' show ArcadeScreen, openArcadeGame;
import 'cloud_ui.dart' show AccountCard, levelRing;
import 'game_practice.dart';
import 'live_match.dart';
import '../widgets/voice_button.dart';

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
  final qs = t == null ? await st.repo.subjectQuestions(exam, sub) : await st.repo.topicQuestions(exam, t);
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
  final pick = await showModalBottomSheet<LiveSendPick>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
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
  final go = await showModalBottomSheet<String>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    builder: (c) => LiveWaitSheet(friend: pick.friend),
  );
  if (!context.mounted) return;
  if (go == 'go') {
    await Navigator.push(context, page(LiveMatchScreen(matchId: liveId(st.cloud.uid ?? '', pick.friend.uid))));
  } else if (go == 'again') {
    // फिर से भेजें — वही पसंद, नया सेट
    final d = await buildLiveDraft(st, pick.choice, svc.seed());
    if (d != null && context.mounted) await _sendAndWait(context, LiveSendPick(pick.friend, d, pick.choice));
  } else {
    await svc.close();
  }
  if (context.mounted) await askNotifyPermission(context);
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
  final s = st.s;
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const ValueKey('nt_ask'),
      title: Text(s.t('nt_ask_t'), style: h2),
      content: Text(s.t('nt_ask_b'), style: body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('nt_ask_later'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(s.t('nt_ask_yes'))),
      ],
    ),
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
              Align(
                alignment: Alignment.centerLeft,
                child: GoldStrip(s.t('lv_send_t'), icon: Icons.sports_kabaddi_rounded, size: 17),
              ),
              const SizedBox(height: 12),
              _crumbs(st),
              const SizedBox(height: 12),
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
      return Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: InkWell(
          key: ValueKey('lv_crumb_$i'),
          borderRadius: BorderRadius.circular(20),
          onTap: i <= step || (i == 3 && _choiceComplete && friend != null) ? () => _go(i) : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: active ? C.tint(color, .22) : C.card2,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: active ? color : C.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(13.5, w: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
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
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              key: ValueKey('lv_friend_${f.uid}'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              accent: friend?.uid == f.uid ? C.notes : null,
              onTap: () => setState(() {
                friend = f;
                step = _choiceComplete ? 3 : 1;
              }),
              child: Row(
                children: [
                  LetterAvatar(name: f.username, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '@${f.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(16, w: FontWeight.w800),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: C.notes),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _kinds(AppState st) {
    final s = st.s;
    Widget tile(LiveKind k) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        key: ValueKey('lv_kind_${k.name}'),
        accent: liveKindColor(k),
        fill: C.tint(liveKindColor(k), k == kind ? .16 : .07),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        onTap: () => setState(() {
          if (k != kind) {
            kind = k;
            level = null;
          }
          step = 2;
        }),
        child: Row(
          children: [
            Icon(liveKindIcon(k), color: liveKindColor(k), size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Text(s.t('lv_kind_${k.name}'), style: ts(16.5, w: FontWeight.w800)),
            ),
            Icon(Icons.chevron_right_rounded, color: liveKindColor(k)),
          ],
        ),
      ),
    );
    return ListView(shrinkWrap: true, children: [for (final k in LiveKind.values) tile(k)]);
  }

  Widget _subjectsStep(AppState st) {
    final s = st.s;
    if (kind != LiveKind.mcq) {
      final levels = liveLevels(kind, st.lang);
      return InfoBox(
        tone: liveKindColor(kind),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final l in levels)
              ListTile(
                key: ValueKey('lv_level_${l.id}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                minTileHeight: 52,
                selected: level == l.id,
                title: Text(levelTitle(l, st.lang), style: ts(15.5, w: FontWeight.w700)),
                trailing: Icon(Icons.chevron_right_rounded, color: liveKindColor(kind)),
                onTap: () => setState(() {
                  level = l.id;
                  step = 3;
                }),
              ),
          ],
        ),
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
              Choice(
                key: ValueKey('lv_subj_${x.id}'),
                label: x.name(st.lang),
                selected: x.id == subject,
                pill: true,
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
          InfoBox(
            tone: C.ol,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  key: const ValueKey('lv_whole_subject'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  minTileHeight: 50,
                  leading: const Icon(Icons.select_all_rounded, color: C.ol),
                  title: Text(s.f('lv_whole', {'s': sb.name(st.lang)}), style: ts(15.5, w: FontWeight.w800)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: C.ol),
                  onTap: () => setState(() {
                    topic = null;
                    step = 3;
                  }),
                ),
                for (final t in sb.topics)
                  if (t.q >= 10)
                    ListTile(
                      key: ValueKey('lv_topic_${t.id}'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      minTileHeight: 48,
                      title: Text(t.name(st.lang), style: ts(14.5, w: FontWeight.w600)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: C.faint),
                      onTap: () => setState(() {
                        topic = t.id;
                        step = 3;
                      }),
                    ),
              ],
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
        const SizedBox(height: 16),
        PrimaryBtn(
          s.t('lv_send_btn'),
          key: const ValueKey('lv_send'),
          icon: Icons.send_rounded,
          color: C.lime,
          onPressed: friend == null || !_choiceComplete || busy ? null : _send,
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
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : .4,
    child: Glass(
      padding: const EdgeInsets.symmetric(vertical: 14),
      accent: selected ? C.gold : null,
      fill: selected ? C.tint(C.gold, .18) : null,
      onTap: enabled ? onTap : null,
      child: Column(
        children: [
          Text('$n', style: numStyle(26, color: selected ? C.gold : C.text)),
          Text(
            label.replaceAll('$n', '').trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ts(12.5, c: C.muted),
          ),
        ],
      ),
    ),
  );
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
    if (l == null) return LetterAvatar(name: widget.name, size: widget.size);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: levelRing(l.$1), width: 2),
      ),
      child: ClipOval(
        child: Integrations.avatar(level: l.$1, size: widget.size - 6, equipped: l.$2.toSet(), animate: false),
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
      Navigator.pop(context, 'go');
    } else if (m.state == 'cancelled') {
      _left = true;
      Navigator.pop(context, 'close');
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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        child: Column(
          key: const ValueKey('lv_wait'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: GoldStrip(s.t('lv_wait_t'), icon: Icons.send_rounded, size: 17),
            ),
            const SizedBox(height: 12),
            InfoBox(
              tone: declined || expired ? C.orange : C.gold,
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: PlayerAvatar(uid: f.uid, name: f.username, size: 72),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '@${f.username}',
                    textAlign: TextAlign.center,
                    style: ts(18, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  if (declined || expired)
                    Text(
                      s.t(declined ? 'lv_declined' : 'lv_unavailable'),
                      key: const ValueKey('lv_wait_msg'),
                      textAlign: TextAlign.center,
                      style: ts(16, w: FontWeight.w700, h: 1.4),
                    )
                  else ...[
                    Text(
                      s.t('lv_waiting'),
                      textAlign: TextAlign.center,
                      style: ts(15, c: C.muted),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
                      key: const ValueKey('lv_wait_clock'),
                      textAlign: TextAlign.center,
                      style: numStyle(48, color: C.gold),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: (left / liveInviteMs).clamp(0, 1), minHeight: 6, color: C.gold, backgroundColor: C.card2),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (declined || expired) ...[
              PrimaryBtn(s.t('lv_again'), key: const ValueKey('lv_again'), icon: Icons.replay_rounded, onPressed: () => Navigator.pop(context, 'again')),
              const SizedBox(height: 8),
              TonalBtn(s.t('close'), color: C.muted, onPressed: () => Navigator.pop(context, 'close')),
            ] else ...[
              TonalBtn(
                s.t('lv_cancel'),
                key: const ValueKey('lv_cancel'),
                color: C.muted,
                icon: Icons.close_rounded,
                onPressed: () async {
                  await svc.cancel();
                  if (context.mounted && !_left) {
                    _left = true;
                    Navigator.pop(context, 'close');
                  }
                },
              ),
            ],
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
    return InfoBox(
      key: ValueKey('lv_inv_${m.id}'),
      tone: C.green,
      padding: EdgeInsets.all(compact ? 12 : 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: compact ? 58 : 68,
                    height: compact ? 58 : 68,
                    child: CircularProgressIndicator(value: (left / liveInviteMs).clamp(0, 1), strokeWidth: 3, color: C.green, backgroundColor: C.card2),
                  ),
                  PlayerAvatar(uid: m.a, name: m.an, size: compact ? 48 : 58, look: look),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.f('lv_inv_from', {'u': m.an}),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ts(compact ? 15.5 : 16.5, w: FontWeight.w800, h: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(liveKindIcon(m.kind), size: 16, color: color),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ts(14, w: FontWeight.w700, c: color),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      s.f('lv_inv_meta', {'k': s.t('lv_kind_${m.kind.name}'), 'n': m.n}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(13, c: C.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    key: ValueKey('lv_accept_${m.id}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: C.green,
                      foregroundColor: C.bg,
                      textStyle: ts(16.5, w: FontWeight.w800),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: onAccept,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(s.t('lv_accept')),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: TextButton(
                    key: ValueKey('lv_later_${m.id}'),
                    onPressed: onLater,
                    child: Text(
                      s.t('lv_later'),
                      style: ts(14.5, w: FontWeight.w700, c: C.muted),
                    ),
                  ),
                ),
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
    return Scaffold(
      appBar: AppBar(title: Text(s.t('ch_title')), actions: const [VoiceReplayButton('live', intro: true), SizedBox(width: 8)]),
      body: !st.cloud.signedIn
          // बिना login: सिर्फ़ सूचना नहीं — वहीं से Google खाता जोड़ें (या "अभी उपलब्ध नहीं" साफ़ दिखे)
          // समीक्षा 06: पहले दो सूचना-डिब्बे और ख़ाली पर्दा — अब क्या मिलेगा + आगे का असली रास्ता
          // (Google से जुड़ें, या ऑनलाइन बंद हो तो साफ़ एक पंक्ति) + तब तक OP आर्केड
          ? ListView(key: const ValueKey('ch_need_login'), padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
              GameCard(
                border: G.special2,
                pad: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.sports_kabaddi_rounded, color: G.special2, size: 26),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.t('ch_out_t'), style: ts(17, w: FontWeight.w800, c: C.text, h: 1.2))),
                    // समीक्षा 08: जो अभी चालू नहीं उस पर हरा ✓ नहीं — ऑनलाइन बंद हो तो छोटा "जल्द"
                    if (!st.cloud.available) ...[const SizedBox(width: 8), OpTag(s.t('soon'), key: const ValueKey('ch_out_soon'), fg: G.special2)],
                  ]),
                  const SizedBox(height: 10),
                  for (final k in ['ch_out_1', 'ch_out_2', 'ch_out_3'])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(children: [
                        const SizedBox(width: 6),
                        Container(width: 6, height: 6, decoration: const BoxDecoration(color: C.muted, shape: BoxShape.circle)),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s.t(k), style: ts(14.5, c: C.text, h: 1.3))),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              if (st.cloud.available)
                const AccountCard(compact: true)
              else
                Row(key: const ValueKey('ch_offline'), children: [
                  const Icon(Icons.cloud_off_rounded, size: 18, color: C.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.t('ch_out_off'), style: small)),
                ]),
              const SizedBox(height: 14),
              GameBtn(
                key: const ValueKey('ch_out_arcade'),
                label: s.t('ch_out_arcade'),
                icon: Icons.sports_esports_rounded,
                kind: GameBtnKind.dark,
                color: G.violet,
                height: 44,
                onTap: () => Navigator.pushReplacement(context, page(const ArcadeScreen())),
              ),
              // ख़ाली पर्दा कम: तब तक सीधे खुलने वाले तीन खेल
              const SizedBox(height: 14),
              Text(s.t('ch_out_try'), style: small),
              const SizedBox(height: 2),
              Wrap(spacing: 8, children: [
                for (final (id, icon) in const [
                  (ArcadeGames.mathRain, Icons.calculate_rounded),
                  (ArcadeGames.fastFire, Icons.bolt_rounded),
                  (ArcadeGames.monsterBattle, Icons.shield_rounded),
                ])
                  ChipX(ArcadeStrings(st.lang == 'en' ? 'en' : 'hi').t('g.$id'), key: ValueKey('ch_out_game_$id'), icon: icon, onTap: () => openArcadeGame(context, id)),
              ]),
            ])
          : ListenableBuilder(
              listenable: svc,
              builder: (c, _) {
                final inv = svc.invites;
                final hist = svc.history;
                return ListView(
                  key: const ValueKey('ch_page'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  children: [
                    if (inv.isNotEmpty)
                      SectionBox(
                        title: s.t('lv_invites'),
                        icon: Icons.mark_email_unread_rounded,
                        tone: C.green,
                        glow: true,
                        child: Column(
                          children: [
                            for (final (k, m) in inv.indexed) ...[
                              if (k > 0) const SizedBox(height: 10),
                              LiveInviteCard(m: m, onAccept: () => acceptLive(context, m), onLater: () => svc.decline(m)),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: Bx.gap),
                    _BigSend(onTap: () => startLiveChallenge(context)),
                    if (hist.isNotEmpty)
                      SectionBox(
                        title: s.t('lv_recent'),
                        icon: Icons.history_rounded,
                        padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
                        child: BoxRows(children: [for (final h in hist.take(10)) _ResultRow(h: h)]),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _BigSend extends StatelessWidget {
  const _BigSend({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Glass(
      key: const ValueKey('ch_new'),
      accent: C.lime,
      glow: true,
      fill: C.tint(C.lime, .10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: C.lime),
            child: const Icon(Icons.sports_kabaddi_rounded, color: C.bg, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(s.t('lv_send_big'), style: ts(19, w: FontWeight.w800, h: 1.25)),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.lime, size: 30),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.h});
  final LiveHistory h;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final (icon, color, word) = switch (h.outcome) {
      LiveOutcome.win => (Icons.emoji_events_rounded, C.gold, s.t('lv_res_win')),
      LiveOutcome.lose => (Icons.trending_up_rounded, C.orange, s.t('lv_res_lose')),
      LiveOutcome.tie => (Icons.handshake_rounded, C.ol, s.t('lv_res_tie')),
    };
    return InkWell(
      key: ValueKey('lv_hist_${h.id}'),
      onTap: () => startLiveChallenge(
        context,
        friend: FriendRow(uid: h.other, username: h.otherName, status: 'ok'),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '@${h.otherName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(15, w: FontWeight.w800),
                  ),
                  Text(
                    h.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(12.5, c: C.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${h.mine} : ${h.theirs}', style: numStyle(17, color: color)),
                Text(
                  word,
                  style: ts(12, w: FontWeight.w700, c: color),
                ),
              ],
            ),
          ],
        ),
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
  final m = ScaffoldMessenger.maybeOf(context);
  m?.showSnackBar(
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
