import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../core/room.dart';
import '../core/study_time.dart';
import '../engine/study_pick.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/rewards.dart';
import 'coins_hub.dart' show openCoinHub;
import 'shell.dart';
import 'study_finder.dart';
import 'friends.dart' show TogetherCard, TogetherInviteBanner;

/// स्टडी रूम (REPORT §6.3, f5, निदेशक): पहले इनाम ("हर 1 मिनट पढ़ाई = 2 सिक्के" + सिक्कों से क्या मिलेगा),
/// फिर कितनी देर (chips), फिर वही विषय → भाग → टॉपिक चुनाव (पढ़ाई टैब वाला), "पिछली बार … जारी रखें" छोटा सुझाव,
/// मुख्य बटन, और सीमाएँ आख़िर में छोटे में (3 मिनट न छुएँ तो गिनती रुकती है)। टाइमर ख़त्म → सार-popup।
class RoomTab extends StatefulWidget {
  const RoomTab({super.key});
  @override
  State<RoomTab> createState() => RoomTabState();
}

class RoomTabState extends State<RoomTab> {
  /// चुना समय (मिनट)
  int minutes = 50;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && AppScope.read(context).room.active && TickerMode.valuesOf(context).enabled) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final r = st.room;
    // v0.3.6 (निदेशक): हर हिस्सा अपने डिब्बे में · क़दम 1 कितनी देर · क़दम 2 क्या पढ़ेंगे (एक पंक्ति) · शुरू।
    // पढ़ाई के आँकड़े मेरी प्रगति में, "अभी पढ़ रहे" साथी में, सिक्कों से क्या मिलेगा "सिक्के कहाँ लगाएँ" में।
    return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
      TabHeader(title: s.t('room_title'), voiceId: 'room'),
      const SizedBox(height: 4),
      // v0.3.2: मित्र का "साथ पढ़ें" न्योता + चालू साथ-पढ़ाई ("आप 25 मि · राहुल 22 मि 🟢")
      if (st.cloud.signedIn) ...[const TogetherInviteBanner(), const TogetherCard()],
      const _RewardCard(),
      if (r.active) _Running(room: r) else ..._setup(context),
      if (!r.active && r.lastSummary != null) ...[const SizedBox(height: 12), _SummaryCard(summary: r.lastSummary!)],
      if (!r.active && r.endedRed) ...[
        const SizedBox(height: 12),
        // v0.3.7 (निदेशक): साफ़ पढ़ने लायक — अपने डिब्बे में, बड़े सफ़ेद अक्षर
        InfoBox(
          key: const ValueKey('room_red_ended'),
          tone: C.medium,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.timer_off_rounded, color: C.medium, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('room_red_ended'), style: ts(15, w: FontWeight.w700, c: C.text, h: 1.4))),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      _BreakCard(),
      const SizedBox(height: 10),
      InfoBox(
        key: const ValueKey('room_self_row'),
        onTap: () => _selfSheet(context),
        child: Row(children: [
          const HexIcon(Icons.book_rounded, color: C.notes, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(s.f('room_self_row', {'m': st.tracker.selfToday}), style: ts(14.5, w: FontWeight.w700, h: 1.3))),
          const Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
    ]);
  }

  /// "अपनी किताब से पढ़ाई" — सूची + जोड़ें (नीचे से शीट)
  void _selfSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121722),
      builder: (c) => SafeArea(
        child: Builder(builder: (c) {
          final st = AppScope.of(c);
          final s = st.s;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.t('self_study'), style: ts(19, w: FontWeight.w800, c: C.gold)),
              const SizedBox(height: 4),
              Text(s.t('self_study_s'), style: small),
              const SizedBox(height: 10),
              if (st.tracker.selfStudy.isEmpty)
                EmptyNote(s.t('self_none'), icon: Icons.book_outlined)
              else
                for (final e in st.tracker.selfStudy.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Box(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Row(children: [
                        const Icon(Icons.book_rounded, color: C.muted, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(e.note.isEmpty ? s.t('self_study') : e.note, style: body, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        Text('${e.minutes} ${s.t('min')}', style: numStyle(14, color: C.muted)),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: C.faint),
                          onPressed: () => st.tracker.removeSelfStudy(e),
                        ),
                      ]),
                    ),
                  ),
              const SizedBox(height: 6),
              TonalBtn(s.t('self_add_t'), key: const ValueKey('room_self_add'), color: C.notes, icon: Icons.add_rounded, onPressed: () => _addSelf(c)),
            ]),
          );
        }),
      ),
    );
  }

  List<Widget> _setup(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    final exam = st.exam;
    String label(int m) => m < 60 ? s.f('n_min', {'n': m}) : (m % 60 == 0 ? s.f('n_hours', {'n': m ~/ 60}) : s.f('n_hours_half', {'n': m ~/ 60}));
    const presets = [25, 50, 90, 120];
    final custom = !presets.contains(minutes);
    final m = st.examAvailable(exam) ? st.repo.manifestIfLoaded(exam) : null;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    final pick = m == null ? null : sel.resolve(m);
    final last = _lastTopic(st);
    final kindLabel = s.t(const {'notes': 'pk_tab_notes', 'ol': 'pk_tab_ol', 'mcq': 'pk_tab_mcq'}[sel.kind] ?? 'pk_tab_notes');
    final what = m == null
        ? null
        : sel.isCa
            ? '${s.t('ca_title')} · $kindLabel'
            : pick == null
                ? null
                : '${switch (pick.scope) { PickScope.topic => pick.topic!.name(st.lang), PickScope.chapter => pick.chapter!.name(st.lang), PickScope.subject => pick.subject.name(st.lang) }}\n${pick.subject.name(st.lang)} · $kindLabel';
    return [
      SectionBox(
        key: const ValueKey('room_step1'),
        title: s.t('room_step1'),
        icon: Icons.timer_rounded,
        tone: C.ol,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in presets) ChipX(label(p), key: ValueKey('room_min_$p'), color: C.ol, selected: minutes == p, onTap: () => setState(() => minutes = p)),
          ChipX(custom ? label(minutes) : s.t('room_custom'), key: const ValueKey('room_custom'), icon: Icons.tune_rounded, color: C.ol, selected: custom, onTap: () => _customTime(context)),
        ]),
      ),
      if (what != null)
        SectionBox(
          key: const ValueKey('room_step2'),
          title: s.t('room_step2'),
          icon: Icons.menu_book_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InfoBox(
              key: const ValueKey('room_choice'),
              tone: C.notes,
              onTap: () => _choiceSheet(context),
              child: Row(children: [
                HexIcon(sel.isCa ? Icons.newspaper_rounded : TopicTabs.icons[pick?.tab ?? 0], color: sel.isCa ? C.ca : TopicTabs.colors[pick?.tab ?? 0], size: 34),
                const SizedBox(width: 10),
                Expanded(child: Text(what, maxLines: 3, style: ts(15, w: FontWeight.w800, h: 1.3))),
                const SizedBox(width: 6),
                Text(s.t('room_change'), style: ts(14, w: FontWeight.w800, c: C.notes)),
                const Icon(Icons.chevron_right_rounded, color: C.notes),
              ]),
            ),
            if (last != null && !sel.isCa && last.id != pick?.topic?.id)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  const Icon(Icons.history_rounded, size: 18, color: C.muted),
                  const SizedBox(width: 6),
                  Expanded(child: Text(s.f('room_last', {'t': last.name(st.lang)}), maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
                  LinkBtn(s.t('room_continue'), color: C.notes, onPressed: () {
                    st.setStudyFinder(exam, sel.copyWith(sub: last.chapter.subject.id, chapter: last.chapter.id, topic: last.id).toJson());
                  }),
                ]),
              ),
          ]),
        ),
      // v0.3.8 (निदेशक): आड़ी stopwatch जैसी घड़ी — शुरू · रोकें · पूरी करें · शून्य करें
      RoomStopwatch(
        goalLabel: label(minutes),
        onStart: () {
          st.room.start(minutes * 60);
          if (m != null && sel.isCa) {
            openCa(context, const {'notes': 0, 'ol': 1, 'mcq': 2}[sel.kind] ?? 0);
          } else if (m != null && pick != null) {
            openPick(context, exam, pick, pick.tab);
          }
        },
      ),
      const SizedBox(height: 8),
      InfoBox(
        key: const ValueKey('room_limits'),
        // v0.3.7 (निदेशक): बटन के नीचे का पाठ साफ़ दिखे — सफ़ेद, 13.5
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.info_outline_rounded, size: 18, color: C.text)),
          const SizedBox(width: 8),
          Expanded(child: Text(s.f('room_limits', {'i': StudyTracker.idleLimit.inMinutes}), style: ts(13.5, w: FontWeight.w600, c: C.text, h: 1.45))),
        ]),
      ),
    ];
  }

  /// "बदलें" — वही विषय → भाग → टॉपिक चुनाव और पढ़ने का तरीक़ा (पढ़ाई टैब के साथ साझा चुनाव)
  void _choiceSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121722),
      builder: (c) => SafeArea(
        child: Builder(builder: (c) {
          final st = AppScope.of(c);
          final s = st.s;
          final exam = st.exam;
          final m = st.repo.manifestIfLoaded(exam);
          if (m == null) return const SizedBox(height: 120, child: Loading());
          final sel = FinderSel.fromJson(st.studyFinder[exam]);
          void set(FinderSel v) => st.setStudyFinder(exam, v.toJson());
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.t('room_step2'), style: ts(19, w: FontWeight.w800, c: C.gold)),
              const SizedBox(height: 10),
              if (sel.isCa) CaFinder(m: m, sel: sel, compact: true, onChanged: set) else StudyPicker(exam: exam, m: m, sel: sel, pick: sel.resolve(m), onChanged: set),
              const SizedBox(height: 12),
              Text(s.t('room_how_read'), style: ts(14.5, w: FontWeight.w800)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, k) in const ['notes', 'ol', 'mcq'].indexed)
                  ChipX(s.t(const ['pk_tab_notes', 'pk_tab_ol', 'pk_tab_mcq'][i]),
                      key: ValueKey('room_kind_$k'), icon: TopicTabs.icons[i], color: TopicTabs.colors[i], selected: sel.kind == k, onTap: () => set(sel.copyWith(kind: k))),
              ]),
              const SizedBox(height: 14),
              PrimaryBtn(s.t('ok'), key: const ValueKey('room_choice_ok'), onPressed: () => Navigator.pop(c)),
            ]),
          );
        }),
      ),
    );
  }

  Topic? _lastTopic(AppState st) {
    final lt = st.progress.lastTopic;
    final parts = lt?.split('|');
    if (parts == null || parts.length < 2 || parts[0] != st.exam) return null;
    return st.repo.manifestIfLoaded(parts[0])?.topicById[parts[1]];
  }

  Future<void> _customTime(BuildContext context) async {
    final s = AppScope.read(context).s;
    var h = minutes ~/ 60, mm = (minutes % 60) ~/ 5 * 5;
    final r = await showDialog<int>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          Widget stepper(String label, int v, int max, int step, ValueChanged<int> on) => Expanded(
                child: Column(children: [
                  Text(label, style: small),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    IconButton(onPressed: v - step < 0 ? null : () => set(() => on(v - step)), icon: const Icon(Icons.remove_circle_outline_rounded, color: C.ol)),
                    Text('$v', style: numStyle(26)),
                    IconButton(onPressed: v + step > max ? null : () => set(() => on(v + step)), icon: const Icon(Icons.add_circle_outline_rounded, color: C.ol)),
                  ]),
                ]),
              );
          return AlertDialog(
            title: Text(s.t('room_custom'), style: h2),
            content: Row(children: [stepper(s.t('hours'), h, 8, 1, (v) => h = v), stepper(s.t('minutes'), mm, 55, 5, (v) => mm = v)]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: Text(s.t('cancel'), style: const TextStyle(color: C.muted))),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.bg),
                onPressed: h * 60 + mm < 5 ? null : () => Navigator.pop(c, h * 60 + mm),
                child: Text(s.t('ok'), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
    if (r != null && mounted) setState(() => minutes = r);
  }

  void _addSelf(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    final mins = TextEditingController();
    final note = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('self_add_t'), style: h2),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: mins, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(hintText: s.t('self_minutes'), suffixText: s.t('min'))),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: InputDecoration(hintText: s.t('self_note'))),
          const SizedBox(height: 8),
          Text(s.t('self_study_s'), style: small),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(s.t('cancel'), style: const TextStyle(color: C.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.bg),
            onPressed: () {
              final m = int.tryParse(mins.text) ?? 0;
              if (m > 0 && m <= 720) st.tracker.addSelfStudy(m, note.text);
              Navigator.pop(c);
            },
            child: Text(s.t('add'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

/// सबसे ऊपर: "हर 1 मिनट पढ़ाई = 2 सिक्के" (पहले इनाम) + "सिक्के कहाँ लगाएँ ›" (v0.3.6: चार खाने "सिक्के कहाँ लगाएँ" में)
class _RewardCard extends StatelessWidget {
  const _RewardCard();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Glass(
      key: const ValueKey('room_reward'),
      chamfer: true,
      accent: C.gold,
      glow: true,
      fill: const Color(0xFF241D0E),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      onTap: () => openCoinHub(context),
      child: Row(children: [
        const Icon(Icons.toll_rounded, color: C.gold, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.f('room_rate', {'n': CoinRules.studyPerMin}), style: ts(18, w: FontWeight.w800, c: C.gold, h: 1.2)),
            Text('${s.t('room_spend')} ›', style: ts(13, w: FontWeight.w800, c: C.goldLight, h: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({required this.room});
  final RoomSession room;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final (color, label) = switch (room.status) {
      RoomStatus.green => (C.easy, s.t('rs_green')),
      RoomStatus.yellow => (C.medium, s.f('rs_yellow', {'m': (room.lastAwaySec / 60).ceil()})),
      RoomStatus.red => (C.hard, s.t('rs_red')),
    };
    final exam = st.exam;
    final m = st.examAvailable(exam) ? st.repo.manifestIfLoaded(exam) : null;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    final pick = m == null ? null : sel.resolve(m);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RoomStopwatch(
        key: const ValueKey('room_running'),
        status: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            PulseDot(color: room.paused ? C.medium : color),
            const SizedBox(width: 10),
            Expanded(child: Text(room.paused ? s.t('t8_room_paused') : label, style: ts(14.5, w: FontWeight.w700, c: C.text, h: 1.35))),
          ]),
          const SizedBox(height: 4),
          Text(st.tracker.counting ? s.t('room_counting') : s.t('room_not_counting'), style: ts(13, c: C.text, h: 1.4)),
        ]),
      ),
      if (m != null && sel.isCa)
        SectionBox(
          title: s.t('room_now_reading'),
          icon: Icons.menu_book_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CaFinder(m: m, sel: sel, compact: true, onChanged: (v) => st.setStudyFinder(exam, v.toJson())),
            const SizedBox(height: 10),
            PrimaryBtn(s.t('room_open_now'), icon: Icons.play_arrow_rounded, onPressed: () => openCa(context, const {'notes': 0, 'ol': 1, 'mcq': 2}[sel.kind] ?? 0)),
          ]),
        )
      else if (pick != null)
        SectionBox(
          title: s.t('room_now_reading'),
          icon: Icons.menu_book_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // v0.3.7: पढ़ाई टैब वाले वही तीन सीधे बटन (नोट्स · वन-लाइनर · MCQ)
            Text(switch (pick.scope) { PickScope.topic => pick.topic!.name(st.lang), PickScope.chapter => pick.chapter!.name(st.lang), PickScope.subject => pick.subject.name(st.lang) },
                maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w800, h: 1.25)),
            const SizedBox(height: 10),
            StudyActions(exam: exam, pick: pick, heading: false, onOpened: (i) => st.setStudyFinder(exam, sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i]).toJson())),
          ]),
        ),
    ]);
  }
}

