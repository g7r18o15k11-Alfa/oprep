import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'voice.dart';

typedef ProPlan = ({String id, String food, String hi, String en, int rupees, String daysHi, String daysEn});

/// दाम और अवधि एक जगह। भुगतान वाला सर्वर यही id पहचानेगा।
const kPlans = <ProPlan>[
  (id: 'pet_test', food: '☕', hi: 'कॉफ़ी गिफ्ट कीजिए', en: 'Gift a coffee', rupees: 25, daysHi: '1 पूरा टेस्ट', daysEn: '1 full test'),
  (id: 'pet_30', food: '🌯', hi: 'पनीर रोल गिफ्ट कीजिए', en: 'Gift a paneer roll', rupees: 50, daysHi: '1 महीना', daysEn: '1 month'),
  (id: 'pet_180', food: '🍔', hi: 'बर्गर कॉम्बो गिफ्ट कीजिए', en: 'Gift a burger combo', rupees: 250, daysHi: '6 महीने', daysEn: '6 months'),
  (id: 'pet_365', food: '🍛', hi: 'बिरयानी पार्टी हो जाए!', en: 'Biryani party!', rupees: 500, daysHi: '1 साल', daysEn: '1 year'),
];

/// एलिट = PRO की हर चीज़ + AI कोच से बातचीत। दाम और सवालों की गिनती Boss से पक्की होने तक खाली: तब तक ख़रीद बंद।
const kElitePlans = <ProPlan>[];

/// PRO में AI कोच से कुल इतने सवाल; फ़्री में शून्य।
const kProQuestions = 3;

void openPro(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProScreen()));

