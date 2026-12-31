// भुगतान पन्ने की सेवा: मेरी स्थिति, भुगतान, "मेरे भुगतान" की सूची, स्थिति-जाँच और शिकायत (अकादमी के WhatsApp पर भरा हुआ
// संदेश; निदेशक, 25 दिसं 2026: "टेलीग्राम पर नहीं, व्हाट्सएप पे ही")। असली बहाव [RazorpayPay] का;
// यहाँ केवल पन्ने के लिए एक जगह जोड़ना। Play Store वाले रूप में [pay] = PlayPay (Google Play)।
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ai_teacher_api.dart';
import 'payment.dart';
import 'premium.dart';
import 'pro_access.dart';
import 'record_prefs.dart' show alfaEnquiryNumber;
import 'trial.dart';

const kAlfaMail = 'help@alfaacademy.in';

/// paid = पैसा मिला, चीज़ चालू · pending = पुष्टि बाकी · failed = पूरा नहीं हुआ
enum PayState { paid, pending, failed }

class PayItem {
  const PayItem({required this.orderId, required this.at, required this.plan, required this.rupees, required this.state, this.paymentId = '', this.exp = '', this.added = 0, this.pack = '', this.packRupees = 0, this.packWait = false, this.play = false});
  final String orderId, plan, paymentId;

  /// PRO: अंतिम तारीख़ (YYMMDD); पैक: जुड़े डाउट
  final String exp;
  final int added, rupees;
  final DateTime at;
  final PayState state;

  /// PRO के साथ उसी भुगतान में लिया डाउट-पैक ('' = नहीं) और उसका दाम ([rupees] = दोनों का जोड़)
  final String pack;
  final int packRupees;

  /// साथ के डाउट अभी जुड़ने बाकी
  final bool packWait;

  /// Google Play से लिया: दोनों चीज़ों का दाम अलग नहीं मिलता ([packRupees] 0), और [rupees] 0 = रकम का पता नहीं चला
  final bool play;

  /// केवल डाउट-पैक
  bool get isPack => isDoubtPack(plan);
  bool get both => pack.isNotEmpty;
  String get id => orderId.isNotEmpty ? orderId : paymentId;
}

/// इस फ़ोन से WhatsApp/ईमेल में खोली शिकायत। आगे की बात वहीं होती है, इसलिए यहाँ जवाब या "हल हुई" जैसी हालत नहीं।
class PayTicket {
  const PayTicket({required this.no, required this.at, required this.why, required this.text, this.paymentId = ''});
  final String no, why, paymentId;

  /// भेजा गया पूरा संदेश ("फिर भेजें" के लिए)
  final String text;
  final DateTime at;
}

/// शिकायत के कारण ; [kMoneyWhy] = भुगतान वाले, इनमें लिखना ज़रूरी नहीं
const kTicketWhy = ['no_pro', 'no_doubt', 'refund', 'new_phone', 'idea', 'other'];
const kMoneyWhy = ['no_pro', 'no_doubt', 'refund'];

class PayDesk extends ChangeNotifier {
  PayDesk({required this.pay, required this.ait, Future<bool> Function(Uri)? launch}) : _launch = launch ?? _open;
  final RazorpayPay pay;
  final AitApi ait;
  final Future<bool> Function(Uri) _launch;

