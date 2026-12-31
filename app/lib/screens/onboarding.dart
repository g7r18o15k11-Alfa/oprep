import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/photo_service.dart';
import '../cloud/sync_logic.dart' show minAppAge;
import '../core/app_state.dart';
import '../core/flavor.dart';
import '../core/l10n.dart';
import '../core/profile.dart';
import '../core/storage.dart';
import '../core/voice_guide.dart';
import '../engine/eligibility.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart';
import '../widgets/gfx/game.dart' show GameBtn, GameBtnKind, ChamferShape;
import '../widgets/page_kit.dart';
import '../widgets/sensitive.dart';
import '../cloud/cloud_service.dart' show CloudStatus;
import 'cloud_ui.dart';
import 'my_profile.dart';
import 'eligibility.dart';
import 'placement.dart';
import 'privacy.dart';
import 'qfilter_sheet.dart';
import '../engine/qfilter.dart';

/// शुरुआत: (0) "अपनी भाषा चुनें" (दो बड़े कार्ड; छूते ही ऐप की भाषा + उसी भाषा में आवाज़ से स्वागत) → (1) परीक्षा-चयन →
/// (2) छात्र-जानकारी (हर सवाल के नीचे कारण) + निजता-संदेश → (3) 18 से कम हों तो अभिभावक की अनुमति → स्तर →
/// (4) तुरंत "आप X भर्तियों के योग्य"। सिपाही-ऐप (flavor constable): परीक्षा-चरण नहीं — परीक्षा पहले से
/// "बिहार पुलिस सिपाही"; भाषा के बाद सीधे जानकारी-चरण (उसके ऊपर भी हिंदी/English)।
/// चरणों के अंक (पुराने): 0 परीक्षा · 1 जानकारी · 2 अनुमति · 4 स्तर · 3 नतीजा · 5 भाषा (नया, सबसे पहले)।
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key, this.startStep});

  /// null = पहला चरण (भाषा, [OnboardingFlowState.langStep])
  final int? startStep;
  @override
  State<OnboardingFlow> createState() => OnboardingFlowState();
}

class OnboardingFlowState extends State<OnboardingFlow> {
  /// आवाज़ से मार्गदर्शन (4 दिसंबर 2026): सबसे पहला चरण — "अपनी भाषा चुनें / Choose your language"
  static const langStep = 5;

  /// भाषा के बाद का पहला चरण: सिपाही-ऐप में परीक्षा-चरण (0) नहीं, सीधे जानकारी (1)
  static int get contentStep => Flavor.isConstable ? 1 : 0;
  late int step = widget.startStep == null ? langStep : (widget.startStep! < contentStep ? contentStep : widget.startStep!);
  late Profile draft = AppScope.read(context).profile.copy()..exams = Flavor.lockedExam == null ? AppScope.read(context).profile.exams.toList() : [Flavor.lockedExam!];
  final _form = GlobalKey<ProfileFormState>();

  void go(int s) => setState(() => step = s);

  /// भाषा का कार्ड छुआ: ऐप की भाषा, उसी भाषा में (इस ऐप-रूप का) स्वागत, फिर अगला चरण
  void pickLang(String l) {
    AppScope.read(context).setLang(l);
    unawaited(VoiceGuide.instance.play(VoiceGuide.welcomeId, auto: true));
    go(contentStep);
  }

  bool get _minor {
    final a = draft.ageOn(AppScope.read(context).now);
    return a != null && a < 18;
  }

