import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/version.dart';
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/player/player.dart' show PageTitle;
import 'cloud_ui.dart' show DeleteAccountScreen;
import 'home.dart';

/// "ALFA Academy" पन्ना (साइड पैनल → सबसे नीचे)। फ़ोन-जाँच 3, F2.3 (निदेशक, 20 दिसं):
/// कई खुलने-बंद होने वाली क्षैतिज पट्टियाँ (पढ़ाई, कोर्सेज़, फ़िज़िकल, कोचिंग, डायरेक्टर, सुविधाएँ) — छूने पर वही खुले,
/// एक समय में एक। ⚠ सामग्री केवल पक्के तथ्यों से: ऐप में पहले से लिखी बातें, ALFA के लेक्चर-स्लाइड (CTA/कवर: निदेशक,
/// PRAHAR बैच, फ़ीस) और निदेशक की पक्की फ़ीस-सूची (मासिक ₹1,000 · कॉम्बो ₹1,200 · एडमिशन ₹1,000 · होमगार्ड ₹5,000)।
/// जो पता नहीं (बैच-समय, अन्य सुविधाएँ) — गढ़ा नहीं; "संपर्क करें" पर भेजा।
/// संपर्क-पट्टियाँ रंगीन 3D (रंग = काम) + एक धीमी चमक-लकीर; अंत में "⚠ खतरा" खंड: पूरा लाल "खाता और डेटा मिटाएँ" बटन।
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, this.initialOpen});

  /// टेस्ट/proof: कौन-सी पट्टी शुरू से खुली (null = कोई नहीं)
  final String? initialOpen;

  /// खुलने वाली पट्टियाँ — (id, आइकन, रंग)। क्रम = निदेशक का क्रम।
  static const sections = <(String, IconData, Color)>[
    ('study', Icons.menu_book_rounded, G.blue),
    ('courses', Icons.school_rounded, G.gold2),
    ('physical', Icons.directions_run_rounded, G.green),
    ('coaching', Icons.co_present_rounded, G.violet),
    ('director', Icons.military_tech_rounded, G.orange),
    ('facilities', Icons.apartment_rounded, G.cyan),
  ];

  /// हर पट्टी के अंदर की पंक्तियाँ (l10n keys) — केवल पक्के तथ्य
  static const bullets = <String, List<String>>{
    'study': ['f2_al_study_1', 'f2_al_study_2', 'f2_al_study_3', 'f2_al_study_4'],
    'courses': [],
    'physical': ['f2_al_phy_1', 'f2_al_phy_2', 'f2_al_phy_3', 'f2_al_phy_ask'],
    'coaching': ['f2_al_coach_1', 'f2_al_coach_2', 'f2_al_coach_3', 'f2_al_coach_ask'],
    'director': [],
    'facilities': ['f2_al_fac_1', 'f2_al_fac_2', 'f2_al_fac_3', 'f2_al_fac_4', 'f2_al_fac_ask'],
  };

  @override
  State<AboutScreen> createState() => AboutScreenState();
}

class AboutScreenState extends State<AboutScreen> {
  /// अभी खुली पट्टी (एक समय में एक)
  String? open;

