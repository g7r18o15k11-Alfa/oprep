// खंड H (निदेशक, 20 दिसं 2026): Direct APK के प्रो-ताले — ताले की जाँचें और ताले-पन्ना (गेम-रूप)।
// नियम (फ़्री-प्रो दस्तावेज़ v1.2 भाग 4.1/4.3/6/10): बंद चीज़ छिपे नहीं (🔒 दिखे); ताला केवल छात्र के छूने पर; कोई
// अपने-आप पॉपअप/नकली जल्दबाज़ी नहीं; एक ही भुगतान-पन्ना: 4 योजना → UPI → WhatsApp पर रसीद + ऐप-ID → कोड।
// Play build: ताले लगते ही नहीं (ProAccess.enforced = false); फिर भी यह पन्ना कभी खुले तो केवल जानकारी — कोई
// UPI/WhatsApp-भुगतान/कोड-खाना नहीं (Play नीति)।
// Razorpay (निदेशक 20 दिसं): Direct में सबसे ऊपर "Razorpay से भुगतान" (TEST बैज) → रिले से order → checkout → जाँच →
// कोड अपने-आप Premium.unlock से → सफल-पन्ना। विफल/रद्द/नेटवर्क पर साफ़ संदेश; UPI + कोड का बैकअप सदा नीचे।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/ai_teacher_api.dart' show AitApi, AitQuota;
import '../core/flavor.dart';
import '../core/l10n.dart' show S;
import '../core/payment.dart';
import '../core/premium.dart';
import '../core/pro_access.dart';
import '../core/razorpay_checkout.dart';
import '../core/trial.dart';
import '../engine/study_pick.dart';
import '../screens/ai_teacher_recharge.dart' show AitRechargeScreen, aitPacks;
import '../screens/home.dart' show whatsappUrl;
import '../screens/notes.dart' show NotesScreen;
import '../screens/oneliners.dart' show OneLinersScreen;
import 'common.dart';
import 'gfx/game.dart';
import 'player/page_title.dart';

export '../core/pro_access.dart' show ProAccess;

/// true = आगे जाने दो। ताले बंद (Play build / स्विच बंद) या प्रो चालू हो तो सीधे true; नहीं तो ताले-पन्ना, सफल अनलॉक पर true।
Future<bool> ensurePremium(BuildContext context, {String Function(String lang)? what}) async {
  if (ProAccess.unlocked) return true;
  final ok = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => PremiumScreen(what: what)));
  return ok == true;
}

/// पढ़ाई का चुनाव (टॉपिक / पूरा भाग / पूरा विषय) खुला है?
bool pickOpen(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic == null || ProAccess.topicOpen(p.topic!),
      PickScope.chapter => p.chapter == null ? ProAccess.subjectOpen(p.subject) : ProAccess.chapterOpen(p.chapter!),
      PickScope.subject => ProAccess.subjectOpen(p.subject),
    };

String Function(String) pickName(StudyPick p) => (lang) => switch (p.scope) {
      PickScope.topic => p.topic?.name(lang) ?? p.subject.name(lang),
      PickScope.chapter => p.chapter?.name(lang) ?? p.subject.name(lang),
      PickScope.subject => p.subject.name(lang),
    };

/// चुनाव बंद हो तो ताले-पन्ना; true = आगे जाओ
Future<bool> ensurePickOpen(BuildContext context, StudyPick p) async => pickOpen(p) || await ensurePremium(context, what: pickName(p));

/// page() का द्वार (main.dart में `pageGuard = proPageGuard`): बंद टॉपिक के नोट्स/वन-लाइनर की जगह ताले-पन्ना —
/// ऐप में कहीं से भी (पढ़ाई टैब, आज, खोज, अगला टॉपिक, दोस्त का भेजा नोट…) खुले, एक ही जाँच।
Widget? proPageGuard(Widget w) {
  if (ProAccess.unlocked) return null;
  if (w is NotesScreen) {
    final t = w.topic;
    return ProAccess.topicOpen(t) ? null : PremiumScreen(what: t.name, then: w);
  }
  if (w is OneLinersScreen) {
    final t = w.topic, c = w.chapter, s = w.subject;
    final open = t != null ? ProAccess.topicOpen(t) : (c != null ? ProAccess.chapterOpen(c) : ProAccess.subjectOpen(s));
    if (open) return null;
    return PremiumScreen(what: (l) => t?.name(l) ?? c?.name(l) ?? s.name(l), then: w);
  }
  return null;
}

