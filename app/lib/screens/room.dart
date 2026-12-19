import 'dart:async';

import 'package:flutter/services.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../core/room.dart';
import '../core/study_time.dart';
import '../engine/study_pick.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/study_zone.dart' show StudyClock;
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
      if (!mounted) return;
      final r = AppScope.read(context).room;
      // लक्ष्य पूरा → एक बार सूचना (AppState सार/मिशन बनाता है); घड़ी के अंक StudyClock ख़ुद चलाता है
      r.tickClock();
      if (r.active && TickerMode.valuesOf(context).enabled) setState(() {});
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
      const SizedBox(height: 8),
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
      const SizedBox(height: 10),
      _BreakCard(),
      const SizedBox(height: 8),
      // 19 दिसं 2026: पतली आड़ी पट्टी (पहले मोटा InfoBox)
      _SlimRow(
        key: const ValueKey('room_self_row'),
        color: C.notes,
        icon: Icons.book_rounded,
        title: s.f('room_self_row', {'m': st.tracker.selfToday}),
        onTap: () => _selfSheet(context),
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
    void start() {
      st.room.start(minutes * 60);
      if (m != null && sel.isCa) {
        openCa(context, const {'notes': 0, 'ol': 1, 'mcq': 2}[sel.kind] ?? 0);
      } else if (m != null && pick != null) {
        openPick(context, exam, pick, pick.tab);
      }
    }

    return [
      // 19 दिसं 2026 (निदेशक, APK v0.5.0): एक ही पैनल = स्टॉप-वॉच। बंद हो तो इसी में "पहले चुनें कि कितनी देर पढ़ेंगे"
      // (बड़ी हेडिंग, सुनहरे तिरछे आयताकार बटन) और "पढ़ाई शुरू करें"।
      RoomStopwatch(
        goalSec: minutes * 60,
        onStart: start,
        chooser: _DurationPick(
          key: const ValueKey('room_step1'),
          minutes: minutes,
          presets: presets,
          custom: custom,
          label: (p) => p < 60
              ? s.f('rmB_m', {'n': p})
              : (p % 60 == 0 ? s.f('rmB_h', {'n': p ~/ 60}) : (p % 60 == 30 ? s.f('rmB_hh', {'n': p ~/ 60}) : s.f('rmB_hm', {'h': p ~/ 60, 'm': p % 60}))),
          onPick: (p) => setState(() => minutes = p),
          onCustom: () => _customTime(context),
        ),
      ),
      if (what != null) ...[
        const SizedBox(height: 8),
        _SlimBox(
          key: const ValueKey('room_step2'),
          title: s.t('rm_step2'),
          icon: Icons.menu_book_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OpCard(
              key: const ValueKey('room_choice'),
              edge: C.notes.withValues(alpha: .6),
              cut: 7,
              pad: const EdgeInsets.fromLTRB(8, 6, 6, 6),
              onTap: () => _choiceSheet(context),
              child: Row(children: [
                HexIcon(sel.isCa ? Icons.newspaper_rounded : TopicTabs.icons[pick?.tab ?? 0], color: sel.isCa ? C.ca : TopicTabs.colors[pick?.tab ?? 0], size: 28),
                const SizedBox(width: 8),
                Expanded(child: Text(what, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w800, h: 1.25))),
                const SizedBox(width: 6),
                StripGo(color: C.notes, label: s.t('room_change')),
              ]),
            ),
            if (last != null && !sel.isCa && last.id != pick?.topic?.id)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  const Icon(Icons.history_rounded, size: 16, color: C.muted),
                  const SizedBox(width: 6),
                  Expanded(child: Text(s.f('room_last', {'t': last.name(st.lang)}), maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
                  LinkBtn(s.t('room_continue'), color: C.notes, onPressed: () {
                    st.setStudyFinder(exam, sel.copyWith(sub: last.chapter.subject.id, chapter: last.chapter.id, topic: last.id).toJson());
                  }),
                ]),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 6),
      // नियम छोटे में — बिना डिब्बे, एक हल्की पंक्ति (पहले मोटा InfoBox)
      Padding(
        key: const ValueKey('room_limits'),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.info_outline_rounded, size: 15, color: C.muted)),
          const SizedBox(width: 6),
          Expanded(child: Text(s.f('rmB_limits', {'i': StudyTracker.idleLimit.inMinutes}), style: ts(12.5, w: FontWeight.w600, c: C.muted, h: 1.4))),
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

/// सबसे ऊपर (19 दिसं 2026, निदेशक: "सुंदर करना पड़ेगा"): पतली सुनहरी सिक्का-पट्टी — चमकता सिक्का ·
/// "हर 1 मिनट पढ़ाई = 2 सिक्के" · दाएँ तिरछा "कहाँ लगाएँ ›" (सिक्के कहाँ लगाएँ खोलता है)। ऊँचाई 44।
class _RewardCard extends StatelessWidget {
  const _RewardCard();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const shape = SlantBorder(slant: 10, side: BorderSide(color: G.gold2, width: 1.4));
    return Semantics(
      button: true,
      label: '${s.f('room_rate', {'n': CoinRules.studyPerMin})}, ${s.t('room_spend')}',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('room_reward'),
        behavior: HitTestBehavior.opaque,
        onTap: () => openCoinHub(context),
        child: Container(
          height: 44,
          padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
          decoration: ShapeDecoration(
            shape: shape,
            gradient: const LinearGradient(colors: [Color(0xFF4A3300), Color(0xFF2A1D00), Color(0xFF17110A)], stops: [0, .45, 1]),
            shadows: [BoxShadow(color: G.gold2.withValues(alpha: .25), blurRadius: 10)],
          ),
          child: Row(children: [
            const GoldCoin(size: 24),
            const SizedBox(width: 9),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(s.f('room_rate', {'n': CoinRules.studyPerMin}),
                    maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 16, color: G.gold1, height: 1.1)),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: const ShapeDecoration(shape: SlantBorder(slant: 6), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)),
              child: Text('${s.t('rmB_spend')} ›', style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.onGold, height: 1.15)),
            ),
          ]),
        ),
      ),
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
    final exam = st.exam;
    final m = st.examAvailable(exam) ? st.repo.manifestIfLoaded(exam) : null;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    final pick = m == null ? null : sel.resolve(m);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RoomStopwatch(key: const ValueKey('room_running'), goalSec: room.goalSec),
      if (m != null && sel.isCa) ...[
        const SizedBox(height: 8),
        _SlimBox(
          title: s.t('room_now_reading'),
          icon: Icons.menu_book_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CaFinder(m: m, sel: sel, compact: true, onChanged: (v) => st.setStudyFinder(exam, v.toJson())),
            const SizedBox(height: 8),
            OpBtn(label: s.t('room_open_now'), icon: Icons.play_arrow_rounded, kind: OpBtnKind.accent, color: G.notes, onTap: () => openCa(context, const {'notes': 0, 'ol': 1, 'mcq': 2}[sel.kind] ?? 0)),
          ]),
        ),
      ] else if (pick != null) ...[
        const SizedBox(height: 8),
        _SlimBox(
          title: s.t('room_now_reading'),
          icon: Icons.menu_book_rounded,
          tone: C.notes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // v0.3.7: पढ़ाई टैब वाले वही तीन सीधे बटन (नोट्स · वन-लाइनर · MCQ)
            Text(switch (pick.scope) { PickScope.topic => pick.topic!.name(st.lang), PickScope.chapter => pick.chapter!.name(st.lang), PickScope.subject => pick.subject.name(st.lang) },
                maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800, h: 1.25)),
            const SizedBox(height: 8),
            StudyActions(exam: exam, pick: pick, heading: false, onOpened: (i) => st.setStudyFinder(exam, sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i]).toJson())),
          ]),
        ),
      ],
    ]);
  }
}

