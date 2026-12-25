// एक मानक भुगतान पन्ना (निदेशक, 25 दिसं 2026: "एक जैसा स्टैंडर्ड एक पेमेंट पेज… प्लान स्टूडेंट्स चूज कर सकें और पेमेंट से रिलेटेड
// जितनी भी चीज़ें… इंक्लूडिंग कोई फीडबैक है या कंप्लेन है")।
//
// ऊपर मेरी स्थिति (PRO/फ़्री + AI डाउट), नीचे तीन टैब:
//   1. प्लान लें: PRO के 4 प्लान + AI टीचर के 3 पैक, सबमें से एक चुनो; एक ही भुगतान बटन, नीचे चिपका (छोटे फ़ोन पर भी सदा दिखे)
//   2. मेरे भुगतान: तारीख़, रकम, हालत, Payment ID, रसीद, "स्थिति जाँचें"
//   3. मदद: कारण चुनो → Payment ID अपने-आप → शिकायत नंबर और हालत; रिफ़ंड के नियम और लिंक
//
// UPI-ID, WhatsApp-रसीद, ऐप-ID और कोड का कोई खाना यहाँ नहीं। केवल Direct build ([PaymentProviders.canBuyInApp]); Play में
// न दाम, न बटन। पन्ना केवल [PayDesk] जानता है; असली रिले/checkout उसी के पीछे।
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ai_teacher_api.dart' show AitQuota;
import '../core/l10n.dart' show S;
import '../core/payment.dart';
import '../core/premium.dart';
import '../core/pro_access.dart';
import '../core/trial.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/player/page_title.dart';
import 'pay_receipt.dart';

const refundUrl = 'https://www.alfaacademy.in/refund-policy.html';
const contactUrl = 'https://www.alfaacademy.in/contact-us.html';

/// AI टीचर के पैक (रिले की /pay/order के नाम: d10 = ₹10, 25 डाउट …)
const kDoubtPacks = [(id: 'd10', rupees: 10, doubts: 25), (id: 'd20', rupees: 20, doubts: 50), (id: 'd100', rupees: 100, doubts: 300)];
const kSuggestedPack = 'd20';

/// paid = पैसा मिला, चीज़ चालू · pending = जाँच में · failed = पूरा नहीं हुआ
enum PayState { paid, pending, failed }

class PayItem {
  const PayItem({required this.orderId, required this.at, required this.plan, required this.rupees, required this.state, this.paymentId = '', this.exp = '', this.added = 0});
  final String orderId, plan, paymentId;

  /// PRO: अंतिम तारीख़ (YYMMDD); पैक: जुड़े डाउट
  final String exp;
  final int added, rupees;
  final DateTime at;
  final PayState state;
  bool get isPack => plan.startsWith('d');
}

enum TicketState { sent, seen, solved }

class PayTicket {
  const PayTicket({required this.no, required this.at, required this.why, required this.state, this.paymentId = '', this.reply = ''});
  final String no, why, paymentId, reply;
  final DateTime at;
  final TicketState state;
}

/// शिकायत के कारण (रिले को यही नाम जाते हैं)
const kTicketWhy = ['no_pro', 'no_doubt', 'refund', 'idea', 'other'];

/// पन्ने की सेवा: सूची, जाँच, भुगतान, शिकायत
abstract class PayDesk extends ChangeNotifier {
  /// null = अभी पूछ रहे हैं
  bool? get online;
  bool get packsOn;
  bool get testMode;
  bool get busy;
  AitQuota? get quota;
  List<PayItem>? get items;
  List<PayTicket> get tickets;

  /// बटन के ऊपर की पंक्ति (रद्द/असफल/जाँच में…); null = कुछ नहीं
  ({String text, bool warn})? get notice;

  Future<void> refresh();

  /// true = सफल
  Future<bool> pay(String plan);
  Future<void> check(PayItem item);

  /// शिकायत नंबर, या null = नहीं भेजी जा सकी
  Future<String?> complain({required String why, required String text, String paymentId = ''});
}

const _mukta = 'Mukta', _num = 'SpaceGrotesk';
const _dim = Color(0xFF34406E), _well = Color(0xFF10152B);

TextStyle _t(double size, {Color color = G.text, FontWeight w = FontWeight.w700, double h = 1.25}) =>
    TextStyle(fontFamily: _mukta, fontFamilyFallback: const [_num, 'OPrepSymbols'], fontSize: size, fontWeight: w, color: color, height: h);
