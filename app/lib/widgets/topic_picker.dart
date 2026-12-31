// "एक टॉपिक, तीन तरीक़े" — साझा UI (पढ़ाई टैब + स्टडी रूम + पढ़ते समय की टिकी पट्टी)। REPORT §5, §12.5।
// क्रम हमेशा: dropdown (1-2-3) → टैब → chip → मुख्य बटन। माता-पिता और बच्चा कभी एक-से नहीं दिखते।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/topic_trend.dart';
import '../engine/qfilter.dart';
import '../engine/study_pick.dart';
import '../content/feeds.dart';
import '../content/label_en.dart';
import '../screens/current_affairs.dart';
import '../screens/launchers.dart';
import '../screens/notes.dart';
import '../screens/oneliners.dart';
import '../screens/mcq_setup.dart';
import '../screens/alfa_soon.dart';
import '../screens/study_finder.dart' show FinderSel;
import '../screens/shell.dart' show HomeShell, HomeShellState;
import '../screens/test_runner.dart';
import '../screens/topic_trend.dart';
import 'common.dart';
import 'q_tools.dart';
import 'gfx/game.dart';
import 'premium_gate.dart' show ProLockStrip, ProLockTag, pickName, pickOpen, topicShowsLock;

/// पढ़ाई टैब का हिस्सा (v0.3.7, निदेशक): एक ही डिब्बा — क़दम 1 (विषय ▾ · भाग ▾ · टॉपिक ▾) और उसी के अंदर
/// तीन बटन: नोट्स · वन-लाइनर · MCQ। अलग टॉपिक-कार्ड ("पढ़ो → याद करो → परखो", स्तर-चुनाव) नहीं;
/// कठिनाई और प्रश्नों की गिनती MCQ दबाने के बाद की शीट में।
class StudyFinder extends StatelessWidget {
  const StudyFinder({super.key, required this.exam, required this.m, this.notice});
  final String exam;
  final Manifest m;

  /// दौर 2: STEP 2 के नीचे एक पट्टी ("इस परीक्षा के ALFA नोट्स जल्द आ रहे हैं"); null = नहीं
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    void set(FinderSel v) => st.setStudyFinder(exam, v.toJson());
    // v0.3.2: "करंट अफ़ेयर्स" भी एक विषय — भाग = साप्ताहिक अंक, टॉपिक = ख़बरों का विषय
    // चरण A (मॉकअप ③): डिब्बा नहीं — STEP 1 "नीचे से चुनें" + पतली तिरछी पट्टियाँ, सुनहरी रेखा, STEP 2 + तीन आड़ी पट्टियाँ
    if (sel.isCa) {
      return Column(key: const ValueKey('study_step1'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GoldStepBox(key: const ValueKey('study_step1_box'), children: [
          StepHead(step: 'STEP 1', title: s.t('st_step1')),
          CaFinder(key: const ValueKey('finder_picker'), m: m, sel: sel, onChanged: set),
        ]),
      ]);
    }
    final pick = sel.resolve(m);
    // दौर 3 (निदेशक फ़ोन-जाँच, 20 दिसं): STEP 1 पूरा एक स्थायी सुनहरी बॉर्डर वाले कटे-कोने डिब्बे में, STEP 2 के सारे चरण
    // दूसरे वैसे ही डिब्बे में (पहली बार के आवाज़-मार्गदर्शन के सुनहरे घेरे जैसा); बीच में थोड़ी जगह
    return Column(key: const ValueKey('study_step1'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GoldStepBox(key: const ValueKey('study_step1_box'), children: [
        StepHead(step: 'STEP 1', title: s.t('st_step1')),
        StudyPicker(key: const ValueKey('finder_picker'), exam: exam, m: m, sel: sel, pick: pick, onChanged: set),
      ]),
      SizedBox(height: GoldStepBox.gap),
      GoldStepBox(key: const ValueKey('study_step2_box'), children: [
        StudyActions(
          key: const ValueKey('study_actions'),
          exam: exam,
          pick: pick,
          notice: notice,
          divider: false,
          onOpened: (i) => set(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i])),
        ),
      ]),
    ]);
  }
}

/// दौर 3 (निदेशक फ़ोन-जाँच, 20 दिसं): पढ़ाई टैब के STEP 1 / STEP 2 का स्थायी सुनहरा डिब्बा — कटे कोने (ओवल नहीं), सुनहरी
/// 2dp बॉर्डर + हल्की चमक, जैसा पहली बार के आवाज़-मार्गदर्शन का सुनहरा घेरा। स्थिर (कोई लूप नहीं — पढ़ाई-क्षेत्र शांत)।
class GoldStepBox extends StatelessWidget {
  const GoldStepBox({super.key, required this.children});
  final List<Widget> children;

  /// दो डिब्बों के बीच की जगह
  static double get gap => Plain.on ? 6 : 8;
  static const border = 2.0;

  @override
  Widget build(BuildContext context) => Container(
        padding: Plain.on ? const EdgeInsets.fromLTRB(8, 0, 8, 2) : const EdgeInsets.fromLTRB(10, 2, 10, 4),
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 12, side: Plain.on ? const BorderSide(color: Plain.edge) : const BorderSide(color: G.gold2, width: border)),
          gradient: const OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFF1E1A12, 0xFFF2EFE9, 0xFFFFFFFF), Duo(0xFF12152A, 0xFFFFFDF6, 0xFFFFFFFF)]),
          shadows: [OpGlow(color: G.gold2.withValues(alpha: .38), blurRadius: 9)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
      );
}

/// दौर 2 (निदेशक, 20 दिसं): "इस परीक्षा के ALFA नोट्स जल्द आ रहे हैं" — एक पतली तिरछी पट्टी (बंद करने वाला ✕ नहीं)
class AlfaSoonStrip extends StatelessWidget {
  const AlfaSoonStrip(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('alfa_soon_strip'),
        padding: const EdgeInsets.only(bottom: 6),
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.fromLTRB(12, 5, 14, 5),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 8, side: BorderSide(color: G.gold2.withValues(alpha: .75), width: 1.2)),
            gradient: const OpLinear(colors: [Duo(0xFF3A2C0C, 0xFFF9F2E1, 0xFFF3F6FA), Duo(0xFF181A26, 0xFFFFFDF6, 0xFFFFFFFF)], stops: [0, .7]),
          ),
          child: Row(children: [
            const Icon(Icons.hourglass_top_rounded, size: 17, color: G.gold1),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: G.gold1, height: 1.2)),
            ),
          ]),
        ),
      );
}

/// v0.3.7: छोटी सुनहरी उप-हेडिंग (डिब्बे के अंदर)
class SubStrip extends StatelessWidget {
  const SubStrip(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.centerLeft, child: GoldStrip(text, icon: icon, size: 14.5));
}

/// v0.3.7 (निदेशक): तीन सीधे बटन — नोट्स पढ़ें · वन-लाइनर याद करें · MCQ से परखें।
/// अगला क़दम (जो अभी बाकी है) भरा और चमकता; बाकी दो रंगीन किनारे वाले। सामग्री न हो = धुँधला + कारण।
class StudyActions extends StatelessWidget {
  const StudyActions({super.key, required this.exam, required this.pick, this.onOpened, this.heading = true, this.notice, this.divider = true, this.trend = true});