/// v0.3.8 (निदेशक): आड़ी stopwatch — बड़े अंक HH:MM:SS (इस सत्र में ऐप की study screens पर असली पढ़ाई), लक्ष्य की
/// पतली पट्टी, और चार साफ़ बटन: शुरू करें / जारी रखें · रोकें · पढ़ाई पूरी करें · शून्य करें (पूछकर)।
/// टाइमर बंद हो तो [onStart] से शुरू होता है (चुने मिनट)।
class RoomStopwatch extends StatelessWidget {
  const RoomStopwatch({super.key, this.onStart, this.goalLabel, this.status});
  final VoidCallback? onStart;
  final String? goalLabel;

  /// चालू घड़ी के नीचे की हालत (🟢/🟡, गिनती चल रही है या नहीं)
  final Widget? status;

  static String hms(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, x = sec % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(x)}';
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final r = st.room;
    final active = r.active;
    final paused = r.paused;
    final sec = r.studiedSec;
    final goal = active ? fmtHM(st, r.goalSec) : (goalLabel ?? '');
    Future<void> finish() async {
      final ok = await confirm(context, s.t('room_stop_q'), s.f('room_stop_b', {'t': fmtHM(st, r.studiedSec)}), s.t('t8_room_finish'));
      if (!ok || !context.mounted) return;
      final sum = st.finishRoom();
      if (sum != null && context.mounted) showRoomSummary(context, sum);
    }