TextStyle _n(double size, {Color color = G.text}) => TextStyle(fontFamily: _num, fontSize: size, fontWeight: FontWeight.w700, color: color, height: 1.05);

String payPlanName(S s, String plan, {int added = 0}) {
  if (!plan.startsWith('d')) return 'PRO · ${s.t('prl_plan_$plan')}';
  final n = added > 0 ? added : kDoubtPacks.where((p) => p.id == plan).firstOrNull?.doubts ?? 0;
  return s.f('pay_pack', {'n': n});
}

String payDate(S s, DateTime at, {bool time = true}) {
  final d = at.toUtc().add(const Duration(hours: 5, minutes: 30));
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final day = '${d.day} ${s.t('mo_${d.month}')} ${d.year}';
  return time ? '$day · $h:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}' : day;
}

class PayScreen extends StatefulWidget {
  const PayScreen({super.key, required this.desk, this.tab = 0, this.plan, this.what, this.onPaid});
  final PayDesk desk;

  /// 0 प्लान · 1 मेरे भुगतान · 2 मदद
  final int tab;

  /// पहले से चुना (AI टीचर से आए तो 'd20')
  final String? plan;

  /// किस चीज़ के ताले से आए (टॉपिक/खेल का नाम)
  final String Function(String lang)? what;

  /// सफल होने पर "आगे बढ़ें"; null = pop(true)
  final VoidCallback? onPaid;
  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  late int _tab = widget.tab;
  late String _plan = widget.plan ?? (ProAccess.paid ? kSuggestedPack : kSuggestedPlan);
  bool _done = false;
  String _why = '';
  PayItem? _about;
  final _text = TextEditingController();
  bool _sending = false;
  String _sentNo = '';