/// सूची में बंद चीज़ का छोटा सुनहरा 🔒 PRO (छिपाना नहीं — भाग 4.1)
class ProLockTag extends StatelessWidget {
  const ProLockTag({super.key, this.size = 11});
  final double size;
  @override
  Widget build(BuildContext context) => OpTag('PRO', fg: G.gold1, icon: Icons.lock_rounded, size: size);
}

/// पढ़ाई के बटनों के ऊपर पतली सुनहरी पट्टी: "🔒 PRO में · पहले 2 टॉपिक मुफ़्त" — छूने पर ताले-पन्ना
class ProLockStrip extends StatelessWidget {
  const ProLockStrip({super.key, this.what});
  final String Function(String lang)? what;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return GameStrip(
      key: const ValueKey('prl_strip'),
      color: G.gold2,
      height: 38,
      tilt: false,
      lead: const Icon(Icons.lock_rounded, size: 18, color: G.gold1),
      title: s.f('prl_strip', {'n': kFreeTopicsPerSubject}),
      trailing: const StripGo(color: G.gold2, label: 'PRO ▶'),
      onTap: () => ensurePremium(context, what: what),
    );
  }
}

/// "24 जनवरी" (आख़िरी मुफ़्त दिन)
String trialDate(S s) => '${Trial.instance.lastDay.day} ${s.t('mo_${Trial.instance.lastDay.month}')}';

/// पहला महीना: "सब कुछ फ़्री · 24 दिन बाकी" — असली तारीख़ के साथ; आख़िरी 7 दिन नारंगी, आख़िरी 2 दिन लाल; ख़त्म होने के बाद
/// 3 दिन "प्रगति सुरक्षित है", फिर ग़ायब। स्विच बंद / Play / PRO = कुछ नहीं (शून्य ऊँचाई)। अपने-आप कोई पॉपअप नहीं।
class TrialStrip extends StatelessWidget {
  const TrialStrip({super.key, this.padding = EdgeInsets.zero});
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Trial.instance,
        builder: (context, _) {
          final tr = Trial.instance;
          if (!tr.on || !ProAccess.enforced || ProAccess.paid || tr.daysLeft < -Trial.endedNoticeDays) return const SizedBox.shrink();
          final s = AppScope.of(context).s;
          final left = tr.daysLeft, over = left < 0;
          final color = over ? G.gold2 : (left <= 1 ? G.red : (left <= 7 ? G.orange : G.green));
          return Padding(
            padding: padding,
            child: GameStrip(
              key: const ValueKey('trial_strip'),
              color: color,
              height: 48,
              tilt: false,
              titleLines: 2,
              lead: Icon(over ? Icons.verified_user_rounded : Icons.lock_open_rounded, size: 20, color: Color.lerp(color, Colors.white, .4)),
              title: over ? s.t('tri_over') : (left == 0 ? s.t('tri_last') : s.f('tri_left', {'n': left})),
              sub: over ? s.t('tri_over_s') : s.f('tri_until', {'d': trialDate(s)}),
              trailing: const StripGo(color: G.gold2, label: 'PRO ▶'),
              onTap: () => Navigator.push(context, MaterialPageRoute<bool>(builder: (_) => const PremiumScreen())),
            ),
          );
        },
      );
}

/// टॉपिक-सूची की पंक्ति पर: बंद हो तो 🔒 PRO
bool topicShowsLock(Topic t) => !ProAccess.topicOpen(t);