  @override
  void initState() {
    super.initState();
    open = widget.initialOpen;
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final cat = st.master.catalog;
    return Scaffold(
      backgroundColor: G.page,
      body: Aurora(
        colors: const [G.gold2, G.blue, G.violet],
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(10, 4, 12, 28), children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                const _Back(),
                Expanded(child: PageTitle(s.t('f2_al_title'), key: const ValueKey('about_title'))),
              ]),
            ),
            // ऊपर: OP-चिह्न · OPrep · Powered by ALFA Academy · संस्करण · ALFA का नारा
            _HeroCard(cat: cat == null ? null : s.f('mb_data_version', {'v': cat.version, 'b': cat.bank})),
            const SizedBox(height: 10),
            for (final (id, icon, color) in AboutScreen.sections)
              _Fold(
                id: id,
                icon: icon,
                color: color,
                title: s.t('f2_al_sec_$id'),
                open: open == id,
                onTap: () => setState(() => open = open == id ? null : id),
                child: _body(context, id, color),
              ),
            const SizedBox(height: 6),
            // Play नीति (Misleading Claims / सरकारी जानकारी): सरकार/आयोग से संबद्ध नहीं — आधिकारिक स्रोत
            _NoticeBox(),
            const SizedBox(height: 4),
            _Head(s.t('contact'), icon: Icons.support_agent_rounded),
            const _Contacts(),
            const SizedBox(height: 4),
            // निजता नीति · शर्तें (Play User Data नीति)
            for (final (i, (label, url)) in legalLinks(s).indexed.take(2))
              _LinkStrip(
                key: ValueKey('about_legal_$i'),
                icon: const [Icons.lock_rounded, Icons.gavel_rounded][i],
                color: const [G.green, Duo(0xFF8FA3D9, 0xFF3A59AB, 0xFF1457B8)][i],
                title: label,
                sub: Uri.parse(url).host + Uri.parse(url).path,
                onTap: () => openLink(context, url),
              ),
            const SizedBox(height: 8),
            const _DangerZone(),
            const SizedBox(height: 10),
            Text(s.t(Flavor.isDirect ? 'about_trial' : 'about_fault'), style: ts(12, w: FontWeight.w600, c: G.muted, h: 1.4).pg, textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, String id, Color color) {
    final s = AppScope.of(context).s;
    switch (id) {
      case 'courses':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, (k, amount, per)) in const [
            ('f2_al_fee_written', '₹1,000', true),
            ('f2_al_fee_physical', '₹1,000', true),
            ('f2_al_fee_combo', '₹1,200', true),
            ('f2_al_fee_admission', '₹1,000', false),
            ('f2_al_fee_homeguard', '₹5,000', false),
          ].indexed) ...[
            if (i > 0) Divider(height: 1, color: color.withValues(alpha: .22)),
            Padding(
              key: ValueKey('about_fee_$i'),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(s.t(k), style: ts(14, w: FontWeight.w700, c: G.text, h: 1.25))),
                const SizedBox(width: 8),
                _FeeTag(amount: amount, per: per ? s.t('f2_al_per_month') : null),
              ]),
            ),
          ],
          const SizedBox(height: 4),
          _Bullet(s.t('f2_al_courses_note'), color: color, ask: true),
          const SizedBox(height: 6),
          _AskBtn(color: G.green),
        ]);
      case 'director':
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: Plain.h(46),
            decoration: ShapeDecoration(shape: ChamferShape(cut: 9, side: BorderSide(color: color, width: 1.4)), gradient: OpLinear(colors: [G.deep(color, .6), G.deep(color, .3)])),
            child: Icon(Icons.military_tech_rounded, color: G.lift(color, .3), size: 28),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('f2_al_dir_name'), key: const ValueKey('about_dir_name'), style: ts(17, w: FontWeight.w800, c: Plain.title(G.gold1), h: 1.2)),
              const SizedBox(height: 2),
              Text(s.t('f2_al_dir_role'), style: ts(13.5, w: FontWeight.w700, c: G.text, h: 1.3)),
              Text(s.t('f2_al_dir_bsf'), style: ts(13.5, w: FontWeight.w700, c: G.lift(color, .35), h: 1.3)),
            ]),
          ),
        ]);
      default:
        final keys = AboutScreen.bullets[id] ?? const <String>[];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, k) in keys.indexed) ...[
            if (i > 0) Divider(height: 1, color: color.withValues(alpha: .18)),
            _Bullet(s.t(k), color: color, ask: k.endsWith('_ask')),
          ],
        ]);
    }
  }
}