  PayDesk get d => widget.desk;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => d.refresh());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _isPack => _plan.startsWith('d');
  int get _rupees => _isPack ? kDoubtPacks.firstWhere((p) => p.id == _plan).rupees : kProPlans.firstWhere((p) => p.id == _plan).rupees;

  /// अभी लेने पर कब तक (फ़्री महीने में: महीना ख़त्म होने के बाद से)
  String _until(ProPlan p) => p.lifetime ? kLifetimeExp : yymmdd(addMonths(ProAccess.inTrial ? Trial.instance.lastDay : Trial.instance.today, p.months));

  Future<void> _pay() async {
    final ok = await d.pay(_plan);
    if (mounted && ok) setState(() => _done = true);
  }

  /// भुगतान की पंक्ति से शिकायत: कारण और Payment ID पहले से भरे
  void _complainFor(PayItem it) => setState(() {
        _tab = 2;
        _about = it;
        _sentNo = '';
        // सफल भुगतान पर कारण छात्र ख़ुद चुने; अटके/असफल पर वही कारण पहले से
        _why = it.state == PayState.paid ? '' : (it.isPack ? 'no_doubt' : 'no_pro');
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
            GameCard(key: const ValueKey('prl_play_info'), border: G.line, child: Text(s.t('prl_play_info'), style: _t(14, w: FontWeight.w600))),
          ]),
        ),
      ]);
    }
    if (_done) return _success(s);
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
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          children: switch (_tab) { 0 => _plans(s), 1 => _payments(s), _ => _help(s) },
        ),
      ),
      if (_tab == 0) _bar(s),
    ]);
  }

  Widget _shell(S s, String title, List<Widget> body) => Scaffold(
        key: const ValueKey('pay_screen'),
        backgroundColor: G.bg,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 10, 2),
              child: Row(children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded, color: G.gold1),
                ),
                Expanded(child: PageTitle(title)),
              ]),
            ),
            ...body,
          ]),
        ),
      );

  // ------------------------------------------------------------------------------------------ मेरी स्थिति

  Widget _status(S s) {
    final tr = Trial.instance, paid = ProAccess.paid, trial = !paid && ProAccess.inTrial;
    final c = paid ? G.gold2 : (trial ? G.green : G.orange);
    final q = d.quota;
    final last = '${tr.lastDay.day} ${s.t('mo_${tr.lastDay.month}')}';
    final (head, sub) = paid
        ? (s.t('pr_on'), s.f('pay_till', {'d': proExpText(Premium.instance.exp, AppScope.of(context).lang)}))
        : trial
            ? (s.t('pay_st_free'), s.f('pay_st_free_s', {'d': last, 'n': tr.daysLeft}))
            : (s.t('pay_st_over'), s.f('pay_st_over_s', {'n': kFreeTopicsPerSubject}));
    Widget cell(String k, IconData ic, Color c, String a, Widget b) => Row(key: ValueKey(k), children: [
          Icon(ic, size: 24, color: c),
          const SizedBox(width: 7),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(a, maxLines: 1, style: _t(14.5, color: Colors.white, w: FontWeight.w800))),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: b),
            ]),
          ),
        ]);
    return GameCard(
      key: const ValueKey('pay_status'),
      border: c,
      pad: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: IntrinsicHeight(
        child: Row(children: [
          Expanded(flex: 11, child: cell('pay_st_pro', paid ? Icons.verified_rounded : (trial ? Icons.lock_open_rounded : Icons.lock_rounded), c, head, Text(sub, maxLines: 1, style: _t(12.5, color: Color.lerp(c, Colors.white, .35)!)))),
          Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), color: _dim),
          Expanded(
            flex: 9,
            child: cell(
              'pay_st_ai',
              Icons.psychology_rounded,
              G.cyan,
              s.t('pay_ai'),
              Text(
                q == null ? s.f('pay_ai_daily', {'n': AitQuota.freePerDay}) : (q.paidLeft > 0 ? s.f('pay_ai_left2', {'n': q.freeLeft, 'p': q.paidLeft}) : s.f('pay_ai_left', {'n': q.freeLeft, 't': AitQuota.freePerDay})),
                maxLines: 1,
                style: _t(12.5, color: Color.lerp(G.cyan, Colors.white, .35)!),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------------------------------ 1. प्लान लें

  Widget _h(String text, {IconData? icon, Color color = G.gold1, String? right}) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 6)],
                Text(text, maxLines: 1, style: _t(15, color: color, w: FontWeight.w800)),
              ]),
            ),
          ),
          if (right != null) ...[
            const SizedBox(width: 8),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(right, maxLines: 1, style: _t(12.5, color: G.muted, w: FontWeight.w600)))),
          ],
        ]),
      );

  List<Widget> _plans(S s) {
    final paid = ProAccess.paid, trial = !paid && ProAccess.inTrial;
    final what = widget.what?.call(AppScope.of(context).lang);
    final last = '${Trial.instance.lastDay.day} ${s.t('mo_${Trial.instance.lastDay.month}')}';
    return [
      if (what != null && !paid && !trial)
        Padding(padding: const EdgeInsets.fromLTRB(2, 4, 2, 0), child: Text(s.f('prl_hero_t', {'t': what}), key: const ValueKey('prl_what'), style: _t(15, color: Colors.white, w: FontWeight.w800))),
      if (!paid) ...[
        _h(s.t('pay_pro_h'), icon: Icons.workspace_premium_rounded),
        for (var r = 0; r < 2; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              for (var i = 0; i < 2; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: _proCard(s, kProPlans[r * 2 + i])),
              ],
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
          child: Text(trial ? s.f('pay_free_safe', {'d': last}) : s.t('pay_pro_what'), key: const ValueKey('pay_pro_note'), style: _t(12.5, color: trial ? G.green : G.muted, w: FontWeight.w600)),
        ),
      ],
      const SizedBox(height: 2),
      _h(s.t('pay_ai_h'), icon: Icons.psychology_rounded, color: G.cyan, right: s.t('pay_ai_30')),
      if (!d.packsOn && d.online == true)
        GameCard(key: const ValueKey('pay_packs_off'), border: _dim, child: Text(s.t('pay_packs_off'), style: _t(13, color: G.muted, w: FontWeight.w600)))
      else
        Row(children: [
          for (final (i, p) in kDoubtPacks.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: _Pick(
                key: ValueKey('ait_pack_$i'),
                on: _plan == p.id,
                onTap: () => setState(() => _plan = p.id),
                height: 52,
                lines: [
                  Text('₹${p.rupees}', style: _n(20, color: _plan == p.id ? G.gold1 : G.text)),
                  Text(s.f('ait_rc_pack', {'n': p.doubts}), style: _t(13, color: _plan == p.id ? Colors.white : G.muted)),
                ],
              ),
            ),
          ],
        ]),
      Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 0), child: Text(s.f('pay_ai_note', {'n': AitQuota.freePerDay}), style: _t(12.5, color: G.muted, w: FontWeight.w600))),
      ...[
        _h(s.t(paid ? 'pay_perks_on' : 'prl_perks_h'), icon: Icons.auto_awesome_rounded),
        for (final (ic, c, k) in const [
          (Icons.menu_book_rounded, G.blue, 'prl_perk_topics'),
          (Icons.description_rounded, G.orange, 'prl_perk_papers'),
          (Icons.sports_esports_rounded, G.violet, 'prl_perk_games'),
          (Icons.headphones_rounded, Color(0xFFFF5FA2), 'prl_perk_media'),
        ])
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 3),
            child: Row(children: [
              Icon(ic, size: 17, color: Color.lerp(c, Colors.white, .35)),
              const SizedBox(width: 7),
              Expanded(child: Text(s.t(k), style: _t(13.5, w: FontWeight.w600))),
              if (paid) const Icon(Icons.check_rounded, size: 18, color: G.green),
            ]),
          ),
      ],
    ];
  }

  Widget _proCard(S s, ProPlan p) {
    final on = _plan == p.id, pm = p.perMonth;
    return _Pick(
      key: ValueKey('prl_plan_${p.id}'),
      on: on,
      onTap: () => setState(() => _plan = p.id),
      height: 66,
      lines: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('prl_plan_${p.id}'), style: _t(13.5, color: on ? Colors.white : G.muted, w: FontWeight.w800, h: 1.2)),
          if (p.id == kSuggestedPlan) ...[const SizedBox(width: 6), OpTag(s.t('prl_suggest'), fg: G.gold1, size: 10)],
        ]),
        Text.rich(TextSpan(children: [
          TextSpan(text: '₹${p.rupees}', style: _n(21, color: on ? G.gold1 : G.text)),
          if (pm != null && p.months > 1) TextSpan(text: '  ${s.f('prl_per_month', {'r': pm})}', style: _t(12, color: G.muted)),
        ])),
        Text(p.lifetime ? s.t('pr_forever') : s.f('pr_until', {'d': proExpText(_until(p))}), key: ValueKey('pr_until_${p.id}'), style: _t(12, color: on ? G.green : G.muted, h: 1.2)),
      ],
    );
  }

  /// नीचे चिपकी पट्टी: क्या चुना + एक ही भुगतान बटन
  Widget _bar(S s) {
    final off = d.online == false, no = d.notice;
    final pro = _isPack ? null : kProPlans.firstWhere((p) => p.id == _plan);
    final sub = pro == null ? s.t('ait_rc_days') : (pro.lifetime ? s.t('pr_forever') : s.f('pr_until', {'d': proExpText(_until(pro))}));
    final text = off ? s.t('pay_net') : no?.text;
    return Container(
      key: const ValueKey('pay_bar'),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: const BoxDecoration(
        color: Color(0xFF0D1122),
        border: Border(top: BorderSide(color: G.gold2, width: 1.2)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (text != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(key: const ValueKey('pay_notice'), children: [
              Icon(off ? Icons.wifi_off_rounded : (no!.warn ? Icons.error_outline_rounded : Icons.hourglass_top_rounded), size: 18, color: off || no!.warn ? G.red : G.amber),
              const SizedBox(width: 7),
              Expanded(child: Text(text, style: _t(13, h: 1.25))),
            ]),
          ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: payPlanName(s, _plan), style: _t(14, color: Colors.white, w: FontWeight.w800)),
              TextSpan(text: '  ·  $sub', style: _t(13, color: G.green)),
              if (d.testMode) TextSpan(text: '  ·  TEST', style: _t(12, color: G.orange)),
            ]),
            key: const ValueKey('pay_pick'),
            maxLines: 1,
          ),
        ),
        const SizedBox(height: 1),
        GameBtn(
          key: const ValueKey('rzp_pay'),
          label: d.busy ? s.t('rzp_busy') : (off ? s.t('pay_again') : s.f('pay_btn', {'r': _rupees})),
          icon: off ? Icons.refresh_rounded : Icons.lock_rounded,
          fontSize: 16,
          onTap: d.busy ? null : (off ? d.refresh : _pay),
        ),
        const SizedBox(height: 2),
        FittedBox(fit: BoxFit.scaleDown, child: Text(s.t('pay_ways'), maxLines: 1, style: _t(11.5, color: G.muted, w: FontWeight.w600))),
      ]),
    );
  }

  Widget _success(S s) {
    final it = d.items?.where((i) => i.state == PayState.paid && i.plan == _plan).firstOrNull;
    return _shell(s, s.t('pay_title'), [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 16), children: [
          GameCard(
            key: const ValueKey('rzp_success'),
            border: G.green,
            pad: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(children: [
              Container(
                width: 58,
                height: 58,
                decoration: ShapeDecoration(
                  shape: const ChamferShape(cut: 12, side: BorderSide(color: Color(0xFFB8F5CF), width: 1.2)),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(G.green, Colors.white, .25)!, G.green, const Color(0xFF168A4A)]),
                  shadows: [BoxShadow(color: G.green.withValues(alpha: .4), blurRadius: 14)],
                ),
                child: const Icon(Icons.check_rounded, size: 36, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(s.t('pay_ok_h'), textAlign: TextAlign.center, style: _t(20, color: Colors.white, w: FontWeight.w800)),
              Text(
                _isPack ? s.f('ait_added', {'n': it?.added ?? kDoubtPacks.firstWhere((p) => p.id == _plan).doubts}) : s.f('prl_ok', {'d': proExpText(it?.exp ?? Premium.instance.exp, AppScope.of(context).lang)}),
                key: const ValueKey('pay_ok_s'),
                textAlign: TextAlign.center,
                style: _t(15, color: G.gold1),
              ),
            ]),
          ),
          if (it != null) ...[const SizedBox(height: 8), _item(s, it, help: false)],
          const SizedBox(height: 8),
          GameBtn(key: const ValueKey('rzp_continue'), label: s.t('rzp_continue'), icon: Icons.arrow_forward_rounded, onTap: widget.onPaid ?? () => Navigator.pop(context, true)),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------------------------------------ 2. मेरे भुगतान

  List<Widget> _payments(S s) {
    final list = d.items;
    if (list == null) {
      return [
        const SizedBox(height: 40),
        if (d.online == false) _empty(Icons.wifi_off_rounded, s.t('pay_net'), s.t('pay_again'), d.refresh) else const Center(child: CircularProgressIndicator(color: G.gold2)),
      ];
    }
    if (list.isEmpty) return [const SizedBox(height: 40), _empty(Icons.receipt_long_rounded, s.t('pay_none'), s.t('pay_tab_0'), () => setState(() => _tab = 0))];
    return [
      _h(s.f('pay_list_h', {'n': list.length}), icon: Icons.receipt_long_rounded),
      for (final it in list) Padding(padding: const EdgeInsets.only(bottom: 6), child: _item(s, it)),
    ];
  }

  Widget _empty(IconData ic, String text, String btn, VoidCallback go) => Column(children: [
        Icon(ic, size: 46, color: G.muted),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: _t(15, color: G.muted)),
        const SizedBox(height: 8),
        GameBtn(key: const ValueKey('pay_empty_go'), label: btn, expand: false, onTap: go),
      ]);

  Widget _item(S s, PayItem it, {bool help = true}) {
    final (c, ic) = switch (it.state) { PayState.paid => (G.green, Icons.check_circle_rounded), PayState.pending => (G.amber, Icons.hourglass_top_rounded), PayState.failed => (G.red, Icons.cancel_rounded) };
    final note = switch (it.state) {
      PayState.pending => s.t('pay_note_pending'),
      PayState.failed => s.t('pay_note_failed'),
      PayState.paid => it.isPack ? s.f('ait_added', {'n': it.added}) : (it.exp == kLifetimeExp ? s.t('pr_forever') : s.f('pay_till', {'d': proExpText(it.exp)})),
    };
    return GameCard(
      key: ValueKey('pay_item_${it.orderId}'),
      border: c.withValues(alpha: .75),
      pad: const EdgeInsets.fromLTRB(10, 7, 10, 5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(payPlanName(s, it.plan, added: it.added), maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, color: Colors.white, w: FontWeight.w800))),
          Text('₹${it.rupees}', style: _n(18, color: G.gold1)),
        ]),
        const SizedBox(height: 2),
        Row(children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(payDate(s, it.at), maxLines: 1, style: _t(12.5, color: G.muted, w: FontWeight.w600)))),
          const SizedBox(width: 6),
          OpTag(s.t('pay_s_${it.state.name}'), fg: c, icon: ic, size: 12),
        ]),
        const SizedBox(height: 2),
        Text(note, style: _t(12.5, color: it.state == PayState.paid ? G.green : G.text, w: FontWeight.w600)),
        if (it.paymentId.isNotEmpty) _copyRow(it.paymentId),
        const SizedBox(height: 2),
        Row(children: [
          if (it.state == PayState.paid)
            Expanded(child: GameBtn(key: ValueKey('pay_receipt_${it.orderId}'), kind: GameBtnKind.dark, color: G.gold2, height: 34, fontSize: 13, icon: Icons.receipt_long_rounded, label: s.t('pay_receipt'), onTap: () => showPayReceipt(context, it)))
          else
            Expanded(child: GameBtn(key: ValueKey('rzp_check_${it.orderId}'), kind: it.state == PayState.pending ? GameBtnKind.gold : GameBtnKind.dark, height: 34, fontSize: 13, icon: Icons.sync_rounded, label: s.t('pay_check'), onTap: d.busy ? null : () => d.check(it))),
          if (help) ...[
            const SizedBox(width: 4),
            Expanded(child: GameBtn(key: ValueKey('pay_help_${it.orderId}'), kind: GameBtnKind.dark, height: 34, fontSize: 13, icon: Icons.support_agent_rounded, label: s.t('pay_help'), onTap: () => _complainFor(it))),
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
              Text('Payment ID  ', style: _t(12, color: G.muted, w: FontWeight.w600)),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(pid, maxLines: 1, style: _n(13)))),
              const SizedBox(width: 6),
              const Icon(Icons.copy_rounded, size: 17, color: G.cyan),
            ]),
          ),
        ),
      );

  // ------------------------------------------------------------------------------------------ 3. मदद और शिकायत

  static const _whyIcon = {
    'no_pro': Icons.lock_rounded,
    'no_doubt': Icons.psychology_rounded,
    'refund': Icons.currency_rupee_rounded,
    'idea': Icons.lightbulb_rounded,
    'other': Icons.more_horiz_rounded,
  };

  Future<void> _send() async {
    setState(() => _sending = true);
    final money = _why != 'idea' && _why != 'other';
    final no = await d.complain(why: _why, text: _text.text.trim(), paymentId: money || _about != null ? (_about ?? _lastItem)?.paymentId ?? '' : '');
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (no != null) {
        _sentNo = no;
        _why = '';
        _about = null;
        _text.clear();
      }
    });
    if (no == null) toast(context, AppScope.read(context).s.t('pay_net'));
  }

  PayItem? get _lastItem => d.items?.where((i) => i.paymentId.isNotEmpty).firstOrNull;

  List<Widget> _help(S s) {
    final money = _why == 'no_pro' || _why == 'no_doubt' || _why == 'refund';
    final about = _about ?? (money ? _lastItem : null);
    final ready = _why.isNotEmpty && (money || _text.text.trim().length >= 5);
    return [
      if (_sentNo.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: GameCard(
            key: const ValueKey('pay_sent'),
            border: G.green,
            child: Row(children: [
              const Icon(Icons.check_circle_rounded, color: G.green, size: 24),
              const SizedBox(width: 8),
              Expanded(child: Text(s.f('pay_sent', {'n': _sentNo}), style: _t(14, w: FontWeight.w700))),
            ]),
          ),
        ),
      _h(s.t('pay_why_h'), icon: Icons.support_agent_rounded),
      for (final w in kTicketWhy)
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: _WhyRow(key: ValueKey('pay_why_$w'), icon: _whyIcon[w]!, label: s.t('pay_why_$w'), on: _why == w, onTap: () => setState(() {
                _why = w;
                _sentNo = '';
              })),
        ),
      if (_why.isNotEmpty) ...[
        const SizedBox(height: 3),
        if (about != null)
          Container(
            key: const ValueKey('pay_about'),
            padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
            decoration: const ShapeDecoration(shape: ChamferShape(cut: 8, side: BorderSide(color: _dim)), color: _well),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${payPlanName(s, about.plan, added: about.added)} · ₹${about.rupees} · ${payDate(s, about.at, time: false)}', style: _t(13)),
              if (about.paymentId.isNotEmpty) Text('Payment ID ${about.paymentId}', style: _t(12, color: G.muted, w: FontWeight.w600)),
            ]),
          ),
        const SizedBox(height: 4),
        TextField(
          key: const ValueKey('pay_text'),
          controller: _text,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
          style: _t(14.5, w: FontWeight.w600),
          decoration: InputDecoration(
            hintText: s.t(money ? 'pay_text_opt' : 'pay_text_must'),
            hintStyle: _t(14, color: G.muted, w: FontWeight.w600),
            counterText: '',
            isDense: true,
            contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          ),
        ),
        const SizedBox(height: 2),
        GameBtn(key: const ValueKey('pay_send'), label: s.t('pay_send'), icon: Icons.send_rounded, onTap: ready && !_sending ? _send : null),
      ],
      if (d.tickets.isNotEmpty) ...[
        _h(s.t('pay_mine_h'), icon: Icons.confirmation_number_rounded),
        for (final t in d.tickets) Padding(padding: const EdgeInsets.only(bottom: 4), child: _ticket(s, t)),
      ],
      _h(s.t('pay_refund_h'), icon: Icons.policy_rounded),
      for (final k in const ['pay_refund_1', 'pay_refund_2', 'pay_refund_3'])
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 5, right: 7), child: Icon(Icons.square_rounded, size: 7, color: G.gold2)),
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
            Expanded(child: GameBtn(key: ValueKey(k), kind: GameBtnKind.dark, height: 34, fontSize: 13, icon: Icons.open_in_new_rounded, label: s.t(k), onTap: () => openLink(context, url))),
          ],
        ]),
    ];
  }

  Widget _ticket(S s, PayTicket t) {
    final (c, ic) = switch (t.state) { TicketState.sent => (G.blue, Icons.send_rounded), TicketState.seen => (G.amber, Icons.visibility_rounded), TicketState.solved => (G.green, Icons.check_circle_rounded) };
    return GameCard(
      key: ValueKey('pay_ticket_${t.no}'),
      border: c.withValues(alpha: .7),
      pad: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('#${t.no}', style: _n(14, color: G.gold1)),
          const SizedBox(width: 8),
          Expanded(child: Text(payDate(s, t.at, time: false), maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, color: G.muted, w: FontWeight.w600))),
          OpTag(s.t('pay_t_${t.state.name}'), fg: c, icon: ic, size: 12),
        ]),
        const SizedBox(height: 2),
        Text(s.t('pay_why_${t.why}'), style: _t(13.5)),
        if (t.reply.isNotEmpty) Text(s.f('pay_reply', {'t': t.reply}), style: _t(13, color: G.green, w: FontWeight.w600, h: 1.3)),
      ]),
    );
  }
}