  /// सबसे ऊपर "एग्ज़ाम ट्रेंड एंड एनालिसिस" (निदेशक, 26 दिसं 2026): छात्र पहले देखे कि इस टॉपिक से क्या और कितना पूछा गया। उसी पन्ने के अंदर false।
  final bool trend;

  /// STEP 2 शीर्षक के ऊपर सुनहरी रेखा (पढ़ाई टैब के डिब्बे में false — डिब्बे की बॉर्डर ही काफ़ी)
  final bool divider;
  final String exam;
  final StudyPick pick;
  final String? notice;

  /// बटन दबा (चुना तरीक़ा याद रखने के लिए)
  final ValueChanged<int>? onOpened;
  final bool heading;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final open = enabledTabs(pick);
    final fb = fallbackTabs(pick);
    bool ok(int i) => open.contains(i) || fb.containsKey(i);
    final t = pick.topic;
    final done = t == null ? const [false, false, false] : pathDone(st.progress, exam, t);
    var main = -1;
    for (var i = 0; i < 3; i++) {
      if (ok(i) && !done[i]) {
        main = i;
        break;
      }
    }
    if (main < 0) main = [0, 1, 2].firstWhere(ok, orElse: () => -1);
    final ol = open.contains(1) ? studyOlCount(pick) : (fb[1]?.olCount ?? 0);
    final q = open.contains(2) ? studyQCount(pick) : (fb[2]?.chapterQ ?? 0);
    final subs = [
      s.t(open.contains(0) || fb.containsKey(0) ? 'pk_tab_notes_s' : (pick.scope == PickScope.topic ? 'pk_no_notes' : 'pk_no_notes_part')),
      ol > 0 ? s.f('t7_n_ol', {'n': ol}) : s.t('pk_no_ol'),
      q > 0 ? s.f('t7_n_q', {'n': q}) : s.t('pk_no_mcq'),
    ];
    final labels = [s.t('st_go_notes'), s.t('st_go_ol'), s.t('st_go_mcq')];
    final counts = [done[0] ? '✓' : '', ol > 0 ? '$ol' : '', q > 0 ? '$q' : ''];
    final mistakes = t == null ? 0 : st.progress.openMistakes(exam).where((m) => m.topic == t.id).length;
    final mcq = open.contains(2);
    final locked = !pickOpen(pick);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (heading) ...[
        if (divider) const GoldDivider(margin: EdgeInsets.fromLTRB(4, 10, 4, 2)),
        StepHead(step: 'STEP 2', title: s.t('st_step2'), hint: s.t('st_step2_hint')),
      ],
      if (notice != null) AlfaSoonStrip(notice!),
      // खंड H: Direct APK — बंद टॉपिक/भाग पर ताला दिखे (छूने पर वही एक ताले-पन्ना)
      if (locked) Padding(padding: const EdgeInsets.only(bottom: 6), child: ProLockStrip(what: pickName(pick))),
      // विश्लेषण सबके लिए खुला (ताला नहीं): इसी पर नोट, वन-लाइनर और MCQ बने हैं
      if (trend && TopicTrends.has(exam))
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: ActionStrip(
            key: const ValueKey('study_go_trend'),
            icon: Icons.insights_rounded,
            color: G.violet,
            label: s.t('tt_title'),
            semantic: s.t('tt_btn_s'),
            onTap: () => Navigator.push(context, page(TopicTrendScreen(exam: exam, pick: pick))),
          ),
        ),
      for (var i = 0; i < 3; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: ValueListenableBuilder<Object?>(
            valueListenable: launching,
            builder: (context, busy, _) => ActionStrip(
              key: ValueKey('study_go_${const ['notes', 'ol', 'mcq'][i]}'),
              icon: locked ? Icons.lock_rounded : (done[i] ? Icons.check_circle_rounded : TopicTabs.icons[i]),
              color: const [G.notesGo, G.oneLiner, G.mcq][i],
              label: labels[i],
              count: counts[i],
              semantic: subs[i],
              main: i == main,
              enabled: ok(i),
              busy: i == 2 && busy == 'study_mcq',
              onTap: () => ok(i) ? _go(context, i, fb) : (i < 2 ? openAlfaSoon(context, exam, i, pick: pick) : toast(context, s.t(disabledReasonKey(pick, i)))),
            ),
          ),
        ),
      // ग़लत सवाल = असली लाल बटन, लगातार चमक (ख़तरे वाली बात)
      if (mcq && mistakes > 0)
        GameBtn(
          key: const ValueKey('study_retry'),
          label: s.f('st_retry', {'n': mistakes}),
          kind: GameBtnKind.danger,
          loop: true,
          height: Plain.h(40),
          onTap: () => startTest(context, () => Launch.weak(st, exam, t!.id)),
        ),
      // दौर 2: "किस तरह के सवाल?" / "और विकल्प" हटे — प्रकार और गिनती अब साझा MCQ-सेटअप में ही
      if (mcq && pick.scope == PickScope.chapter)
        GameBtn(
          key: const ValueKey('study_boss'),
          label: s.t('pk_boss'),
          icon: Icons.local_fire_department_rounded,
          kind: GameBtnKind.dark,
          color: G.orange,
          height: Plain.h(38),
          fontSize: 13,
          onTap: () => startTest(context, () => Launch.boss(st, exam, pick.chapter!)),
        ),
    ]);
  }

  void _go(BuildContext context, int i, Map<int, TabFallback> fb) {
    final st = AppScope.read(context);
    onOpened?.call(i);
    final open = enabledTabs(pick);
    if (open.contains(i)) {
      if (i == 2) {
        showMcqStartSheet(context, exam, pick);
      } else {
        openPick(context, exam, pick, i);
      }
      return;
    }
    // v0.3.2: टॉपिक की अपनी सामग्री नहीं — पास वाले टॉपिक के नोट्स / पूरे भाग (या विषय) के वन-लाइनर-प्रश्न (कुछ गढ़ा नहीं)
    final f = fb[i];
    if (f == null) return;
    if (f.nearTopic != null) toast(context, st.s.f('pk_fb_notes_s', {'t': f.nearTopic!.name(st.lang)}));
    openTabFallback(context, exam, pick, i, f);
  }
}

/// चरण A: पढ़ने के तरीक़े की आड़ी तिरछी पट्टी (38dp, छूने में 44) — बाएँ आइकन + नाम, दाएँ गिनती; अपना रंग।
/// [main] = अगला क़दम: पूरा भरा + लगातार चमक (स्क्रीन का एक ही लूप-बटन)। बंद = धुँधला (दबाने पर कारण)।
class ActionStrip extends StatelessWidget {
  const ActionStrip({super.key, required this.icon, required this.color, required this.label, required this.onTap, this.count = '', this.semantic, this.main = false, this.enabled = true, this.busy = false});
  final IconData icon;
  final Color color;
  final String label, count;
  final String? semantic;
  final bool main, enabled, busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 10);
    final c = color;
    final grad = main
        ? [opShade(c, Colors.white, .12), c, opShade(c, Colors.black, .2)]
        : [G.deep(c, .62), G.deep(c, .38), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)];
    Widget body = Container(
      height: Plain.on ? 30 : 38,
      padding: const EdgeInsets.fromLTRB(14, 0, 16, 0),
      decoration: ShapeDecoration(
        shape: main ? shape : SlantBorder(slant: 10, side: BorderSide(color: c.withValues(alpha: .7), width: 1.2)),
        gradient: OpLinear(colors: grad, stops: main ? const [0, .5, 1] : const [0, .45, 1]),
        shadows: [OpGlow(color: opShade(c, Colors.black, .55), offset: const Offset(0, 3)), if (main) OpGlow(color: c.withValues(alpha: .35), blurRadius: 12)],
      ),
      child: Row(children: [
        busy
            ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(key: const ValueKey('study_busy'), strokeWidth: 2.2, color: main ? Colors.white : c))
            : Icon(icon, size: 19, color: main ? Colors.white : G.lift(c, .3)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: main ? Colors.white : C.hi, height: 1.1, shadows: const [OpTextGlow(color: Duo(0x66000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)])),
        ),
        if (count.isNotEmpty) Text(count, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 13, color: main ? Colors.white : C.hi, height: 1)),
      ]),
    );
    if (main && enabled) body = ShimmerSweep(period: const Duration(milliseconds: 2800), strength: .4, shape: shape, child: body);
    return Semantics(
      button: true,
      enabled: enabled,
      label: semantic == null ? label : '$label. $semantic',
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: Plain.on ? 32 : 44), child: Center(heightFactor: 1, child: body)),
        ),
      ),
    );
  }
}