/// ← वापस (सुनहरी किनार, तिरछा)
class _Back extends StatelessWidget {
  const _Back();
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: AppScope.of(context).s.t('back'),
        child: OpGesture(
          key: const ValueKey('about_back'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.maybePop(context),
          child: SizedBox(
            width: 42,
            height: Plain.h(48),
            child: Center(
              child: Container(
                width: 36,
                height: 32,
                decoration: ShapeDecoration(
                  shape: const SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.3)),
                  gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(G.gold2, .45), const Duo(0xFF0E1226, 0xFFFFFDF6, 0xFFFFFFFF)]),
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 19, color: G.gold1),
              ),
            ),
          ),
        ),
      );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({this.cat});
  final String? cat;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 12, side: BorderSide(color: G.gold2.withValues(alpha: .85), width: 1.4)),
        gradient: const OpLinear(colors: [Duo(0xFF3A2A00, 0xFFFBE9B8, 0xFFF3F6FA), Duo(0xFF1A1405, 0xFFFFF8E4, 0xFFFFFFFF), Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)], stops: [0, .4, 1]),
        shadows: GfxScope.lite(context) ? null : [OpGlow(color: G.gold2.withValues(alpha: .25), blurRadius: 14)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: const ShapeDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad), shape: ChamferShape(cut: 11)),
            child: Text('OP', style: numStyle(24, color: G.onGold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('OPrep', style: numStyle(24, color: Plain.title(G.gold1))),
              // सिपाही-ऐप (flavor constable)
              if (Flavor.isConstable) Text(s.t('flavor_bpc'), key: const ValueKey('about_flavor'), style: ts(15, w: FontWeight.w800, c: C.goldLight)),
              Text('Powered by ALFA Academy · $appVersionLabel', key: const ValueKey('about_version'), style: ts(12.5, w: FontWeight.w700, c: G.text, h: 1.3)),
              // सामग्री-संस्करण (पहले मास्टर बैंक के नीचे छात्रों को दिखता था) — अब सिर्फ़ यहाँ
              if (cat != null) Text(cat!, key: const ValueKey('about_data_version'), style: ts(11.5, w: FontWeight.w600, c: G.muted, h: 1.3)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        // ALFA का अपना नारा (लेक्चर-स्लाइड के CTA से)
        Text(s.t('f2_al_motto'), key: const ValueKey('about_motto'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w800, c: G.gold1, h: 1.3)),
        const SizedBox(height: 2),
        Text(s.t('f2_al_place'), textAlign: TextAlign.center, style: ts(12, w: FontWeight.w600, c: G.muted, h: 1.3)),
      ]),
    );
  }
}

/// खुलने-बंद होने वाली पट्टी: बंद = 44 dp की तिरछी 3D पट्टी (आइकन · शीर्षक · हिलता तीर); खुली = नीचे उसी रंग का डिब्बा
class _Fold extends StatelessWidget {
  const _Fold({required this.id, required this.icon, required this.color, required this.title, required this.open, required this.onTap, required this.child});
  final String id, title;
  final IconData icon;
  final Color color;
  final bool open;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final k = color;
    final still = GfxScope.still(context);
    final strip = Semantics(
      button: true,
      expanded: open,
      label: title,
      excludeSemantics: true,
      child: OpGesture(
        key: ValueKey('about_sec_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: Plain.h(44),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 10, both: false, side: BorderSide(color: k.withValues(alpha: open ? .95 : .6), width: open ? 1.6 : 1.1)),
            gradient: OpLinear(colors: [G.deep(k, open ? .7 : .5), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .6]),
            shadows: [OpGlow(color: G.deep(k, .2), offset: const Offset(0, 3)), if (open && !GfxScope.lite(context)) OpGlow(color: k.withValues(alpha: .4), blurRadius: 12)],
          ),
          child: Stack(fit: StackFit.passthrough, children: [
            Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 5, color: k)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: ShapeDecoration(shape: ChamferShape(cut: 6, side: BorderSide(color: k.withValues(alpha: .8))), color: G.deep(k, .45)),
                  child: Icon(icon, size: 18, color: G.lift(k, .3)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi, height: 1.1))),
                DropArrow(open: open, color: G.lift(k, .35), size: 24, animate: !still),
              ]),
            ),
          ]),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        strip,
        // कम-एनिमेशन में सीधे (AnimatedSize का Duration.zero layout-त्रुटि देता है)
        _maybeAnimate(
          still: still,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Container(
                  key: ValueKey('about_body_$id'),
                  margin: const EdgeInsets.only(top: 4, left: 6, right: 4),
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  decoration: ShapeDecoration(
                    shape: ChamferShape(cut: 8, side: BorderSide(color: k.withValues(alpha: .55))),
                    gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(k, .28), const Duo(0xF00C1022, 0xF0FFFDF6, 0xF0FFFFFF)]),
                  ),
                  child: child,
                ),
        ),
      ]),
    );
  }

  static Widget _maybeAnimate({required bool still, required Widget child}) =>
      still ? child : AnimatedSize(duration: const Duration(milliseconds: 200), curve: Curves.easeOut, alignment: Alignment.topCenter, child: child);
}