/// PRO: क्या खुलेगा, कितने दिन, कितने में। एक ही मुख्य बटन।
class ProScreen extends StatefulWidget {
  const ProScreen({super.key, this.onPay, this.onCheck, this.elite = false});
  final bool elite;
  final ValueChanged<ProPlan>? onPay;
  final VoidCallback? onCheck;
  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  ProPlan _plan = kPlans[1];
  late bool _elite = widget.elite;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final plans = _elite ? kElitePlans : kPlans;
    return themed(Scaffold(
      backgroundColor: G.page,
      appBar: pAppBar(context, st.s('अपना प्लान', 'Your plan'), actions: const [GuideSwitch('pro')]),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
                Row(children: [
                  for (final (i, e) in const [false, true].indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: PlaceBtn(key: ValueKey(e ? 'pro_elite' : 'pro_pro'), icon: e ? Icons.diamond_rounded : Icons.workspace_premium_rounded, label: e ? st.s('एलिट', 'ELITE') : 'PRO', on: _elite == e, height: 48, onTap: () => setState(() => _elite = e))),
                  ],
                ]),
                const SizedBox(height: 14),
                GoldHead(_elite ? st.s('PRO की हर चीज़, और कोच से बातचीत', 'All of PRO, and talk to the coach') : st.s('कोच साथ, तो हर कदम पर बात', 'Your coach on every lap'), size: 22),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (icon, hi, en, color) in const [
                    (Icons.record_voice_over_rounded, 'लाइव कोच', 'Live coach', WC.blue),
                    (Icons.workspace_premium_rounded, 'अंक का अनुमान', 'Marks estimate', WC.orange),
                    (Icons.height_rounded, 'कूद और गोला', 'Jump and shot', WC.violet),
                    (Icons.insights_rounded, 'पूरी प्रगति', 'Full progress', WC.green),
                  ])
                    Expanded(child: _gain(icon, st.s(hi, en), color)),
                ]),
                const SizedBox(height: 14),
                if (_elite) ...[
                  _talk(Icons.forum_rounded, st.s('अपनी दौड़ पर सवाल पूछो', 'Ask about your own runs'), st.s('"मेरा तीसरा चक्कर कहाँ सुधरे?"', '"Where can my third lap improve?"')),
                  const SizedBox(height: 10),
                  _talk(Icons.event_repeat_rounded, st.s('हर हफ़्ते नए सवाल', 'New questions every week'), st.s('ज़्यादा पूछना हो तो अलग रिचार्ज', 'Recharge if you need more')),
                  const SizedBox(height: 14),
                  if (plans.isEmpty) GoldHead(st.s('जल्द आ रहा है', 'Coming soon'), size: 26),
                ] else ...[
                  Text(st.s('साथ में AI कोच से $kProQuestions सवाल', 'With $kProQuestions questions to the AI coach'), textAlign: TextAlign.center, style: wRow.copyWith(fontWeight: FontWeight.w700, color: PC.text.pg)),
                  const SizedBox(height: 10),
                ],
                for (final p in plans) ...[_card(p, st), const SizedBox(height: 9)],
                if (!_elite) Text(st.s('यह PRO की ख़रीद है। पहले से सहेजी सारी दौड़ें भी एक साथ खुलेंगी।', 'This is a purchase of PRO. All runs already saved open too.'),
                    textAlign: TextAlign.center, style: wSmall.copyWith(color: PC.text.pg)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: plans.isEmpty ? const SizedBox.shrink() : ActionBtn(
                  key: const ValueKey('pro_pay'),
                  label: st.s('गिफ्ट कीजिए  ₹${_plan.rupees}', 'Gift  ₹${_plan.rupees}'),
                  icon: Icons.card_giftcard_rounded,
                  tone: ActTone.green,
                  onTap: () => widget.onPay?.call(_plan)),
            ),
            Semantics(
              button: true,
              child: GestureDetector(
                key: const ValueKey('pro_check'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onCheck,
                child: SizedBox(
                  height: 44,
                  child: Center(child: Text(st.s('मेरा भुगतान जाँचें', 'Check my payment'), style: wRow.copyWith(fontSize: 16, color: WC.title.pg, decoration: TextDecoration.underline, decorationColor: WC.title.pg))),
                ),
              ),
            ),
          ]),
        ),
      ),
    ));
  }

  Widget _gain(IconData icon, String text, Color color) => Column(children: [
        Container(
          width: 46,
          height: 46,
          decoration: ShapeDecoration(
            shape: const ChamferShape(cut: 10),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, const Color(0xFFFFFFFF), .25)!, Color.lerp(color, const Color(0xFF000000), .25)!]),
            shadows: const [OpGlow(color: Color(0x99000000), offset: Offset(0, 4), blurRadius: 2)],
          ),
          child: CustomPaint(painter: const Emboss(ChamferShape(cut: 10), depth: 3.5, light: .5), child: Icon(icon, size: 27, color: const Color(0xFFFFFFFF))),
        ),
        const SizedBox(height: 5),
        Text(text, textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 15, height: 1.2, fontWeight: FontWeight.w700, color: PC.text.pg)),
      ]);

  Widget _talk(IconData icon, String title, String line) {
    const shape = SlantBorder(slant: 10, side: BorderSide(color: Color(0xFFC9B3FF), width: 1.2));
    return Container(
      constraints: const BoxConstraints(minHeight: 84),
      decoration: const ShapeDecoration(shape: shape, gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7D4BE0), Color(0xFF2F1470)]), shadows: [OpGlow(color: Color(0x8C000000), offset: Offset(0, 4), blurRadius: 3)]),
      child: CustomPaint(
        foregroundPainter: const Emboss(shape, depth: 4, light: .4, gloss: .08),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Row(children: [
            Icon(icon, size: 38, color: const Color(0xFFFFE27A)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: wRow.copyWith(fontSize: 18, height: 1.25, fontWeight: FontWeight.w800, color: const Color(0xFFFFFFFF))),
                Text(line, style: wSmall.copyWith(height: 1.3, color: const Color(0xFFFFFFFF))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _card(ProPlan p, AppState st) {
    final on = p.id == _plan.id;
    final shape = SlantBorder(slant: 10, side: BorderSide(color: on ? const Color(0xFFFFF0A8) : WC.boxLine.pg, width: on ? 2.5 : 1.2));
    final ink = on ? const Color(0xFF2A1700) : PC.text.pg;
    void pick() => setState(() => _plan = p);
    return Semantics(
      button: true,
      selected: on,
      onTap: pick,
      child: GestureDetector(
        key: ValueKey('plan_${p.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: pick,
        child: Container(
          constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height > 740 ? 86 : 72),
          decoration: ShapeDecoration(
            shape: shape,
            color: !on && (Duo.golden || Plain.on) ? WC.row.pg : null,
            gradient: on
                ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0A8), Color(0xFFFFB300), Color(0xFFE98A00)])
                : (Duo.golden || Plain.on ? null : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A3668), Color(0xFF151C3A)])),
            shadows: const [OpGlow(color: Color(0x8C000000), offset: Offset(0, 4), blurRadius: 3)],
          ),
          child: CustomPaint(
            foregroundPainter: Emboss(shape, depth: 4, light: on ? .6 : .3, gloss: .08),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
              child: Row(children: [
                Text(p.food, style: const TextStyle(fontSize: 40, height: 1.1, fontFamilyFallback: ['NotoColorEmoji'])),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(MediaQuery.sizeOf(context).width < 350 ? st.s(p.hi.replaceAll(' गिफ्ट कीजिए', ''), p.en) : st.s(p.hi, p.en), style: wRow.copyWith(fontSize: 18, height: 1.2, fontWeight: FontWeight.w800, color: ink)),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(st.s('PRO: ${p.daysHi}', 'PRO: ${p.daysEn}'), style: wSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: ink))),
                  ]),
                ),
                const SizedBox(width: 8),
                Text('₹${p.rupees}', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 26, fontWeight: FontWeight.w700, color: on ? const Color(0xFF2A1700) : WC.title.pg)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