/// 1. विषय ▾  2. भाग ▾  /  3. टॉपिक ▾  — भाग 1 ही हो तो छिपा; भाग न हों तो सिर्फ़ विषय
class StudyPicker extends StatelessWidget {
  const StudyPicker({super.key, required this.exam, required this.m, required this.sel, required this.pick, required this.onChanged, this.compact = false});
  final String exam;
  final Manifest m;
  final FinderSel sel;
  final StudyPick pick;
  final ValueChanged<FinderSel> onChanged;

  /// समीक्षा 13 🟠4 (रूम, छोटे फ़ोन): तीनों चुनाव **एक पंक्ति** में (विषय · भाग · टॉपिक, टॉपिक दुगुना चौड़ा),
  /// नाम 2 पंक्ति तक — ताकि 640 ऊँचाई पर भी स्टॉप-वॉच का "स्टार्ट" पर्दे में रहे। वही keys, वही शीटें।
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.lang;
    final subject = SlimPickField(
      key: const ValueKey('finder_subject'),
      label: s.t('pk_f_subject'),
      color: G.cyan,
      value: pick.subject.name(lang),
      onTap: () => _pickSubject(context),
    );
    // दौर 2 (निदेशक, 20 दिसं): हर परीक्षा में **तीनों** बटन (विषय · भाग · टॉपिक) — 1 भाग हो या भाग/टॉपिक हों ही नहीं
    // (NTPC/SSC GD), बटन ग़ायब नहीं: 1 भाग = वही नाम; 0 = फीका "पूरा विषय" + छूने पर साफ़ कारण
    final none = pick.noChapters;
    final part = SlimPickField(
      key: const ValueKey('finder_part'),
      label: s.t('pk_f_part'),
      color: G.violet,
      value: none ? s.t('pk_whole_subject') : (pick.allPartsView ? s.t('pk_all_parts') : (pick.chapter ?? pick.topic?.chapter)?.name(lang) ?? s.t('pk_whole_subject')),
      enabled: !none,
      onTap: none ? () => toast(context, s.t('kq_no_topics_soon')) : () => _pickPart(context),
    );
    final topic = SlimPickField(
      key: const ValueKey('finder_topic'),
      label: s.t('pk_f_topic'),
      color: G.orange,
      value: pick.scope == PickScope.topic ? pick.topic!.name(lang) : s.t(none ? 'pk_whole_subject' : 'pk_whole_part'),
      enabled: !none,
      onTap: none ? () => toast(context, s.t('kq_no_topics_soon')) : () => showTopicSheet(context, exam: exam, m: m, sel: sel, pick: pick, onPick: onChanged),
    );
    if (compact) {
      final topicVal = pick.scope == PickScope.topic ? pick.topic!.name(lang) : s.t(none ? 'pk_whole_subject' : 'pk_whole_part_short');
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: MiniPickField(key: const ValueKey('finder_subject'), label: subject.label, value: subject.value, color: subject.color, onTap: subject.onTap)),
          const SizedBox(width: 4),
          Expanded(child: MiniPickField(key: const ValueKey('finder_part'), label: part.label, value: part.value, color: part.color, enabled: part.enabled, onTap: part.onTap)),
          const SizedBox(width: 4),
          Expanded(flex: 2, child: MiniPickField(key: const ValueKey('finder_topic'), label: topic.label, value: topicVal, color: topic.color, enabled: topic.enabled, onTap: topic.onTap)),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      subject,
      part,
      topic,
    ]);
  }

  void _pickSubject(BuildContext context) => pickStudySubject(context, m: m, sel: sel, current: pick.subject.id, onChanged: onChanged);

  void _pickPart(BuildContext context) {
    final st = AppScope.read(context);
    final s = st.s;
    final sub = pick.subject;
    final rec = pick.recOnly;
    _sheet(context, s.t('pk_part_l'), (c) => [
          if (rec && sub.recBasis == 'topic')
            _SheetRow(
              title: s.t('pk_all_parts'),
              icon: Icons.track_changes_rounded,
              selected: pick.allPartsView,
              onTap: () {
                Navigator.pop(c);
                onChanged(sel.copyWith(chapter: allParts, clearTopic: true));
              },
            ),
          for (final (i, ch) in chaptersFor(sub, recOnly: rec).indexed)
            _SheetRow(
              n: i + 1,
              title: ch.name(st.lang),
              meta: [
                s.f('pk_n_topics', {'n': ch.topics.length}),
                if (chapterNotesProgress(st.progress, exam, ch).$2 > 0)
                  s.f('pk_read_of', {'a': chapterNotesProgress(st.progress, exam, ch).$1, 'b': chapterNotesProgress(st.progress, exam, ch).$2}),
              ].join(' · '),
              hot: rec && ch.rec != null,
              selected: !pick.allPartsView && ch == pick.chapter,
              onTap: () {
                Navigator.pop(c);
                onChanged(sel.copyWith(chapter: ch.id, clearTopic: true));
              },
            ),
        ]);
  }
}

/// चरण A: पतली (36dp) तिरछी चुनाव-पट्टी — बाएँ रंगीन किनार, अंदर छोटा रंगीन लेबल + मान + ▾ (छूने की जगह 44dp)
class SlimPickField extends StatelessWidget {
  const SlimPickField({super.key, required this.label, required this.value, required this.color, this.onTap, this.enabled = true});
  final String label, value;
  final Color color;
  final VoidCallback? onTap;

  /// false = फीका (सामग्री नहीं) — बटन फिर भी दिखे, छूने पर कारण
  final bool enabled;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: enabled,
        label: '$label: $value',
        excludeSemantics: true,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Opacity(opacity: enabled ? 1 : .5, child: SizedBox(
            height: Plain.h(44),
            child: Center(
              child: Container(
                height: Plain.h(36),
                decoration: ShapeDecoration(
                  // लाइट: हल्के डिब्बे के भीतर हल्की पट्टी, इसलिए गहरी रंगीन किनार
                  shape: SlantBorder(slant: 8, both: false, side: Duo.golden ? BorderSide(color: color, width: 1.2) : BorderSide.none),
                  gradient: OpLinear(colors: [G.deep(color, .30), G.s1], stops: const [0, .5]),
                ),
                child: Row(children: [
                  Container(width: 4, color: color),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 50,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11.5, color: color, height: 1)),
                      ),
                    ),
                  ),
                  Expanded(
                    child: FitTwoLines(value, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi, height: 1.1)),
                  ),
                  DropArrow(icon: Icons.arrow_drop_down_rounded, color: color, size: 24),
                  const SizedBox(width: 10),
                ]),
              ),
            ),
          )),
        ),
      );
}