  void _nextFromDetails() {
    final st = AppScope.read(context);
    final err = _form.currentState?.collect();
    if (err != null) {
      toast(context, st.s.t(err));
      return;
    }
    // login अनिवार्य है और न्यूनतम आयु है (निजता नीति; Play में 18, सीधे APK में 13) — कम आयु पर आगे नहीं बढ़ते
    final age = draft.ageOn(st.now);
    if (st.cloud.requireLogin && age != null && age < minAppAge) {
      toast(context, st.s.t(Flavor.isDirect ? 'ob_under13' : 'ob_under18'));
      return;
    }
    go(_minor ? 2 : 4);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final Widget body = switch (step) {
      langStep => LanguageStep(onPick: pickLang),
      0 => _ExamStep(draft: draft, onChanged: () => setState(() {})),
      // v0.3.6 (निदेशक): शीर्षक · एक डिब्बे में "क्यों + निजता" · तीन खंड (सुनहरी पट्टी) · वैकल्पिक बंद
      1 => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (step == contentStep) ...[const _BrandLangRow(), const SizedBox(height: 10)],
          Text(s.t('ob_details_t'), style: h1.pg),
          const SizedBox(height: 8),
          const _PrivacyLine(),
          const SizedBox(height: 12),
          ProfileForm(key: _form, profile: draft, collapseOptional: true),
        ]),
      2 => ConsentView(draft: draft, onChanged: () => setState(() {})),
      4 => LevelStep(draft: draft, onChanged: () => setState(() {})),
      _ => _ResultStep(draft: draft),
    };
    final canNext = switch (step) {
      0 => draft.exams.isNotEmpty,
      2 => draft.guardianConsent,
      4 => draft.level != null,
      _ => true,
    };
    // v0.3.6: चरण-गिनती सूची से (पहले "जानकारी" और "अनुमति" दोनों पर 2/4 लिखा था; 18 से कम = 5 चरण)
    final order = [langStep, if (contentStep == 0) 0, 1, if (_minor) 2, 4, 3];
    final n = order.indexOf(step) + 1;
    final stepBar = _StepBar(n: n, t: order.length, name: s.t('ob_sn_$step'), inBar: !(step == langStep || step == contentStep));
    // भाषा-चरण और उसके बाद का पहला चरण: बिना AppBar (ऊपर सिर्फ़ चरण-पट्टी); भाषा-चरण पर नीचे का बटन भी नहीं (कार्ड ही बटन)
    final top = step == langStep || step == contentStep;
    return Scaffold(
      appBar: top
          ? null
          : AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => go(switch (step) { 3 => 4, 4 => _minor ? 2 : 1, _ => step - 1 }),
              ),
              titleSpacing: 0,
              title: stepBar,
            ),
      body: SafeArea(
        child: top
            ? Column(children: [Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: stepBar), Expanded(child: body)])
            : body,
      ),
      bottomNavigationBar: step == langStep
          ? null
          : SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (step == 2 && !canNext)
              Padding(
                key: const ValueKey('ob_need_tick'),
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(s.t('ob_need_tick'), textAlign: TextAlign.center, style: ts(13.5, c: C.yellowText.pg, w: FontWeight.w700)),
              ),
            PrimaryButton(
            label: step == 3 ? s.t('ob_start') : s.t('next'),
            onPressed: !canNext
                ? null
                : () {
                    switch (step) {
                      case 0:
                        go(1);
                      case 1:
                        _nextFromDetails();
                      case 2:
                        draft.consentDate = st.today;
                        go(4);
                      case 4:
                        go(3);
                      default:
                        st.completeOnboarding(draft);
                    }
                  },
            ),
          ]),
        ),
      ),
    );
  }
}

/// "चरण 2/4 · आपकी जानकारी" + खानेदार सुनहरी पट्टी
class _StepBar extends StatelessWidget {
  const _StepBar({required this.n, required this.t, required this.name, this.inBar = false});
  final bool inBar;
  final int n, t;
  final String name;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(key: const ValueKey('ob_stepbar'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${s.f('ob_step', {'n': n, 't': t})} · $name', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15.5, w: FontWeight.w800, c: inBar ? (Plain.on ? barInk : C.text) : C.text.pg)),
      const SizedBox(height: 5),
      SizedBox(width: 200, child: HudBar(value: n / t, segments: t, color: inBar && Plain.on ? Plain.white : C.goldLight, color2: inBar && Plain.on ? Plain.white : C.gold, height: 8)),
    ]);
  }
}

/// जानकारी-पन्ने पर: क्यों पूछते हैं + निजता एक पंक्ति में; "पूरी बात पढ़ें" दबाने पर पूरा निजता-संदेश (पाठ वही)
class _PrivacyLine extends StatefulWidget {
  const _PrivacyLine();
  @override
  State<_PrivacyLine> createState() => _PrivacyLineState();
}

class _PrivacyLineState extends State<_PrivacyLine> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return InfoBox(
      key: const ValueKey('ob_privacy_line'),
      tone: C.green,
      onTap: () => setState(() => _open = !_open),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('ob_details_s'), style: ts(13.5, c: C.text, h: 1.35)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lock_rounded, color: C.greenText, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text(s.t('ob_privacy_line'), style: ts(13.5, c: C.greenText, w: FontWeight.w700, h: 1.35))),
        ]),
        const SizedBox(height: 2),
        Row(children: [
          Text(s.t('ob_privacy_more'), style: ts(13, c: C.greenText, w: FontWeight.w800)),
          DropArrow(open: _open, color: C.greenText, size: 18),
        ]),
        if (_open) ...[const SizedBox(height: 6), Text(privacyText(s), style: ts(13.5, c: C.text, h: 1.45))],
      ]),
    );
  }
}