    Future<void> reset() async {
      final ok = await confirm(context, s.t('t8_room_reset_q'), s.t('t8_room_reset_b'), s.t('t8_room_reset'));
      if (ok && context.mounted) st.room.resetClock();
    }

    return SectionBox(
      key: const ValueKey('room_clock'),
      title: s.t('t8_room_clock_h'),
      icon: Icons.timer_rounded,
      tone: C.ol,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // बड़े अंक — गहरे खाने में, सुनहरी किनारी
        Container(
          key: const ValueKey('room_digits'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1218),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Bx.edge(C.gold), width: 1.6),
          ),
          child: Row(children: [
            Icon(paused ? Icons.pause_circle_filled_rounded : Icons.timer_rounded, color: paused ? C.medium : (active ? C.ol : C.muted), size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(hms(sec), maxLines: 1, style: numStyle(40, color: active ? C.text : C.muted).copyWith(letterSpacing: 1)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(s.f('t8_room_goal', {'t': goal, 'p': (r.progress * 100).floor()}), style: ts(13.5, w: FontWeight.w700, c: C.text, h: 1.3))),
        ]),
        const SizedBox(height: 6),
        HudBar(value: active ? r.progress : 0, segments: 12, color: C.ol, height: 8),
        if (status != null) ...[const SizedBox(height: 10), status!],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _ClockBtn(
              key: const ValueKey('room_start'),
              icon: Icons.play_arrow_rounded,
              label: s.t(paused ? 't8_room_resume' : 't8_room_start'),
              color: C.lime,
              filled: true,
              onTap: !active ? onStart : (paused ? r.resume : null),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _ClockBtn(key: const ValueKey('room_pause'), icon: Icons.pause_rounded, label: s.t('t8_room_pause'), color: C.medium, onTap: active && !paused ? r.pause : null)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _ClockBtn(key: const ValueKey('room_finish'), icon: Icons.flag_rounded, label: s.t('t8_room_finish'), color: C.gold, onTap: active ? finish : null)),
          const SizedBox(width: 8),
          Expanded(child: _ClockBtn(key: const ValueKey('room_reset'), icon: Icons.restart_alt_rounded, label: s.t('t8_room_reset'), color: C.hard, onTap: active ? reset : null)),
        ]),
      ]),
    );
  }
}