/// 19 दिसं 2026 (निदेशक, APK v0.5.0): कमरे का एक ही ऊपरी पैनल = स्टॉप-वॉच ("सेल्फ़ स्टडी रूम चालू", MM:SS.cc,
/// लक्ष्य · बचा समय, पतली ProgressHue रेखा) — अलग दूसरी घड़ी नहीं। चालू = हरी किनार, रुकी = नारंगी, बंद = सुनहरी।
/// बंद हो तो [chooser] (कितनी देर) और "पढ़ाई शुरू करें" ([onStart]); चालू हो तो रोकें/जारी रखें · पूरी करें · शून्य करें।
/// अंक [RoomSession.clockMs] से — असली बीता समय (रुकावट घटाकर), इसलिए कमरे के टैब पर भी हर सौवाँ हिस्सा चलता है।
class RoomStopwatch extends StatelessWidget {
  const RoomStopwatch({super.key, required this.goalSec, this.onStart, this.chooser});
  final VoidCallback? onStart;

  /// बंद घड़ी में चुना लक्ष्य (चालू में सत्र का लक्ष्य)
  final int goalSec;
  final Widget? chooser;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final r = st.room;
    final active = r.active;
    final paused = r.paused;
    final goal = active ? r.goalSec : goalSec;
    final tone = !active ? G.gold2 : (paused ? G.orange : G.green);
    Future<void> finish() async {
      final ok = await confirm(context, s.t('room_stop_q'), s.f('room_stop_b', {'t': fmtHM(st, r.clockSec)}), s.t('t8_room_finish'));
      if (!ok || !context.mounted) return;
      final sum = st.finishRoom();
      if (sum != null && context.mounted) showRoomSummary(context, sum);
    }