/// टैब: चुना = सुनहरा, बाकी गहरा (44dp छूने को, 38 दिखे)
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
                  shape: SlantBorder(slant: 8, side: BorderSide(color: on ? G.goldLip : _dim, width: 1.2)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? G.goldGrad : const [Color(0xFF1B2242), G.s1]),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    Icon(icon, size: 17, color: on ? G.onGold : G.muted),
                    const SizedBox(width: 5),
                    Text(label, style: _t(14, color: on ? G.onGold : G.text, w: FontWeight.w800, h: 1.15)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// चुनने वाला कार्ड (प्लान और पैक दोनों का एक रूप): चुना = सुनहरी किनार + सुनहरा भराव + ✓; बाकी = डिम किनार + ख़ाली गोला।
class _Pick extends StatelessWidget {
  const _Pick({super.key, required this.on, required this.onTap, required this.height, required this.lines});
  final bool on;
  final VoidCallback onTap;
  final double height;
  final List<Widget> lines;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        inMutuallyExclusiveGroup: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: GameCard(
            border: on ? G.gold2 : _dim,
            fill: on ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4A3A12), Color(0xFF17162A)]) : null,
            pad: const EdgeInsets.fromLTRB(9, 4, 7, 4),
            child: SizedBox(
              height: MediaQuery.textScalerOf(context).scale(height),
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final l in lines) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: l),
                  ]),
                ),
                const SizedBox(width: 3),
                Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: on ? G.gold1 : const Color(0xFF56628F)),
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
              shape: SlantBorder(slant: 8, side: BorderSide(color: on ? G.gold2 : _dim, width: on ? 1.6 : 1)),
              gradient: LinearGradient(colors: on ? const [Color(0xFF4A3A12), Color(0xFF17162A)] : const [Color(0xFF171D38), G.s1]),
            ),
            child: Row(children: [
              Icon(icon, size: 18, color: on ? G.gold1 : G.muted),
              const SizedBox(width: 9),
              Expanded(child: Text(label, style: _t(14, color: on ? Colors.white : G.text, h: 1.2))),
              Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 19, color: on ? G.gold1 : const Color(0xFF56628F)),
            ]),
          ),
        ),
      );
}
