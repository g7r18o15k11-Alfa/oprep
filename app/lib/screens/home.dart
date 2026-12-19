import 'package:material_ui/material_ui.dart';

import '../master/master_screens.dart';
import '../core/app_state.dart';
import '../core/flavor.dart';
import '../engine/qfilter.dart';
import '../integrations.dart';
import 'qfilter_sheet.dart';
import '../widgets/ai_teacher_button.dart' show AiTeacherButton;
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/photo_avatar.dart';
import '../widgets/sensitive.dart';
import '../widgets/voice_button.dart';
import 'about.dart';
import 'onboarding.dart' show ProfileEditScreen;
import 'inbox.dart' show NotifyBell;
import 'shell.dart';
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
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        const HomeHeader(),
        const MovedHint(),
        // v0.3.2: मित्र ने "साथ पढ़ें" बुलाया हो तो (घर: स्टडी रूम)
        if (st.cloud.signedIn) ...[const SizedBox(height: 8), const TogetherInviteBanner()],
        const StudyTodayBox(),
        TodayMission(exam: exam, items: items, available: _usable(st, exam), fallback: exam != st.exam ? s.f('td_exam_fallback', {'a': st.examName(st.exam), 'b': st.examName(exam)}) : null),
      ],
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
    backgroundColor: const Color(0xFF121722),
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
              // v0.4.0: सारी परीक्षाएँ (मास्टर बैंक) — SSC, रेलवे, UP, रक्षा, PSC …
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
          borderRadius: BorderRadius.circular(999),
          onTap: () => st.setLang(st.lang == 'hi' ? 'en' : 'hi'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF151C2A),
                  shape: BoxShape.circle,
                  border: Border.all(color: C.line),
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
  const LangDropChip({super.key, this.compact = false});

  /// तंग जगह: केवल "हिं ▾" / "EN ▾"
  final bool compact;

  static Future<void> pick(BuildContext context) async {
    final st = AppScope.read(context);
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    RelativeRect? pos;
    if (box != null && overlay != null && box.hasSize) {
      final tl = box.localToGlobal(Offset(0, box.size.height), ancestor: overlay);
      final br = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
      pos = RelativeRect.fromRect(Rect.fromPoints(tl, br), Offset.zero & overlay.size);
    }
    PopupMenuItem<String> item(String code, String label) => PopupMenuItem<String>(
      key: ValueKey('lang_opt_$code'),
      value: code,
      height: 44,
      child: Row(
        children: [
          Icon(st.lang == code ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 18, color: G.gold2),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white),
          ),
        ],
      ),
    );
    final v = await showMenu<String>(
      context: context,
      position: pos ?? const RelativeRect.fromLTRB(1000, 80, 8, 0),
      color: G.s1,
      shape: const ChamferShape(cut: 8, side: BorderSide(color: G.gold2, width: 1.2)),
      items: [item('hi', 'हिंदी'), item('en', 'English')],
    );
    if (v != null && v != st.lang) st.setLang(v);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final hi = st.lang == 'hi';
    final label = compact ? (hi ? 'हिं' : 'EN') : st.s.t('ga_lang_chip');
    const shape = SlantBorder(slant: 6);
    return Semantics(
      button: true,
      label: 'भाषा बदलें / Change language',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('lang_chip'),
        behavior: HitTestBehavior.opaque,
        onTap: () => pick(context),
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
                  const Icon(Icons.arrow_drop_down_rounded, size: 18, color: G.onGold),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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

/// हेडर (गेम-रूप, निदेशक 19 दिसं 2026 — mockup ①): पतला प्लेयर-कार्ड, एक पंक्ति: ☰ (चमकता) · षट्कोण सुनहरे फ़्रेम में
/// बड़ा अवतार + "LV n" · चमकता नाम + "ID · @username" सुनहरी पट्टी · सिक्के (लगातार चमक → "सिक्के कहाँ लगाएँ")।
/// नीचे पतली पंक्ति (दाएँ): 🔥 लगातार दिन · 🔔 · "भाषा: हिंदी ▾"। फिर सुनहरी रेखा।
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final narrow = MediaQuery.sizeOf(context).width < 350;
    final user = st.cloud.signedIn ? st.cloud.username : null;
    final av = narrow ? 46.0 : 50.0;
    final name = st.profile.name.isEmpty ? 'OPrep' : st.profile.name;
    final streak = st.streak;
    final avatar = Semantics(
      button: true,
      label: s.t('my_profile'),
      child: GestureDetector(
        key: const ValueKey('home_avatar'),
        behavior: HitTestBehavior.opaque,
        onTap: () => openProfile(context),
        child: SizedBox(
          width: av + 4,
          height: av + 8,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              ClipPath(
                clipper: const HexClipper(),
                child: Container(
                  width: av,
                  height: av,
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: G.goldGrad),
                  ),
                  child: ClipPath(
                    clipper: const HexClipper(),
                    child: ColoredBox(
                      color: G.s1,
                      // v0.3.7: अपनी फ़ोटो (हो तो) — सिर्फ़ ख़ुद को और आपसी दोस्तों को दिखती है
                      child: MyPhotoOr(
                        size: av - 5,
                        fallback: Integrations.avatar(level: st.coins.levelIndex, size: av - 5, equipped: st.coins.equippedSet),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(bottom: 0, left: 0, child: GoldTag(s.f('ga_lv', {'n': st.coins.levelIndex + 1}), size: 9.5)),
            ],
          ),
        ),
      ),
    );
    final nameCol = Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openProfile(context),
        child: Sensitive(
          child: Column(
            key: const ValueKey('home_name'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // पूरा नाम पढ़ा जाए: जगह कम हो तो अक्षर थोड़े छोटे (20 → 13), फिर भी न आए तो "…"
              LayoutBuilder(
                builder: (context, box) {
                  var size = narrow ? 18.0 : 20.0;
                  while (size > 13) {
                    final tp = TextPainter(
                      text: TextSpan(
                        text: name,
                        style: DefaultTextStyle.of(context).style.merge(ts(size, w: FontWeight.w800, h: 1.15)),
                      ),
                      textDirection: TextDirection.ltr,
                      textScaler: MediaQuery.textScalerOf(context),
                      maxLines: 1,
                    )..layout();
                    if (tp.width <= box.maxWidth) break;
                    size -= .5;
                  }
                  return ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (r) => const LinearGradient(colors: [Colors.white, G.gold1, G.gold2], stops: [0, .55, 1]).createShader(r),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(size, w: FontWeight.w800, c: Colors.white, h: 1.15),
                    ),
                  );
                },
              ),
              if (user != null && user.isNotEmpty) ...[
                const SizedBox(height: 3),
                Container(
                  key: const ValueKey('home_username'),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
                  decoration: const ShapeDecoration(
                    shape: SlantBorder(slant: 5),
                    gradient: LinearGradient(colors: [G.gold1, G.gold2]),
                  ),
                  child: Text(
                    s.f('ga_id', {'u': '@$user'}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 11, color: G.onGold, height: 1.25),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    final coins = Semantics(
      label: s.t('coin_hub_title'),
      child: CoinShine(key: coinChipKey, text: compactCoins(st.coins.balance, st.lang), onTap: CoinChip.openHub == null ? null : () => CoinChip.openHub!(context)),
    );
    return Column(
      key: const ValueKey('home_header'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GameCard(
          pad: const EdgeInsets.fromLTRB(4, 3, 8, 3),
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                MenuGlowButton(key: const ValueKey('menu_button'), onTap: () => HomeShell.openMenu(context)),
                const SizedBox(width: 6),
                avatar,
                const SizedBox(width: 8),
                nameCol,
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: narrow ? 92 : 112),
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: coins),
                ),
              ],
            ),
          ),
        ),
        // पतली दूसरी पंक्ति (दाएँ): 🔊 · 🔥 · 🔔 · भाषा
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const VoiceReplayButton('today', size: 26, minWidth: 40, minHeight: 40),
              // AI टीचर (निदेशक, 19 दिसं): हर मुख्य टैब के ऊपर — यहाँ बाईं ख़ाली जगह में, पूरे नाप का (FittedBox में नहीं, ताकि छोटा न हो)
              AiTeacherButton(label: MediaQuery.sizeOf(context).width >= 360),
              const Spacer(),
              Flexible(
                flex: 20,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (streak > 0) ...[
                        Container(
                          key: const ValueKey('home_streak'),
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          decoration: ShapeDecoration(
                            shape: const SlantBorder(slant: 6, side: BorderSide(color: G.orange, width: 1.2)),
                            gradient: LinearGradient(colors: [G.deep(G.orange, .5), G.s1]),
                          ),
                          child: StreakFlame(streak: streak, studiedToday: st.tracker.todaySeconds > 0, evening: st.now.hour >= 18),
                        ),
                        const SizedBox(width: 4),
                      ],
                      const NotifyBell(size: 34),
                      const SizedBox(width: 2),
                      const LangDropChip(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const GoldDivider(margin: EdgeInsets.fromLTRB(4, 0, 4, 4)),
      ],
    );
  }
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
          AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final v = Curves.easeInOut.transform(_c.value);
              return Transform.rotate(
                angle: _nudge ? (v - .5) * .2 : 0,
                child: Transform.scale(scale: 1 + .05 * v, child: child),
              );
            },
            child: const Icon(Icons.local_fire_department_rounded, color: C.physical, size: 18),
          ),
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

  static const colors = [Color(0xFFEFFAD0), Color(0xFFC9F24D), Color(0xFF8FD14F), Color(0xFF4CAF50), Color(0xFF2E7D32)];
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
  'notes' => (Icons.menu_book_rounded, C.notes),
  'ol' => (Icons.bolt_rounded, C.ol),
  'quiz' => (Icons.quiz_rounded, C.mcq),
  'paper' => (Icons.description_rounded, C.mock),
  'room' => (Icons.timer_rounded, C.ol),
  'arcade' => (Icons.sports_esports_rounded, C.games),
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