    Future<void> reset() async {
      final ok = await confirm(context, s.t('t8_room_reset_q'), s.t('t8_room_reset_b'), s.t('t8_room_reset'));
      if (ok && context.mounted) st.room.resetClock();
    }

    final (statusColor, statusText) = !active
        ? (G.gold1, s.t('rmB_idle'))
        : paused
            ? (G.orange, s.t('rmB_paused'))
            : switch (r.status) {
                RoomStatus.green => (C.easy, s.t('room_banner')),
                RoomStatus.yellow => (C.medium, s.t('room_banner')),
                RoomStatus.red => (C.hard, s.t('rs_red')),
              };
    final head = Row(children: [
      if (active && !paused) PulseDot(color: statusColor, size: 9) else Icon(paused ? Icons.pause_circle_filled_rounded : Icons.timer_rounded, size: 17, color: statusColor),
      const SizedBox(width: 8),
      Expanded(child: Text(statusText, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Color.lerp(statusColor, Colors.white, .25), height: 1.15))),
      if (active) OpTag('${(r.progress * 100).floor()}%', fg: tone, size: 12),
    ]);
    final digits = Row(key: const ValueKey('room_digits'), crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: StudyClock(
            size: 32,
            dim: !active,
            minutesOnly: true,
            millis: () => st.room.clockMs,
            seconds: () => st.room.clockSec,
            running: () => st.room.active && !st.room.paused,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        Text(s.f('rmB_goal', {'t': fmtHM(st, goal)}), key: const ValueKey('room_goal'), maxLines: 1, style: ts(13, w: FontWeight.w800, c: C.text, h: 1.25)),
        if (active)
          Text(s.f('rmB_left', {'t': StudyClock.ms(r.remainingSec)}), key: const ValueKey('room_left'), maxLines: 1, style: numStyle(13, color: Color.lerp(tone, Colors.white, .3)!))
        else
          Text(s.t('rmB_ready'), maxLines: 1, style: ts(12, w: FontWeight.w700, c: C.muted, h: 1.25)),
      ]),
    ]);
    Widget btn(String key, IconData icon, String label, GameBtnKind kind, Color? color, VoidCallback? onTap, {bool loop = false}) => Expanded(
          child: GameBtn(key: ValueKey(key), icon: icon, label: label, kind: kind, color: color, height: 40, fontSize: 13.5, loop: loop, onTap: onTap),
        );
    final buttons = !active
        ? Row(children: [btn('room_start', Icons.play_arrow_rounded, s.t('rmB_start'), GameBtnKind.gold, null, onStart, loop: true)])
        : Row(children: [
            paused
                ? btn('room_start', Icons.play_arrow_rounded, s.t('t8_room_resume'), GameBtnKind.gold, null, r.resume, loop: true)
                : btn('room_pause', Icons.pause_rounded, s.t('t8_room_pause'), GameBtnKind.accent, G.orange, r.pause),
            const SizedBox(width: 6),
            btn('room_finish', Icons.flag_rounded, s.t('rmB_finish'), GameBtnKind.dark, G.gold2, finish),
            const SizedBox(width: 6),
            // शून्य करें = सिर्फ़ चिह्न वाला छोटा तिरछा बटन (लाल किनार = ख़तरा), ताकि 320 पर बाकी दो के नाम पूरे दिखें
            _ResetBtn(label: s.t('t8_room_reset'), onTap: reset),
          ]);
    final yellow = active && !paused && r.status == RoomStatus.yellow;
    return OpCard(
      key: const ValueKey('room_clock'),
      edge: tone.withValues(alpha: .85),
      edgeWidth: 1.5,
      glow: active,
      cut: 12,
      pad: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      fill: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.deep(tone, active ? .32 : .22), const Color(0xFF0D1122)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        head,
        const SizedBox(height: 8),
        digits,
        const SizedBox(height: 8),
        _HueLine(value: active ? r.progress : 0),
        if (!active && chooser != null) ...[const SizedBox(height: 10), chooser!],
        if (yellow) ...[
          const SizedBox(height: 6),
          Text(s.f('rs_yellow', {'m': (r.lastAwaySec / 60).ceil()}), style: ts(12.5, w: FontWeight.w700, c: C.medium, h: 1.35)),
        ],
        if (active) ...[
          const SizedBox(height: 5),
          Text(st.tracker.counting ? s.t('rmB_coins_on') : s.t('rmB_coins_hint'), key: const ValueKey('room_coin_hint'), style: ts(12.5, w: FontWeight.w600, c: C.muted, h: 1.35)),
        ],
        const SizedBox(height: 10),
        buttons,
      ]),
    );
  }
}