/// सिपाही-ऐप का पहला चरण (जानकारी) — ऊपर OPrep + हिंदी/English + परीक्षा का (न बदलने वाला) बिल्ला
class _BrandLangRow extends StatelessWidget {
  const _BrandLangRow();
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Column(key: const ValueKey('ob_brand_lang'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'O', style: TextStyle(color: Plain.on ? Plain.green : C.gold.pg)),
            TextSpan(text: 'Prep'),
          ]),
          style: numStyle(30).pg,
        ),
        const Spacer(),
        for (final l in ['hi', 'en']) ...[
          const SizedBox(width: 8),
          Choice(label: l == 'hi' ? 'हिंदी' : 'English', selected: st.lang == l, pill: true, onTap: () => st.setLang(l)),
        ],
      ]),
      const SizedBox(height: 4),
      ExamBadge(st.s.t('exam_${Flavor.constableExam}'), key: const ValueKey('ob_locked_exam'), compact: true),
    ]);
  }
}

/// पहला चरण (नए छात्र): "अपनी भाषा चुनें / Choose your language" — दो बड़े कार्ड (हिंदी / English), सुनहरी पट्टी वाले डिब्बे में।
/// छूते ही [onPick] (भाषा + स्वागत की आवाज़ + अगला चरण)। पाठ दोनों भाषाओं में, क्योंकि अभी भाषा चुनी नहीं गई।
class LanguageStep extends StatelessWidget {
  const LanguageStep({super.key, required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    const hi = S('hi'), en = S('en');
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      Text.rich(
        TextSpan(children: [
          TextSpan(text: 'O', style: TextStyle(color: Plain.on ? Plain.green : C.gold.pg)),
          TextSpan(text: 'Prep'),
        ]),
        style: numStyle(30).pg,
      ),
      const SizedBox(height: 6),
      SectionBox(
        key: const ValueKey('ob_lang_box'),
        title: '${hi.t('ob_lang_t')} / ${en.t('ob_lang_t')}',
        titleSize: 17.5,
        icon: Icons.translate_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final l in const ['hi', 'en']) ...[
            _LangCard(lang: l, selected: st.lang == l, onTap: () => onPick(l)),
            const SizedBox(height: 12),
          ],
          Text(hi.t('ob_lang_s'), style: ts(13.5, c: C.muted, h: 1.4)),
          const SizedBox(height: 4),
          Text(en.t('ob_lang_s'), style: ts(13.5, c: C.muted, h: 1.4)),
        ]),
      ),
    ]);
  }
}

/// भाषा का बड़ा कार्ड: सुनहरा गोला (हिं / EN) · भाषा का नाम · "हिंदी में पढ़ें और सुनें" · →
class _LangCard extends StatelessWidget {
  const _LangCard({required this.lang, required this.selected, required this.onTap});
  final String lang;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = S(lang);
    return Material(
      color: selected ? C.goldBg : C.fieldFill,
      // दौर 2: गोल (16) नहीं — कटे कोने
      shape: ChamferShape(cut: 12, side: BorderSide(color: selected ? C.gold : C.gold.withValues(alpha: .45), width: selected ? 2 : 1.4)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('ob_lang_$lang'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle, // oval-ok: सजावटी आइकन-गोला (बटन नहीं)
                gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8)]),
              ),
              child: Text(lang == 'hi' ? 'अ' : 'A', style: ts(20, w: FontWeight.w900, c: C.onGold, h: 1.1)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('ob_lang_name'), style: ts(24, w: FontWeight.w800, c: C.text, h: 1.15)),
                const SizedBox(height: 2),
                Text(s.t('ob_lang_card'), style: ts(14, c: C.muted, h: 1.3)),
              ]),
            ),
            const Icon(Icons.arrow_forward_rounded, color: C.gold, size: 26),
          ]),
        ),
      ),
    );
  }
}

class _ExamStep extends StatelessWidget {
  const _ExamStep({required this.draft, required this.onChanged});
  final Profile draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      Row(children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'O', style: TextStyle(color: Plain.on ? Plain.green : C.gold.pg)),
            const TextSpan(text: 'Prep'),
          ]),
          style: numStyle(30).pg,
        ),
        const Spacer(),
        for (final l in ['hi', 'en']) ...[
          const SizedBox(width: 8),
          Choice(label: l == 'hi' ? 'हिंदी' : 'English', selected: st.lang == l, pill: true, onTap: () => st.setLang(l)),
        ],
      ]),
      const SizedBox(height: 4),
      Text(s.t('app_tagline'), style: TextStyle(color: C.muted.pg, fontSize: 15)),
      const SizedBox(height: 6),
      // v0.3.6: सवाल सुनहरी पट्टी पर, सारे विकल्प उसी डिब्बे में
      SectionBox(
        key: const ValueKey('ob_exam_box'),
        title: s.t('ob_exam_q'),
        titleSize: 17.5,
        sub: s.t('ob_exam_why'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final e in appExams) ...[
            _ExamTile(
              exam: e,
              selected: draft.exams.contains(e),
              onTap: () {
                draft.exams.contains(e) ? draft.exams.remove(e) : draft.exams.add(e);
                onChanged();
              },
            ),
            const SizedBox(height: 8),
          ],
          Text(s.t('ob_exam_multi'), style: small),
        ]),
      ),
    ]);
  }
}