/// एक पंक्ति: रंगीन छोटा तिरछा निशान + 1–2 पंक्ति पाठ। [ask] = "संपर्क करें" वाली पंक्ति (फ़ोन-आइकन, हल्का रंग)
class _Bullet extends StatelessWidget {
  const _Bullet(this.text, {required this.color, this.ask = false});
  final String text;
  final Color color;
  final bool ask;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: ask
                ? Icon(Icons.call_rounded, size: 15, color: G.lift(color, .3))
                : Container(width: 10, height: 12, decoration: ShapeDecoration(shape: const SlantBorder(slant: 3), color: color)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: ts(14, w: ask ? FontWeight.w600 : FontWeight.w700, c: ask ? G.muted : G.text, h: 1.35))),
        ]),
      );
}

/// फ़ीस-टैग: सुनहरी तिरछी किनार · ₹ राशि · "/माह"
class _FeeTag extends StatelessWidget {
  const _FeeTag({required this.amount, this.per});
  final String amount;
  final String? per;
  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.fromLTRB(8, 0, 11, 0),
        decoration: const ShapeDecoration(
          shape: SlantBorder(slant: 6, side: BorderSide(color: G.gold2, width: 1.2)),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF3A2A00, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF1D1500, 0xFFFBF0D2, 0xFFF3F6FA)]),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text(amount, style: numStyle(15, color: G.gold1)),
          if (per != null) Text(' $per', style: ts(11, w: FontWeight.w700, c: G.gold1.withValues(alpha: .8))),
        ]),
      );
}

/// "WhatsApp पर पूछें" — हरा पतला बटन
class _AskBtn extends StatelessWidget {
  const _AskBtn({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return OpBtn(
      key: const ValueKey('about_ask_wa'),
      label: s.t('campus_whatsapp'),
      icon: Icons.chat_rounded,
      kind: OpBtnKind.dark,
      color: color,
      height: Plain.h(38),
      fontSize: 14,
      onTap: () => openLink(context, '$whatsappUrl?text=${Uri.encodeComponent(s.t('wa_prefill'))}'),
    );
  }
}

/// छोटी हेडिंग = सुनहरी तिरछी पट्टी के अंदर गहरे अक्षर
class _Head extends StatelessWidget {
  const _Head(this.text, {required this.icon});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 40, 8),
        child: Container(
          height: 30,
          padding: const EdgeInsets.fromLTRB(10, 0, 18, 0),
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 10, both: false, side: BorderSide(color: G.headLip, width: 1)),
            gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.headGrad),
            shadows: GfxScope.lite(context) ? null : [OpGlow(color: G.gold2.withValues(alpha: .35), blurRadius: 8), const OpGlow(color: G.goldLip, offset: Offset(0, 2))],
          ),
          child: Row(children: [
            Icon(icon, size: 17, color: G.onGold),
            const SizedBox(width: 6),
            Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: G.onGold, height: 1.1))),
          ]),
        ),
      );
}

