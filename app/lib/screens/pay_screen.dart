// एक मानक भुगतान पन्ना (निदेशक, 25 दिसं 2026: "एक जैसा स्टैंडर्ड एक पेमेंट पेज… प्लान स्टूडेंट्स चूज कर सकें और पेमेंट से रिलेटेड
// जितनी भी चीज़ें… इंक्लूडिंग कोई फीडबैक है या कंप्लेन है")।
//
// ऊपर मेरी स्थिति (PRO/फ़्री + AI डाउट), नीचे तीन टैब:
//   1. प्लान लें: PRO के 3 प्लान (छूने पर पूरा विवरण) + AI टीचर के 3 पैक, PRO में से एक और पैक में से एक, दोनों साथ या कोई एक (पहले से कुछ चुना नहीं, दोबारा छूने पर हटे); एक ही भुगतान बटन, नीचे चिपका (छोटे फ़ोन पर भी सदा दिखे)
//   2. मेरे भुगतान: तारीख़, रकम, हालत, Payment ID, रसीद, "स्थिति जाँचें"
//   3. मदद: कारण चुनो → अकादमी के WhatsApp पर भरा हुआ संदेश (Payment ID, प्लान, तारीख़ अपने-आप); रिफ़ंड के नियम और लिंक
//
// UPI-ID, स्क्रीनशॉट वाली रसीद और कोड का कोई खाना यहाँ नहीं। Direct में Razorpay, Play Store वाले रूप में Google Play (दाम Google से
// आते हैं); constable में न दाम, न बटन, न रिले को कोई कॉल ([PaymentProviders.canBuyInApp])।
// रूप: रसीद वाली लाइट थीम, हर खंड अपने बॉक्स में (pay_ui.dart)। पन्ना केवल [PayDesk] जानता है; असली रिले/checkout उसी के पीछे।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ai_teacher_api.dart' show AitQuota;
import '../core/l10n.dart' show S;
import '../core/flavor.dart';
import '../core/pay_desk.dart';
import '../core/payment.dart';
import '../core/play_pay.dart' show PlayPay;
import '../core/premium.dart';
import '../core/pro_access.dart';
import '../core/trial.dart';
import '../core/version.dart' show appVersion;
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/pay_ui.dart';
import '../widgets/player/page_title.dart';
import '../widgets/pro_plan_detail.dart';
import '../widgets/state_pick.dart';
import '../widgets/teacher_interest.dart';
import 'pay_receipt.dart';

export '../core/pay_desk.dart';

const refundUrl = 'https://www.alfaacademy.in/refund-policy.html';
const contactUrl = 'https://www.alfaacademy.in/contact-us.html';

const _t = payText, _n = payNum;

String payPlanName(S s, String plan, {int added = 0}) {
  if (!isDoubtPack(plan)) return 'PRO · ${s.t('prl_plan_$plan')}';
  final n = added > 0 ? added : kDoubtPacks.where((p) => p.id == plan).firstOrNull?.doubts ?? 0;
  return s.f('pay_pack', {'n': n});
}

/// एक भुगतान में जो लिया: "PRO · 1 माह + AI टीचर · 20 डाउट"
String payItemName(S s, PayItem it) => [payPlanName(s, it.plan, added: it.added), if (it.both) payPlanName(s, it.pack, added: it.added)].join(' + ');

/// साल वाला प्लान 6 माह वाले से सचमुच सस्ता पड़ता है? तभी "सुझाव" का बिल्ला (25 दिसं: दोनों ₹42/माह, इसलिए नहीं)
bool yearSaves(RazorpayPay pay) {
  final y = pay.priceOf('y1'), h = pay.priceOf('m6');
  return y != null && h != null && y * 6 < h * 12;
}

/// "₹50", "₹49.50"; दाम न पता हो तो "₹…"
String rupeeText(num? r) => r == null ? '₹…' : '₹${rupeeNum(r)}';
String rupeeNum(num r) => r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(2);

String payDate(S s, DateTime at, {bool time = true}) {
  final d = at.toUtc().add(const Duration(hours: 5, minutes: 30));
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final day = '${d.day} ${s.t('mo_${d.month}')} ${d.year}';
  return time ? '$day · $h:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}' : day;
}

class PayScreen extends StatefulWidget {
  const PayScreen({super.key, required this.desk, this.tab = 0, this.packsFirst = false, this.what, this.onPro, this.onPack});
  final PayDesk desk;

  /// 0 प्लान · 1 मेरे भुगतान · 2 मदद
  final int tab;

  /// AI टीचर से आए: डाउट के पैक ऊपर
  final bool packsFirst;

  /// किस चीज़ के ताले से आए (टॉपिक/खेल का नाम)
  final String Function(String lang)? what;

  /// PRO चालू होने के बाद "आगे बढ़ें"; null = pop(true)
  final VoidCallback? onPro;

  /// डाउट जुड़ते ही (AI टीचर पर तुरंत लौटना); null = सफल-पन्ना, फिर यहीं
  final void Function(int added)? onPack;
  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  late int _tab = widget.tab;

  /// चुना PRO प्लान और चुना डाउट-पैक; '' = नहीं चुना
  String _pro = '', _pack = '';
  RzpResult? _done;
  String _why = '';
  PayItem? _about;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  /// WhatsApp में खुली शिकायत का नंबर; [_noWa] = इस फ़ोन में WhatsApp नहीं मिला
  String _sentNo = '';
  bool _noWa = false;

  PayDesk get d => widget.desk;