/// घड़ी का एक बटन (आइकन + पाठ, ≥ 52 dp; बंद = धुँधला)
class _ClockBtn extends StatelessWidget {
  const _ClockBtn({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.filled = false});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final fg = filled && on ? C.bg : (on ? C.text : C.faint);
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: on ? 1 : .45,
        child: Material(
          color: filled && on ? color : Color.alphaBlend(color.withValues(alpha: on ? .16 : .06), C.boxFill),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? color : C.fieldLine, width: 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 22, color: filled && on ? C.bg : color),
                  const SizedBox(width: 6),
                  Flexible(child: Text(label, maxLines: 2, textAlign: TextAlign.center, style: ts(14.5, w: FontWeight.w800, c: fg, h: 1.2))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// रुकने के बाद Room टैब में छोटा सार-कार्ड (popup बंद करने पर भी दिखे; ✕ से हटे)
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final RoomSummary summary;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final coins = st.coinsBetween(summary.startMs, summary.endMs);
    return Glass(
      accent: C.ol,
      child: Row(children: [
        const Illo('reward', size: 48, radius: 10),
        const SizedBox(width: 12),
        Expanded(
          child: Text(s.f('room_last_sum', {'m': summary.studiedSec ~/ 60, 'c': coins, 't': summary.topics.length}), style: ts(14, w: FontWeight.w700, h: 1.35)),
        ),
        IconButton(tooltip: s.t('close'), onPressed: st.room.dismissSummary, icon: const Icon(Icons.close_rounded, color: C.muted)),
      ]),
    );
  }
}

