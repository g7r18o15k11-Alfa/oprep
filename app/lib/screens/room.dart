import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../core/room.dart';
import '../engine/study_pick.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/study_zone.dart' show StudyClock;
import '../widgets/topic_picker.dart' show ActionStrip, studyOlCount, studyQCount;
import '../widgets/rewards.dart';
import 'coins_hub.dart' show openCoinHub;
import 'shell.dart';
import 'study_finder.dart';
import 'friends.dart' show TogetherCard, TogetherInviteBanner;

/// सेल्फ़ स्टडी रूम (दौर 2, निदेशक 19 दिसं रात) — ऊपर से नीचे एक तार्किक क्रम, बिना बीच के पन्ने/popup:
/// पतली सिक्का-पट्टी ("हर 1 मिनट = 2 सिक्के") → (1) विषय ▾ · अध्याय ▾ · टॉपिक ▾ (पढ़ाई टैब वाला साझा StudyPicker)
/// → (2) "अभी क्या पढ़ेंगे" (नोट्स पढ़ें · वन-लाइनर दोहराएँ · MCQ से टेस्ट — वही launchers) → (3) सबसे नीचे स्टॉप-वॉच
/// (बड़े सुनहरे अंक, "लक्ष्य · % पूरा", रंग बदलती पट्टी, केवल स्टार्ट · स्टॉप · एंड)।
/// ब्रेक ज़ोन और "अपनी किताब से पढ़ाई जोड़ें" हटे। (2) का कोई भी बटन घड़ी को चलाता है — बंद हो तो शुरू, रुकी हो तो
/// फिर से (पहले रुकी घड़ी के साथ पढ़ने चले जाते थे और ऊपर की घड़ी जमी रहती थी — "जारी रखने के बाद घड़ी नहीं चलती")।
class RoomTab extends StatefulWidget {
  const RoomTab({super.key});
  @override
  State<RoomTab> createState() => RoomTabState();
}