  @override
  void initState() {
    super.initState();
    if (!PaymentProviders.canBuyInApp) return;
    if (d.pay case final PlayPay p) p.askArea = () async => mounted ? await pickState(context) : null;
    WidgetsBinding.instance.addPostFrameCallback((_) => d.refresh());
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// चुनी चीज़ों का दाम पता है? (Play में Google से आने तक नहीं)
  bool get _priced => [_pro, _pack].every((p) => p.isEmpty || d.pay.priceOf(p) != null);

  bool get _none => _pro.isEmpty && _pack.isEmpty;
  bool get _both => _pro.isNotEmpty && _pack.isNotEmpty;
  num get _sum => (_pro.isEmpty ? 0 : d.pay.priceOf(_pro) ?? 0) + (_pack.isEmpty ? 0 : d.pay.priceOf(_pack) ?? 0);

  /// Play में दाम Google से आता है: आने तक "₹…"
  String _rs(String plan) => rupeeText(d.pay.priceOf(plan));

  /// Play Console में जो चीज़ न मिले वह बिकती नहीं दिखे; दाम अभी आए ही न हों तो सब "₹…" के साथ
  bool _shown(String plan) => d.pay.priceOf(plan) != null || ![...kProPlans.map((p) => p.id), ...kDoubtPacks.map((p) => p.id)].any((p) => d.pay.priceOf(p) != null);

  /// पैसा कट चुका, पुष्टि बाकी (चुनी चीज़ की क़िस्म में; कुछ न चुना हो तो कोई भी)
  bool get _pending => _none ? d.pay.hasPending : (_pro.isNotEmpty && d.pay.pendingFor(pack: false) || _pack.isNotEmpty && d.pay.pendingFor(pack: true));

  final _detail = GlobalKey();

  void _pick(String plan) {
    if (d.busy) return; // भुगतान चल रहा हो तो नीचे की रकम न बदले
    final pack = isDoubtPack(plan), on = plan != (pack ? _pack : _pro);
    setState(() {
      if (pack) {
        _pack = on ? plan : '';
      } else {
        _pro = on ? plan : '';
      }
      // पुरानी रिले दोनों एक भुगतान में नहीं ले सकती: एक बार में एक ही चीज़
      if (on && _both && !d.pay.comboUp) pack ? _pro = '' : _pack = '';
      d.result = null;
    });
    if (pack || !on) return;
    // विवरण प्लान के ठीक नीचे खुलता है; छोटे फ़ोन पर वह नीचे छिपे तो थोड़ा ऊपर लाएँ (चुना प्लान दिखता रहे)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _detail.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !_scroll.hasClients) return;
      final h = MediaQuery.sizeOf(context).height, over = box.localToGlobal(Offset.zero).dy - h * .5;
      if (over <= 0) return;
      _scroll.animateTo((_scroll.offset + over).clamp(0, _scroll.position.maxScrollExtent), duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  Future<void> _pay() async {
    if (_pending) return _check();
    if (_none) {
      if (_scroll.hasClients) await _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    final s = AppScope.read(context).s;
    final names = [for (final x in [_pro, _pack]) if (x.isNotEmpty) payPlanName(s, x)].join(' + ');
    final r = await d.buy(_pro.isEmpty ? _pack : _pro, 'OPrep $names', extra: _both ? _pack : '');
    // इसी बीच रिले पुरानी लग गई: साथ वाला भुगतान नहीं होगा, PRO चुना रहने दें
    if (mounted && _both && d.pay.up == true && !d.pay.comboUp) setState(() => _pack = '');
    _finish(r);
  }

  Future<void> _check() async {
    final s = AppScope.read(context).s;
    final r = await d.check();
    if (!mounted) return;
    if (r == null) return toast(context, s.t(d.pay.reached ? 'rzp_none' : 'rzp_net'));
    _finish(r);
  }

  void _finish(RzpResult? r) {
    if (!mounted || r == null || r.outcome != RzpOutcome.ok) return;
    AppScope.read(context).payChanged();
    // केवल डाउट: AI टीचर पर तुरंत लौटना; साथ में PRO भी हो तो पहले सफल-पन्ना, दोनों चीज़ें दिखें
    if (isDoubtPack(r.plan) && r.added > 0 && widget.onPack != null) return widget.onPack!(r.added);
    setState(() => _done = r);
  }

  /// सफल-पन्ने से आगे: डाउट के बाद यहीं (ताला डाउट से नहीं खुलता), PRO के बाद जहाँ से आए थे
  void _next(RzpResult r) {
    if (isDoubtPack(r.plan)) {
      setState(() {
        _done = null;
        _pro = _pack = '';
      });
    } else if (r.both && !r.packWait && widget.onPack != null) {
      widget.onPack!(r.added);
    } else if (widget.onPro != null) {
      widget.onPro!();
    } else {
      Navigator.pop(context, true);
    }
  }

  /// भुगतान की पंक्ति से शिकायत: कारण और Payment ID पहले से भरे
  void _complainFor(PayItem it) => setState(() {
        _tab = 2;
        _about = it;
        _sentNo = '';
        // सफल भुगतान पर कारण छात्र ख़ुद चुने; अटके/असफल पर वही कारण पहले से
        _why = it.packWait ? 'no_doubt' : it.state == PayState.paid ? '' : (it.isPack ? 'no_doubt' : 'no_pro');
      });

  void _copy(String v) {
    Clipboard.setData(ClipboardData(text: v));
    toast(context, AppScope.read(context).s.t('prl_copied'));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: d, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final s = AppScope.of(context).s;
    if (!PaymentProviders.canBuyInApp) {
      return _shell(s, s.t('prl_title'), [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            PayCard(key: const ValueKey('prl_play_info'), child: Text(s.t(Flavor.isDirect ? 'prl_direct_off' : 'prl_play_info'), style: _t(14, w: FontWeight.w600))),
          ]),
        ),
      ]);
    }
    if (_done case final r?) return _success(s, r);
    return _shell(s, s.t('pay_title'), [
      Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 0), child: _status(s)),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
        child: Row(children: [
          for (final (i, ic) in const [Icons.workspace_premium_rounded, Icons.receipt_long_rounded, Icons.support_agent_rounded].indexed) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(child: _Tab(key: ValueKey('pay_tab_$i'), icon: ic, label: s.t('pay_tab_$i'), on: _tab == i, onTap: () => setState(() => _tab = i))),
          ],
        ]),
      ),
      Expanded(
        child: ListView(
          key: ValueKey('pay_list_$_tab'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
          children: switch (_tab) { 0 => _plans(s), 1 => _payments(s), _ => _help(s) },
        ),
      ),
      if (_tab == 0) _bar(s),
    ]);
  }

  Widget _shell(S s, String title, List<Widget> body) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: PayInk.overlay,
      child: Scaffold(
        key: const ValueKey('pay_screen'),
        backgroundColor: PayInk.bg,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 10, 2),
              child: Row(children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded, color: PayInk.ink),
                ),
                Expanded(child: PageTitle(title, fixed: true)),
              ]),
            ),
            ...body,
          ]),
        ),
      ));

  // ------------------------------------------------------------------------------------------ मेरी स्थिति

  Widget _status(S s) {
    final tr = Trial.instance, paid = ProAccess.paid, trial = !paid && ProAccess.inTrial;
    final c = paid ? PayInk.goldInk : (trial ? PayInk.green : PayInk.red);
    final q = d.quota;
    final last = '${tr.lastDay.day} ${s.t('mo_${tr.lastDay.month}')}';
    final (head, sub) = paid
        ? (s.t('pr_on'), Premium.instance.exp == kLifetimeExp ? s.t('pr_forever') : s.f('pay_till', {'d': proExpText(Premium.instance.exp, AppScope.of(context).lang)}))
        : trial
            ? (s.t('pay_st_free'), s.f('pay_st_free_s', {'d': last, 'n': tr.daysLeft}))
            : Premium.instance.needNet
            ? (s.t('pro_net_s'), s.t('tri_net'))
            : (s.t('pay_st_over'), s.f('pay_st_over_s', {'n': kFreeTopicsPerSubject}));
    Widget cell(String k, IconData ic, Color c, String a, Widget b) => Row(key: ValueKey(k), children: [
          Icon(ic, size: 24, color: c),
          const SizedBox(width: 7),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(a, maxLines: 1, style: _t(14.5, w: FontWeight.w800))),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: b),
            ]),
          ),
        ]);
    return PayCard(
      key: const ValueKey('pay_status'),
      border: c,
      pad: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: IntrinsicHeight(
        child: Row(children: [
          Expanded(flex: 11, child: cell('pay_st_pro', paid ? Icons.verified_rounded : (trial ? Icons.lock_open_rounded : Icons.lock_rounded), c, head, Text(sub, maxLines: 1, style: _t(12.5, color: c)))),
          Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), color: PayInk.line),
          Expanded(
            flex: 9,
            child: cell(
              'pay_st_ai',
              Icons.psychology_rounded,
              PayInk.teal,
              s.t('pay_ai'),
              Text(
                q == null ? s.f('pay_ai_daily', {'n': AitQuota.freePerDay}) : (q.paidLeft > 0 ? s.f('pay_ai_left2', {'n': q.freeLeft, 'p': q.paidLeft}) : s.f('pay_ai_left', {'n': q.freeLeft, 't': AitQuota.freePerDay})),
                maxLines: 1,
                style: _t(12.5, color: PayInk.teal),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------------------------------ 1. प्लान लें

  Widget _note(String text, String key, {Color color = PayInk.soft}) =>
      Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 0), child: Text(text, key: ValueKey(key), textAlign: TextAlign.center, style: _t(12.5, color: color, w: FontWeight.w600)));

  /// PRO और AI टीचर दो अलग चीज़ें हैं: दो बॉक्स, बीच में खुली जगह; तीसरे बॉक्स में चुने हुए की सुविधाएँ
  List<Widget> _plans(S s) {
    final st = AppScope.of(context), paid = ProAccess.paid, trial = !paid && ProAccess.inTrial, extend = d.canExtend;
    final what = widget.what?.call(st.lang);
    final last = '${Trial.instance.lastDay.day} ${s.t('mo_${Trial.instance.lastDay.month}')}';
    final pro = PayBox(
      key: const ValueKey('pay_box_pro'),
      band: PayBand.gold,
      icon: Icons.workspace_premium_rounded,
      title: s.t(extend ? 'pay_extend_h' : 'pay_pro_h'),
      children: [
        for (final (i, p) in kProPlans.where((p) => _shown(p.id)).indexed) ...[if (i > 0) const SizedBox(height: 5), _proCard(s, p)],
        if (_pro.isEmpty)
          _note(s.t('pd_hint'), 'pd_hint', color: PayInk.navy)
        else
          Padding(key: _detail, padding: const EdgeInsets.only(top: 6), child: ProPlanDetail(plan: proPlan(_pro), trial: trial, priceOf: d.pay.priceOf)),
        _note(
          extend ? s.f('pay_extend_s', {'d': proExpText(Premium.instance.exp, st.lang)}) : (trial ? s.f('pay_free_safe', {'d': last}) : s.t('pay_pro_what')),
          'pay_pro_note',
          color: extend || trial ? PayInk.green : PayInk.soft,
        ),
      ],
    );
    final packs = PayBox(
      key: const ValueKey('pay_box_ai'),
      band: PayBand.teal,
      icon: Icons.psychology_rounded,
      title: s.t('pay_ai_h'),
      children: [
        Row(children: [
          for (final (i, p) in kDoubtPacks.where((p) => _shown(p.id)).indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: _Pick(
                key: ValueKey('ait_pack_${p.rupees}'),
                on: _pack == p.id,
                onTap: () => _pick(p.id),
                height: 50,
                lines: [
                  Text(_rs(p.id), style: _n(20)),
                  Text(s.f('ait_rc_pack', {'n': p.doubts}), style: _t(13, color: _pack == p.id ? PayInk.ink : PayInk.soft)),
                ],
              ),
            ),
          ],
        ]),
        _note(s.f('pay_ai_note', {'n': AitQuota.freePerDay}), 'pr_ai_s'),
      ],
    );
    const gap = SizedBox(height: 14);
    final sell = !paid || extend;
    // चुने पैक की सुविधाएँ उसी के ठीक नीचे
    final ai = [packs, if (_pack.isNotEmpty) ...[const SizedBox(height: 8), _features(s)]];
    // दोनों बॉक्स के बीच: साथ लेने की बात (केवल तब, जब रिले सच में ले सके)
    final mid = !d.pay.comboUp
        ? gap
        : Padding(
            key: const ValueKey('pay_both'),
            padding: const EdgeInsets.fromLTRB(4, 9, 4, 9),
            child: Row(children: [
              const Icon(Icons.library_add_check_rounded, size: 20, color: PayInk.navy),
              const SizedBox(width: 8),
              Expanded(child: Text(s.t('pay_both'), style: _t(13, color: PayInk.navy, h: 1.3))),
            ]),
          );
    return [
      if (what != null && !paid && !trial)
        Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 4), child: Text(s.f('prl_hero_t', {'t': what}), key: const ValueKey('prl_what'), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: _t(15, w: FontWeight.w800))),
      if (ProAccess.strict) Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 6), child: Text(s.t('tri_safe'), key: const ValueKey('tri_safe'), textAlign: TextAlign.center, style: _t(12.5, color: PayInk.green, w: FontWeight.w600))),
      if (widget.packsFirst) ...[...ai, if (sell) ...[mid, pro]] else ...[if (sell) ...[pro, mid], ...ai],
      gap,
      if (paid && !extend) ...[PayBox(key: const ValueKey('pay_perks'), icon: Icons.auto_awesome_rounded, title: s.t('pay_perks_on'), children: const [ProPlanDetail()]), gap],
      TeacherInterest(send: d.sendMessage),
    ];
  }

  /// चुने पैक की सुविधाएँ (PRO प्लान का विवरण [ProPlanDetail] में)
  Widget _features(S s) {
    final n = kDoubtPacks.firstWhere((p) => p.id == _pack).doubts;
    final rows = [
      (Icons.psychology_rounded, PayInk.teal, 'pay_fp_1', s.f('pay_fp_1', {'n': n, 'f': AitQuota.freePerDay})),
      (Icons.event_available_rounded, PayInk.green, 'pay_fp_2', s.t('pay_fp_2')),
      (Icons.bolt_rounded, PayInk.amber, 'pay_fp_3', s.t('pay_fp_3')),
    ];
    return PayBox(
      key: const ValueKey('pay_features'),
      icon: Icons.auto_awesome_rounded,
      title: s.t('pay_feat_pack'),
      pad: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      children: [
        Text(s.t('pay_fp_h'), textAlign: TextAlign.center, style: _t(15, color: PayInk.teal, w: FontWeight.w800)),
        const SizedBox(height: 3),
        for (final (ic, c, k, text) in rows)
          Padding(
            key: ValueKey(k),
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(children: [
              Icon(ic, size: 19, color: c),
              const SizedBox(width: 9),
              Expanded(child: Text(text, style: _t(14))),
              const Icon(Icons.check_rounded, size: 19, color: PayInk.green),
            ]),
          ),
        if (_pro.isEmpty) _note(s.t('pay_fp_no'), 'pay_feat_note'),
      ],
    );
  }

  /// एक प्लान = पूरी चौड़ाई की एक पट्टी: बाएँ अवधि और अंतिम तारीख़, दाएँ दाम और ₹ प्रति माह
  Widget _proCard(S s, ProPlan p) {
    final on = _pro == p.id;
    return _Pick(
      key: ValueKey('prl_plan_${p.id}'),
      on: on,
      onTap: () => _pick(p.id),
      height: 42,
      lines: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('prl_plan_${p.id}'), style: _t(16, w: FontWeight.w800, h: 1.2)),
          if (p.id == kSuggestedPlan && yearSaves(d.pay)) ...[const SizedBox(width: 6), PayTag(s.t('prl_suggest'), color: PayInk.goldInk, size: 10)],
        ]),
        Text(s.f('pr_until', {'d': proExpText(d.until(p))}), key: ValueKey('pr_until_${p.id}'), style: _t(12.5, color: on ? PayInk.green : PayInk.soft, h: 1.2)),
      ],
      side: [
        Text(_rs(p.id), style: _n(21)),
        if (d.pay.priceOf(p.id) case final r? when p.months > 1) Text(s.f('prl_per_month', {'r': (r / p.months).round()}), style: _t(12.5, color: PayInk.soft, h: 1.2)),
      ],
    );
  }

  /// नतीजे की पंक्ति: (नाम, पाठ, चेतावनी?)। पैसा कट चुका हो तो सबसे पहले वही: दोबारा न दें।
  (String, String, bool)? _notice(S s) {
    if (d.busy) return null;
    final p = d.pay, r = d.result;
    if (_pending || r?.outcome == RzpOutcome.pending) {
      final pack = _pro.isEmpty && _pack.isNotEmpty || !p.pendingFor(pack: false);
      return ('pending', s.f(pack ? 'rzp_pending_ai' : 'rzp_pending', {'id': r?.paymentId.isNotEmpty == true ? r!.paymentId : p.pendingPaymentId}), false);
    }
    if (r == null) {
      if (p.up == false) return p.netOk ? ('relayDown', s.t(p.downKey), false) : ('network', s.t('rzp_net'), true);
      return _pack.isNotEmpty && p.up == true && !p.packsUp ? ('relayDown', s.t('rzp_down'), false) : null;
    }
    return switch (r.outcome) {
      RzpOutcome.cancelled => ('cancelled', s.t('rzp_cancel'), true),
      RzpOutcome.failed => ('failed', s.t('rzp_fail'), true),
      RzpOutcome.network => ('network', s.t('rzp_net'), true),
      RzpOutcome.relayDown => ('relayDown', s.t(p.downKey), false),
      RzpOutcome.waiting => ('waiting', s.t('gp_waiting'), false),
      RzpOutcome.packBlocked => ('packBlocked', s.t('gp_pack_no'), true),
      RzpOutcome.noStore => ('noStore', s.t('gp_none'), true),
      RzpOutcome.verifyFailed => ('verifyFailed', s.f('rzp_verify_fail', {'id': r.paymentId}), true),
      RzpOutcome.codeRejected => ('codeRejected', s.f('rzp_not_applied', {'id': r.paymentId}), true),
      RzpOutcome.otherPhone => ('otherPhone', s.t('mv_pay'), true),
      RzpOutcome.tooMany => ('tooMany', s.t('mv_pay_many'), true),
      RzpOutcome.nowLive => ('nowLive', s.f('rzp_now_live', {'r': rupeeNum(_sum)}), true),
      _ => null,
    };
  }

  /// नीचे चिपकी पट्टी: क्या चुना + एक ही भुगतान बटन
  Widget _bar(S s) {
    final msg = _notice(s), pend = msg?.$1 == 'pending', none = _none;
    final pro = _pro.isEmpty ? null : proPlan(_pro);
    final sub = pro == null ? s.t('ait_rc_days') : (pro.lifetime ? s.t('pr_forever') : s.f('pr_until', {'d': proExpText(d.until(pro))}));
    return Container(
      key: const ValueKey('pay_bar'),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: const BoxDecoration(
        color: PayInk.paper,
        border: Border(top: BorderSide(color: PayInk.gold, width: 1.4)),
        boxShadow: [BoxShadow(color: Color(0x265B4410), blurRadius: 8, offset: Offset(0, -2))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (msg != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(key: ValueKey('rzp_msg_${msg.$1}'), children: [
              Icon(msg.$1 == 'network' ? Icons.wifi_off_rounded : (pend ? Icons.hourglass_top_rounded : Icons.error_outline_rounded), size: 18, color: msg.$3 ? PayInk.red : PayInk.amber),
              const SizedBox(width: 7),
              Expanded(child: Text(msg.$2, style: _t(13, h: 1.25))),
            ]),
          ),
        if (!none || d.pay.testMode == true)
          Row(children: [
            Expanded(
              child: none
                  ? const SizedBox()
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        _both
                            ? TextSpan(children: [
                                TextSpan(text: 'PRO ${s.t('prl_plan_$_pro')} ${_rs(_pro)} + ${s.f('ait_rc_pack', {'n': kDoubtPacks.firstWhere((p) => p.id == _pack).doubts})} ${_rs(_pack)}', style: _t(14)),
                                TextSpan(text: ' = ${rupeeText(_sum)}', style: _t(15, color: PayInk.green, w: FontWeight.w800)),
                              ])
                            : TextSpan(children: [
                                TextSpan(text: payPlanName(s, _pro.isEmpty ? _pack : _pro), style: _t(14, w: FontWeight.w800)),
                                TextSpan(text: '  ·  $sub', style: _t(13, color: PayInk.green)),
                              ]),
                        key: const ValueKey('pay_pick'),
                        maxLines: 1,
                      ),
                    ),
            ),
            if (d.pay.testMode == true) const PayTag('TEST', key: ValueKey('rzp_test_badge'), color: PayInk.amber, size: 11),
          ]),
        const SizedBox(height: 1),
        GameBtn(fixed: true, 
          key: const ValueKey('rzp_pay'),
          kind: none && !pend ? GameBtnKind.light : GameBtnKind.gold,
          color: none && !pend ? PayInk.gold : null,
          label: d.busy ? s.t('rzp_busy') : (pend ? s.t('rzp_retry') : (none ? s.t('pay_choose') : _priced ? s.f('pay_btn', {'r': rupeeNum(_sum)}) : s.t('gp_price'))),
          icon: pend ? Icons.refresh_rounded : (none ? Icons.touch_app_rounded : Icons.lock_rounded),
          fontSize: 16,
          onTap: d.busy || !none && !pend && !_priced && d.pay.up == null ? null : _pay,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: d.pay.testMode == true
              ? Text(s.t('rzp_test_note'), key: const ValueKey('rzp_test_note'), maxLines: 1, style: _t(11.5, color: PayInk.amber, w: FontWeight.w600))
              : Text(s.t(d.pay.store ? 'gp_ways' : 'pay_ways'), maxLines: 1, style: _t(11.5, color: PayInk.soft, w: FontWeight.w600)),
        ),
      ]),
    );
  }

  Widget _success(S s, RzpResult r) {
    final it = d.items?.where((i) => i.state == PayState.paid && i.paymentId == r.paymentId && r.paymentId.isNotEmpty).firstOrNull;
    final e = Premium.instance.exp;
    return _shell(s, s.t('pay_title'), [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 16), children: [
          PayCard(
            key: const ValueKey('rzp_success'),
            border: PayInk.green,
            pad: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(children: [
              Container(
                width: 58,
                height: 58,
                decoration: ShapeDecoration(
                  shape: const ChamferShape(fixed: true, cut: 12, side: BorderSide(color: Color(0xFFB8F5CF), width: 1.2)),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(G.fixGreen, Colors.white, .25)!, G.fixGreen, const Color(0xFF168A4A)]),
                  shadows: [BoxShadow(color: G.fixGreen.withValues(alpha: .4), blurRadius: 14)],
                ),
                child: const Icon(Icons.check_rounded, size: 36, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(s.t('pay_ok_h'), textAlign: TextAlign.center, style: _t(20, w: FontWeight.w800)),
              Text(
                isDoubtPack(r.plan) ? s.f('ait_added', {'n': r.added}) : s.f('prl_ok', {'d': proExpText(e.compareTo(r.exp) > 0 ? e : r.exp, AppScope.of(context).lang)}),
                key: const ValueKey('pay_ok_s'),
                textAlign: TextAlign.center,
                style: _t(15, color: PayInk.green),
              ),
              if (r.both)
                Text(
                  r.packWait ? s.t('pay_ok_wait') : s.f('pay_ok_ai', {'n': r.added}),
                  key: const ValueKey('pay_ok_ai'),
                  textAlign: TextAlign.center,
                  style: _t(15, color: r.packWait ? PayInk.amber : PayInk.teal),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          GameBtn(fixed: true, key: const ValueKey('rzp_continue'), label: s.t('rzp_continue'), icon: Icons.arrow_forward_rounded, onTap: () => _next(r)),
          if (it != null) ...[const SizedBox(height: 8), _item(s, it, help: false)],
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------------------------------------ 2. मेरे भुगतान

  List<Widget> _payments(S s) {
    final list = d.items;
    // ऐप दोबारा डाला हो तो यहाँ कोई पंक्ति नहीं होगी, फिर भी चुकाया हुआ यहीं से लौटे
    final check = PayCard(
      pad: const EdgeInsets.fromLTRB(10, 0, 4, 0),
      child: Row(children: [
        const Icon(Icons.manage_search_rounded, size: 20, color: PayInk.navy),
        const SizedBox(width: 7),
        Expanded(child: Text(s.t('pay_missing'), style: _t(13.5))),
        GameBtn(fixed: true, key: const ValueKey('rzp_check'), kind: GameBtnKind.light, color: PayInk.gold, expand: false, height: 32, fontSize: 13, label: s.t('pay_check_go'), onTap: d.busy ? null : _check),
      ]),
    );
    if (list == null && d.pay.up != false) return const [SizedBox(height: 40), Center(child: CircularProgressIndicator(color: PayInk.gold))];
    if (list == null || list.isEmpty) {
      final off = d.pay.up == false && !d.pay.netOk;
      return [
        const SizedBox(height: 40),
        off ? _empty(Icons.wifi_off_rounded, s.t('rzp_net'), s.t('pay_again'), d.refresh) : _empty(Icons.receipt_long_rounded, s.t('pay_none'), s.t('pay_tab_0'), () => setState(() => _tab = 0)),
        const SizedBox(height: 24),
        check,
      ];
    }
    return [
      PayBox(icon: Icons.receipt_long_rounded, title: s.f('pay_list_h', {'n': list.length}), children: [
        for (final (i, it) in list.indexed) ...[if (i > 0) const SizedBox(height: 8), _item(s, it)],
      ]),
      const SizedBox(height: 10),
      check,
    ];
  }

  Widget _empty(IconData ic, String text, String btn, VoidCallback go) => Column(children: [
        Icon(ic, size: 46, color: PayInk.soft),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: _t(15, color: PayInk.soft)),
        const SizedBox(height: 8),
        GameBtn(fixed: true, key: const ValueKey('pay_empty_go'), label: btn, expand: false, onTap: go),
      ]);

  Widget _item(S s, PayItem it, {bool help = true}) {
    final (c, ic) = switch (it.state) { PayState.paid => (PayInk.green, Icons.check_circle_rounded), PayState.pending => (PayInk.amber, Icons.hourglass_top_rounded), PayState.failed => (PayInk.red, Icons.cancel_rounded) };
    final note = switch (it.state) {
      PayState.pending => s.t('pay_note_pending'),
      PayState.failed => s.t('pay_note_failed'),
      PayState.paid => it.added == 0 && it.exp.isEmpty ? s.t('pay_ok_h') : it.isPack ? s.f('ait_added', {'n': it.added}) : (it.exp == kLifetimeExp ? s.t('pr_forever') : s.f('pay_till', {'d': proExpText(it.exp)})) + (!it.both ? '' : '\n${it.packWait || it.added == 0 ? s.t('pay_ok_wait') : s.f('pay_ok_ai', {'n': it.added})}'),
    };
    // Google से साथ ली दो चीज़ों का दाम अलग नहीं मिलता; रकम 0 = पता नहीं चली, तब दाम लिखना ही नहीं
    final split = !it.both || it.packRupees > 0;
    Widget part(String name, int r) => Row(children: [
          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, w: FontWeight.w800))),
          if (split && r > 0) Text('₹$r', style: _n(it.both ? 15 : 18)),
        ]);
    return PayCard(
      key: ValueKey('pay_item_${it.id}'),
      border: c.withValues(alpha: .75),
      pad: const EdgeInsets.fromLTRB(10, 7, 10, 5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        part(payPlanName(s, it.plan, added: it.added), it.rupees - it.packRupees),
        if (it.both) ...[
          part(payPlanName(s, it.pack, added: it.added), it.packRupees),
          if (it.rupees > 0) const Divider(height: 7, color: PayInk.line),
          if (it.rupees > 0) Row(key: ValueKey('pay_total_${it.id}'), children: [Expanded(child: Text(s.t('pay_total'), style: _t(13, color: PayInk.soft))), Text('₹${it.rupees}', style: _n(18))]),
        ],
        const SizedBox(height: 2),
        Row(children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(payDate(s, it.at), maxLines: 1, style: _t(12.5, color: PayInk.soft, w: FontWeight.w600)))),
          const SizedBox(width: 6),
          PayTag(s.t('pay_s_${it.state.name}'), color: c, icon: ic, size: 12),
        ]),
        const SizedBox(height: 2),
        Text(note, style: _t(12.5, color: it.state == PayState.paid ? PayInk.green : PayInk.ink, w: FontWeight.w600)),
        if (it.paymentId.isNotEmpty) _copyRow(it.paymentId),
        const SizedBox(height: 2),
        Row(children: [
          if (it.state == PayState.paid)
            Expanded(child: GameBtn(fixed: true, key: ValueKey('pay_receipt_${it.id}'), kind: GameBtnKind.light, color: PayInk.gold, height: 34, fontSize: 13, icon: Icons.receipt_long_rounded, label: s.t('pay_receipt'), onTap: () => showPayReceipt(context, it)))
          else
            Expanded(child: GameBtn(fixed: true, key: ValueKey('rzp_check_${it.id}'), kind: it.state == PayState.pending ? GameBtnKind.gold : GameBtnKind.light, height: 34, fontSize: 13, icon: Icons.sync_rounded, label: s.t('pay_check'), onTap: d.busy ? null : _check)),
          if (help) ...[
            const SizedBox(width: 4),
            Expanded(child: GameBtn(fixed: true, key: ValueKey('pay_help_${it.id}'), kind: GameBtnKind.light, height: 34, fontSize: 13, icon: Icons.support_agent_rounded, label: s.t('pay_help'), onTap: () => _complainFor(it))),
          ],
        ]),
      ]),
    );
  }

  Widget _copyRow(String pid) => Semantics(
        button: true,
        child: GestureDetector(
          key: ValueKey('pay_copy_$pid'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _copy(pid),
          child: SizedBox(
            height: 34,
            child: Row(children: [
              Text('Payment ID  ', style: _t(12, color: PayInk.soft, w: FontWeight.w600)),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(pid, maxLines: 1, style: _n(13)))),
              const SizedBox(width: 6),
              const Icon(Icons.copy_rounded, size: 17, color: PayInk.teal),
            ]),
          ),
        ),
      );

  // ------------------------------------------------------------------------------------------ 3. मदद और शिकायत

  static const _whyIcon = {
    'no_pro': Icons.lock_rounded,
    'no_doubt': Icons.psychology_rounded,
    'refund': Icons.currency_rupee_rounded,
    'new_phone': Icons.phonelink_setup_rounded,
    'idea': Icons.lightbulb_rounded,
    'other': Icons.more_horiz_rounded,
  };

  /// निदेशक को कुछ और पूछना न पड़े: नंबर, कारण, भुगतान, ऐप-ID, तारीख़ और छात्र की बात एक ही संदेश में
  String _message(S s, String no, DateTime at, PayItem? a) {
    final text = _text.text.trim();
    return [
      s.f('pay_m_head', {'n': no}),
      s.f('pay_m_why', {'t': s.t('pay_why_$_why')}),
      if (a != null) ...[
        s.f('pay_m_plan', {'t': payItemName(s, a), 'r': a.rupees}),
        if (a.play) 'Google Play',
        s.f('pay_m_paid', {'d': payDate(s, a.at), 't': s.t('pay_s_${a.state.name}')}),
        if (a.paymentId.isNotEmpty) 'Payment ID: ${a.paymentId}',
        if (a.orderId.isNotEmpty) 'Order ID: ${a.orderId}',
      ],
      s.f('pay_m_app', {'a': Premium.instance.appIdShown, 'v': appVersion}),
      s.f('pay_m_at', {'d': payDate(s, at)}),
      if (text.isNotEmpty) '\n$text',
    ].join('\n');
  }

  Future<void> _send(PayItem? about, {bool mail = false}) async {
    final s = AppScope.read(context).s, at = Trial.instance.now(), no = PayDesk.newNo(at.toUtc().add(const Duration(hours: 5, minutes: 30)));
    final t = PayTicket(no: no, at: at, why: _why, text: _message(s, no, at, about), paymentId: about?.paymentId ?? '');
    setState(() => _sending = true);
    final ok = await d.sendMessage(t.text, subject: s.f('pay_m_head', {'n': no}), mail: mail);
    if (ok) await d.keepTicket(t);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _noWa = !ok && !mail;
      if (ok) {
        _sentNo = no;
        _why = '';
        _about = null;
        _text.clear();
      }
    });
    if (ok && _scroll.hasClients) _scroll.jumpTo(0);
    if (!ok && mail) toast(context, s.t('pay_no_mail'));
  }

  List<Widget> _help(S s) {
    final money = kMoneyWhy.contains(_why);
    // कारण के हिसाब से सबसे ताज़ा भुगतान अपने-आप (PRO की बात में पैक नहीं जुड़ता)
    final last = d.items?.where((i) => (_why == 'refund' ? i.state != PayState.failed : _why == 'no_doubt' ? i.isPack || i.both : !i.isPack)).firstOrNull;
    final about = _about ?? (money ? last : null);
    final ready = _why.isNotEmpty && (money || _text.text.trim().length >= 5);
    return [
      if (_sentNo.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PayCard(
            key: const ValueKey('pay_sent'),
            border: PayInk.green,
            child: Row(children: [
              const Icon(Icons.check_circle_rounded, color: PayInk.green, size: 24),
              const SizedBox(width: 8),
              Expanded(child: Text(s.f('pay_sent', {'n': _sentNo}), style: _t(14, w: FontWeight.w700))),
            ]),
          ),
        ),
      PayBox(icon: Icons.support_agent_rounded, title: s.t('pay_why_h'), children: [
      for (final w in kTicketWhy)
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: _WhyRow(key: ValueKey('pay_why_$w'), icon: _whyIcon[w]!, label: s.t('pay_why_$w'), on: _why == w, onTap: () => setState(() {
                _why = w;
                _sentNo = '';
                _noWa = false;
                _about = null;
              })),
        ),
      if (_why.isNotEmpty) ...[
        const SizedBox(height: 3),
        if (about != null)
          Container(
            key: const ValueKey('pay_about'),
            padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
            decoration: const ShapeDecoration(shape: ChamferShape(fixed: true, cut: 8, side: BorderSide(color: PayInk.line)), color: Color(0xFFF8F1DF)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${payItemName(s, about)} · ₹${about.rupees} · ${payDate(s, about.at, time: false)}', style: _t(13)),
              if (about.paymentId.isNotEmpty) Text('Payment ID ${about.paymentId}', style: _t(12, color: PayInk.soft, w: FontWeight.w600)),
            ]),
          ),
        const SizedBox(height: 4),
        TextField(
          key: const ValueKey('pay_text'),
          controller: _text,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          cursorColor: PayInk.gold,
          onChanged: (_) => setState(() {}),
          style: _t(14.5, w: FontWeight.w600),
          decoration: InputDecoration(
            hintText: s.t(money ? 'pay_text_opt' : (_why == 'new_phone' ? 'pay_text_phone' : 'pay_text_must')),
            hintStyle: _t(14, color: PayInk.soft, w: FontWeight.w600),
            counterText: '',
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            enabledBorder: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(4)), borderSide: BorderSide(color: PayInk.line, width: 1.2)),
            focusedBorder: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(4)), borderSide: BorderSide(color: PayInk.gold, width: 1.8)),
            contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          ),
        ),
        const SizedBox(height: 2),
        GameBtn(fixed: true, key: const ValueKey('pay_send'), label: s.t('pay_send'), icon: Icons.chat_rounded, onTap: ready && !_sending ? () => _send(about) : null),
        if (_noWa) ...[
          _note(s.t('pay_no_wa'), 'pay_no_wa', color: PayInk.red),
          GameBtn(fixed: true, key: const ValueKey('pay_mail'), kind: GameBtnKind.light, icon: Icons.mail_rounded, label: s.t('pay_mail'), onTap: _sending ? null : () => _send(about, mail: true)),
        ] else
          _note(s.t('pay_wa_note'), 'pay_wa_note'),
      ],
      ]),
      if (d.tickets.isNotEmpty) ...[
        const SizedBox(height: 14),
        PayBox(icon: Icons.confirmation_number_rounded, title: s.t('pay_mine_h'), children: [
          for (final (i, t) in d.tickets.indexed) ...[if (i > 0) const SizedBox(height: 6), _ticket(s, t)],
        ]),
      ],
      const SizedBox(height: 14),
      PayBox(icon: Icons.policy_rounded, title: s.t('pay_refund_h'), children: [
      for (final k in ['pay_refund_1', 'pay_refund_2', ...d.pay.store ? const ['gp_refund'] : const ['pay_refund_3', 'pay_refund_4']])
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 5, right: 7), child: Icon(Icons.square_rounded, size: 7, color: PayInk.gold)),
            Expanded(child: Text(s.t(k), style: _t(13, w: FontWeight.w600, h: 1.3))),
          ]),
        ),
      const SizedBox(height: 4),
      for (final pair in [
        [('pay_l_refund', refundUrl), ('pay_l_terms', termsUrl)],
        [('pay_l_contact', contactUrl), ('pay_l_privacy', privacyUrl)],
      ])
        Row(children: [
          for (final (i, (k, url)) in pair.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: GameBtn(fixed: true, key: ValueKey(k), kind: GameBtnKind.light, height: 34, fontSize: 13, icon: Icons.open_in_new_rounded, label: s.t(k), onTap: () => openLink(context, url))),
          ],
        ]),
      ]),
    ];
  }

  Widget _ticket(S s, PayTicket t) => PayCard(
        key: ValueKey('pay_ticket_${t.no}'),
        pad: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('pay_why_${t.why}'), style: _t(13.5)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '#${t.no}', style: _n(12.5, color: PayInk.goldInk)),
                  TextSpan(text: '  ·  ${payDate(s, t.at, time: false)}', style: _t(12, color: PayInk.soft, w: FontWeight.w600)),
                ])),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          GameBtn(fixed: true, 
            key: ValueKey('pay_again_${t.no}'),
            kind: GameBtnKind.light,
            expand: false,
            height: 32,
            fontSize: 12.5,
            label: s.t('pay_resend'),
            onTap: () async {
              if (!await d.sendMessage(t.text) && mounted) toast(context, s.t('pay_no_wa'));
            },
          ),
        ]),
      );
}