// ---------------------------------------------------------------------------------------------- ताले-पन्ना

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key, this.what, this.then, this.rzp});

  /// किस चीज़ पर ताला (टॉपिक/भाग/खेल का नाम) — null = सामान्य "PRO"
  final String Function(String lang)? what;

  /// सफल अनलॉक पर यह पन्ना खुले (नहीं तो pop(true))
  final Widget? then;

  /// Razorpay बहाव (टेस्ट नक़ली रिले/checkout देते हैं; null = असली)
  final RazorpayPay? rzp;
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final _c = TextEditingController();
  String? _err;
  String _plan = kSuggestedPlan;

  ProPlan get _p => kProPlans.firstWhere((p) => p.id == _plan);

  /// UPI + कोड (बैकअप) खुला? Razorpay चलता हो तो बंद पट्टी; रिले चुप हो या भुगतान अटके तो अपने-आप खुला
  bool _upiOpen = false;

  /// योजना [p] अभी लेने पर कब तक (फ़्री महीने में: महीना ख़त्म होने के बाद से)
  String _until(ProPlan p) {
    if (p.lifetime) return kLifetimeExp;
    final tr = Trial.instance;
    return yymmdd(addMonths(ProAccess.inTrial ? tr.lastDay : tr.today, p.months));
  }

  RazorpayPay? _pay;
  bool _rzpBusy = false;
  RzpResult? _rzpRes;

  RazorpayPay get _rzp => _pay ??= widget.rzp ??
      RazorpayPay(prefs: AppScope.read(context).store.prefs, appId: Premium.instance.appId, checkout: openRazorpayCheckout, redeem: (c) => Premium.instance.unlock(c));

  @override
  void initState() {
    super.initState();
    if (!PaymentProviders.canBuyInApp || !const RazorpayProvider().available) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _rzp.probe();
      if (mounted) setState(() => _upiOpen = _upiOpen || _rzp.testMode == null);
    });
  }

  /// Razorpay: नया भुगतान, या पिछला "भुगतान हुआ पर कोड नहीं मिला" फिर जाँचना
  Future<void> _rzpGo() async {
    if (_rzpBusy) return;
    final s = AppScope.read(context).s;
    setState(() {
      _rzpBusy = true;
      _rzpRes = null;
    });
    final r = await _rzp.buy(_p, description: 'OPrep PRO · ${s.t('prl_plan_${_p.id}')}', freeUntil: ProAccess.inTrial ? yymmdd(Trial.instance.lastDay) : null);
    if (!mounted) return;
    setState(() {
      _rzpBusy = false;
      _rzpRes = r;
      if (r.outcome != RzpOutcome.ok) _upiOpen = true;
    });
  }

  void _done() {
    if (widget.then != null) {
      Navigator.pushReplacement(context, page(widget.then!));
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final s = AppScope.read(context).s;
    final r = await Premium.instance.unlock(_c.text);
    if (!mounted) return;
    if (r.ok) {
      toast(context, s.f('prl_ok', {'d': proExpText(Premium.instance.exp, AppScope.read(context).lang)}));
      _done();
    } else {
      setState(() => _err = s.t(r.expired ? 'prl_err_old' : 'prl_err_bad'));
    }
  }

  Future<void> _recharge() async {
    final st = AppScope.read(context);
    final id = Premium.instance.appId;
    final n = await Navigator.push<int>(context, page(AitRechargeScreen(api: AitApi(prefs: st.store.prefs, appId: id), appId: id)));
    if (mounted && n != null && n > 0) toast(context, st.s.f('ait_added', {'n': n}));
  }

  void _copy(String v) {
    Clipboard.setData(ClipboardData(text: v));
    toast(context, AppScope.read(context).s.t('prl_copied'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final appId = Premium.instance.appIdShown;
    final canBuy = PaymentProviders.canBuyInApp;
    const upi = UpiCodeProvider();
    final what = widget.what?.call(st.lang);
    final trial = ProAccess.inTrial && !ProAccess.paid;
    const head = TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w800, color: G.gold1, height: 1.3);
    const body = TextStyle(fontFamily: 'Mukta', fontSize: 13.5, fontWeight: FontWeight.w600, color: G.muted, height: 1.3);

    Widget copyRow(String k, String label, String value) => Container(
          key: ValueKey(k),
          height: 44,
          padding: const EdgeInsets.only(left: 10),
          decoration: const ShapeDecoration(shape: ChamferShape(cut: 8, side: BorderSide(color: Color(0xFF34406E))), color: Color(0xFF10152B)),
          child: Row(children: [
            Text('$label  ', style: const TextStyle(fontFamily: 'Mukta', fontSize: 13, fontWeight: FontWeight.w600, color: G.muted)),
            Expanded(
              child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 15.5, fontWeight: FontWeight.w700, color: G.text)),
            ),
            IconButton(key: ValueKey('${k}_copy'), tooltip: s.t('prl_copy'), icon: const Icon(Icons.copy_rounded, size: 19, color: G.cyan), onPressed: () => _copy(value)),
          ]),
        );

    // AI टीचर यहाँ नहीं: PRO में उसका एक भी डाउट ज़्यादा नहीं मिलता, उसका रिचार्ज अलग है (नीचे)
    final perks = [
      (Icons.sports_esports_rounded, G.violet, 'prl_perk_games'),
      (Icons.headphones_rounded, const Color(0xFFFF5FA2), 'prl_perk_media'),
      (Icons.description_rounded, G.orange, 'prl_perk_papers'),
      (Icons.menu_book_rounded, G.blue, 'prl_perk_topics'),
    ];

    final rzpOn = canBuy && const RazorpayProvider().available;
    final res = _rzpRes;
    if (res != null && res.outcome == RzpOutcome.ok) {
      return Scaffold(
        key: const ValueKey('pro_lock_screen'),
        backgroundColor: G.bg,
        appBar: GoldTitleBar(title: s.t('prl_title')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 18, 14, 28), children: [
          GameCard(
            key: const ValueKey('rzp_success'),
            border: G.green,
            pad: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: Column(children: [
              Container(
                width: 64,
                height: 64,
                decoration: ShapeDecoration(
                  shape: const ChamferShape(cut: 12, side: BorderSide(color: Color(0xFFB8F5CF), width: 1.2)),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(G.green, Colors.white, .25)!, G.green, const Color(0xFF168A4A)]),
                  shadows: [BoxShadow(color: G.green.withValues(alpha: .45), blurRadius: 16)],
                ),
                child: const Icon(Icons.check_rounded, size: 40, color: Colors.white),
              ),
              const SizedBox(height: 10),
              Text(s.t('rzp_ok_h'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
              const SizedBox(height: 4),
              Text(s.f('prl_ok', {'d': proExpText(Premium.instance.exp.compareTo(res.exp) > 0 ? Premium.instance.exp : res.exp, st.lang)}), textAlign: TextAlign.center, style: head),
            ]),
          ),
          const SizedBox(height: 10),
          copyRow('rzp_code', s.t('rzp_code'), res.code),
          const SizedBox(height: 12),
          GameBtn(key: const ValueKey('rzp_continue'), label: s.t('rzp_continue'), icon: Icons.arrow_forward_rounded, height: 44, onTap: _done),
        ]),
      );
    }

    final paid = ProAccess.enforced && ProAccess.paid;
    final buying = canBuy && !paid;
    final codeField = [
      TextField(
        key: const ValueKey('premium_code'),
        controller: _c,
        textCapitalization: TextCapitalization.characters,
        style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w700, color: G.text),
        decoration: InputDecoration(hintText: s.t('prl_code_hint'), hintStyle: const TextStyle(fontFamily: 'Mukta', fontFamilyFallback: ['SpaceGrotesk', 'OPrepSymbols'], fontSize: 15, color: G.muted), errorText: _err, errorMaxLines: 2),
        onSubmitted: (_) => _go(),
      ),
      const SizedBox(height: 6),
      GameBtn(key: const ValueKey('premium_unlock'), label: s.t('prl_unlock'), icon: Icons.lock_open_rounded, height: 44, onTap: _go),
    ];

    return Scaffold(
      key: const ValueKey('pro_lock_screen'),
      backgroundColor: G.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 10, 4),
            child: Row(children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: G.gold1),
              ),
              Expanded(child: PageTitle(s.t(canBuy ? 'pr_title' : 'prl_title'))),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 20),
              children: [
                // ऊपर: चमकता ताला + किस पर ताला (स्क्रीन का एक ही लूप)
                GameCard(
                  key: const ValueKey('prl_hero'),
                  border: trial || paid ? G.green : G.gold2,
                  pad: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Row(children: [
                    ShimmerSweep(
                      period: const Duration(milliseconds: 2600),
                      strength: .5,
                      shape: const ChamferShape(cut: 10),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: ShapeDecoration(
                          shape: const ChamferShape(cut: 10, side: BorderSide(color: Color(0xFFFFE9A6), width: 1.2)),
                          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: G.goldGrad),
                          shadows: [BoxShadow(color: G.gold2.withValues(alpha: .45), blurRadius: 14)],
                        ),
                        child: Icon(paid ? Icons.verified_rounded : (trial ? Icons.lock_open_rounded : Icons.lock_rounded), size: 26, color: G.onGold),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(
                          paid
                              ? s.t('pr_on')
                              : trial
                              ? s.f('tri_hero', {'d': trialDate(s)})
                              : (what == null ? s.t('prl_hero_any') : s.f('prl_hero_t', {'t': what})),
                          key: const ValueKey('prl_what'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Mukta', fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          paid
                              ? s.f('pr_on_s', {'d': proExpText(Premium.instance.exp, st.lang)})
                              : trial
                              ? s.f(canBuy ? 'pr_free_safe' : 'tri_until', {'d': trialDate(s)})
                              : s.f('prl_hero_s', {'n': kFreeTopicsPerSubject}),
                          key: const ValueKey('prl_what_s'),
                          style: body,
                        ),
                        if (ProAccess.strict) ...[
                          const SizedBox(height: 2),
                          Text(s.t('tri_safe'), key: const ValueKey('tri_safe'), style: body.copyWith(color: G.green)),
                        ],
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                Text(s.t(trial ? 'pr_perks_after' : 'prl_perks_h'), style: head),
                const SizedBox(height: 4),
                Wrap(spacing: 12, runSpacing: 3, children: [
                  for (final (ic, c, k) in perks)
                    Row(key: ValueKey(k), mainAxisSize: MainAxisSize.min, children: [
                      Icon(ic, size: 17, color: Color.lerp(c, Colors.white, .35)),
                      const SizedBox(width: 5),
                      Flexible(child: Text(s.t(k), style: body.copyWith(color: G.text))),
                    ]),
                ]),
                const SizedBox(height: 8),
                // Play: दाम/योजना भी नहीं (ऐप के बाहर भुगतान की ओर इशारा न लगे) — केवल जानकारी
                if (buying) ...[
                  // 4 योजना, 2×2 — चुनी = सुनहरी किनार
                  for (var r = 0; r < 2; r++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(children: [
                        for (var i = 0; i < 2; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: _PlanCard(
                              plan: kProPlans[r * 2 + i],
                              until: _until(kProPlans[r * 2 + i]),
                              selected: kProPlans[r * 2 + i].id == _plan,
                              onTap: () => setState(() => _plan = kProPlans[r * 2 + i].id),
                            ),
                          ),
                        ],
                      ]),
                    ),
                  const SizedBox(height: 4),
                  if (rzpOn) ...[
                    _rzpSection(s, appId),
                    const SizedBox(height: 6),
                    GameStrip(
                      key: const ValueKey('rzp_or'),
                      color: const Color(0xFF34406E),
                      height: 44,
                      lead: const Icon(Icons.currency_rupee_rounded, size: 18, color: G.gold1),
                      title: s.t('rzp_or'),
                      trailing: Icon(_upiOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: G.gold1),
                      onTap: () => setState(() => _upiOpen = !_upiOpen),
                    ),
                  ],
                  if (_upiOpen || !rzpOn) ...[
                    StepHead(step: '1', title: s.f('prl_step1', {'r': _p.rupees})),
                    GameBtn(
                      key: const ValueKey('prl_upi'),
                      label: s.f('prl_upi_btn', {'r': _p.rupees}),
                      icon: Icons.currency_rupee_rounded,
                      loop: false,
                      height: 44,
                      onTap: () {
                        final u = upi.startUri(_p, appId);
                        if (u != null) openLink(context, u.toString());
                      },
                    ),
                    const SizedBox(height: 4),
                    copyRow('prl_upi_id', 'UPI', kProUpiId),
                    StepHead(step: '2', title: s.t('prl_step2')),
                    copyRow('prl_appid', s.t('prl_appid'), appId),
                    const SizedBox(height: 4),
                    GameBtn(
                      key: const ValueKey('prl_wa'),
                      label: s.t('prl_wa_btn'),
                      icon: Icons.chat_rounded,
                      kind: GameBtnKind.accent,
                      color: const Color(0xFF1FA855),
                      height: 44,
                      onTap: () => openLink(context, '$whatsappUrl?text=${Uri.encodeComponent(s.f('prl_wa_text', {'id': appId, 'r': _p.rupees, 'p': s.t('prl_plan_${_p.id}')}))}'),
                    ),
                    StepHead(step: '3', title: s.t('prl_step3')),
                    ...codeField,
                  ],
                ],
                if (canBuy) ...[
                  const SizedBox(height: 8),
                  _aiCard(s),
                  if (paid) ...[const SizedBox(height: 10), Text(s.t('pr_renew'), style: head), const SizedBox(height: 4), ...codeField],
                ] else
                  // Play (या कोई और build): केवल जानकारी — कोई ख़रीद-बटन नहीं
                  GameCard(
                    key: const ValueKey('prl_play_info'),
                    border: G.line,
                    child: Text(s.t(Flavor.isDirect ? 'prl_direct_off' : 'prl_play_info'), style: body.copyWith(color: G.text)),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

extension on _PremiumScreenState {
  /// AI टीचर का रिचार्ज: PRO से अलग हिस्सा। रोज़ की मुफ़्त सीमा फ़्री महीने और PRO दोनों में वही (गिनती रिले पर)।
  Widget _aiCard(S s) => GestureDetector(
        key: const ValueKey('pr_ai'),
        behavior: HitTestBehavior.opaque,
        onTap: _recharge,
        child: GameCard(
          border: G.cyan,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.psychology_rounded, size: 20, color: G.cyan),
              const SizedBox(width: 6),
              Expanded(child: Text(s.t('pr_ai_h'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w800, color: G.cyan, height: 1.25))),
              const Icon(Icons.chevron_right_rounded, size: 22, color: G.cyan),
            ]),
            Text(s.f('pr_ai_s', {'n': AitQuota.freePerDay}), key: const ValueKey('pr_ai_s'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 13.5, fontWeight: FontWeight.w600, color: G.muted, height: 1.3)),
            const SizedBox(height: 5),
            Row(children: [
              for (final (i, (rs, n)) in aitPacks.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    decoration: const ShapeDecoration(shape: ChamferShape(cut: 7, side: BorderSide(color: Color(0xFF34406E))), color: Color(0xFF10152B)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '₹$rs ', style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 16, fontWeight: FontWeight.w700, color: G.gold1)),
                        TextSpan(text: s.f('ait_rc_pack', {'n': n}), style: const TextStyle(fontFamily: 'Mukta', fontSize: 13, fontWeight: FontWeight.w700, color: G.text)),
                      ])),
                    ),
                  ),
                ),
              ],
            ]),
          ]),
        ),
      );

  /// Razorpay पट्टी (तिरछी, 44dp, TEST बैज) + नतीजे का संदेश
  Widget _rzpSection(S s, String appIdShown) {
    const msgStyle = TextStyle(fontFamily: 'Mukta', fontSize: 13.5, fontWeight: FontWeight.w700, color: G.text, height: 1.3);
    final res = _rzpRes;
    final pending = res?.outcome == RzpOutcome.pending || (res == null && !_rzpBusy && _rzp.hasPending);
    final pid = res?.paymentId.isNotEmpty == true ? res!.paymentId : (pending ? _rzp.pendingPaymentId : '');
    String? msg;
    if (pending) {
      msg = s.t('rzp_pending');
    } else if (res != null) {
      msg = switch (res.outcome) {
        RzpOutcome.cancelled => s.t('rzp_cancel'),
        RzpOutcome.failed => s.t('rzp_fail'),
        RzpOutcome.network => s.t('rzp_net'),
        RzpOutcome.relayDown => s.t('rzp_down'),
        RzpOutcome.verifyFailed => s.f('rzp_verify_fail', {'id': res.paymentId}),
        RzpOutcome.codeRejected => s.t('rzp_code_manual'),
        RzpOutcome.nowLive => s.f('rzp_now_live', {'r': _p.rupees}),
        _ => null,
      };
    }
    final needWa = res?.outcome == RzpOutcome.verifyFailed || res?.outcome == RzpOutcome.codeRejected;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('rzp_h'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w800, color: G.gold1, height: 1.3)),
      const SizedBox(height: 6),
      GameBtn(
        key: const ValueKey('rzp_pay'),
        label: _rzpBusy ? s.t('rzp_busy') : (pending ? s.t('rzp_retry') : s.f('rzp_btn', {'r': _p.rupees})),
        icon: pending ? Icons.refresh_rounded : Icons.bolt_rounded,
        kind: GameBtnKind.accent,
        color: const Color(0xFF2B6BFF),
        height: 44,
        onTap: _rzpBusy ? null : _rzpGo,
        trailing: _rzp.testMode == true ? const OpTag('TEST', key: ValueKey('rzp_test_badge'), fg: Colors.white, bg: Color(0x33FFFFFF), size: 11) : null,
      ),
      if (_rzp.testMode == true) ...[
        const SizedBox(height: 4),
        Text(s.t('rzp_test_note'), key: const ValueKey('rzp_test_note'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w600, color: G.faint, height: 1.25)),
      ],
      if (msg != null) ...[
        const SizedBox(height: 6),
        GameCard(
          key: ValueKey('rzp_msg_${pending ? 'pending' : res!.outcome.name}'),
          border: pending ? G.amber : G.red,
          child: Text(msg, style: msgStyle),
        ),
      ],
      if (needWa || pending && pid.isNotEmpty) ...[
        const SizedBox(height: 6),
        GameBtn(
          key: const ValueKey('rzp_wa'),
          label: s.t('rzp_wa'),
          icon: Icons.chat_rounded,
          kind: GameBtnKind.dark,
          color: const Color(0xFF1FA855),
          height: 42,
          onTap: () => openLink(context,
              '$whatsappUrl?text=${Uri.encodeComponent(s.f('rzp_wa_text', {'pid': pid, 'id': appIdShown, 'c': res?.code.isNotEmpty == true ? ' · ${s.t('rzp_code')}: ${res!.code}' : ''}))}'),
        ),
      ],
    ]);
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.until, required this.selected, required this.onTap});
  final ProPlan plan;

  /// अभी लेने पर अंतिम तारीख़ (YYMMDD)
  final String until;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final pm = plan.perMonth;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: ValueKey('prl_plan_${plan.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: selected ? 1 : .9,
          child: GameCard(
            border: selected ? G.gold2 : const Color(0xFF34406E),
            pad: const EdgeInsets.fromLTRB(6, 3, 6, 3),
            child: SizedBox(
              height: MediaQuery.textScalerOf(context).scale(60),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                // बड़े अक्षर + 320 चौड़ाई पर "Suggested" बाहर न निकले
                FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('₹${plan.rupees}', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 21, fontWeight: FontWeight.w700, color: selected ? G.gold1 : G.text, height: 1.05)),
                  if (plan.id == kSuggestedPlan) ...[const SizedBox(width: 6), OpTag(s.t('prl_suggest'), fg: G.gold1, size: 10)],
                ])),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                  pm == null || plan.months == 1 ? s.t('prl_plan_${plan.id}') : '${s.t('prl_plan_${plan.id}')} · ${s.f('prl_per_month', {'r': pm})}',
                  maxLines: 1,
                  style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w700, color: G.muted, height: 1.2),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    plan.lifetime ? s.t('pr_forever') : s.f('pr_until', {'d': proExpText(until)}),
                    key: ValueKey('pr_until_${plan.id}'),
                    style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w700, color: selected ? G.green : G.muted, height: 1.2),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