/// टाइमर ख़त्म/रुका — सार (f6): मिनट · सिक्के · टॉपिक (✓✓✓) · सरप्राइज़ बक्सा (कभी-कभी) · "+5 मिनट और" / "अगला टॉपिक"
Future<void> showRoomSummary(BuildContext context, RoomSummary sum) {
  final st = AppScope.read(context);
  final s = st.s;
  final coins = st.coinsBetween(sum.startMs, sum.endMs);
  final mins = sum.studiedSec ~/ 60;
  final topics = [
    for (final k in sum.topics)
      if (k.split('|').length == 2) st.repo.manifestIfLoaded(k.split('|')[0])?.topicById[k.split('|')[1]],
  ].whereType<Topic>().toList();
  final next = topics.isEmpty ? null : nextTopicInChapter(topics.last);
  st.fb.complete();
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xCC05070B),
    builder: (c) => RewardPanel(
      color: C.ol,
      stars: 0,
      children: [
        const Center(child: Breathe(child: Icon(Icons.emoji_events_rounded, color: C.gold, size: 48))),
        const SizedBox(height: 4),
        Text(sum.reached ? s.f('room_done_t', {'m': mins}) : s.f('room_stop_t', {'m': mins}),
            key: const ValueKey('room_summary'), textAlign: TextAlign.center, style: ts(22, w: FontWeight.w800, c: C.gold, h: 1.25)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: StatTile(value: '$mins', label: s.t('sum_minutes'), color: C.ol)),
          const SizedBox(width: 8),
          Expanded(child: StatTile(value: '+$coins', label: s.t('sum_coins'), color: C.gold)),
          const SizedBox(width: 8),
          Expanded(child: StatTile(value: '${topics.length}', label: s.t('sum_topics'), color: C.notes)),
        ]),
        if (topics.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(s.t('sum_read_today'), style: ts(13, c: C.muted, w: FontWeight.w700)),
          for (final t in topics.take(4))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Expanded(child: Text(t.name(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700))),
                for (final (i, d) in pathDone(st.progress, st.exam, t).indexed)
                  Padding(
                    padding: const EdgeInsets.only(left: 3),
                    child: Icon(d ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 16, color: d ? PathTicks.colors[i] : C.faint),
                  ),
              ]),
            ),
        ],
        if (sum.surprise > 0) ...[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('surprise'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: C.tint(C.gold, .14), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.gold.withValues(alpha: .6))),
            child: Row(children: [
              const Illo('surprise', size: 52, radius: 10, border: false),
              const SizedBox(width: 10),
              Expanded(child: Text(s.f('surprise_t', {'n': sum.surprise}), style: ts(14.5, w: FontWeight.w800, c: C.gold, h: 1.3))),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: TonalBtn(s.t('room_plus5'), key: const ValueKey('room_plus5'), color: C.ol, icon: Icons.add_rounded, onPressed: () {
              Navigator.pop(c);
              st.room.dismissSummary();
              st.room.start(5 * 60);
            }),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PrimaryBtn(next != null ? s.t('rw_next_topic') : s.t('ok'), key: const ValueKey('room_next'), onPressed: () {
              Navigator.pop(c);
              st.room.dismissSummary();
              if (next != null) {
                final p = StudyPick(subject: next.chapter.subject, chapter: next.chapter, topic: next, scope: PickScope.topic, tab: 0);
                final open = enabledTabs(p);
                final tab = open.isEmpty ? 2 : open.first;
                st.setStudyFinder(st.exam, FinderSel.of(StudyPick(subject: p.subject, chapter: p.chapter, topic: next, scope: PickScope.topic, tab: tab)).toJson());
                openPick(context, st.exam, p, tab);
              }
            }),
          ),
        ]),
      ],
    ),
  );
}