class _ExamTile extends StatelessWidget {
  const _ExamTile({required this.exam, required this.selected, required this.onTap});
  final String exam;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final avail = st.examAvailable(exam);
    return Box(
      onTap: onTap,
      color: selected ? C.goldBg : C.fieldFill,
      border: selected ? C.gold : C.fieldLine,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Icon(selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: selected ? C.gold : C.faint),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('exam_$exam'), style: h3),
            Text(s.t('exam_${exam}_sub'), style: small),
          ]),
        ),
        if (!avail) const SoonTag(),
      ]),
    );
  }
}

/// निजता-संदेश — सिर्फ़ सच्ची बातें। ट्रायल: डेटा सिर्फ़ इसी फ़ोन में।
/// TODO(firebase): Firebase (Google Cloud, भारत region asia-south1) जुड़ने पर 'privacy_firebase'
/// वाला संदेश दिखाएँ — तब तक नहीं, क्योंकि अभी कोई server नहीं है।
class PrivacyNote extends StatelessWidget {
  const PrivacyNote({super.key, this.compact = false});

  /// प्रोफ़ाइल पन्ना: एक पंक्ति + "पूरी बात पढ़ें" (समीक्षा 06: नीचे निजता का बहुत लंबा पाठ)
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    if (compact) {
      return InfoBox(
        key: const ValueKey('privacy_note_compact'),
        tone: C.green,
        // दौर 2: नीचे का सादा sheet नहीं — नया "निजता और शर्तें" पन्ना
        onTap: () => openPrivacy(context),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lock_rounded, color: C.greenText, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('ob_privacy_line'), style: ts(13.5, c: C.text, h: 1.35)),
              const SizedBox(height: 2),
              Text('${s.t('ob_privacy_more')} ›', style: ts(13, c: C.greenText, w: FontWeight.w800)),
            ]),
          ),
        ]),
      );
    }
    return Box(
      color: C.greenBg,
      border: const Duo(0xFF1F3A28, 0xFFE8F3EB, 0xFFE6F4EB),
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lock_rounded, color: C.greenText, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('privacy_t'), style: const TextStyle(fontWeight: FontWeight.w800, color: C.greenText, fontSize: 15)),
            const SizedBox(height: 4),
            Text(privacyText(s), style: const TextStyle(color: C.text, fontSize: 14, height: 1.45)),
          ]),
        ),
      ]),
    );
  }
}

/// छात्र-जानकारी फ़ॉर्म — शुरुआत और "प्रोफ़ाइल बदलें" दोनों में
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.profile, this.showExams = false, this.showDistrict = false, this.collapseOptional = false});
  final Profile profile;
  final bool showExams;

  /// onboarding: "शारीरिक माप (वैकल्पिक)" बंद रहे, दबाकर खुले (need-to-know)
  final bool collapseOptional;

  /// v0.3.2 "मेरी प्रोफ़ाइल": ज़िला भी (लीडरबोर्ड/दोस्तों में दिखता है)
  final bool showDistrict;
  @override
  State<ProfileForm> createState() => ProfileFormState();
}

class ProfileFormState extends State<ProfileForm> {
  late final _name = TextEditingController(text: widget.profile.name);
  late final _h = TextEditingController(text: _numText(widget.profile.heightCm));
  late final _c = TextEditingController(text: _numText(widget.profile.chestCm));
  late final _w = TextEditingController(text: _numText(widget.profile.weightKg));
  late final _dist = TextEditingController(text: widget.profile.district ?? '');
  int? _d, _m, _y;

  static String _numText(double? v) => v == null ? '' : (v == v.roundToDouble() ? '${v.toInt()}' : '$v');