class RoomTabState extends State<RoomTab> {
  /// चुना लक्ष्य (मिनट) — "लक्ष्य 50 मिनट" पंक्ति छूकर बदलें (घड़ी बंद हो तब)
  int minutes = 50;
  static const presets = [25, 50, 90, 120];
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final r = AppScope.read(context).room;
      // लक्ष्य पूरा → एक बार सूचना (AppState सार/मिशन बनाता है); अंक StudyClock ख़ुद हर फ़्रेम चलाता है,
      // यहाँ सिर्फ़ "% पूरा" और रंगीन पट्टी
      r.tickClock();
      if (r.active && !r.paused && TickerMode.valuesOf(context).enabled) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  /// पढ़ने का कोई तरीक़ा खोला — घड़ी बंद हो तो चालू, रुकी हो तो फिर से चलाएँ
  void _clockOn(AppState st) {
    final r = st.room;
    if (!r.active) {
      r.start(minutes * 60);
    } else if (r.paused) {
      r.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final r = st.room;
    final exam = st.exam;
    final available = st.examAvailable(exam);
    final m = available ? st.repo.manifestIfLoaded(exam) : null;
    return ListView(padding: const EdgeInsets.fromLTRB(12, 6, 12, 20), children: [
      TabHeader(title: s.t('room_title'), voiceId: 'room'),
      const SizedBox(height: 2),
      // v0.3.2: मित्र का "साथ पढ़ें" न्योता + चालू साथ-पढ़ाई
      if (st.cloud.social) ...[const TogetherInviteBanner(), const TogetherCard()],
      const _RewardCard(),
      const SizedBox(height: 5),
      if (m == null)
        _NoManifest(exam: exam, available: available, onLoaded: () => setState(() {}))
      else
        ..._pickAndWhat(context, st, m),
      if (!r.active && r.endedRed) ...[
        const SizedBox(height: 5),
        Row(key: const ValueKey('room_red_ended'), crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.timer_off_rounded, color: C.medium.pg, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text(s.t('room_red_ended'), style: ts(12.5, w: FontWeight.w700, c: C.medium, h: 1.35).pg)),
        ]),
      ],
      const SizedBox(height: 6),
      RoomStopwatch(goalSec: minutes * 60, onPickGoal: () => _goalSheet(context)),
    ]);
  }

  /// (1) विषय → अध्याय → टॉपिक और (2) "अभी क्या पढ़ेंगे"
  List<Widget> _pickAndWhat(BuildContext context, AppState st, Manifest m) {
    final s = st.s;
    final exam = st.exam;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    void set(FinderSel v) => st.setStudyFinder(exam, v.toJson());
    final pick = sel.isCa ? null : sel.resolve(m);
    // समीक्षा 13 🟠4: छोटे फ़ोन (ऊँचाई < 760) पर विषय/भाग/टॉपिक एक पंक्ति, "अभी क्या पढ़ेंगे" तीन खाने एक पंक्ति —
    // 360×640 / 320×640 पर भी स्टॉप-वॉच के तीनों बटन बिना स्क्रॉल दिखें
    final compact = MediaQuery.sizeOf(context).height < 760;
    return [
      _SlimBox(
        key: const ValueKey('room_step1'),
        title: compact && !sel.isCa ? null : s.t('rmL_pick_h'),
        icon: Icons.account_tree_rounded,
        tone: G.cyan,
        child: sel.isCa
            ? CaFinder(key: const ValueKey('room_picker'), m: m, sel: sel, compact: true, onChanged: set)
            : StudyPicker(key: const ValueKey('room_picker'), exam: exam, m: m, sel: sel, pick: pick!, onChanged: set, compact: compact),
      ),
      const SizedBox(height: 5),
      _SlimBox(
        key: const ValueKey('room_step2'),
        title: s.t('rmL_what_h'),
        icon: Icons.menu_book_rounded,
        tone: C.notes,
        child: sel.isCa
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: ActionStrip(
                      key: ValueKey('room_ca_${const ['notes', 'ol', 'mcq'][i]}'),
                      icon: TopicTabs.icons[i],
                      color: const [G.notesGo, G.oneLiner, G.mcq][i],
                      label: s.t(const ['st_go_notes', 'st_go_ol', 'st_go_mcq'][i]),
                      main: sel.kind == const ['notes', 'ol', 'mcq'][i],
                      onTap: () {
                        set(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i]));
                        _clockOn(st);
                        openCa(context, i);
                      },
                    ),
                  ),
              ])
            : _WhatStrips(
                key: const ValueKey('room_actions'),
                exam: exam,
                pick: pick!,
                compact: compact,
                onOpened: (i) {
                  set(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i]));
                  _clockOn(st);
                },
              ),
      ),
    ];
  }

  /// "लक्ष्य 50 मिनट" छूने पर (घड़ी बंद हो तब): एक पंक्ति में 4 सुनहरे तिरछे बटन — चुनते ही बंद
  void _goalSheet(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    String label(int p) => p < 60 ? s.f('rmB_m', {'n': p}) : (p % 60 == 0 ? s.f('rmB_h', {'n': p ~/ 60}) : s.f('rmB_hh', {'n': p ~/ 60}));
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
      builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.t('rmL_goal_pick'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18, color: G.gold1, height: 1.2)),
            const SizedBox(height: 8),
            Row(children: [
              for (final (i, p) in presets.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _GoldPick(
                    key: ValueKey('room_min_$p'),
                    label: label(p),
                    selected: minutes == p,
                    onTap: () {
                      Navigator.pop(c);
                      setState(() => minutes = p);
                    },
                  ),
                ),
              ],
            ]),
          ]),
        ),
      );
    },
    );
  }
}

