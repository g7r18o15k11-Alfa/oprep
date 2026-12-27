import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../master/master_screens.dart';
import '../core/app_state.dart';
import '../core/flavor.dart';
import '../core/l10n.dart' show S;
import '../engine/qfilter.dart';
import 'qfilter_sheet.dart';
import '../widgets/common.dart';
import '../widgets/en_missing.dart';
import '../widgets/premium_gate.dart' show TrialStrip;
import '../widgets/gfx/game.dart';
import 'about.dart';
import 'record_flow.dart' show startAppRecording;
import 'onboarding.dart' show ProfileEditScreen;
import 'friends.dart' show TogetherInviteBanner;
import '../widgets/today/today_tasks.dart';

const whatsappUrl = 'https://wa.me/919955150786';
const telegramUrl = 'https://t.me/alfaacademykne';

/// "आज" (निदेशक, 1 दिसंबर 2026 — ux_simplify/PLAN.md §1): सिर्फ़ आज के काम, हर हिस्सा अपने डिब्बे में।
/// सुनहरा हेडर (अवतार · नाम · @username · सिक्के · हिं/EN) → [एक बार: "बाकी सब ☰ मेनू में"] → [मित्र का न्योता] →
/// "आज की पढ़ाई" का डिब्बा → "आज का मिशन" का डिब्बा (सारे काम, अगला काम खुला)। परीक्षा-बिल्ला, नौकरी, करंट अफ़ेयर्स
/// के सारे अंक, PET, लीडरबोर्ड और कैंपस अपने घरों में हैं (मेनू, पढ़ाई टैब, साथी, About)।
class TodayTab extends StatefulWidget {
  const TodayTab({super.key});
  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  /// मिशन के लिए परीक्षा: चुनी हुई, पर उसमें सामग्री न हो तो पहली सामग्री वाली चुनी परीक्षा
  /// 19 दिसं 2026: "उपलब्ध" के साथ यह भी कि सामग्री इस build में सच में खुलती है (ContentRepo.missingIfKnown) —
  /// सीधे APK में दरोगा की सामग्री छूटी थी तो मिशन 1/2/4/पेपर चुपचाप ख़ाली/बेकार थे।
  bool _usable(AppState st, String e) => st.examAvailable(e) && !st.repo.missingIfKnown(e);

  String _missionExam(AppState st) {
    if (_usable(st, st.exam)) return st.exam;
    for (final e in st.profile.exams) {
      if (_usable(st, e)) return e;
    }
    // सिपाही की सामग्री हर ऐप-रूप में बंडल है (pubspec: बिना flavor-सीमा) — आख़िरी सहारा
    if (_usable(st, Flavor.constableExam)) return Flavor.constableExam;
    return st.exam;
  }

  /// जिन परीक्षाओं की सामग्री जाँची जा चुकी (हर एक की एक ही बार)
  final Set<String> _checked = {};

  void _check(AppState st, String exam) {
    if (!st.examAvailable(exam) || !_checked.add(exam)) return;
    st.repo.examLoads(exam).then((ok) {
      if (!ok && mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final exam = _missionExam(st);
    _check(st, exam);
    final items = st.mission(exam);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) st.settle();
    });
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
      children: [
        // ऊपरी प्लेयर-पट्टी/शीर्षक/औज़ार अब HomeShell में (हर टैब पर एक जैसे) — यहाँ दोहराए नहीं
        // निदेशक (दूसरा फ़ीडबैक, 19 दिसं): आज पन्ने के ऊपर ही परीक्षा बदलने का विकल्प (वही परीक्षा-शीट)
        if (!Flavor.isConstable) const AajExamBar(),
        const TrialStrip(padding: EdgeInsets.only(bottom: 6)), // पहले महीने के बचे दिन; स्विच बंद / Play / PRO पर ऊँचाई 0
        const MovedHint(),
        // v0.3.2: मित्र ने "साथ पढ़ें" बुलाया हो तो (घर: स्टडी रूम)
        if (st.cloud.social) const TogetherInviteBanner(),
        const StudyTodayBox(),
        TodayMission(exam: exam, items: items, available: _usable(st, exam), fallback: exam != st.exam ? s.f('td_exam_fallback', {'a': st.examName(st.exam), 'b': st.examName(exam)}) : null),
      ],
    );
  }
}