  @override
  void initState() {
    super.initState();
    final dob = widget.profile.dob;
    if (dob != null) {
      final d = parseDay(dob);
      _d = d.day;
      _m = d.month;
      _y = d.year;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _h, _c, _w, _dist]) {
      c.dispose();
    }
    super.dispose();
  }

  /// ग़लती वाला खाना (v0.3.6: ग़लती उसी खाने पर लाल + वहाँ तक scroll; toast भी)
  String? _errKey;
  bool _bodyOpen = false;
  final _keys = {for (final f in ['exams', 'name', 'dob', 'district', 'height', 'chest', 'weight']) f: GlobalKey()};
  static const _errField = {
    'ob_need_name': 'name',
    'ob_need_dob': 'dob',
    'ob_bad_dob': 'dob',
    'ob_bad_height': 'height',
    'ob_bad_chest': 'chest',
    'ob_bad_weight': 'weight',
    'ob_need_exam': 'exams',
    'ob_bad_district': 'district',
  };

  /// मान draft में भरें; ग़लती हो तो l10n key लौटाएँ (और वह खाना लाल दिखे)
  String? collect() {
    final err = _collect();
    setState(() {
      _errKey = err;
      if (const {'height', 'chest', 'weight'}.contains(_errField[err])) _bodyOpen = true;
    });
    final f = _errField[err];
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _keys[f]?.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 250), alignment: .2);
      });
    }
    return err;
  }

  String? _errFor(S s, String field) => _errKey != null && _errField[_errKey] == field ? s.t(_errKey!) : null;

  String? _collect() {
    final p = widget.profile;
    if (_name.text.trim().isEmpty) return 'ob_need_name';
    if (_d == null || _m == null || _y == null) return 'ob_need_dob';
    final dt = DateTime(_y!, _m!, _d!);
    if (dt.month != _m) return 'ob_bad_dob';
    p.name = _name.text.trim();
    p.dob = dayKey(dt);
    double? num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));
    p.heightCm = num(_h);
    p.chestCm = p.gender == 'M' ? num(_c) : null;
    p.weightKg = num(_w);
    if (p.heightCm != null && (p.heightCm! < 100 || p.heightCm! > 230)) return 'ob_bad_height';
    if (p.chestCm != null && (p.chestCm! < 50 || p.chestCm! > 150)) return 'ob_bad_chest';
    if (p.weightKg != null && (p.weightKg! < 25 || p.weightKg! > 200)) return 'ob_bad_weight';
    if (widget.showExams && p.exams.isEmpty) return 'ob_need_exam';
    if (widget.showDistrict) {
      final d = _dist.text.trim();
      if (d.length > 40) return 'ob_bad_district';
      p.district = d.isEmpty ? null : d;
    }
    return null;
  }

  /// एक सवाल (v0.3.6): पूरा-वाक्य लेबल ऊपर · खाना · "यह क्यों पूछा? ▾" · ग़लती उसी जगह
  Widget _field(S s, String key, Widget child, {bool optional = false, String? helper}) => KeyedSubtree(
        key: _keys[key],
        child: FieldBlock(label: s.t('fq_$key'), optional: optional, why: helper == null ? s.t('why_$key') : null, helper: helper, error: _errFor(s, key), child: child),
      );

  Widget _choices(List<String> values, String current, String prefix, ValueChanged<String> onPick, S s) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in values) Choice(label: s.t('$prefix$v'), selected: current == v, onTap: () => setState(() => onPick(v))),
        ],
      );

  Widget _numField(TextEditingController c, String unit, String key) => GlowFocus(
        child: TextField(
          key: ValueKey('pf_$key'),
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          decoration: InputDecoration(suffixText: unit, suffixStyle: const TextStyle(color: C.muted), hintText: s0.t('ob_num_hint')),
        ),
      );

  S get s0 => AppScope.read(context).s;

  Widget _drop<T>(String hint, T? value, List<T> items, String Function(T) label, ValueChanged<T?> onChanged, {bool error = false}) => Expanded(
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: fieldBox(error: error),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(elevation: Plain.on ? 0 : 8, 
              value: value,
              isExpanded: true,
              dropdownColor: C.card,
              icon: const DropArrow(icon: Icons.arrow_drop_down_rounded, color: C.muted, size: 26),
              hint: Text(hint, style: const TextStyle(color: C.muted)),
              style: const TextStyle(fontFamily: 'Mukta', fontSize: 16, color: C.text, fontWeight: FontWeight.w600),
              items: [for (final i in items) DropdownMenuItem<T>(value: i, child: Text(label(i)))],
              onChanged: (v) => setState(() => onChanged(v)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final p = widget.profile;
    final nowYear = st.now.year;
    final dobErr = _errFor(s, 'dob') != null;
    final bodyOpen = _bodyOpen || !widget.collapseOptional;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 1. आपके बारे में
      SectionBox(
        key: const ValueKey('pf_sec_about'),
        title: s.t('ob_sec_about'),
        icon: Icons.person_rounded,
        tone: C.gold,
        margin: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.showExams)
            _field(
              s,
              'exams',
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in appExams)
                  Choice(
                    label: s.t('exam_$e'),
                    selected: p.exams.contains(e),
                    many: true,
                    onTap: () => setState(() => p.exams.contains(e) ? p.exams.remove(e) : p.exams.add(e)),
                  ),
              ]),
            ),
          _field(
            s,
            'name',
            // v0.3.4: रिकॉर्डिंग के दौरान असली नाम धुंधला
            Sensitive(
              child: GlowFocus(
                child: TextField(
                  key: const ValueKey('pf_name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(hintText: s.t('ob_name_hint'), error: _errFor(s, 'name') == null ? null : const SizedBox.shrink()),
                ),
              ),
            ),
            helper: s.t('ob_name_helper'),
          ),
          _field(
            s,
            'dob',
            Sensitive(child: Row(children: [
              _drop<int>(s.t('day'), _d, List.generate(31, (i) => i + 1), (v) => '$v', (v) => _d = v, error: dobErr),
              const SizedBox(width: 8),
              _drop<int>(s.t('month'), _m, List.generate(12, (i) => i + 1), (v) => s.t('mo_$v'), (v) => _m = v, error: dobErr),
              const SizedBox(width: 8),
              _drop<int>(s.t('year'), _y, List.generate(45, (i) => nowYear - 12 - i), (v) => '$v', (v) => _y = v, error: dobErr),
            ])),
          ),
          _field(s, 'gender', _choices(genders, p.gender, 'g_', (v) => p.gender = v, s)),
        ]),
      ),
      // 2. भर्ती के नियम जाँचने के लिए
      SectionBox(
        key: const ValueKey('pf_sec_rules'),
        title: s.t('ob_sec_rules'),
        icon: Icons.rule_rounded,
        tone: C.notes,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _field(s, 'category', _choices(categories, p.category, 'cat_', (v) => p.category = v, s)),
          _field(s, 'domicile', _choices(domicileStates, p.domicile, 'st_', (v) => p.domicile = v, s)),
          _field(s, 'education', _choices(educationLevels, p.education, 'edu_', (v) => p.education = v, s)),
          if (widget.showDistrict)
            _field(
              s,
              'district',
              GlowFocus(
                child: TextField(
                  key: const ValueKey('pf_district'),
                  controller: _dist,
                  maxLength: 40,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(hintText: s.t('ob_district_hint'), counterText: ''),
                ),
              ),
              optional: true,
            ),
        ]),
      ),
      // 3. शारीरिक माप (वैकल्पिक) — onboarding में बंद, दबाकर खुले
      SectionBox(
        key: const ValueKey('pf_sec_body'),
        title: s.t('ob_sec_body'),
        icon: Icons.straighten_rounded,
        tone: C.physical,
        sub: s.t('ob_sec_body_s'),
        trailing: widget.collapseOptional
            ? IconButton(
                key: const ValueKey('pf_body_toggle'),
                tooltip: s.t('ob_sec_body'),
                onPressed: () => setState(() => _bodyOpen = !_bodyOpen),
                icon: DropArrow(open: bodyOpen, color: C.muted),
              )
            : null,
        child: !bodyOpen
            ? InkWell(
                key: const ValueKey('pf_body_open'),
                borderRadius: opRadius(10),
                onTap: () => setState(() => _bodyOpen = true),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: Plain.h(44)),
                  child: Align(alignment: Alignment.centerLeft, child: Text(s.t('ob_sec_body_open'), style: ts(14.5, w: FontWeight.w800, c: C.physical))),
                ),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _field(s, 'height', _numField(_h, s.t('cm'), 'height'), optional: true),
                if (p.gender == 'M') _field(s, 'chest', _numField(_c, s.t('cm'), 'chest'), optional: true),
                _field(s, 'weight', _numField(_w, s.t('kg'), 'weight'), optional: true),
              ]),
      ),
    ]);
}
}