/// "अभी क्या पढ़ेंगे" — केवल तीन तिरछी आड़ी पट्टियाँ (पढ़ाई टैब वाली ActionStrip): नोट्स पढ़ें · वन-लाइनर दोहराएँ ·
/// MCQ से टेस्ट, वही launchers (openPick / showMcqStartSheet; टॉपिक की अपनी सामग्री न हो तो पास का टॉपिक/पूरा भाग)।
/// अगला बाकी क़दम भरा-चमकता; सामग्री न हो = धुँधला + दबाने पर कारण। [onOpened] पहले — घड़ी चलती है, फिर पन्ना।
class _WhatStrips extends StatelessWidget {
  const _WhatStrips({super.key, required this.exam, required this.pick, required this.onOpened, this.compact = false});
  final bool compact;
  final String exam;
  final StudyPick pick;
  final ValueChanged<int> onOpened;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final open = enabledTabs(pick);
    final fb = fallbackTabs(pick);
    bool ok(int i) => open.contains(i) || fb.containsKey(i);
    final t = pick.topic;
    final done = t == null ? const [false, false, false] : pathDone(st.progress, exam, t);
    var main = [0, 1, 2].firstWhere((i) => ok(i) && !done[i], orElse: () => -1);
    if (main < 0) main = [0, 1, 2].firstWhere(ok, orElse: () => -1);
    final ol = open.contains(1) ? studyOlCount(pick) : (fb[1]?.olCount ?? 0);
    final q = open.contains(2) ? studyQCount(pick) : (fb[2]?.chapterQ ?? 0);
    final counts = [done[0] ? '✓' : '', ol > 0 ? '$ol' : '', q > 0 ? '$q' : ''];
    if (compact) {
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              child: _WhatTile(
                key: ValueKey('study_go_${const ['notes', 'ol', 'mcq'][i]}'),
                icon: done[i] ? Icons.check_circle_rounded : TopicTabs.icons[i],
                color: const [G.notesGo, G.oneLiner, G.mcq][i],
                label: s.t(const ['st_go_notes', 'st_go_ol', 'st_go_mcq'][i]),
                count: counts[i],
                main: i == main,
                enabled: ok(i),
                onTap: () => ok(i) ? _go(context, i, open, fb) : toast(context, s.t(disabledReasonKey(pick, i))),
              ),
            ),
          ],
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 3; i++)
        ActionStrip(
          key: ValueKey('study_go_${const ['notes', 'ol', 'mcq'][i]}'),
          icon: done[i] ? Icons.check_circle_rounded : TopicTabs.icons[i],
          color: const [G.notesGo, G.oneLiner, G.mcq][i],
          label: s.t(const ['st_go_notes', 'st_go_ol', 'st_go_mcq'][i]),
          count: counts[i],
          main: i == main,
          enabled: ok(i),
          onTap: () => ok(i) ? _go(context, i, open, fb) : toast(context, s.t(disabledReasonKey(pick, i))),
        ),
    ]);
  }

  void _go(BuildContext context, int i, Set<int> open, Map<int, TabFallback> fb) {
    final st = AppScope.read(context);
    onOpened(i);
    if (open.contains(i)) {
      if (i == 2) {
        showMcqStartSheet(context, exam, pick);
      } else {
        openPick(context, exam, pick, i);
      }
      return;
    }
    final f = fb[i];
    if (f == null) return;
    // खंड K: भाग/विषय वाला रास्ता भी (साझा openTabFallback)
    if (f.nearTopic != null) toast(context, st.s.f('pk_fb_notes_s', {'t': f.nearTopic!.name(st.lang)}));
    openTabFallback(context, exam, pick, i, f);
  }
}

/// समीक्षा 13 🟠4: "अभी क्या पढ़ेंगे" का छोटा खाना (छोटे फ़ोन पर तीनों एक पंक्ति में) — ऊपर आइकन + गिनती,
/// नीचे नाम (2 पंक्ति तक, कटे नहीं)। ActionStrip जैसे रंग: [main] = भरा (अगला क़दम), बाकी गहरा + रंगीन किनार।
class _WhatTile extends StatelessWidget {
  const _WhatTile({super.key, required this.icon, required this.color, required this.label, required this.count, required this.main, required this.enabled, required this.onTap});
  final IconData icon;
  final Color color;
  final String label, count;
  final bool main, enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = color;
    final grad = main
        ? [opShade(c, Colors.white, .12), c, opShade(c, Colors.black, .2)]
        : [G.deep(c, .62), G.deep(c, .38), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)];
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.fromLTRB(9, 5, 8, 6),
            decoration: ShapeDecoration(
              shape: main ? const SlantBorder(slant: 7) : SlantBorder(slant: 7, side: BorderSide(color: c.withValues(alpha: .7), width: 1.2)),
              gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: grad),
              shadows: [OpGlow(color: opShade(c, Colors.black, .55), offset: const Offset(0, 3))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(children: [
                Icon(icon, size: 17, color: main ? Colors.white : G.lift(c, .3)),
                const Spacer(),
                if (count.isNotEmpty) Text(count, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12.5, color: main ? Colors.white : C.hi, height: 1)),
              ]),
              const SizedBox(height: 3),
              FitTwoLines(label,
                  always: true,
                  style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: main ? Colors.white : C.hi, height: 1.12, shadows: const [OpTextGlow(color: Duo(0x66000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)])),
            ]),
          ),
        ),
      ),
    );
  }
}

/// परीक्षा-पैक अभी नहीं आया: लोड हो रहा (छोटा चक्र) / त्रुटि ("दोबारा कोशिश") / इस परीक्षा में सामग्री ही नहीं
class _NoManifest extends StatefulWidget {
  const _NoManifest({required this.exam, required this.available, required this.onLoaded});
  final String exam;
  final bool available;
  final VoidCallback onLoaded;
  @override
  State<_NoManifest> createState() => _NoManifestState();
}