/// समीक्षा 13: StudyPicker(compact) का एक खाना — ऊपर छोटा रंगीन लेबल + ▾, नीचे मान (2 पंक्ति तक, कटे नहीं;
/// बहुत लम्बा हो तभी "…")। तिरछा आयत, बाएँ रंगीन किनार; छूने की ऊँचाई ≥ 44।
class MiniPickField extends StatelessWidget {
  const MiniPickField({super.key, required this.label, required this.value, required this.color, this.onTap, this.enabled = true});
  final String label, value;
  final Color color;
  final VoidCallback? onTap;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: enabled,
        label: '$label: $value',
        excludeSemantics: true,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Opacity(
            opacity: enabled ? 1 : .5,
            child: Container(
              constraints: BoxConstraints(minHeight: Plain.h(46)),
              padding: const EdgeInsets.fromLTRB(9, 4, 6, 5),
              decoration: ShapeDecoration(
                shape: const SlantBorder(slant: 6, both: false),
                gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(color, .34), G.s1]),
              ),
              foregroundDecoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 3))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Row(children: [
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 11, color: color, height: 1.1)))),
                  DropArrow(icon: Icons.arrow_drop_down_rounded, color: color, size: 16),
                ]),
                FitTwoLines(value, always: true, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: C.hi, height: 1.12)),
              ]),
            ),
          ),
        ),
      );
}

/// "विषय चुनें" शीट — सबसे ऊपर "करंट अफ़ेयर्स" (नया अंक हो तो "नया अंक"), फिर पैक के विषय
void pickStudySubject(BuildContext context, {required Manifest m, required FinderSel sel, required String current, required ValueChanged<FinderSel> onChanged}) {
  final st = AppScope.read(context);
  final s = st.s;
  final b = st.feeds.ca;
  _sheet(context, s.t('pk_subject_l'), (c) => [
        if (b != null)
          _SheetRow(
            key: const ValueKey('subj_row_ca'),
            title: s.t('ca_title'),
            icon: Icons.newspaper_rounded,
            meta: s.f('ca_subject_meta', {'a': caIssueLabel(b.issue.label, st.lang), 'n': b.cards.length}),
            badge: caIssueIsNew(st, b) ? s.t('ca_new_issue') : null,
            selected: current == caSubjectId,
            onTap: () {
              Navigator.pop(c);
              onChanged(sel.copyWith(sub: caSubjectId, clearChapter: true, clearTopic: true));
            },
          ),
        for (final x in m.subjects)
          _SheetRow(
            key: ValueKey('subj_row_${x.id}'),
            title: x.name(st.lang),
            meta: [
              if (x.chapters.isNotEmpty) s.f('pk_n_topics', {'n': x.topics.length}),
              if (x.q > 0) s.f('n_q', {'n': x.q}),
            ].join(' · '),
            selected: x.id == current,
            onTap: () {
              Navigator.pop(c);
              onChanged(sel.copyWith(sub: x.id, clearChapter: true, clearTopic: true));
            },
          ),
      ]);
}

/// टॉपिक ▾ की शीट: 🎯 सिर्फ़ ज़रूरी · क्रम-संख्या वाली पंक्तियाँ (✓ / 🔴 / 🔥) · "पूरा भाग" · पहचान-सूची
Future<void> showTopicSheet(BuildContext context,
    {required String exam, required Manifest m, required FinderSel sel, required StudyPick pick, required ValueChanged<FinderSel> onPick}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
    builder: (c) => _TopicSheet(exam: exam, m: m, sel: sel, pick: pick, onPick: (v) {
      Navigator.pop(c);
      onPick(v);
    }),
  );
}

class _TopicSheet extends StatefulWidget {
  const _TopicSheet({required this.exam, required this.m, required this.sel, required this.pick, required this.onPick});
  final String exam;
  final Manifest m;
  final FinderSel sel;
  final StudyPick pick;
  final ValueChanged<FinderSel> onPick;
  @override
  State<_TopicSheet> createState() => _TopicSheetState();
}