/// "शून्य करें" — 52×40 तिरछा गहरा बटन, लाल किनार, सिर्फ़ ⟲ चिह्न (नाम semantics/tooltip में)
class _ResetBtn extends StatelessWidget {
  const _ResetBtn({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('room_reset'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: 52,
              height: 48,
              child: Center(
                child: Container(
                  height: 40,
                  decoration: const ShapeDecoration(
                    shape: SlantBorder(slant: 8, side: BorderSide(color: G.red, width: 1.3)),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF222A4D), G.s2]),
                    shadows: [BoxShadow(color: Color(0xFF0B0F22), offset: Offset(0, 3))],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.restart_alt_rounded, size: 21, color: Color(0xFFFF8A8A)),
                ),
              ),
            ),
          ),
        ),
      );
}

/// "पहले चुनें कि कितनी देर पढ़ेंगे" — बड़ी हेडिंग + एक पंक्ति में 5 सुनहरे तिरछे आयताकार बटन (25 · 50 · 90 मि · 2 घं · अपना)
class _DurationPick extends StatelessWidget {
  const _DurationPick({super.key, required this.minutes, required this.presets, required this.custom, required this.label, required this.onPick, required this.onCustom});
  final int minutes;
  final List<int> presets;
  final bool custom;
  final String Function(int) label;
  final ValueChanged<int> onPick;
  final VoidCallback onCustom;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(s.t('rmB_pick_h'), key: const ValueKey('room_pick_h'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18.5, color: G.gold1, height: 1.2)),
      const SizedBox(height: 7),
      Row(children: [
        for (final (i, p) in presets.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(flex: 4, child: _GoldPick(key: ValueKey('room_min_$p'), label: label(p), selected: minutes == p, onTap: () => onPick(p))),
        ],
        const SizedBox(width: 6),
        Expanded(
          flex: 5,
          child: _GoldPick(key: const ValueKey('room_custom'), label: custom ? label(minutes) : s.t('rmB_custom'), icon: custom ? null : Icons.tune_rounded, selected: custom, onTap: onCustom),
        ),
      ]),
    ]);
  }
}