/// आज पन्ने के ऊपर का परीक्षा-बटन: छोटा नाम बड़े अक्षरों में + मोटा उछलता तीर — दबाने पर "अपनी परीक्षा बदलें" शीट
/// (निदेशक, 25 दिसं 2026: "परीक्षा:" और "बदलें" न लिखें, नाम को जगह दें)
class AajExamBar extends StatelessWidget {
  const AajExamBar({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    // F2.4 (निदेशक, 20 दिसं): परीक्षा-पट्टी के दाएँ की ख़ाली जगह में लाल "रिकॉर्ड और शेयर" — सीधे ऐप-रिकॉर्डिंग
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Expanded(child: _bar(context, st, s)),
        const SizedBox(width: 6),
        const RecordShareButton(),
      ]),
    );
  }

  Widget _bar(BuildContext context, AppState st, S s) {
    const shape = SlantBorder(slant: 9, side: BorderSide(color: G.gold2, width: 1.4));
    return Semantics(
      button: true,
      label: '${s.t('exam_sheet_title')}: ${st.examName(st.exam)}',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('aaj_exam_bar'),
        behavior: HitTestBehavior.opaque,
        onTap: () => pickExam(context),
        child: ShimmerSweep(
          period: const Duration(milliseconds: 3600),
          strength: .28,
          shape: shape,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.fromLTRB(12, 1, 8, 1),
            decoration: const ShapeDecoration(
              shape: shape,
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF26346B, 0xFFCDBF95), Duo(0xFF141C3D, 0xFFF4EBD3)]),
            ),
            child: Row(
              children: [
                // केवल छोटा नाम, बड़े अक्षरों में ("परीक्षा:" और "बदलें" नहीं) — कटे नहीं, ज़रूरत पर थोड़ा सिकुड़े
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      s.t('exam_short_${st.exam}'),
                      key: const ValueKey('aaj_exam_name'),
                      maxLines: 1,
                      style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 18, color: G.gold1, height: 1.15),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const _ExamArrow(key: ValueKey('aaj_exam_change')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// परीक्षा-बटन का मोटा तीर: लगातार हल्का उछाल और सुनहरी चमक, ताकि दिखे कि यहाँ से परीक्षा बदलती है।
/// lite/कम-एनिमेशन में स्थिर।
class _ExamArrow extends StatefulWidget {
  const _ExamArrow({super.key});
  @override
  State<_ExamArrow> createState() => _ExamArrowState();
}

class _ExamArrowState extends State<_ExamArrow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GfxScope.still(context) || !TickerMode.valuesOf(context).enabled) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: const Size(24, 26), painter: _ExamArrowPainter(_c)));
}

class _ExamArrowPainter extends CustomPainter {
  _ExamArrowPainter(this.t) : super(repaint: t);
  final Animation<double> t;
  @override
  void paint(Canvas canvas, Size size) {
    final k = Curves.easeInOut.transform(t.value);
    final dy = 5 * k;
    final path = Path()
      ..moveTo(3, 6 + dy)
      ..lineTo(size.width / 2, 15 + dy)
      ..lineTo(size.width - 3, 6 + dy);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w
      ..color = c;
    canvas.drawPath(path, line(G.gold2.withValues(alpha: .18 + .3 * k), 10));
    canvas.drawPath(path, line(G.gold1, 5.5));
  }

  @override
  bool shouldRepaint(_ExamArrowPainter o) => false;
}

/// लाल, कॉम्पैक्ट "रिकॉर्ड और शेयर" बटन (42 dp ऊँचा, तिरछे किनारे) — छूते ही record_flow का वही रास्ता
/// ([startAppRecording]: अनुमति-खिड़की → उलटी गिनती → रिकॉर्डिंग → शेयर-स्क्रीन)। धीमी धड़कती लाल चमक (lite/कम-एनिमेशन में स्थिर)।
class RecordShareButton extends StatefulWidget {
  const RecordShareButton({super.key});

  /// टेस्ट: असली रिकॉर्डिंग की जगह
  @visibleForTesting
  static Future<void> Function(BuildContext context)? debugStart;

  @override
  State<RecordShareButton> createState() => _RecordShareButtonState();
}