class _TopicSheetState extends State<_TopicSheet> {
  late FinderSel sel = widget.sel;
  String q = '';

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pick = sel.resolve(widget.m);
    final sub = pick.subject;
    final topics = topicsFor(sub, pick.chapter, recOnly: pick.recOnly);
    final open = st.progress.openMistakes(widget.exam);
    final shown = q.isEmpty ? topics : topics.where((t) => t.name(st.lang).toLowerCase().contains(q.toLowerCase())).toList();
    final title = pick.allPartsView ? s.t('pk_all_parts') : (pick.chapter?.name(st.lang) ?? sub.name(st.lang));
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text(s.f('pk_pick_topic_t', {'p': title}), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(18, w: FontWeight.w800, c: C.gold)),
        ),
        if (recAvailable(sub))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Container(
              decoration: BoxDecoration(color: C.tint(C.physical, .12), borderRadius: opRadius(12), border: Border.all(color: C.physical.withValues(alpha: .5))),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SwitchRow(
                key: const ValueKey('rec_switch'),
                icon: Icons.track_changes_rounded,
                color: C.physical,
                title: s.t('pk_rec_only'),
                sub: s.t(sub.recBasis == 'chapter' ? 'pk_rec_only_ch' : 'pk_rec_only_s'),
                value: pick.recOnly,
                onChanged: (v) => setState(() => sel = sel.copyWith(mode: v ? 'rec' : 'full', clearTopic: true, clearChapter: !v && sel.chapter == allParts)),
              ),
            ),
          ),
        if (topics.length > 14)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              decoration: InputDecoration(hintText: s.t('pk_search'), prefixIcon: const Icon(Icons.search_rounded, color: C.muted)),
              onChanged: (v) => setState(() => q = v.trim()),
            ),
          ),
        Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 4, 8, 8), children: [
            for (final t in shown)
              _TopicRow(
                n: (pick.chapter?.topics ?? topics).indexOf(t) + 1,
                t: t,
                marks: marksFor(st.progress, widget.exam, t, open: open),
                selected: pick.scope == PickScope.topic && pick.topic == t,
                showPart: pick.allPartsView,
                onTap: () => widget.onPick(sel.copyWith(sub: sub.id, chapter: pick.allPartsView ? allParts : pick.chapter?.id, topic: t.id)),
              ),
            if (topics.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(s.t('pk_rec_none'), style: small)),
            if (pick.chapter != null)
              _SheetRow(
                key: const ValueKey('whole_part_row'),
                icon: Icons.layers_rounded,
                title: s.t('pk_whole_part'),
                meta: s.t('pk_whole_part_s'),
                selected: pick.scope == PickScope.chapter,
                onTap: () => widget.onPick(sel.copyWith(sub: sub.id, chapter: pick.chapter!.id, topic: wholePart)),
              ),
          ]),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(spacing: 14, runSpacing: 4, children: [
              _legend(const Icon(Icons.check_circle_rounded, size: 14, color: C.easy), s.t('pk_lg_read')),
              _legend(const StatusDot(C.hard, size: 8), s.t('pk_lg_mistakes')),
              _legend(const Icon(Icons.local_fire_department_rounded, size: 14, color: C.physical), s.t('pk_lg_pyq')),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _legend(Widget icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 4), Text(text, style: ts(12, c: C.muted))]);
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.n, required this.t, required this.marks, required this.selected, required this.onTap, this.showPart = false});
  final int n;
  final Topic t;
  final TopicMarks marks;
  final bool selected, showPart;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? C.tint(C.gold, .14) : Colors.transparent,
        borderRadius: opRadius(12),
        child: InkWell(
          borderRadius: opRadius(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: Plain.h(48)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                SizedBox(width: 26, child: Text('$n', textAlign: TextAlign.center, style: numStyle(13, color: selected ? C.gold : C.muted))),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(t.name(st.lang), style: ts(15.5, w: FontWeight.w700, c: selected ? C.gold : C.text, h: 1.25))),
                      if (marks.mistakes > 0) const Padding(padding: EdgeInsets.only(left: 6), child: StatusDot(C.hard, size: 8)),
                    ]),
                    if (marks.pyq > 0 || showPart)
                      Text.rich(
                        TextSpan(children: [
                          if (marks.pyq > 0) ...[
                            const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.local_fire_department_rounded, size: 13, color: C.physical)),
                            TextSpan(text: ' ${s.f('pyq_times', {'n': marks.pyq})}', style: ts(12, w: FontWeight.w700, c: C.physical)),
                          ],
                          if (showPart) TextSpan(text: '${marks.pyq > 0 ? '  ·  ' : ''}${t.chapter.name(st.lang)}', style: ts(12, c: C.muted)),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ]),
                ),
                if (marks.read) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.check_circle_rounded, color: C.easy, size: 20)),
                if (topicShowsLock(t)) Padding(padding: const EdgeInsets.only(left: 6), child: ProLockTag(key: ValueKey('prl_topic_${t.id}'))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({super.key, required this.title, required this.onTap, this.meta, this.selected = false, this.n, this.icon, this.hot = false, this.badge});
  final String title;
  final String? badge;
  final String? meta;
  final bool selected, hot;
  final int? n;
  final IconData? icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: selected ? C.tint(C.gold, .14) : Colors.transparent,
        borderRadius: opRadius(12),
        child: InkWell(
          borderRadius: opRadius(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: Plain.h(48)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                if (n != null) SizedBox(width: 26, child: Text('$n', textAlign: TextAlign.center, style: numStyle(13, color: selected ? C.gold : C.muted))),
                if (icon != null) SizedBox(width: 26, child: Icon(icon, size: 20, color: C.gold)),
                if (n != null || icon != null) const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ts(15.5, w: FontWeight.w700, c: selected ? C.gold : C.text, h: 1.25)),
                    if (meta != null && meta!.isNotEmpty) Text(meta!, style: ts(12, c: C.muted)),
                  ]),
                ),
                if (badge != null) NewBadge(badge!),
                if (hot) const Icon(Icons.local_fire_department_rounded, color: C.physical, size: 18),
                if (selected) const Icon(Icons.check_rounded, color: C.gold, size: 20),
              ]),
            ),
          ),
        ),
      );
}

void _sheet(BuildContext context, String title, List<Widget> Function(BuildContext) rows) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(title, style: ts(18, w: FontWeight.w800, c: C.gold))),
          Flexible(child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 12), children: rows(c))),
        ]),
      ),
    ),
  );
}

int studyOlCount(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.ol,
      PickScope.chapter => p.chapter!.topics.fold(0, (a, t) => a + t.ol),
      PickScope.subject => p.subject.ol,
    };

int studyQCount(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.q,
      PickScope.chapter => p.chapter!.q,
      PickScope.subject => p.subject.q,
    };

TypeCounts _qtc(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic!.qtc,
      PickScope.chapter => p.chapter!.qtc,
      PickScope.subject => p.subject.qtc,
    };

/// MCQ-खेल के लिए अधिकतम कितने प्रश्न एक बार में लाएँ (गिनती-चुनाव की ऊपरी सीमा)
const maxPracticeSet = 100;

/// चुने स्तर पर उपलब्ध प्रश्न (अधिकतम [maxPracticeSet])
int availableFor(StudyPick p, int? lvl, [Set<String> types = const {}]) => countFor(_qtc(p), types: types, level: lvl).clamp(0, maxPracticeSet);

/// v0.3.8 (निदेशक): MCQ दबाने पर सीधे एक ही खिड़की। दौर 2 (निदेशक, 20 दिसं): वह खिड़की अब **पूरे ऐप का साझा MCQ-सेटअप**
/// (mcq_setup.dart): विषय/टॉपिक → किस तरह के प्रश्न → कितने → स्टार्ट MCQ। कठिनाई कहीं नहीं; पुराना सहेजा स्तर बेअसर।
Future<void> showMcqStartSheet(BuildContext context, String exam, StudyPick pick, {String? pageTitle}) {
  final st = AppScope.read(context);
  final p = StudyPick(subject: pick.subject, chapter: pick.chapter, topic: pick.topic, scope: pick.scope, tab: 2, lvl: null);
  // समीक्षा 09: हर पढ़ाई-रास्ते (AI टीचर, ख़ाली ग़लती-डायरी, टॉपिक) पर एक ही नाम — मेनू का "MCQ अभ्यास", पुराना "MCQ टेस्ट" नहीं
  return openMcqSetup(context, McqSetup.scope(exam, p), pageTitle: pageTitle ?? st.s.t('t7_dr_mcq'), tag: 'study_mcq');
}

/// चुने टॉपिक/भाग/विषय का MCQ-सेट (साझा सेटअप वाला; [pool]/[count]/[level] पुराने बुलाने वालों के लिए, अब बेअसर)
Future<TestSpec?> mcqSpec(AppState st, String exam, StudyPick p, {int? pool, int? count, int? level, String? pageTitle}) =>
    buildMcqSpec(st, McqSetup.scope(exam, p), pageTitle: pageTitle);

/// खंड K: चुने टॉपिक/भाग में वह सामग्री नहीं — fallbackTabs का रास्ता खोलें: पास वाले टॉपिक के नोट्स,
/// भाग/विषय के वन-लाइनर, भाग/विषय के MCQ (पढ़ाई टैब, साइड-मेनू, स्टडी रूम — तीनों यहीं से)।
Future<void> openTabFallback(BuildContext context, String exam, StudyPick pick, int i, TabFallback f, {String? pageTitle}) async {
  if (f.nearTopic != null) {
    await Navigator.push(context, page(NotesScreen(exam: exam, topic: f.nearTopic!)));
  } else if (i == 1 && f.wider != null) {
    await openPick(context, exam, f.wider!, 1);
  } else if (i == 2) {
    final wider = f.wider ?? StudyPick(subject: pick.subject, chapter: pick.topic?.chapter, scope: PickScope.chapter, tab: 2, lvl: pick.lvl);
    await showMcqStartSheet(context, exam, wider, pageTitle: pageTitle);
  }
}