class _NoManifestState extends State<_NoManifest> {
  Future<Manifest>? _f;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (!widget.available) return;
    final f = AppScope.read(context).repo.manifest(widget.exam);
    f.then((_) {
      if (mounted) widget.onLoaded();
    }, onError: (_) {});
    if (_f == null) {
      _f = f; // initState: अभी build नहीं हुआ
    } else {
      setState(() => _f = f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    if (!widget.available) {
      return EmptyNote(s.t('rmL_no_content'), icon: Icons.hourglass_empty_rounded);
    }
    return FutureBuilder<Manifest>(
      future: _f,
      builder: (c, snap) {
        if (snap.hasError) {
          return Row(key: const ValueKey('room_load_err'), children: [
            Expanded(child: Text(s.t('rmL_load_err'), style: ts(13, w: FontWeight.w700, c: C.medium))),
            LinkBtn(s.t('rmL_retry'), color: C.notes, onPressed: _load),
          ]);
        }
        return const SizedBox(height: 60, child: Loading());
      },
    );
  }
}

/// सबसे ऊपर (19 दिसं 2026, निदेशक: "सुंदर करना पड़ेगा"): पतली सुनहरी सिक्का-पट्टी — चमकता सिक्का ·
/// "हर 1 मिनट पढ़ाई = 2 सिक्के" · दाएँ तिरछा "कहाँ लगाएँ ›" (सिक्के कहाँ लगाएँ खोलता है)। ऊँचाई 40।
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
      child: OpGesture(
        key: const ValueKey('room_reward'),
        behavior: HitTestBehavior.opaque,
        onTap: () => openCoinHub(context),
        child: Container(
          height: Plain.h(40),
          padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
          decoration: ShapeDecoration(
            shape: shape,
            gradient: const OpLinear(colors: [Duo(0xFF4A3300, 0xFFFBF2E0, 0xFFFFFFFF), Duo(0xFF2A1D00, 0xFFFBF2E0, 0xFFFFFFFF), Duo(0xFF17110A, 0xFFF4EEE6, 0xFFF3F6FA)], stops: [0, .45, 1]),
            shadows: [OpGlow(color: G.gold2.withValues(alpha: .25), blurRadius: 10)],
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
              decoration: const ShapeDecoration(shape: SlantBorder(slant: 6), gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)),
              child: Text('${s.t('rmB_spend')} ›', style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.onGold, height: 1.15)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// स्टॉप-वॉच (दौर 2, निदेशक): पूरी चौड़ाई, बड़े **सुनहरे** अंक बिना किनार (`MM:SS.mmm`, घंटा 1 घंटे बाद ही) ·
/// एक पंक्ति "लक्ष्य 50 मिनट · 24% पूरा" (घड़ी बंद हो तो छूकर लक्ष्य बदलें) · रंग बदलती ProgressHue पट्टी ·
/// केवल तीन बटन एक पंक्ति में: **स्टार्ट** (बंद → शुरू, रुकी → फिर चले) · **स्टॉप** (रोकें) · **एंड** (सत्र ख़त्म →
/// सार → घड़ी अपने-आप शून्य)। घड़ी और बटनों के बीच और कुछ नहीं लिखा।
/// अंक [RoomSession.clockMs] से — असली बीता समय (रुकावटें घटाकर), हर फ़्रेम।
class RoomStopwatch extends StatelessWidget {
  const RoomStopwatch({super.key, required this.goalSec, this.onPickGoal});

  /// बंद घड़ी में चुना लक्ष्य (चालू में सत्र का अपना लक्ष्य)
  final int goalSec;
  final VoidCallback? onPickGoal;

  /// F1: "लक्ष्य … मिनट" पंक्ति का आसमानी रंग (गहरे पर 4.5:1 से ऊपर)
  static const sky = Duo(0xFF7DD3FC, 0xFF046390, 0xFF1457B8);

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final r = st.room;
    final active = r.active;
    final paused = r.paused;
    final running = active && !paused;
    final goal = active ? r.goalSec : goalSec;
    final pct = active ? (r.progress * 100).floor() : 0;

    void start() => active ? r.resume() : r.start(goalSec);
    Future<void> end() async {
      final sum = st.finishRoom();
      if (sum != null && context.mounted) await showRoomSummary(context, sum);
      // सार दिखा — घड़ी शून्य पर, अगला सत्र नए सिरे से
      st.room.dismissSummary();
    }

    Widget btn(String key, IconData icon, String label, GameBtnKind kind, Color? color, VoidCallback? onTap, {bool loop = false}) => Expanded(
          child: GameBtn(key: ValueKey(key), icon: icon, label: label, kind: kind, color: color, height: 42, fontSize: 15, loop: loop, vivid: Duo.golden || Plain.on, onTap: onTap),
        );

    return Container(
      key: const ValueKey('room_clock'),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: const ShapeDecoration(
        shape: ChamferShape(cut: 12),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF15182C, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF0C0F1E, 0xFFFFFDF6, 0xFFFFFFFF)]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          key: const ValueKey('room_digits'),
          height: 64,
          // F1 (निदेशक, फ़ोन-जाँच 3): चलती घड़ी पर हल्का प्रभाव — पीछे साँस लेती सुनहरी आभा + नीचे धीरे गुज़रती चमक-रेखा
          // (पढ़ाई-क्षेत्र: केवल घड़ी चलते समय, एक ही धीमा लूप; रुकी/बंद घड़ी और "एनिमेशन बंद" पर स्थिर)
          child: _ClockAura(
            running: running,
            child: Center(
              child: StudyClock(
                size: 52,
                dim: !active,
                millis: () => st.room.clockMs,
                running: () => st.room.active && !st.room.paused,
              ),
            ),
          ),
        ),
        Semantics(
          button: !active,
          child: OpGesture(
            key: const ValueKey('room_goal'),
            behavior: HitTestBehavior.opaque,
            onTap: active ? null : onPickGoal,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                // F1 (निदेशक): "लक्ष्य 50 मिनट" आसमानी (sky blue) रंग में
                Flexible(
                  child: Text(s.f('rmL_goal', {'t': fmtHM(st, goal), 'p': pct}),
                      key: const ValueKey('room_goal_text'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(14.5, w: FontWeight.w800, c: running ? RoomStopwatch.sky : RoomStopwatch.sky.withValues(alpha: .85), h: 1.2)),
                ),
                if (!active) DropArrow(icon: Icons.arrow_drop_down_rounded, size: 20, color: RoomStopwatch.sky),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 5),
        _HueLine(value: active ? r.progress : 0),
        const SizedBox(height: 8),
        Row(children: [
          btn('room_start', Icons.play_arrow_rounded, s.t('rmL_start'), GameBtnKind.gold, null, running ? null : start, loop: !running),
          const SizedBox(width: 6),
          btn('room_pause', Icons.pause_rounded, s.t('rmL_stop'), GameBtnKind.accent, G.orange, running ? r.pause : null),
          const SizedBox(width: 6),
          btn('room_finish', Icons.stop_rounded, s.t('rmL_end'), GameBtnKind.accent, G.red, active ? end : null),
        ]),
      ]),
    );
  }
}