/// 18 वर्ष से कम: अभिभावक की अनुमति
class ConsentView extends StatelessWidget {
  const ConsentView({super.key, required this.draft, required this.onChanged});
  final Profile draft;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      SectionBox(
        title: s.t('consent_t'),
        icon: Icons.family_restroom_rounded,
        titleSize: 17.5,
        margin: EdgeInsets.zero,
        child: Text(s.t('consent_b'), style: const TextStyle(fontSize: 16, color: C.text, height: 1.5)),
      ),
      const SizedBox(height: 12),
      Box(
        key: const ValueKey('consent_box'),
        onTap: () {
          draft.guardianConsent = !draft.guardianConsent;
          onChanged();
        },
        color: draft.guardianConsent ? C.goldBg : C.fieldFill,
        border: draft.guardianConsent ? C.gold : C.fieldLine,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(draft.guardianConsent ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
              color: draft.guardianConsent ? C.gold : C.faint),
          const SizedBox(width: 12),
          Expanded(child: Text(s.t('consent_check'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.4))),
        ]),
      ),
      const SizedBox(height: 14),
      const PrivacyNote(),
    ]);
  }
}

/// पढ़ाई का स्तर: 🌱 शुरुआत / 📘 मध्यम / 🔥 एडवांस + वैकल्पिक 10 प्रश्नों की "स्तर-जाँच"
class LevelStep extends StatelessWidget {
  const LevelStep({super.key, required this.draft, required this.onChanged});
  final Profile draft;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final st = AppScope.read(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      SectionBox(
        title: s.t('ob_level_t'),
        titleSize: 17.5,
        sub: s.t('ob_level_s'),
        margin: EdgeInsets.zero,
        child: LevelCards(
        value: draft.level == null ? null : levelFromId(draft.level),
        onPick: (l) {
          draft.level = l.name;
          onChanged();
        },
      )),
      const SizedBox(height: 12),
      Box(
        key: const ValueKey('placement_start'),
        onTap: () async {
          final exam = draft.exams.firstWhere(st.examAvailable, orElse: () => '');
          if (exam.isEmpty) return;
          final l = await openPlacement(context, exam: exam);
          if (l != null) {
            draft.level = l.name;
            onChanged();
          }
        },
        child: Row(children: [
          const Icon(Icons.fact_check_outlined, color: C.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('pl_take'), style: h3),
              Text(s.t('pl_take_s'), style: small),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
      const SizedBox(height: 10),
      InfoBox(child: Text(s.t('lv_change_later'), style: small)),
    ]);
  }
}

class _ResultStep extends StatelessWidget {
  const _ResultStep({required this.draft});
  final Profile draft;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    // दौर 2 (जाँच-रिपोर्ट #2): पहले `!hasData → Loading()` बिना त्रुटि-शाखा → AsyncBody (लोडिंग / त्रुटि + दोबारा कोशिश)।
    // ख़ाली सूची पर भी आगे बढ़ने का रास्ता (लॉग-इन कार्ड) बना रहे, इसलिए यहाँ ख़ाली-हालत अलग नहीं।
    return AsyncBody<List<EligResult>>(
      id: 'ob_result',
      load: () => eligibilityFor(st, draft),
      builder: (context, rs) {
        final n = rs.where((r) => r.eligible).length;
        return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          Sensitive(child: Text(s.f('ob_hi_name', {'name': draft.name.split(' ').first}), style: h1.pg)),
          const SizedBox(height: 12),
          EligSummary(count: n, total: rs.length),
          const SizedBox(height: 4),
          KitNote(s.t('elig_basis'), icon: Icons.gavel_rounded),
          for (final r in rs) EligCard(r: r),
          if (st.cloud.available && !st.cloud.requireLogin) ...[
            const SizedBox(height: 6),
            OnboardingLoginCard(draft: draft),
          ],
        ]);
      },
    );
  }
}