/// चुनी चीज़ खोलें: 0 नोट्स · 1 वन-लाइनर · 2 MCQ (स्तर सीधे, शीट नहीं)
Future<void> openPick(BuildContext context, String exam, StudyPick p, int tab, {bool replace = false}) async {
  final st = AppScope.read(context);
  st.progress.setLastTopic(exam, p.topic?.id ?? p.chapter?.topics.first.id ?? '');
  Future<void> push(Widget w) async {
    if (replace) {
      await Navigator.pushReplacement(context, page(w));
    } else {
      await Navigator.push(context, page(w));
    }
  }

  switch (tab) {
    case 0:
      if (p.topic != null) await push(NotesScreen(exam: exam, topic: p.topic!));
    case 1:
      await push(OneLinersScreen(exam: exam, subject: p.subject, topic: p.scope == PickScope.topic ? p.topic : null, chapter: p.scope == PickScope.chapter ? p.chapter : null));
    default:
      // पढ़ते समय MCQ टैब / स्टडी रूम: सीधे खेल (गिनती खेल के शुरू-पन्ने पर, पहले से 10)
      final all = StudyPick(subject: p.subject, chapter: p.chapter, topic: p.topic, scope: p.scope, tab: 2);
      await openMcqSetup(context, McqSetup.scope(exam, all));
  }
}

/// v0.3.7 (निदेशक, साइड-मेनू "पढ़ाई का सामान"): स्टडी नोट्स / वन-लाइनर / MCQ अभ्यास — पढ़ाई टैब खुलता है और
/// वहाँ चुने टॉपिक पर वही तरीक़ा (MCQ = कठिनाई और गिनती वाली शीट)। उस टॉपिक में वह सामग्री न हो तो कारण बताकर
/// पढ़ाई टैब पर ही रुकता है (वहाँ दूसरा टॉपिक चुन सकते हैं)।
/// [pageTitle] = MCQ-खिड़की का शीर्षक (मेनू-पंक्ति का नाम: "MCQ अभ्यास" / "प्रश्न-बारिश")
Future<void> openStudyKind(BuildContext context, int kind, {String? pageTitle}) async {
  final st = AppScope.read(context);
  final exam = st.exam;
  HomeShell.goTab(context, 1);
  final ctx0 = HomeShellState.current?.context ?? navigatorKey.currentContext;
  // दौर 2 (निदेशक, 20 दिसं): सामग्री नहीं / लोड न हो — toast या चुप्पी नहीं, साफ़ ख़ाली-हालत पन्ना ("ALFA … जल्द आ रहे हैं")
  if (!st.examAvailable(exam)) {
    if (ctx0 != null && ctx0.mounted && kind < 2) await openAlfaSoon(ctx0, exam, kind);
    return;
  }
  final Manifest m;
  try {
    m = await st.repo.manifest(exam);
  } catch (e) {
    debugPrint('openStudyKind: $e');
    if (ctx0 != null && ctx0.mounted) launchFailNote(ctx0, missing: true, retry: () => openStudyKind(ctx0, kind, pageTitle: pageTitle));
    return;
  }
  final ctx = HomeShellState.current?.context ?? navigatorKey.currentContext;
  if (ctx == null || !ctx.mounted) return;
  final key = const ['notes', 'ol', 'mcq'][kind];
  final sel = FinderSel.fromJson(st.studyFinder[exam]).copyWith(kind: key);
  st.setStudyFinder(exam, sel.toJson());
  if (sel.isCa) {
    await openCa(ctx, kind);
    return;
  }
  final pick = sel.resolve(m);
  final fb = fallbackTabs(pick);
  if (!enabledTabs(pick).contains(kind) && !fb.containsKey(kind)) {
    if (kind < 2) {
      await openAlfaSoon(ctx, exam, kind, pick: pick);
    } else {
      toast(ctx, st.s.t(disabledReasonKey(pick, kind)));
    }
    return;
  }
  if (!enabledTabs(pick).contains(kind)) {
    await openTabFallback(ctx, exam, pick, kind, fb[kind]!, pageTitle: pageTitle);
    return;
  }
  if (kind == 2) {
    await showMcqStartSheet(ctx, exam, pick, pageTitle: pageTitle);
  } else {
    await openPick(ctx, exam, pick, kind);
  }
}

/// पढ़ते समय ऊपर टिकी पट्टी: 📍 विषय › भाग › टॉपिक बदलें ⌄ + 3 टैब (टैब बदलें, टॉपिक वही)।
/// काँच (blur) — एक स्क्रीन पर दो में से एक blur यही है।
class TopicReaderHeader extends StatelessWidget {
  const TopicReaderHeader({super.key, required this.exam, required this.topic, required this.tab});
  final String exam;
  final Topic topic;
  final int tab;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = topic.chapter;
    final path = [c.subject.name(st.lang), if (c.subject.chapters.length > 1) c.name(st.lang), topic.name(st.lang)].join(' › ');
    final p = StudyPick(subject: c.subject, chapter: c, topic: topic, scope: PickScope.topic, tab: tab);
    final open = enabledTabs(p);
    void tapTab(int i) {
      if (i == tab) return;
      if (!open.contains(i)) {
        toast(context, s.t(disabledReasonKey(p, i)));
        return;
      }
      _remember(st, p, i);
      openPick(context, exam, StudyPick(subject: c.subject, chapter: c, topic: topic, scope: PickScope.topic, tab: i, lvl: _lvl(st)), i, replace: true);
    }

    final labels = [s.t('pk_tab_notes'), s.t('pk_tab_ol'), s.t('pk_tab_mcq')];
    final counts = ['', topic.ol > 0 ? '${topic.ol}' : '', topic.q > 0 ? '${topic.q}' : ''];
    // चरण A (मॉकअप ④): नीली→आसमानी तिरछी पट्टी "विषय › भाग › टॉपिक" + साफ़ सफ़ेद "⇄ टॉपिक बदलें";
    // नीचे तीन अलग रंग के टैब (नोट्स हरा · वन-लाइनर नारंगी · MCQ नीला), चुना = भरा
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 3, 10, 2),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          label: '$path. ${s.t('pk_change')}',
          excludeSemantics: true,
          child: OpGesture(
            key: const ValueKey('topic_bar'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _change(context),
            child: Container(
              constraints: const BoxConstraints(minHeight: 32),
              padding: const EdgeInsets.fromLTRB(12, 2, 6, 2),
              decoration: const ShapeDecoration(
                shape: SlantBorder(slant: 9),
                gradient: OpLinear(colors: [Duo(0xFF2C5BFF, 0xFF2C5BFF, 0xFF157A3C), Duo(0xFF22C1E8, 0xFF0E86B4, 0xFF157A3C)]),
                shadows: [OpGlow(color: Duo(0x5522C1E8, 0x5522C1E8, 0x551457B8), blurRadius: 10)],
              ),
              child: Row(children: [
                Expanded(
                  // टॉपिक का नाम सबसे अंत में है: वह कभी "…" में न कटे, जगह कम हो तो अक्षर छोटे
                  child: FitTwoLines(path,
                      style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white, height: 1.12,
                          shadows: [OpTextGlow(color: Duo(0x66000000, 0x00000000), offset: Offset(0, 1), blurRadius: 2)])),
                ),
                if (tab == 0) SizedBox(width: 34, height: 26, child: OverflowBox(minHeight: 0, maxHeight: 44, child: FavStar(favOfTopic(exam, topic, st.lang), width: 34, color: Colors.white))) else const SizedBox(width: 6),
                Container(
                  key: const ValueKey('topic_change_btn'),
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: const ShapeDecoration(
                    shape: SlantBorder(slant: 6),
                    color: Colors.white,
                    shadows: [OpGlow(color: Duo(0xFF1B3A99, 0xFF1B3A99, 0xFF1457B8), offset: Offset(0, 1.5))],
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.swap_horiz_rounded, size: 17, color: Duo(0xFF123A9C, 0xFF123A9C, 0xFF1457B8)),
                    const SizedBox(width: 3),
                    Text(s.t('pk_change'), maxLines: 1, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: Duo(0xFF123A9C, 0xFF123A9C, 0xFF1457B8), height: 1)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 3),
        StudyKindStrip(
          key: const ValueKey('reader_tabs'),
          labels: labels,
          counts: counts,
          selected: tab,
          enabled: [for (var i = 0; i < 3; i++) open.contains(i)],
          onTap: tapTab,
        ),
      ]),
    );
  }

  int? _lvl(AppState st) => FinderSel.fromJson(st.studyFinder[exam]).lvl;

  void _remember(AppState st, StudyPick p, int tab) {
    final sel = FinderSel.fromJson(st.studyFinder[exam]);
    st.setStudyFinder(exam, sel.copyWith(sub: p.subject.id, chapter: p.chapter?.id, topic: p.topic?.id, kind: const ['notes', 'ol', 'mcq'][tab]).toJson());
  }

  void _change(BuildContext context) {
    final st = AppScope.read(context);
    final m = st.repo.manifestIfLoaded(exam);
    if (m == null) return;
    final base = FinderSel.fromJson(st.studyFinder[exam]).copyWith(sub: topic.chapter.subject.id, chapter: topic.chapter.id, topic: topic.id, kind: const ['notes', 'ol', 'mcq'][tab]);
    showTopicSheet(context, exam: exam, m: m, sel: base, pick: base.resolve(m), onPick: (v) {
      st.setStudyFinder(exam, v.toJson());
      final p = v.resolve(m);
      final open = enabledTabs(p);
      final t = open.contains(tab) ? tab : (open.isEmpty ? tab : open.first);
      openPick(context, exam, StudyPick(subject: p.subject, chapter: p.chapter, topic: p.topic, scope: p.scope, tab: t, lvl: p.lvl), t, replace: true);
    });
  }
}