class _RecordShareButtonState extends State<RecordShareButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GfxScope.still(context) || !TickerMode.valuesOf(context).enabled) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final narrow = MediaQuery.sizeOf(context).width < 340;
    const shape = SlantBorder(slant: 9, side: BorderSide(color: G.dangerLip, width: 1));
    return Semantics(
      button: true,
      label: s.t('f2_rec_share_a'),
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('aaj_rec_share'),
        behavior: HitTestBehavior.opaque,
        onTap: () => (RecordShareButton.debugStart ?? startAppRecording)(context),
        child: RepaintBoundary(child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) => Container(
            height: 36,
            constraints: BoxConstraints(minWidth: narrow ? 74 : 98, maxWidth: narrow ? 82 : 116),
            padding: EdgeInsets.fromLTRB(narrow ? 6 : 9, 0, narrow ? 7 : 10, 0),
            decoration: ShapeDecoration(
              shape: shape,
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.danger1, G.danger2, Color(0xFFA5121D)]),
              shadows: [const BoxShadow(color: G.dangerLip, offset: Offset(0, 2)), BoxShadow(color: G.danger2.withValues(alpha: .35 + .35 * _c.value), blurRadius: 6 + 8 * _c.value)],
            ),
            child: child,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.videocam_rounded, color: Colors.white, size: narrow ? 16 : 20),
            SizedBox(width: narrow ? 3 : 5),
            Flexible(
              child: FitTwoLines(s.t('f2_rec_share'),
                  center: true,
                  style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: narrow ? 11.5 : 12.5, color: Colors.white, height: 1.05)),
            ),
          ]),
        )),
      ),
    );
  }
}

/// "मेरी प्रोफ़ाइल" खोलें (Home हेडर, मेनू)
void openProfile(BuildContext context) => Navigator.push(context, page(const ProfileEditScreen()));

/// परीक्षा बदलें — नीचे से शीट (Home, पढ़ाई टैब, मेनू)। v0.3.2: हर परीक्षा दिखती है (सिर्फ़ प्रोफ़ाइल वाली नहीं),
/// ✓ = अभी वाली; नई परीक्षा चुनने पर वह प्रोफ़ाइल में जुड़ती है और तुरंत खुलती है। प्रगति हर परीक्षा की अलग रहती है
/// (Progress की कुंजियाँ 'exam|…')।
Future<void> pickExam(BuildContext context) async {
  if (Flavor.isConstable) return; // सिपाही-ऐप: परीक्षा नहीं बदलती (कोई बटन भी नहीं दिखता)
  final st = AppScope.read(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6),
    builder: (c) => ExamSwitchSheet(
      onDone: (msg) {
        Navigator.pop(c);
        if (msg != null && context.mounted) toast(context, msg);
      },
      st: st,
    ),
  );
}

/// "अपनी परीक्षा बदलें" शीट का भीतरी भाग (टेस्ट/गोल्डन के लिए अलग)
class ExamSwitchSheet extends StatelessWidget {
  const ExamSwitchSheet({super.key, required this.st, required this.onDone});
  final AppState st;
  final void Function(String? toast) onDone;

  void _choose(String e) {
    if (e == st.exam) return onDone(null);
    if (!st.profile.exams.contains(e)) {
      final p = st.profile..exams = [...st.profile.exams, e];
      st.updateProfile(p);
    }
    st.setExam(e);
    onDone(st.s.f('exam_switched', {'c': st.examName(e)}));
  }