/// टैब: चुना = सुनहरा, बाकी सफ़ेद (44dp छूने को, 38 दिखे)
class _Tab extends StatelessWidget {
  const _Tab({super.key, required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: 36,
                width: double.infinity,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: ShapeDecoration(
                  shape: SlantBorder(fixed: true, slant: 8, side: BorderSide(color: on ? G.fixLip : PayInk.line, width: 1.2)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? G.fixGrad : const [Colors.white, Color(0xFFF4EBD3)]),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    Icon(icon, size: 17, color: on ? G.fixInk : PayInk.soft),
                    const SizedBox(width: 5),
                    Text(label, style: _t(14, color: on ? G.fixInk : PayInk.ink, w: FontWeight.w800, h: 1.15)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// चुनने वाला कार्ड (प्लान और पैक दोनों का एक रूप): चुना = सुनहरी किनार + हल्का सुनहरा भराव + ✓; बाकी = हल्की किनार + ख़ाली गोला।
class _Pick extends StatelessWidget {
  const _Pick({super.key, required this.on, required this.onTap, required this.height, required this.lines, this.side = const []});
  final bool on;
  final VoidCallback onTap;
  final double height;
  final List<Widget> lines;

  /// दाईं ओर (दाम), दाएँ सटा
  final List<Widget> side;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: PayCard(
            border: on ? PayInk.gold : PayInk.line,
            width: on ? 2.2 : 1.3,
            color: on ? PayInk.pick : Colors.white,
            pad: const EdgeInsets.fromLTRB(9, 4, 7, 4),
            child: SizedBox(
              height: MediaQuery.textScalerOf(context).scale(height),
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final l in lines) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: l),
                  ]),
                ),
                if (side.isNotEmpty)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (final l in side) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: l),
                    ]),
                  ),
                SizedBox(width: side.isEmpty ? 3 : 8),
                Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: on ? PayInk.goldInk : const Color(0xFF8A8264)),
              ]),
            ),
          ),
        ),
      );
}

class _WhyRow extends StatelessWidget {
  const _WhyRow({super.key, required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            decoration: ShapeDecoration(
              shape: SlantBorder(fixed: true, slant: 8, side: BorderSide(color: on ? PayInk.gold : PayInk.line, width: on ? 2 : 1.2)),
              gradient: LinearGradient(colors: on ? const [PayInk.pick, PayInk.pick] : const [Colors.white, Color(0xFFFBF6E8)]),
            ),
            child: Row(children: [
              Icon(icon, size: 18, color: on ? PayInk.goldInk : PayInk.soft),
              const SizedBox(width: 9),
              Expanded(child: Text(label, style: _t(14, h: 1.2))),
              Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 19, color: on ? PayInk.goldInk : const Color(0xFF8A8264)),
            ]),
          ),
        ),
      );
}