/// दौर 2 (निदेशक, 19 दिसं रात): नोट्स | वन-लाइनर | MCQ — **एक जुड़ी पट्टी**, तीन बराबर हिस्से, बीच में सिर्फ़ पतली खड़ी
/// रेखा। हर हिस्सा अपने पूरे खाने में अपने रंग से भरा (नोट्स हरा · वन-लाइनर नारंगी · MCQ नीला; अंडरलाइन जितना रंग नहीं):
/// चुना = चटक पूरा भराव + सफ़ेद गाढ़े अक्षर, बाकी = उसी रंग का गहरा भराव। नोट्स-रीडर और वन-लाइनर दोनों में यही widget
/// ([TopicReaderHeader] से)। पट्टी 32 ऊँची (छूने में 44, TouchReach)।
class StudyKindStrip extends StatelessWidget {
  const StudyKindStrip({super.key, required this.labels, required this.selected, required this.onTap, this.counts = const ['', '', ''], this.enabled = const [true, true, true]});
  final List<String> labels, counts;
  final int selected;
  final List<bool> enabled;
  final ValueChanged<int> onTap;

  static const colors = [G.green, G.orange, G.blue];
  static const height = 32.0;

  @override
  Widget build(BuildContext context) {
    Widget seg(int i) {
      final c = colors[i];
      final on = i == selected;
      final ok = enabled[i];
      final fg = Plain.on ? (on ? Plain.blue : Plain.muted) : (on ? Colors.white : (ok ? G.lift(c, .55) : G.muted));
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          enabled: ok,
          label: counts[i].isEmpty ? labels[i] : '${labels[i]} ${counts[i]}',
          excludeSemantics: true,
          child: OpGesture(
            key: ValueKey('reader_tab_$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: Container(
                  key: ValueKey('reader_tab_fill_$i'),
                  height: height,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: Plain.on
                      ? BoxDecoration(color: Plain.white, border: Border(bottom: BorderSide(color: on ? Plain.blue : Plain.line, width: on ? 3 : 1)))
                      : BoxDecoration(
                    gradient: on
                        ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(c, Colors.white, .12), c])
                        : OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(c, ok ? .42 : .22), G.deep(c, ok ? .30 : .16)]),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(TopicTabs.icons[i], size: 16, color: fg),
                      const SizedBox(width: 4),
                      Text(labels[i], maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: on ? FontWeight.w900 : FontWeight.w700, fontSize: 14, color: fg, height: 1)),
                      if (counts[i].isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Text(counts[i], style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 11, color: fg.withValues(alpha: .85), height: 1)),
                      ],
                    ]),
                  ),
                ),
          ),
        ),
      );
    }

    // पूरी पट्टी एक तिरछे आकार में कटी (दोनों सिरों पर), हिस्सों के बीच 1.2 की खड़ी रेखा
    return ClipPath(
      clipper: ShapeBorderClipper(shape: const SlantBorder(slant: 8)),
      child: Row(children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) Container(key: ValueKey('reader_tab_div_$i'), width: 1.2, height: height, color: Plain.on ? Plain.white : C.hi.withValues(alpha: .55)),
          seg(i),
        ],
      ]),
    );
  }
}

/// "🔥 पिछले पेपरों में 23 बार"
class PyqBadge extends StatelessWidget {
  const PyqBadge({super.key, required this.n});
  final int n;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.local_fire_department_rounded, size: 13, color: C.physical),
        const SizedBox(width: 3),
        Flexible(child: Text(AppScope.of(context).s.f('pyq_times', {'n': n}), overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w700, c: C.physical))),
      ]);
}


// ------------------------------------------------------------------ करंट अफ़ेयर्स — एक "विषय" (v0.3.2)

/// FinderSel.sub का ख़ास मान: करंट अफ़ेयर्स (पैक का विषय नहीं — PRAHAR साप्ताहिक feed)
const caSubjectId = '_ca';

/// अंक पिछले 8 दिनों में ख़त्म हुआ = "नया अंक"
bool caIssueIsNew(AppState st, CaBundle b) => st.now.difference(b.issue.to).inDays <= 8;

/// करंट अफ़ेयर्स स्क्रीन खोलें — [tab] 0 = तथ्य-कार्ड, 1 = वन-लाइनर, 2 = MCQ (अभ्यास-खेल)
Future<void> openCa(BuildContext context, int tab) => Navigator.push(context, page(CurrentAffairsScreen(initialTab: tab)));