/// "ज़रूरी सूचना" (Play नीति) — नीला कटे-कोने का डिब्बा
class _NoticeBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const k = G.ca;
    return Container(
      key: const ValueKey('about_notice'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 9, side: BorderSide(color: k.withValues(alpha: .6))),
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(k, .3), const Duo(0xEE0C1022, 0xFFFFFDF6, 0xEEFFFFFF)]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Icon(Icons.info_rounded, size: 18, color: k),
          const SizedBox(width: 6),
          Expanded(child: Text(s.t('about_notice_t'), style: ts(15, w: FontWeight.w800, c: Plain.title(G.lift(k, .5)), h: 1.2))),
        ]),
        const SizedBox(height: 4),
        Text(s.t(Flavor.isConstable ? 'about_notgov_bpc' : 'about_notgov'), style: ts(13.5, w: FontWeight.w600, c: G.text, h: 1.45)),
        if (Flavor.isConstable) ...[
          const SizedBox(height: 8),
          _LinkStrip(
            key: const ValueKey('about_official_site'),
            icon: Icons.account_balance_rounded,
            color: k,
            title: s.t('about_official_site'),
            sub: 'csbc.bihar.gov.in',
            onTap: () => openLink(context, 'https://csbc.bihar.gov.in'),
          ),
        ],
      ]),
    );
  }
}

/// संपर्क: हर तरीक़ा अपनी रंगीन 3D पट्टी (रंग = काम) — पूरे समूह पर एक धीमी चमक-लकीर (एक ही लूप)
class _Contacts extends StatelessWidget {
  const _Contacts();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final rows = <(String, IconData, Color, String, String, String?)>[
      ('phone', Icons.call_rounded, G.green, s.t('phone'), '9955150786', 'tel:9955150786'),
      ('whatsapp', Icons.chat_rounded, const Duo(0xFF25D366, 0xFF136C34, 0xFF1457B8), s.t('campus_whatsapp'), '+91 99551 50786', '$whatsappUrl?text=${Uri.encodeComponent(s.t('wa_prefill'))}'),
      ('email', Icons.mail_rounded, G.blue, s.t('email'), 'help@alfaacademy.in', 'mailto:help@alfaacademy.in'),
      ('address', Icons.location_on_rounded, G.orange, s.t('address'), s.t('address_v'), null),
      ('website', Icons.language_rounded, G.cyan, s.t('website'), 'www.alfaacademy.in', 'https://www.alfaacademy.in'),
      ('telegram', Icons.send_rounded, const Duo(0xFF2AABEE, 0xFF0C6492, 0xFF1457B8), 'Telegram', 't.me/alfaacademykne', telegramUrl),
    ];
    return ShimmerSweep(
      period: const Duration(milliseconds: 6000),
      strength: .10,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (id, icon, color, label, value, url) in rows)
          _LinkStrip(key: ValueKey('about_contact_$id'), icon: icon, color: color, title: value, sub: label, onTap: url == null ? null : () => openLink(context, url), external: url != null),
      ]),
    );
  }
}

/// रंगीन तिरछी 3D पट्टी: बाएँ आइकन-खाना · छोटा लेबल ऊपर, मान नीचे (बड़ा) · दाएँ "खोलें" तीर
class _LinkStrip extends StatelessWidget {
  const _LinkStrip({super.key, required this.icon, required this.color, required this.title, this.sub, this.onTap, this.external = true});
  final IconData icon;
  final Color color;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final bool external;
  @override
  Widget build(BuildContext context) {
    final k = color;
    final w = Container(
      constraints: BoxConstraints(minHeight: Plain.h(46)),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 10, both: false, side: BorderSide(color: k.withValues(alpha: .7), width: 1.1)),
        gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.deep(k, .55), G.deep(k, .22), const Duo(0xFF10142A, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .45, 1]),
        shadows: [OpGlow(color: G.deep(k, .18), offset: const Offset(0, 3))],
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 5, color: k),
          const SizedBox(width: 8),
          Center(
            child: Container(
              width: 30,
              height: 30,
              decoration: ShapeDecoration(
                shape: const ChamferShape(cut: 6),
                gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [opShade(k, Colors.white, .3), k, G.deep(k, .6)]),
              ),
              child: Icon(icon, size: 17, color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11.5, w: FontWeight.w700, c: G.lift(k, .45), h: 1.15)),
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: C.hi, h: 1.2)),
              ]),
            ),
          ),
          if (onTap != null && external) Padding(padding: const EdgeInsets.only(left: 6, right: 16), child: Center(child: StripGo(color: k, label: '↗'))) else const SizedBox(width: 14),
        ]),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: onTap == null
          ? w
          : Semantics(button: true, label: sub == null ? title : '$sub, $title', child: OpGesture(behavior: HitTestBehavior.opaque, onTap: onTap, child: w)),
    );
  }
}