/// onboarding के अंत में "Google से जुड़ें" (वैकल्पिक) — पहले प्रोफ़ाइल पूरी, फिर login
class OnboardingLoginCard extends StatelessWidget {
  const OnboardingLoginCard({super.key, required this.draft});
  final Profile draft;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Box(
      key: const ValueKey('ob_login'),
      color: const Duo(0xFF101A2A, 0xFFFFFDF6, 0xFFFFFFFF),
      border: const Duo(0xFF26406A, 0xFFCDBF95, 0xFFD5DCE6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('cl_join_t'), style: h3),
        const SizedBox(height: 2),
        Text(s.t('cl_ob_s'), style: small),
        const SizedBox(height: 4),
        Text(s.t('cl_privacy_line'), style: const TextStyle(fontSize: 12.5, color: C.greenText, height: 1.4)),
        const SizedBox(height: 10),
        PrimaryButton(
          label: s.t('cl_join'),
          icon: Icons.login_rounded,
          outline: true,
          onPressed: () async {
            st.completeOnboarding(draft);
            await Future<void>.delayed(const Duration(milliseconds: 300));
            final c = navigatorKey.currentContext;
            if (c != null && c.mounted) await googleLogin(c);
          },
        ),
      ]),
    );
  }
}

/// "मेरी प्रोफ़ाइल" (v0.3.2) — मेनू के ऊपर अवतार/नाम, Home का अवतार, मेनू-पंक्ति "मेरी प्रोफ़ाइल और जानकारी बदलें",
/// सेटिंग → प्रोफ़ाइल। ऊपर: अवतार (दुकान में बदलें) + username (खाता हो तो, अनोखा); नीचे वही फ़ॉर्म (हर फ़ील्ड के
/// साथ "यह क्यों पूछा?") + ज़िला + परीक्षाएँ। सहेजने पर योग्यता अपने-आप दोबारा गिनी जाती है (Home/योग्यता प्रोफ़ाइल
/// बदलते ही फिर से जाँचते हैं)।
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});
  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final Profile draft = AppScope.read(context).profile.copy();
  final _form = GlobalKey<ProfileFormState>();
  late final TextEditingController _un;
  String? _unErr;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _un = TextEditingController(text: AppScope.read(context).cloud.username ?? '');
  }

  @override
  void dispose() {
    _un.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final st = AppScope.read(context);
    final s = st.s;
    final err = _form.currentState?.collect();
    if (err != null) {
      toast(context, s.t(err));
      return;
    }
    // Play वाला रूप केवल 18+: कम आयु वाली जन्मतिथि सहेजते ही ऐप बंद हो जाता, इसलिए पहले बताओ
    final age = draft.ageOn(st.now);
    if (!Flavor.isDirect && st.cloud.requireLogin && age != null && age < 18) {
      toast(context, s.t('ob_under18'));
      return;
    }
    final cloud = st.cloud;
    if (cloud.signedIn && _un.text.trim().toLowerCase() != (cloud.username ?? '')) {
      setState(() => _busy = true);
      final e = await cloud.changeUsername(_un.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _unErr = e == null ? null : s.t(e);
      });
      if (e != null) {
        toast(context, s.t(e));
        return;
      }
    }
    final districtChanged = draft.district != st.profile.district;
    st.updateProfile(draft);
    if (cloud.signedIn && districtChanged) cloud.syncNow(force: true).ignore();
    PhotoService.of(cloud).syncMine().ignore(); // जन्मतिथि बदलकर 18 से कम हुई: दोस्तों को दिखती फ़ोटो हटे
    if (!mounted) return;
    Navigator.pop(context);
    toast(context, s.t('prof_saved'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final cloud = st.cloud;
    return Scaffold(
      // खंड G (फ़ोन-जाँच 3): बीच में बड़ा "MY PROFILE"; ऊपर सज्जा की लाइव झलक + फ़ोटो (केवल इसी फ़ोन में) +
      // पूर्णता-मीटर + सज्जा-पट्टियाँ; नीचे पहले जैसा username और फ़ॉर्म
      appBar: const MyProfileBar(),
      // lazy ListView नहीं: ऊपर सज्जा लंबी है — फ़ॉर्म scroll से बाहर जाकर dispose न हो (भरे खाने/जाँच न खोएँ)
      body: SingleChildScrollView(
        key: const ValueKey('profile_list'),
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MyProfileHero(),
        const SizedBox(height: 8),
        MyPhotoRow(onAvatar: () => Navigator.push(context, page(const ShopRoute()))),
        const SizedBox(height: 8),
        const ProfileMeter(),
        const SizedBox(height: 12),
        const LookCustomizer(),
        const SizedBox(height: 6),
        KitNote(s.t('my_profile_s'), icon: Icons.person_outline_rounded),
        // v0.3.6: username अपने डिब्बे में (अवतार अब ऊपर की झलक में)
        SectionBox(
          key: const ValueKey('prof_identity'),
          title: s.t('prof_identity'),
          icon: Icons.badge_rounded,
          tone: C.games,
          titleSize: 15,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // username — सिर्फ़ खाते के साथ (लीडरबोर्ड/दोस्तों में यही नाम)
        Text(s.t('f_username'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: C.text)),
        const SizedBox(height: 2),
        Text(s.t('why_username'), style: const TextStyle(fontSize: 13, color: C.faint, height: 1.35)),
        const SizedBox(height: 8),
        if (cloud.signedIn)
          GlowFocus(child: TextField(
            key: const ValueKey('prof_username'),
            controller: _un,
            maxLength: 20,
            autocorrect: false,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9_]'))],
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            decoration: InputDecoration(prefixText: '@', errorText: _unErr, helperText: s.t('prof_username_h')),
          ))
        else if (cloud.available)
          // Google से जुड़ें → (पहली बार) username बनाने के कदम; सीधे यहीं से
          SizedBox(
            height: Plain.h(46),
            child: GameBtn(
              key: const ValueKey('prof_login'),
              label: s.t(cloud.status == CloudStatus.needsUsername ? 'aaj2_make_username' : 'cl_join'),
              icon: cloud.status == CloudStatus.needsUsername ? Icons.alternate_email_rounded : Icons.login_rounded,
              kind: GameBtnKind.dark,
              color: const Duo(0xFF1D4ED8, 0xFF1D4ED8, 0xFF1457B8),
              height: Plain.h(40),
              fontSize: 13.5,
              expand: false,
              onTap: () async {
                await googleLogin(context);
                if (mounted) setState(() => _un.text = AppScope.read(context).cloud.username ?? '');
              },
            ),
          )
        else
          Text(s.t('prof_username_none'), key: const ValueKey('prof_username_none'), style: small),
          ]),
        ),
        const SizedBox(height: 12),
        ProfileForm(key: _form, profile: draft, showExams: !Flavor.isConstable, showDistrict: true),
        const SizedBox(height: 12),
        const PrivacyNote(compact: true),
      ])),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: PrimaryButton(key: const ValueKey('prof_save'), label: s.t(_busy ? 'wait' : 'prof_save'), onPressed: _busy ? null : _save),
        ),
      ),
    );
  }
}