  @override
  Widget build(BuildContext context) {
    final s = st.s;
    final ids = [
      for (final e in st.exams)
        if (appExams.contains(e.id)) e.id,
    ];
    final mine = [
      for (final e in st.profile.exams)
        if (ids.contains(e)) e,
    ];
    final others = [
      for (final e in ids)
        if (!mine.contains(e)) e,
    ];
    Widget row(String e) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RadioRow(
        key: ValueKey('exam_pick_$e'),
        title: st.examName(e),
        sub: s.t('exam_${e}_sub'),
        selected: e == st.exam,
        color: C.gold,
        trailing: e == st.exam
            ? const Icon(Icons.check_circle_rounded, color: C.gold)
            : mine.contains(e)
            ? null
            : const Icon(Icons.add_circle_outline_rounded, color: C.muted),
        onTap: () => _choose(e),
      ),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t('exam_sheet_title'),
                style: ts(19, w: FontWeight.w800, c: C.gold),
              ),
              const SizedBox(height: 4),
              Text(s.t('exam_sheet_note'), key: const ValueKey('exam_sheet_note'), style: small),
              const SizedBox(height: 12),
              for (final e in mine) row(e),
              if (others.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  s.t('exam_add_more'),
                  key: const ValueKey('exam_add_more'),
                  style: ts(15, w: FontWeight.w800, c: C.text),
                ),
                const SizedBox(height: 2),
                Text(s.t('exam_add_more_sub'), style: small),
                const SizedBox(height: 8),
                for (final e in others) row(e),
              ],
              // v0.4.0: मास्टर बैंक: केवल वे परीक्षाएँ जो core/exam_shelf.dart में खुली हैं
              const SizedBox(height: 8),
              TonalBtn(
                st.s.t('mb_all_exams_btn'),
                key: const ValueKey('exam_sheet_all'),
                color: C.gold,
                icon: Icons.account_tree_rounded,
                onPressed: () {
                  final nav = Navigator.of(context);
                  onDone(null);
                  nav.push(page(const MasterExamPicker()));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ऐप-भाषा का छोटा pill (हेडर में) — एक टैप पर पूरा ऐप हिंदी ↔ English; सेटिंग जैसा ही सहेजता है
class LangPill extends StatelessWidget {
  const LangPill({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    const label = 'भाषा बदलें / Change language';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          customBorder: const ChamferShape(cut: 8),
          onTap: () => st.setLang(st.lang == 'hi' ? 'en' : 'hi'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                // ओवल-प्रतिबंध: गोल नहीं, कटे कोने वाला खाना
                decoration: const ShapeDecoration(
                  color: Duo(0xFF151C2A, 0xFFFFFDF6),
                  shape: ChamferShape(cut: 8, side: BorderSide(color: C.line)),
                ),
                child: Text(
                  st.lang == 'hi' ? 'हिं' : 'EN',
                  style: ts(14, w: FontWeight.w800, c: C.text, h: 1.1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ऐप-भाषा का सुनहरा तिरछा ड्रॉपडाउन chip — "भाषा: हिंदी ▾" / "Language: English ▾"; दबाने पर छोटा मेनू
/// (हिंदी / English)। सेटिंग जैसा ही सहेजता है। हेडर (आज) और हर टैब का हेडर इसे इस्तेमाल कर सकते हैं।
class LangDropChip extends StatelessWidget {
  const LangDropChip({super.key, this.compact = false, this.enMissing = false, this.around});

  /// इस पन्ने की English नहीं है: सूची में English धुंधला, चुनने पर साफ़ संदेश (भाषा नहीं बदलती)
  final bool enMissing;

  /// सूची खुलने से पहले/बाद कुछ करना हो (वन-लाइनर: बोलना रुके और फिर चले)
  final Future<void> Function(Future<void> Function() open)? around;

  /// तंग जगह: केवल "हिं ▾" / "EN ▾"
  final bool compact;

  static Future<void> pick(BuildContext context, {bool enMissing = false}) async {
    final st = AppScope.read(context);
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    RelativeRect? pos;
    if (box != null && overlay != null && box.hasSize) {
      final tl = box.localToGlobal(Offset(0, box.size.height), ancestor: overlay);
      final br = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
      pos = RelativeRect.fromRect(Rect.fromPoints(tl, br), Offset.zero & overlay.size);
    }
    final now = enMissing ? 'hi' : st.lang;
    PopupMenuItem<String> item(String code, String label) => PopupMenuItem<String>(
      key: ValueKey('lang_opt_$code'),
      value: code,
      height: 44,
      child: Opacity(opacity: enMissing && code == 'en' ? EnMissing.dim : 1, child: Row(
        children: [
          Icon(now == code ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 18, color: G.gold2),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: C.hi),
          ),
        ],
      )),
    );
    final v = await showMenu<String>(
      context: context,
      position: pos ?? const RelativeRect.fromLTRB(1000, 80, 8, 0),
      color: G.s1,
      shape: const ChamferShape(cut: 8, side: BorderSide(color: G.gold2, width: 1.2)),
      items: [item('hi', 'हिंदी'), item('en', 'English')],
    );
    if (v == 'en' && enMissing) {
      if (context.mounted) toast(context, st.s.t('en_missing'));
      return;
    }
    if (v != null && v != st.lang) st.setLang(v);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final hi = enMissing || st.lang == 'hi';
    if (!compact) return LangPair(hi: hi, onPick: (l) => l == 'en' && enMissing ? toast(context, st.s.t('en_missing')) : (l == st.lang ? null : st.setLang(l)));
    final label = hi ? 'हिं' : 'EN';
    const shape = SlantBorder(slant: 6);
    return Semantics(
      button: true,
      label: 'भाषा बदलें / Change language',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('lang_chip'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Future<void> open() => pick(context, enMissing: enMissing);
          unawaited(around == null ? open() : around!(open));
        },
        child: SizedBox(
          height: 44,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(
                shape: shape,
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad),
                shadows: [
                  BoxShadow(color: G.gold2.withValues(alpha: .35), blurRadius: 8),
                  const BoxShadow(color: G.goldLip, offset: Offset(0, 2)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.onGold, height: 1.1),
                  ),
                  DropArrow(icon: Icons.arrow_drop_down_rounded, size: 18, color: G.onGold),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "हिंदी | English" (निदेशक, 27 दिसं): सीधे दोनों नाम, चुना हुआ सुनहरा; एक छुअन में बदले
class LangPair extends StatelessWidget {
  const LangPair({super.key, required this.hi, required this.onPick});
  final bool hi;
  final ValueChanged<String> onPick;

  Widget _seg(String id, String label) {
    final on = hi == (id == 'hi');
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('lang_seg_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onPick(id),
        child: SizedBox(
          height: 44,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 28,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: ShapeDecoration(
                shape: SlantBorder(slant: 6, side: on ? BorderSide.none : const BorderSide(color: Duo(0xFF3A4677, 0xFFCDBF95), width: 1.1)),
                gradient: on
                    ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad)
                    : const LinearGradient(colors: [Duo(0xFF1C2342, 0xFFF4EBD3), Duo(0xFF151A33, 0xFFF4EBD3)]),
              ),
              child: Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, height: 1.1, color: on ? G.onGold : C.hi)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(key: const ValueKey('lang_chip'), mainAxisSize: MainAxisSize.min, children: [_seg('hi', 'हिंदी'), const SizedBox(width: 2), _seg('en', 'English')]);
}

/// षट्कोण आकार (अवतार का सुनहरा फ़्रेम)
class HexClipper extends CustomClipper<Path> {
  const HexClipper();
  @override
  Path getClip(Size s) {
    final w = s.width, h = s.height;
    return Path()
      ..moveTo(w * .5, 0)
      ..lineTo(w, h * .25)
      ..lineTo(w, h * .75)
      ..lineTo(w * .5, h)
      ..lineTo(0, h * .75)
      ..lineTo(0, h * .25)
      ..close();
  }

  @override
  bool shouldReclip(HexClipper old) => false;
}

/// 🔥 लगातार दिन — धीरे "साँस लेती" (2 s, 1→1.05); शाम को आज की पढ़ाई न हुई हो तो थोड़ी तेज़ हिलती (0.8 s) —
/// बस याद दिलाने को, कोई डराने वाला शब्द नहीं। lite/कम-एनिमेशन में स्थिर।
class StreakFlame extends StatefulWidget {
  const StreakFlame({super.key, required this.streak, required this.studiedToday, required this.evening});
  final int streak;
  final bool studiedToday, evening;
  @override
  State<StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<StreakFlame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool get _nudge => widget.evening && !widget.studiedToday;

  void _sync() {
    if (GfxScope.still(context)) {
      _c.stop();
      return;
    }
    _c.duration = Duration(milliseconds: _nudge ? 800 : 2000);
    _c.repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StreakFlame old) {
    super.didUpdateWidget(old);
    if (old.evening != widget.evening || old.studiedToday != widget.studiedToday) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Semantics(
      label: s.f('streak_days', {'n': widget.streak}),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final v = Curves.easeInOut.transform(_c.value);
              return Transform.rotate(
                angle: _nudge ? (v - .5) * .2 : 0,
                child: Transform.scale(scale: 1 + .05 * v, child: child),
              );
            },
            child: const Icon(Icons.local_fire_department_rounded, color: C.physical, size: 18),
          )),
          Text(
            ' ${s.f('n_days', {'n': widget.streak})}',
            style: ts(13, w: FontWeight.w700, c: C.text),
          ),
        ],
      ),
    );
  }
}

/// आज की पढ़ाई की आड़ी पट्टी (v0.3.0) — रंग-सीमा का हिसाब; टेस्ट/दूसरी जगहों के लिए बनी रहती है
class StudyBar extends StatelessWidget {
  const StudyBar({super.key, required this.value, this.hours = 4, this.height = 16});
  final double value;
  final int hours;
  final double height;

  static const colors = [Duo(0xFFEFFAD0, 0xFF4E650B), Duo(0xFFC9F24D, 0xFF4D6407), Duo(0xFF8FD14F, 0xFF42691B), Duo(0xFF4CAF50, 0xFF2E6B31), Color(0xFF2E7D32)];
  static const stops = [0.0, 0.25, 0.5, 0.75, 1.0];

  /// पट्टी पर किसी जगह का रंग (प्रतिशत के अंक भी इसी रंग में)।
  static Color colorAt(double v) {
    final t = v.clamp(0.0, 1.0);
    for (var i = 0; i < stops.length - 1; i++) {
      if (t <= stops[i + 1]) {
        final f = (t - stops[i]) / (stops[i + 1] - stops[i]);
        return Color.lerp(colors[i], colors[i + 1], f)!;
      }
    }
    return colors.last;
  }

  @override
  Widget build(BuildContext context) => HudBar(value: value, segments: hours * 4, color: colorAt(.1), color2: colorAt(1), height: height);
}

/// मिशन के हर काम का आइकन, रंग, क्रिया
(IconData, Color) missionLook(String id) => switch (id) {
  'news' => (Icons.campaign_rounded, C.notes),
  'fix' => (Icons.replay_rounded, G.danger2),
  'ol' => (Icons.bolt_rounded, C.ol),
  'quiz' => (Icons.quiz_rounded, C.mcq),
  'paper' => (Icons.description_rounded, C.mock),
  'room' => (Icons.timer_rounded, C.ol),
  'ess' => (Icons.inventory_2_rounded, C.kit),
  'ca' => (Icons.newspaper_rounded, C.ca),
  _ => (Icons.directions_run_rounded, C.physical),
};

/// "अगले स्तर पर चलें?" — 7 दिन ≥85% के बाद; कभी अपने-आप नहीं बदलता
class LevelUpCard extends StatelessWidget {
  const LevelUpCard({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final next = StudentLevel.values[st.level.index + 1];
    return Glass(
      accent: levelColor(next),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(levelIcon(next), color: levelColor(next)),
              const SizedBox(width: 10),
              Expanded(child: Text(s.t('lvup_t'), style: h3)),
            ],
          ),
          const SizedBox(height: 4),
          Text(s.f('lvup_s', {'l': s.t('lv_${st.level.name}_short'), 'n': s.t('lv_${next.name}_short')}), style: small),
          const SizedBox(height: 10),
          // गेम-रूप (19 दिसं 2026): तिरछे 42dp बटन — "बाद में" गहरा, "हाँ" सुनहरा
          Row(
            children: [
              Expanded(
                child: GameBtn(key: const ValueKey('lvup_later'), label: s.t('lvup_later'), kind: GameBtnKind.dark, onTap: st.dismissLevelPrompt),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GameBtn(key: const ValueKey('lvup_yes'), label: s.f('lvup_yes', {'l': s.t('lv_${next.name}_short')}), onTap: () => st.setLevel(next)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ALFA की ऑफ़लाइन कोचिंग व फ़िज़िकल (निदेशक: इसका प्रचार ठीक है; बाकी ALFA-प्रचार कम)
class CampusCard extends StatelessWidget {
  const CampusCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget fee(String label, String amount) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: C.card2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.line),
        ),
        child: Column(
          children: [
            Text(amount, style: numStyle(17, color: C.gold)),
            const SizedBox(height: 2),
            Text(label, style: tiny, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
    return Glass(
      accent: C.goldDeep,
      onTap: () => Navigator.push(context, page(const AboutScreen())),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_rounded, color: C.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(s.t('campus_t'), style: h3)),
            ],
          ),
          const SizedBox(height: 4),
          Text(s.t('campus_s'), style: small),
          const SizedBox(height: 12),
          Row(children: [fee(s.t('fee_written'), '₹1,000'), const SizedBox(width: 8), fee(s.t('fee_physical'), '₹1,000'), const SizedBox(width: 8), fee(s.t('fee_combined'), '₹1,200')]),
          const SizedBox(height: 6),
          Text(s.t('fee_per_month'), style: tiny),
          const SizedBox(height: 12),
          PrimaryButton(
            outline: true,
            color: C.jobs,
            icon: Icons.chat_rounded,
            label: s.t('campus_whatsapp'),
            onPressed: () => openLink(context, '$whatsappUrl?text=${Uri.encodeComponent(s.t('wa_prefill'))}'),
          ),
        ],
      ),
    );
  }
}