/// सुनहरा तिरछा आयताकार चुनाव-बटन (ओवल नहीं): चुना = सुनहरा भराव, बाकी गहरा + सुनहरी किनार। दिखने में 36, छूने में 44।
class _GoldPick extends StatelessWidget {
  const _GoldPick({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? G.onGold : G.gold1;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            heightFactor: 1,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 7, side: selected ? BorderSide.none : BorderSide(color: G.gold2.withValues(alpha: .7), width: 1.2)),
                gradient: selected
                    ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)
                    : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B2108), Color(0xFF15110A)]),
                shadows: selected ? const [BoxShadow(color: G.goldLip, offset: Offset(0, 2.5))] : null,
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 3)],
                  Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk'], fontWeight: FontWeight.w800, fontSize: 14, color: fg, height: 1.1)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// पतली रंगीन प्रगति-रेखा (ProgressHue: लाल → नारंगी → हरा), 4dp
class _HueLine extends StatelessWidget {
  const _HueLine({required this.value});
  final double value;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 1).toDouble();
    return Container(
      key: const ValueKey('room_hue_line'),
      height: 4,
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10), borderRadius: BorderRadius.circular(2)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: v,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: ProgressHue.gradient(v)),
            borderRadius: BorderRadius.circular(2),
            boxShadow: [BoxShadow(color: ProgressHue.at(v).withValues(alpha: .6), blurRadius: 4)],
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

/// 19 दिसं 2026 (निदेशक): ब्रेक ज़ोन — एक पतली आड़ी पट्टी (ऊँचाई ~52): चित्र · नाम + "5 मिनट के खेल · 1 घंटे में 1 बार"
/// · दाएँ तिरछा "खोलें" (ताला हो तो "42 मि बाद" धुँधला)। संगीत अब नहीं (निदेशक: "सब बेकार है")।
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

    return _SlimRow(
      key: const ValueKey('room_break'),
      color: C.ca,
      lead: const Illo('break', size: 38, radius: 8, border: false),
      title: s.t('break_title'),
      sub: s.t('rmB_break_s'),
      onTap: open,
      trailing: left == null
          ? Container(
              key: const ValueKey('room_break_go'),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: ShapeDecoration(
                shape: const SlantBorder(slant: 6),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(C.ca, Colors.white, .15)!, G.deep(C.ca, .85)]),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.sports_esports_rounded, size: 15, color: Colors.white),
                const SizedBox(width: 4),
                Text(s.t('rmB_break_go'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white, height: 1.15)),
              ]),
            )
          : OpTag(s.f('rmB_break_lock', {'m': left.inMinutes + 1}), key: const ValueKey('room_break_lock'), fg: C.muted, icon: Icons.lock_rounded, size: 12),
    );
  }
}

/// पतली आड़ी पट्टी (कटे कोने, बाईं रंगीन धार): [lead]/[icon] · शीर्षक (+ [sub]) · [trailing] या ›
class _SlimRow extends StatelessWidget {
  const _SlimRow({super.key, required this.color, required this.title, this.sub, this.icon, this.lead, this.trailing, this.onTap});
  final Color color;
  final String title;
  final String? sub;
  final IconData? icon;
  final Widget? lead, trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return OpCard(
      edge: color.withValues(alpha: .55),
      cut: 8,
      pad: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      fill: LinearGradient(colors: [G.deep(color, .30), const Color(0xFF10142A)], stops: const [0, .6]),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(children: [
          lead ?? Icon(icon ?? Icons.circle, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: C.text, h: 1.2)),
              if (sub != null) Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w600, c: Color.lerp(color, Colors.white, .35)!, h: 1.25)),
            ]),
          ),
          const SizedBox(width: 6),
          trailing ?? Icon(Icons.chevron_right_rounded, color: Color.lerp(color, Colors.white, .3)),
        ]),
      ),
    );
  }
}

/// चरण A: पतला गेम-कार्ड (कटे कोने, आधी गद्दी) + ऊपर छोटा रंगीन शीर्षक
class _SlimBox extends StatelessWidget {
  const _SlimBox({super.key, required this.title, required this.child, this.icon, this.tone = C.gold});
  final String title;
  final IconData? icon;
  final Color tone;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final head = Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 5),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 16, color: tone), const SizedBox(width: 6)],
        Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: Color.lerp(tone, Colors.white, .35), height: 1.15))),
      ]),
    );
    return GameCard(
      border: tone.withValues(alpha: .75),
      pad: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [head, child]),
    );
  }
}