/// F1: चलती स्टॉप-वॉच का हल्का प्रभाव — अंकों के पीछे साँस लेती सुनहरी आभा और नीचे बाएँ से दाएँ धीरे गुज़रती पतली
/// चमक-रेखा (एक controller, 2.8 s)। [running] false या GfxScope.still → केवल [child]।
class _ClockAura extends StatefulWidget {
  const _ClockAura({required this.running, required this.child});
  final bool running;
  final Widget child;
  @override
  State<_ClockAura> createState() => _ClockAuraState();
}

class _ClockAuraState extends State<_ClockAura> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
  bool _still = false;

  void _sync() {
    if (widget.running && !_still) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = GfxScope.still(context);
    _sync();
  }

  @override
  void didUpdateWidget(_ClockAura old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.running || _still || Plain.on) return widget.child;
    return Stack(fit: StackFit.expand, children: [
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(child: CustomPaint(key: const ValueKey('room_clock_aura'), painter: _AuraPainter(_c))),
        ),
      ),
      widget.child,
    ]);
  }
}

class _AuraPainter extends CustomPainter {
  _AuraPainter(this.t) : super(repaint: t);
  final Animation<double> t;
  @override
  void paint(Canvas canvas, Size s) {
    final v = t.value;
    // साँस: 0 → 1 → 0
    final b = v < .5 ? v * 2 : (1 - v) * 2;
    final c = Offset(s.width / 2, s.height / 2);
    final r = Rect.fromCenter(center: c, width: s.width * .62, height: s.height * .9);
    canvas.drawRect(
      r,
      Paint()
        ..color = G.gold2.withValues(alpha: .06 + .10 * b)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 + 8 * b),
    );
    // नीचे गुज़रती पतली चमक-रेखा
    final w = s.width * .22;
    final x = -w + (s.width + w) * v;
    final y = s.height - 3;
    final line = Rect.fromLTWH(x, y, w, 2);
    canvas.drawRect(
      line,
      Paint()
        ..shader = OpLinear(colors: [G.gold1.withValues(alpha: 0), G.gold1.withValues(alpha: .85), G.gold1.withValues(alpha: 0)]).createShader(line),
    );
  }

  @override
  bool shouldRepaint(_AuraPainter o) => false;
}