  static Future<bool> _open(Uri u) async {
    try {
      return await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  AitQuota? quota;

  /// null = अभी पूछ रहे हैं
  List<PayItem>? items;
  bool busy = false;

  /// पिछली कोशिश का नतीजा (संदेश की पंक्ति)
  RzpResult? result;
  bool _dead = false;

  @override
  void dispose() {
    _dead = true;
    super.dispose();
  }

  void _tell() {
    if (!_dead) notifyListeners();
  }

  Future<void> refresh() async {
    items ??= pay.history.isEmpty && !pay.hasPending ? null : _local();
    await pay.probe();
    if (_dead) return; // पन्ना बंद हो चुका
    _tell();
    await Future.wait([_loadItems(), _loadQuota()]);
  }

  Future<void> _loadQuota() async {
    final r = await ait.quota();
    if (r.ok) quota = AitQuota.from(r.json) ?? quota;
    _tell();
  }

  Future<void> _loadItems() async {
    final r = await pay.fetchHistory();
    if (r == null) {
      items = _local();
    } else {
      final l = [for (final x in r) ?_item(x)];
      // फ़ोन को पता है कि पैसा कट गया, रिले को अभी नहीं
      items = [for (final p in _pendingLocal()) if (!l.any((x) => x.orderId == p.orderId && x.state == PayState.paid)) p, ...l.where((x) => x.state == PayState.paid || !_pendingLocal().any((p) => p.orderId == x.orderId))]
        ..sort((a, b) => b.at.compareTo(a.at));
    }
    _tell();
  }

  static PayItem? _item(Map<String, Object?> x) {
    final at = DateTime.tryParse('${x['at']}'), plan = '${x['plan']}';
    // created/none: order बना पर किसी ने पैसा नहीं भेजा
    final state = const {'paid': PayState.paid, 'wait': PayState.pending, 'open': PayState.failed}['${x['state']}'];
    if (at == null || state == null || !_known(plan)) return null;
    return PayItem(
      orderId: '${x['order_id'] ?? ''}',
      at: at,
      plan: plan,
      rupees: ((x['amount'] as num?) ?? 0) ~/ 100,
      state: state,
      paymentId: '${x['payment_id'] ?? ''}',
      exp: '${x['exp'] ?? ''}',
      added: (x['added'] as num?)?.toInt() ?? 0,
      pack: '${x['pack'] ?? ''}',
      packRupees: ((x['pack_amount'] as num?) ?? 0) ~/ 100,
      packWait: x['pack_wait'] == true,
      play: x['store'] == 'play',
    );
  }

  static DateTime _ms(Object? v) => DateTime.fromMillisecondsSinceEpoch((v as num?)?.toInt() ?? 0);
  static bool _known(Object? plan) => proPlan('$plan') != null || kDoubtPacks.any((p) => p.id == plan);

  static String _pack(Map x) => kDoubtPacks.any((p) => p.id == x['pack']) ? '${x['pack']}' : '';
  static int _sum(Map x) => (x['rupees'] as num?)?.round() ?? planRupees('${x['plan']}') + planRupees(_pack(x));
  static bool _play(Map x) => x['store'] == 'play';
  static int _packSum(Map x) => _play(x) ? 0 : planRupees(_pack(x));

  List<PayItem> _pendingLocal() => [
        for (final x in pay.pendingOrders)
          if (_known(x['plan'])) PayItem(orderId: '${x['order_id']}', at: _ms(x['at']), plan: '${x['plan']}', rupees: _sum(x), state: PayState.pending, paymentId: '${x['payment_id']}', pack: _pack(x), packRupees: _packSum(x), play: _play(x)),
      ];

  /// रिले चुप या पुरानी: इस फ़ोन में लिखे भुगतान
  List<PayItem> _local() => [
        ..._pendingLocal(),
        for (final x in pay.history)
          if (_known(x['plan']))
            PayItem(
              orderId: '',
              at: _ms(x['at']),
              plan: '${x['plan']}',
              rupees: _sum(x),
              state: PayState.paid,
              paymentId: '${x['payment_id']}',
              exp: '${x['exp'] ?? ''}',
              added: (x['added'] as num?)?.toInt() ?? 0,
              pack: _pack(x),
              packRupees: _packSum(x),
              play: _play(x),
            ),
      ];

  // ------------------------------------------------------------------ PRO आगे बढ़ाना

  /// चालू PRO (लाइफ़टाइम नहीं) को आगे बढ़ा सकते हैं? तभी, जब रिले पक्का नई अवधि चालू तारीख़ के बाद से गिने: वरना दिन कटेंगे।
  bool get canExtend {
    final e = Premium.instance.exp;
    if (!ProAccess.paid || e.isEmpty || e == kLifetimeExp) return false;
    return pay.extendUp || (items ?? const []).any((x) => x.state == PayState.paid && x.exp == e);
  }

  /// योजना [p] अभी लेने पर अंतिम तारीख़: चालू PRO के बाद से, फ़्री महीने में महीना ख़त्म होने के बाद से, वरना आज से
  String until(ProPlan p) {
    if (p.lifetime) return kLifetimeExp;
    final tr = Trial.instance, e = Premium.instance.exp;
    var from = ProAccess.inTrial ? tr.lastDay : tr.today;
    if (ProAccess.paid && e.length == 6 && e != kLifetimeExp) {
      final d = DateTime.utc(2000 + int.parse(e.substring(0, 2)), int.parse(e.substring(2, 4)), int.parse(e.substring(4, 6)));
      if (d.isAfter(from)) from = d;
    }
    return yymmdd(addMonths(from, p.months));
  }

  // ------------------------------------------------------------------ भुगतान और जाँच

  Future<RzpResult?> _run(Future<RzpResult?> Function() f) async {
    if (busy) return null;
    busy = true;
    result = null;
    _tell();
    try {
      result = await f();
      if (result?.outcome == RzpOutcome.otherPhone) unawaited(Premium.instance.refresh?.call());
    } finally {
      busy = false;
      _tell();
    }
    return result;
  }

  /// भुगतान; पिछला अटका हो तो [RazorpayPay] पहले वही जाँचता है (दोबारा पैसा नहीं)
  /// [extra] = PRO के साथ डाउट-पैक भी, एक ही भुगतान में ('' = नहीं)
  Future<RzpResult?> buy(String plan, String description, {String extra = ''}) async {
    final pack = isDoubtPack(plan);
    bool ready() => pay.up == true && (!pack || pay.packsUp) && (extra.isEmpty || pay.comboUp);
    final r = await _run(() async {
      // रिले चुप दिखी थी तो पहले उसी से पूछो: भुगतान शुरू तभी हो जब पुष्टि देने वाली सेवा चल रही हो
      if (!ready()) {
        await pay.probe();
        if (!ready()) return RzpResult(pay.netOk ? RzpOutcome.relayDown : RzpOutcome.network);
      }
      if (pack) return pay.buyPack(kDoubtPacks.firstWhere((p) => p.id == plan), description: description);
      return pay.buy(kProPlans.firstWhere((p) => p.id == plan), description: description, freeUntil: ProAccess.inTrial ? yymmdd(Trial.instance.lastDay) : null, pack: kDoubtPacks.where((p) => p.id == extra).firstOrNull);
    });
    await _after(r);
    return r;
  }

  /// "भुगतान की स्थिति जाँचें": पैसा कट चुका हो तो PRO/डाउट यहीं मिलें; ऐप दोबारा डाला हो तो चालू PRO लौटे।
  /// null = नया कुछ नहीं ([RazorpayPay.reached] बताता है कि रिले तक बात पहुँची या नहीं)
  Future<RzpResult?> check() async {
    final had = ProAccess.paid, before = Premium.instance.exp;
    final r = await _run(() async {
      final l = await pay.recover(always: true);
      final both = l.where((r) => r.outcome == RzpOutcome.ok && r.both).firstOrNull;
      if (both != null) return both;
      final n = l.fold(0, (n, r) => n + r.added);
      if (n > 0) return RzpResult(RzpOutcome.ok, added: n, plan: l.firstWhere((r) => r.added > 0).plan);
      final pro = l.firstOrNull;
      // पहले से चालू वही PRO दोबारा "सफल" नहीं कहलाता
      if (pro != null && !(pro.outcome == RzpOutcome.ok && had && pro.paymentId.isEmpty && Premium.instance.exp == before)) return pro;
      if (pay.hasPending) return RzpResult(RzpOutcome.pending, paymentId: pay.pendingPaymentId);
      return null;
    });
    await _after(r, always: true);
    return r;
  }

  Future<void> _after(RzpResult? r, {bool always = false}) async {
    if (r == null && !always || _dead) return;
    await Future.wait([_loadItems(), if ((r?.added ?? 0) > 0) _loadQuota()]);
  }

  // ------------------------------------------------------------------ शिकायत

  static const kTickets = 'pay_tickets';

  /// शिकायत का नंबर: महीना-दिन + 3 अंक (0116-482); फ़ोन में ही बनता है
  static String newNo(DateTime at) => '${'${at.month}'.padLeft(2, '0')}${'${at.day}'.padLeft(2, '0')}-${100 + Random(at.millisecondsSinceEpoch).nextInt(900)}';

  /// इस फ़ोन की शिकायतें, नई पहले
  List<PayTicket> get tickets {
    try {
      return [
        for (final x in jsonDecode(pay.prefs.getString(kTickets) ?? '[]') as List)
          PayTicket(no: '${x['no']}', at: _ms(x['at']), why: '${x['why']}', text: '${x['text']}', paymentId: '${x['pid']}'),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// अकादमी के WhatsApp पर भरा हुआ संदेश खोलना; [mail] = ईमेल में। false = वह ऐप इस फ़ोन में नहीं।
  Future<bool> sendMessage(String text, {String subject = '', bool mail = false}) => _launch(mail
      ? Uri.parse('mailto:$kAlfaMail?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(text)}')
      : Uri.parse('whatsapp://send?phone=91$alfaEnquiryNumber&text=${Uri.encodeComponent(text)}'));

  Future<void> keepTicket(PayTicket t) async {
    final l = [t, ...tickets.where((x) => x.no != t.no)].take(20);
    await pay.prefs.setString(kTickets, jsonEncode([for (final x in l) {'no': x.no, 'at': x.at.millisecondsSinceEpoch, 'why': x.why, 'text': x.text, 'pid': x.paymentId}]));
    _tell();
  }
}