/// पढ़ाई टैब / स्टडी रूम में "करंट अफ़ेयर्स" चुना हो: 1. विषय ▾ 2. कौन-से हफ़्ते का अंक? ▾ 3. किस विषय के करंट अफ़ेयर्स? ▾
/// + तीन खाने (तथ्य-कार्ड = नोट्स · वन-लाइनर · MCQ) + मुख्य बटन। [compact] = स्टडी रूम (बटन रूम का अपना)।
class CaFinder extends StatelessWidget {
  const CaFinder({super.key, required this.m, required this.sel, required this.onChanged, this.compact = false});
  final Manifest m;
  final FinderSel sel;
  final ValueChanged<FinderSel> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final b = st.feeds.ca;
    final subject = DropField(
      key: const ValueKey('finder_subject'),
      onCard: true,
      label: '1. ${s.t('pk_subject_l')}',
      value: s.t('ca_title'),
      icon: Icons.newspaper_rounded,
      accent: C.ca,
      onTap: () => pickStudySubject(context, m: m, sel: sel, current: caSubjectId, onChanged: onChanged),
    );
    if (b == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [subject, const SizedBox(height: 10), EmptyNote(s.t('ca_none'))]);
    }
    final tag = caTagIn(st);
    final n = caCounts(b, tag);
    final tab = const {'notes': 0, 'ol': 1, 'mcq': 2}[sel.kind] ?? 0;
    final counts = [n.cards, n.ol, n.mcq];
    final isNew = caIssueIsNew(st, b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // करंट अफ़ेयर्स: तीनों पूरी चौड़ाई में (अंक का नाम लंबा होता है)
      subject,
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: DropField(
            key: const ValueKey('finder_part'),
            onCard: true,
            label: '2. ${s.t('pk_ca_issue_l')}',
            value: caIssueLabel(b.issue.label, st.lang),
            accent: C.ca,
            onTap: () => _sheet(context, s.t('pk_ca_issue_l'), (c) => [
                  _SheetRow(
                    key: const ValueKey('ca_issue_row'),
                    title: 'PRAHAR · ${caIssueLabel(b.issue.label, st.lang)}',
                    meta: s.f('ca_issue_meta', {'n': b.cards.length}),
                    badge: isNew ? s.t('ca_new_issue') : null,
                    selected: true,
                    onTap: () => Navigator.pop(c),
                  ),
                  Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 4), child: Text(s.t('ca_one_issue_note'), style: small)),
                ]),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      DropField(
        key: const ValueKey('finder_topic'),
        onCard: true,
        label: '3. ${s.t('pk_ca_tag_l')}',
        value: tag == null ? s.f('ca_all_subjects', {'n': b.cards.length}) : '${caTagLabel(tag, st.lang)} (${n.cards})',
        accent: C.ca,
        onTap: () => _sheet(context, s.t('pk_ca_tag_l'), (c) => [
              _SheetRow(
                key: const ValueKey('ca_tag_all'),
                title: s.f('ca_all_subjects', {'n': b.cards.length}),
                selected: tag == null,
                onTap: () {
                  Navigator.pop(c);
                  st.setCaTag(null);
                },
              ),
              for (final t in caAllTags(st))
                _SheetRow(
                  key: ValueKey('ca_tag_$t'),
                  title: '${caTagLabel(t, st.lang)} (${caCounts(b, t).cards})',
                  selected: tag == t,
                  onTap: () {
                    Navigator.pop(c);
                    st.setCaTag(t);
                  },
                ),
            ]),
      ),
      const SizedBox(height: 12),
      if (!compact) ...[
        // v0.3.7: पढ़ाई टैब — उसी डिब्बे में तीन सीधे बटन (चुना तरीक़ा भरा हुआ)
        SubStrip(tag == null ? s.f('ca_card_title', {'a': caIssueLabel(b.issue.label, st.lang)}) : s.f('ca_card_title_tag', {'a': caIssueLabel(b.issue.label, st.lang), 't': caTagLabel(tag, st.lang)}), icon: Icons.newspaper_rounded),
        const SizedBox(height: 10),
        Column(
          key: const ValueKey('ca_tabs'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ActionStrip(
                  key: ValueKey('ca_go_$i'),
                  icon: TopicTabs.icons[i],
                  color: i == 0 ? G.ca : const [G.notes, G.oneLiner, G.mcq][i],
                  label: s.t(const ['t7_ca_cards', 't7_go_ol', 't7_go_mcq'][i]),
                  count: '${counts[i]}',
                  semantic: s.f(const ['t7_n_cards', 't7_n_ol', 't7_n_q'][i], {'n': counts[i]}),
                  main: i == tab,
                  // विषय चुना हो तो इस अंक में 0 होने पर भी पुराने अंकों में मिलता है
                  enabled: counts[i] > 0 || tag != null,
                  onTap: () {
                    if (counts[i] == 0 && tag == null) return;
                    onChanged(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i]));
                    openCa(context, i);
                  },
                ),
              ),
          ],
        ),
      ] else
      Glass(
        key: const ValueKey('ca_card'),
        accent: C.ca,
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Row(children: [
              Expanded(child: Text(tag == null ? s.f('ca_card_title', {'a': caIssueLabel(b.issue.label, st.lang)}) : s.f('ca_card_title_tag', {'a': caIssueLabel(b.issue.label, st.lang), 't': caTagLabel(tag, st.lang)}), style: ts(17, w: FontWeight.w800, h: 1.25))),
              if (isNew) NewBadge(s.t('ca_new_issue')),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8), child: Text(s.t('pk_choose_kind'), style: ts(14.5, w: FontWeight.w800, c: C.text, h: 1.3))),
          TopicTabs(
            key: const ValueKey('ca_tabs'),
            index: tab,
            labels: [s.t('ca_k_cards'), s.t('pk_tab_ol'), s.t('pk_tab_mcq')],
            counts: ['${counts[0]}', '${counts[1]}', '${counts[2]}'],
            subs: [s.t('ca_k_cards_s'), s.t('pk_tab_ol_s'), s.t('ca_k_mcq_s')],
            disabled: {for (var i = 0; i < 3; i++) if (counts[i] == 0 && tag == null) i},
            onTap: (i) => onChanged(sel.copyWith(kind: const ['notes', 'ol', 'mcq'][i])),
          ),
          if (!compact) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: PrimaryBtn(
                s.t(const ['ca_go_cards', 'ca_go_ol', 'ca_go_mcq'][tab]),
                key: const ValueKey('ca_go'),
                icon: Icons.play_arrow_rounded,
                color: C.ca,
                onPressed: counts[tab] == 0 && tag == null ? null : () => openCa(context, tab),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}

/// पढ़ाई टैब के ऊपर: "इस हफ़्ते के करंट अफ़ेयर्स" छोटा कार्ड (नया अंक हो तो चमकीला बिल्ला)
class CaShortcutCard extends StatelessWidget {
  const CaShortcutCard({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final b = st.feeds.ca;
    if (b == null) return const SizedBox.shrink();
    final isNew = caIssueIsNew(st, b);
    return Glass(
      key: const ValueKey('ca_shortcut'),
      accent: C.ca,
      onTap: () => openCa(context, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(children: [
        const HexIcon(Icons.newspaper_rounded, color: C.ca, size: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(s.t('ca_short_t'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15.5, w: FontWeight.w800, h: 1.2))),
              if (isNew) ...[const SizedBox(width: 6), NewBadge(s.t('ca_new_issue'))],
            ]),
            Text(s.f('ca_subject_meta', {'a': caIssueLabel(b.issue.label, st.lang), 'n': b.cards.length}), maxLines: 2, overflow: TextOverflow.ellipsis, style: small),
          ]),
        ),
        const SizedBox(width: 6),
        Text(s.t('ca_short_go'), style: ts(14, w: FontWeight.w800, c: C.ca)),
        const Icon(Icons.chevron_right_rounded, color: C.ca),
      ]),
    );
  }
}

/// छोटा "नया" बिल्ला
class NewBadge extends StatelessWidget {
  const NewBadge(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: const ShapeDecoration(color: C.ca, shape: SlantBorder(slant: 5)),
        child: Text(text, style: ts(11.5, w: FontWeight.w800, c: C.onAccent, h: 1.2)),
      );
}