/// "⚠ खतरा" खंड: छात्र अपना खाता मिटा सकता है — लाल चेतावनी, पूरा लाल बटन (DeleteAccountScreen खोलता है, वहाँ फिर पुष्टि);
/// नीचे छोटी पंक्ति = वेबसाइट का "खाता मिटाने का वेब-पन्ना" (ऐप न खुले/फ़ोन बदल जाए तो — Play की User Data नीति)।
class _DangerZone extends StatelessWidget {
  const _DangerZone();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final lite = GfxScope.lite(context);
    return Container(
      key: const ValueKey('about_danger'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 10, side: BorderSide(color: G.danger1.withValues(alpha: .9), width: 1.6)),
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF3A0A10, 0xFFFAE1E4, 0xFFFDEBEA), Duo(0xFF1A0608, 0xFFF8E2E4, 0xFFFDEBEA)]),
        shadows: lite ? null : [OpGlow(color: G.danger2.withValues(alpha: .35), blurRadius: 14)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(s.t('f2_al_danger'), key: const ValueKey('about_danger_title'), style: ts(19, w: FontWeight.w900, c: G.danger1, h: 1.1)),
        ]),
        const SizedBox(height: 4),
        Text(s.t('f2_al_danger_b'), style: ts(13.5, w: FontWeight.w700, c: const Duo(0xFFFFD6D6, 0xFFBD0505, 0xFFC02020), h: 1.4)),
        const SizedBox(height: 8),
        // पूरा लाल बटन
        Semantics(
          button: true,
          label: s.t('del_title'),
          excludeSemantics: true,
          child: OpGesture(
            key: const ValueKey('about_delete_btn'),
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.push(context, page(const DeleteAccountScreen())),
            child: Container(
              height: Plain.h(44),
              decoration: ShapeDecoration(
                shape: const SlantBorder(slant: 10, side: BorderSide(color: G.dangerLip, width: 1)),
                gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.danger1, G.danger2, Duo(0xFFA5121D, 0xFFA5121D, 0xFFC02020)]),
                shadows: [const OpGlow(color: G.dangerLip, offset: Offset(0, 3)), if (!lite) OpGlow(color: G.danger2.withValues(alpha: .6), blurRadius: 12)],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.delete_forever_rounded, color: Colors.white, size: 21),
                const SizedBox(width: 8),
                Flexible(child: Text(s.t('del_title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w900, c: Colors.white, h: 1.1))),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // वेबसाइट का पन्ना (ऐप के बाहर से खाता मिटाने का अनुरोध)
        Semantics(
          button: true,
          child: OpGesture(
            key: const ValueKey('about_legal_2'),
            behavior: HitTestBehavior.opaque,
            onTap: () => openLink(context, deleteAccountUrl),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: Plain.h(44)),
              child: Row(children: [
                const Icon(Icons.open_in_new_rounded, size: 16, color: Duo(0xFFFF9A9A, 0xFFBD0505, 0xFFC02020)),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(s.t('legal_delete'), style: ts(13.5, w: FontWeight.w800, c: const Duo(0xFFFFB3B3, 0xFFBD0505, 0xFFC02020), h: 1.2)),
                    Text(s.t('f2_al_web_s'), style: ts(11.5, w: FontWeight.w600, c: const Duo(0xFFD9A0A0, 0xFF9D3F3F, 0xFFC02020), h: 1.3)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