/// रंग बदलती प्रगति-पट्टी (ProgressHue: लाल → नारंगी → हरा), 8dp, तिरछे सिरे
class _HueLine extends StatelessWidget {
  const _HueLine({required this.value});
  final double value;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 1).toDouble();
    return Container(
      key: const ValueKey('room_hue_line'),
      height: 8,
      decoration: ShapeDecoration(color: C.hi.withValues(alpha: .10), shape: const SlantBorder(slant: 4)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: v,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 4),
            gradient: OpLinear(colors: ProgressHue.gradient(v)),
            shadows: [OpGlow(color: ProgressHue.at(v).withValues(alpha: .6), blurRadius: 5)],
          ),
        ),
      ),
    );
  }
}

/// सुनहरा तिरछा आयताकार चुनाव-बटन (ओवल नहीं): चुना = सुनहरा भराव, बाकी गहरा + सुनहरी किनार। दिखने में 36, छूने में 44।
class _GoldPick extends StatelessWidget {
  const _GoldPick({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? G.onGold : G.gold1;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: Plain.h(44)),
          child: Center(
            heightFactor: 1,
            child: Container(
              height: Plain.h(36),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 7, side: selected ? BorderSide.none : BorderSide(color: G.gold2.withValues(alpha: .7), width: 1.2)),
                gradient: selected
                    ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)
                    : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF2B2108, 0xFFF9F2E1, 0xFFF3F6FA), Duo(0xFF15110A, 0xFFF3EFE7, 0xFFF3F6FA)]),
                shadows: selected ? const [OpGlow(color: G.goldLip, offset: Offset(0, 2.5))] : null,
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols'], fontWeight: FontWeight.w800, fontSize: 14, color: fg, height: 1.1)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// टाइमर ख़त्म/रुका — सार (f6): मिनट · सिक्के · टॉपिक (✓✓✓) · सरप्राइज़ बक्सा (कभी-कभी) · "+5 मिनट और" / "अगला टॉपिक"
Future<void> showRoomSummary(BuildContext context, RoomSummary sum) {
  final st = AppScope.read(context);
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
    barrierColor: const Duo(0xCC05070B, 0xCC05070B, 0xCCF3F6FA),
    builder: (c) {
      final s = AppScope.of(c).s;
      return RewardPanel(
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
            decoration: BoxDecoration(color: C.tint(C.gold, .14), borderRadius: opRadius(12), border: Border.all(color: C.gold.withValues(alpha: .6))),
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
            // दौर 2: तिरछा आयताकार (गोल/ओवल बटन नहीं)
            child: GameBtn(key: const ValueKey('room_plus5'), label: s.t('rmL_plus5'), kind: GameBtnKind.dark, color: C.ol, height: 42, fontSize: 14, onTap: () {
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
    );
    },
  );
}

/// चरण A: पतला गेम-कार्ड (कटे कोने, आधी गद्दी) + ऊपर छोटा रंगीन शीर्षक
class _SlimBox extends StatelessWidget {
  const _SlimBox({super.key, required this.title, required this.child, this.icon, this.tone = C.gold});

  /// null = शीर्षक-पंक्ति नहीं (छोटे फ़ोन पर विषय-चुनाव, जहाँ खानों के अपने लेबल हैं)
  final String? title;
  final IconData? icon;
  final Color tone;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final head = Padding(
      padding: const EdgeInsets.only(top: 1, bottom: 3),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 16, color: Plain.title(tone)), const SizedBox(width: 6)],
        Flexible(child: Text(title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14.5, color: Plain.title(G.lift(tone, .35)), height: 1.15))),
      ]),
    );
    return GameCard(
      border: tone.withValues(alpha: .75),
      pad: const EdgeInsets.fromLTRB(10, 3, 10, 5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [if (title != null) head else const SizedBox(height: 4), child]),
    );
  }
}