/// v0.3.7 (निदेशक): ब्रेक ज़ोन — सुनहरी पट्टी वाला अपना डिब्बा, साफ़ बटन (ताला हो तो कितनी देर बाद खुलेगा)
class _BreakCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final left = st.room.breakLockLeft();
    void open() {
      final l = st.room.breakLockLeft();
      if (l != null) {
        toast(context, s.f('break_locked', {'m': l.inMinutes + 1}));
        return;
      }
      // ताला खुलते ही (screen खुलते समय) — बीच में बंद करके दोबारा नहीं खुलेगा; ब्रेक में न पढ़ाई-समय, न सिक्के
      st.room.openBreak();
      Navigator.push(context, page(Builder(builder: (c) => Integrations.breakZoneScreen(c, lang: st.lang, onExit: () => Navigator.pop(c)))));
    }

    return SectionBox(
      key: const ValueKey('room_break'),
      title: s.t('break_title'),
      icon: Icons.free_breakfast_rounded,
      tone: C.ca,
      margin: EdgeInsets.zero,
      onTap: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Illo('break', size: 56, radius: 12, border: false),
          const SizedBox(width: 12),
          Expanded(child: Text(s.t('break_s'), style: ts(14.5, w: FontWeight.w700, c: C.text, h: 1.4))),
        ]),
        const SizedBox(height: 10),
        left == null
            ? TonalBtn(s.t('t7_break_go'), key: const ValueKey('room_break_go'), color: C.ca, icon: Icons.sports_esports_rounded, onPressed: open)
            : InfoBox(
                tone: C.muted,
                child: Row(children: [
                  const Icon(Icons.lock_rounded, color: C.text, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.f('break_locked', {'m': left.inMinutes + 1}), style: ts(14, w: FontWeight.w700, c: C.text, h: 1.35))),
                ]),
              ),
      ]),
    );
  }
}
