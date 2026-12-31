// खंड G (फ़ोन-जाँच 3, निदेशक 20 दिसं): "MY PROFILE" पन्ने के हिस्से — बीच में बड़ा शीर्षक, सज्जा की लाइव झलक
// (बैनर + षट्कोण-बैज + उपाधि + विषय/परीक्षा + आँकड़े), फ़ोटो (केवल इसी फ़ोन में), प्रोफ़ाइल-पूर्णता मीटर
// (लाल → पीला → हरा → आसमानी) और खुलने-बंद होने वाली सज्जा-पट्टियाँ (एक समय एक; लेवल/सिक्कों से खुलें)।
// निजता: core/profile_look.dart के शीर्ष पर लिखा फ़ैसला — फ़ोटो/सज्जा कभी server पर नहीं।

import 'package:oprep_style/plain.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import '../cloud/photo_service.dart';
import '../core/app_state.dart';
import '../core/coins.dart' show Levels;
import '../core/l10n.dart' show S;
import '../core/profile_look.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/form_fields.dart' show GlowFocus;
import '../widgets/gfx/game.dart';
import '../widgets/photo_avatar.dart';
import '../widgets/player/player.dart';

/// MY PROFILE की ऊपरी पट्टी: ← वापस · बीच में बड़ा, चमकता "MY PROFILE" (सुनहरी तिरछी पट्टी)
class MyProfileBar extends StatelessWidget implements PreferredSizeWidget {
  const MyProfileBar({super.key});
  static const double height = 60;
  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const shape = SlantBorder(slant: 16, side: BorderSide(color: G.headLip, width: 1.3));
    final title = Container(
      key: const ValueKey('gp_title'),
      height: Plain.h(46),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.headGrad),
        shadows: GfxScope.lite(context) ? null : [OpGlow(color: G.gold2.withValues(alpha: .5), blurRadius: 12), const OpGlow(color: G.goldLip, offset: Offset(0, 2.5))],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Semantics(
          header: true,
          child: Text(s.t('gp_title'),
              maxLines: 1,
              style: const TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: ['Mukta', 'OPrepSymbols'], fontWeight: FontWeight.w800, fontSize: 27, letterSpacing: 2.6, color: G.onGold, height: 1.1)),
        ),
      ),
    );
    return Material(
      color: C.page,
      shape: Plain.on ? const Border(bottom: BorderSide(color: Plain.green, width: 2)) : null,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height,
          child: Row(children: [
            const SizedBox(width: 4),
            const _BackBtn(),
            Expanded(child: ShimmerSweep(period: const Duration(milliseconds: 3400), strength: .35, shape: shape, child: title)),
            // शीर्षक ठीक बीच में रहे: बाएँ जितनी ही दाएँ जगह
            const SizedBox(width: 56),
          ]),
        ),
      ),
    );
  }
}

class _BackBtn extends StatelessWidget {
  const _BackBtn();
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        child: OpGesture(
          key: const ValueKey('gp_back'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.maybePop(context),
          child: SizedBox(
            width: 52,
            height: Plain.h(48),
            child: Center(
              child: Container(
                width: 42,
                height: Plain.h(36),
                decoration: const ShapeDecoration(shape: SlantBorder(slant: 7, side: BorderSide(color: G.gold2, width: 1.3)), color: Duo(0xFF15192E, 0xFFF4EBD3, 0xFFF3F6FA)),
                child: const Icon(Icons.arrow_back_rounded, color: G.gold1, size: 22),
              ),
            ),
          ),
        ),
      );
}

/// बैनर-थीम का gradient (अपनी प्रोफ़ाइल-पट्टी)
LinearGradient lookBanner(ProfileLook look) {
  final c = look.bannerColors;
  return OpLinear(colors: [...c, const Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)], stops: [for (var i = 0; i < c.length; i++) i * .6 / (c.length - 1 == 0 ? 1 : c.length - 1), 1]);
}

/// उपाधि + पसंदीदा विषय + लक्ष्य परीक्षा (अपनी प्रोफ़ाइल पर) — कुछ न हो तो खाली
class MyLookChips extends StatelessWidget {
  const MyLookChips({super.key, this.center = true, this.onPage = false});

  /// सीधे पन्ने पर (हल्के कार्ड पर नहीं)
  final bool onPage;
  final bool center;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    return ListenableBuilder(
      listenable: look,
      builder: (context, _) {
        final subj = look.subject;
        final exam = look.showExam && st.profile.exams.isNotEmpty ? st.examName(st.exam) : null;
        if (look.tagline.isEmpty && subj == null && exam == null) return const SizedBox.shrink();
        return Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (look.tagline.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('“${look.tagline}”',
                  key: const ValueKey('gp_tagline_view'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: center ? TextAlign.center : TextAlign.start,
                  style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, fontSize: 16, color: onPage ? G.gold1.pg : G.gold1, height: 1.2)),
            ),
          Wrap(alignment: center ? WrapAlignment.center : WrapAlignment.start, spacing: 6, runSpacing: 6, children: [
            if (subj != null) _Tag(key: const ValueKey('gp_subject_view'), icon: subj.icon ?? Icons.star_rounded, color: subj.colors.first, text: s.t(subj.nameKey)),
            if (exam != null) _Tag(key: const ValueKey('gp_exam_view'), icon: Icons.shield_rounded, color: G.violet, text: exam),
          ]),
        ]);
      },
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({super.key, required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 7, side: BorderSide(color: color.withValues(alpha: .8), width: 1.2)),
          gradient: OpLinear(colors: [G.deep(color, .45), G.deep(color, .18)]),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: G.readable(G.lift(color, .35))),
          const SizedBox(width: 5),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w800, c: G.text, h: 1.1))),
        ]),
      );
}

/// सज्जा की लाइव झलक: बैनर पर बड़ा षट्कोण-बैज, नीचे कार्ड-रंग में उपाधि/विषय/परीक्षा, आँकड़े और अगले लेवल की पट्टी
class MyProfileHero extends StatelessWidget {
  const MyProfileHero({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    return ListenableBuilder(
      listenable: look,
      builder: (context, _) {
        final data = PlayerBadgeData.me(st);
        final edge = look.frameColors?[1] ?? data.tier.color;
        const top = SlantBorder(slant: 14);
        final banner = Container(
          key: const ValueKey('gp_banner'),
          padding: const EdgeInsets.fromLTRB(14, 10, 16, 8),
          decoration: ShapeDecoration(
            shape: top,
            gradient: lookBanner(look),
            shadows: [OpGlow(color: edge.withValues(alpha: .4), blurRadius: 16, spreadRadius: -4)],
          ),
          child: Row(children: [Flexible(child: PlayerBadge(data: data, size: PlayerBadgeSize.large, showCoins: false))]),
        );
        final toNext = Levels.toNext(st.coins.rankEarned);
        final frac = Levels.progress(st.coins.rankEarned);
        final card = Container(
          key: const ValueKey('gp_card'),
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: ShapeDecoration(
            shape: ChamferShape(cut: 10, side: BorderSide(color: edge.withValues(alpha: .75), width: 1.3)),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: look.cardColors),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const MyLookChips(),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Expanded(child: _MiniStat(icon: Icons.military_tech_rounded, color: data.tier.color, value: '${data.levelNo}', label: s.t('gp_stat_level'))),
                Expanded(child: _MiniStat(coin: true, color: G.gold1, value: compactCoins(st.coins.balance, st.lang), label: s.t('gp_stat_coins'))),
                Expanded(child: _MiniStat(icon: Icons.local_fire_department_rounded, color: G.orange, value: '${st.streak}', label: s.t('gp_stat_streak'))),
              ]),
            ),
            const SizedBox(height: 6),
            _HueBar(value: toNext == null ? 1 : frac),
            const SizedBox(height: 2),
            Text(toNext == null ? s.t('gp_max_lv') : s.f('gp_next_lv', {'n': toNext}),
                key: const ValueKey('gp_next_lv'), textAlign: TextAlign.center, style: ts(12, c: G.muted, w: FontWeight.w700, h: 1.2)),
          ]),
        );
        return Column(key: const ValueKey('gp_hero'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ShimmerSweep(period: const Duration(milliseconds: 3600), strength: .25, shape: top, child: banner),
          card,
        ]);
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.color, required this.value, required this.label, this.icon, this.coin = false});
  final Color color;
  final String value, label;
  final IconData? icon;
  final bool coin;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (coin) const GoldCoin(size: 16) else Icon(icon, size: 18, color: color),
          const SizedBox(width: 4),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: numStyle(18, color: color)))),
        ]),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11.5, c: G.text.withValues(alpha: .75), w: FontWeight.w700, h: 1.1)),
      ]);
}

/// रंग-बदलती पतली पट्टी (लाल → पीला → हरा → आसमानी)
class _HueBar extends StatelessWidget {
  const _HueBar({required this.value});
  final double value;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Container(
      height: 7,
      decoration: const ShapeDecoration(shape: SlantBorder(slant: 3), color: Duo(0x22FFFFFF, 0x2214192E, 0x2217212F)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: v == 0 ? .02 : v,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const SlantBorder(slant: 3),
            gradient: OpLinear(colors: ProgressHue.gradient(v)),
            shadows: [OpGlow(color: ProgressHue.at(v).withValues(alpha: .6), blurRadius: 5)],
          ),
        ),
      ),
    );
  }
}

/// फ़ोटो लगाएँ/बदलें · अवतार सजाएँ · हटाएँ + "केवल इसी फ़ोन पर" पंक्ति
class MyPhotoRow extends StatefulWidget {
  const MyPhotoRow({super.key, this.pick, this.onAvatar});

  /// टेस्ट: picker की जगह
  final Future<Uint8List?> Function()? pick;
  final VoidCallback? onAvatar;
  @override
  State<MyPhotoRow> createState() => _MyPhotoRowState();
}

class _MyPhotoRowState extends State<MyPhotoRow> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    return ListenableBuilder(
      listenable: Listenable.merge([look, if (st.cloud.signedIn) PhotoService.of(st.cloud)]),
      builder: (context, _) {
        final ph = MyPhotoState.of(st);
        final has = ph.has;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: GameBtn(
                key: const ValueKey('gp_photo'),
                label: s.t(has ? 'gp_ph_change' : 'gp_ph_pick'),
                icon: Icons.add_a_photo_rounded,
                kind: GameBtnKind.accent,
                color: const Duo(0xFF0E86C7, 0xFF0E86C7, 0xFF1457B8),
                fontSize: 13.5,
                onTap: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        try {
                          await pickAndSetMyPhoto(context, pick: widget.pick);
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GameBtn(
                key: const ValueKey('prof_avatar'),
                label: s.t('gp_avatar'),
                // 320 dp पर पाठ पूरा दिखे (आइकन हटे)
                icon: MediaQuery.sizeOf(context).width < 350 && has ? null : Icons.checkroom_rounded,
                kind: GameBtnKind.dark,
                color: const Duo(0xFFFFB300, 0xFF7C5803, 0xFF1457B8),
                fontSize: 13.5,
                onTap: widget.onAvatar,
              ),
            ),
            if (has) ...[
              const SizedBox(width: 8),
              _IconSlant(
                key: const ValueKey('gp_photo_remove'),
                icon: Icons.delete_outline_rounded,
                color: G.danger1,
                label: s.t('gp_ph_remove'),
                onTap: () => removeMyPhoto(context),
              ),
            ],
          ]),
          const SizedBox(height: 2),
          Row(children: [
            Icon(Icons.lock_rounded, size: 15, color: C.greenText.pg),
            const SizedBox(width: 6),
            Expanded(child: Text(s.t(ph.noteKey), key: const ValueKey('gp_photo_privacy'), style: ts(12.5, c: C.greenText, w: FontWeight.w700, h: 1.25).pg)),
            // 0.5.7 में "केवल इसी फ़ोन पर" कहकर लगी फ़ोटो अपने-आप नहीं जाती: छात्र ख़ुद दबाए
            if (ph.canShare && look.photo != null && !ph.shared) ...[
              const SizedBox(width: 8),
              GameBtn(
                key: const ValueKey('gp_photo_share'),
                label: s.t('gp_ph_share_s'),
                kind: GameBtnKind.accent,
                color: const Duo(0xFF16835A, 0xFF16835A, 0xFF157A3C),
                icon: Icons.group_rounded,
                expand: false,
                height: Plain.h(38),
                fontSize: 13,
                onTap: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        final e = await shareMyPhoto(st);
                        if (!mounted) return;
                        setState(() => _busy = false);
                        if (context.mounted) toast(context, s.t(e ?? 's7_ph_saved'));
                      },
              ),
            ],
          ]),
        ]);
      },
    );
  }
}

class _IconSlant extends StatelessWidget {
  const _IconSlant({super.key, required this.icon, required this.color, required this.label, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: Plain.h(48),
            child: Center(
              child: Container(
                width: 44,
                height: Plain.h(42),
                decoration: ShapeDecoration(shape: SlantBorder(slant: 8, side: BorderSide(color: color, width: 1.3)), color: G.deep(color, .25)),
                child: Icon(icon, color: G.lift(color, .3), size: 22),
              ),
            ),
          ),
        ),
      );
}

/// प्रोफ़ाइल कितनी पूरी — रंग-बदलती पट्टी + बाक़ी काम
class ProfileMeter extends StatelessWidget {
  const ProfileMeter({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    return ListenableBuilder(
      listenable: look,
      builder: (context, _) {
        final (v, left) = look.completeness();
        final pct = (v * 100).round();
        return Container(
          key: const ValueKey('gp_meter'),
          padding: const EdgeInsets.fromLTRB(12, 7, 14, 7),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 10, side: BorderSide(color: ProgressHue.at(v).withValues(alpha: .7), width: 1.2)),
            gradient: OpLinear(colors: [G.deep(ProgressHue.at(v), .35), const Duo(0xFF10142A, 0xFFFFFDF6, 0xFFFFFFFF)], stops: const [0, .7]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(v >= 1 ? Icons.verified_rounded : Icons.person_pin_rounded, size: 18, color: ProgressHue.at(v)),
              const SizedBox(width: 6),
              Expanded(child: Text(s.f('gp_meter', {'n': pct}), style: ts(14.5, w: FontWeight.w800, c: G.text, h: 1.15))),
            ]),
            const SizedBox(height: 5),
            _HueBar(value: v),
            const SizedBox(height: 4),
            Text(left.isEmpty ? s.t('gp_meter_done') : s.f('gp_meter_left', {'x': [for (final k in left) s.t(k)].join(', ')}),
                key: const ValueKey('gp_meter_left'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: G.muted, w: FontWeight.w600, h: 1.25)),
          ]),
        );
      },
    );
  }
}

/// सज्जा: खुलने-बंद होने वाली पट्टियाँ (एक समय एक)
class LookCustomizer extends StatefulWidget {
  const LookCustomizer({super.key});
  @override
  State<LookCustomizer> createState() => _LookCustomizerState();
}

enum _Sec { frame, hexStyle, banner, card, tagline, subject, exam }

class _LookCustomizerState extends State<LookCustomizer> {
  _Sec? _open;
  late final TextEditingController _tag;
  final _stripKeys = {for (final x in _Sec.values) x: GlobalKey()};

  /// खोलें/बंद करें; खुली पट्टी ऊपर की बंद होने से खिसके नहीं — वह दिखती रहे
  void _toggle(_Sec x) {
    setState(() => _open = _open == x ? null : x);
    if (_open == null) return;
    // ऊपर की खुली पट्टी बंद होने (AnimatedSize 180 ms + एक frame) के बाद जगह पक्की होती है
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      final c = _stripKeys[x]?.currentContext;
      if (!mounted || _open != x || c == null || !c.mounted) return;
      final box = c.findRenderObject() as RenderBox?;
      final view = Scrollable.maybeOf(c)?.context.findRenderObject() as RenderBox?;
      if (box == null || view == null) return;
      final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
      // पट्टी ऊपर छिप गई हो तभी खिसकाएँ (नीचे की ओर खुले तो जैसा है वैसा)
      if (top < 0) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 200));
    });
  }

  @override
  void initState() {
    super.initState();
    _tag = TextEditingController(text: ProfileLook.of(AppScope.read(context)).tagline);
  }

  @override
  void dispose() {
    _tag.dispose();
    super.dispose();
  }

  static const _colors = {
    _Sec.frame: Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8),
    _Sec.hexStyle: Duo(0xFF38BDF8, 0xFF05658F, 0xFF1457B8),
    _Sec.banner: Duo(0xFFF97316, 0xFF9F4404, 0xFF1457B8),
    _Sec.card: Duo(0xFF14B8A6, 0xFF0C6A5F, 0xFF1457B8),
    _Sec.tagline: Duo(0xFFE879F9, 0xFFA208B9, 0xFF1457B8),
    _Sec.subject: Duo(0xFF22C55E, 0xFF136D34, 0xFF1457B8),
    _Sec.exam: Duo(0xFF8B5CF6, 0xFF8B5CF6, 0xFF1457B8),
  };
  static const _icons = {
    _Sec.frame: Icons.hexagon_rounded,
    _Sec.hexStyle: Icons.auto_awesome_rounded,
    _Sec.banner: Icons.panorama_rounded,
    _Sec.card: Icons.palette_rounded,
    _Sec.tagline: Icons.format_quote_rounded,
    _Sec.subject: Icons.menu_book_rounded,
    _Sec.exam: Icons.shield_rounded,
  };

  LookGroup? _group(_Sec x) => switch (x) {
        _Sec.frame => LookGroup.frame,
        _Sec.hexStyle => LookGroup.hexStyle,
        _Sec.banner => LookGroup.banner,
        _Sec.card => LookGroup.card,
        _Sec.subject => LookGroup.subject,
        _ => null,
      };

  String _current(S s, ProfileLook look, AppState st, _Sec x) {
    final g = _group(x);
    if (g != null) return s.t(look.option(g).nameKey);
    if (x == _Sec.tagline) return look.tagline.isEmpty ? s.t('gp_tag_none') : look.tagline;
    return look.showExam ? '${s.t('gp_show')} · ${st.examName(st.exam)}' : s.t('gp_hide');
  }

  Future<void> _tap(LookGroup g, LookOption o) async {
    final st = AppScope.read(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    switch (look.stateOf(g, o)) {
      case LookState.active:
        return;
      case LookState.unlocked:
        look.pick(g, o.id);
      case LookState.needLevel:
        toast(context, s.f('gp_need_level', {'n': o.minLevel + 1}));
      case LookState.buy:
        if (st.coins.balance < o.price) {
          toast(context, s.t('gp_need_coins'));
          return;
        }
        final ok = await confirm(context, s.f('gp_buy_q', {'n': o.price}), s.f('gp_buy_b', {'x': s.t(o.nameKey)}), s.t('gp_buy'));
        if (!ok || !mounted) return;
        final e = look.buy(g, o.id);
        toast(context, e == null ? s.t('gp_bought') : s.t(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final look = ProfileLook.of(st);
    return ListenableBuilder(
      listenable: look,
      builder: (context, _) => Column(key: const ValueKey('gp_custom'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.brush_rounded, size: 20, color: Plain.title(G.gold1.pg)),
          const SizedBox(width: 6),
          Expanded(child: Text(s.t('gp_custom_t'), style: ts(17, w: FontWeight.w800, c: Plain.title(G.gold1.pg), h: 1.2))),
          Semantics(
            button: true,
            label: s.t('gp_reset'),
            child: OpGesture(
              key: const ValueKey('gp_reset'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                look.resetLook();
                _tag.text = '';
                toast(context, s.t('gp_reset_done'));
              },
              child: SizedBox(width: 44, height: 44, child: Icon(Icons.restart_alt_rounded, color: G.muted.pg, size: 22)),
            ),
          ),
        ]),
        Text(s.t('gp_private'), key: const ValueKey('gp_private'), style: ts(12, c: C.greenText, w: FontWeight.w600, h: 1.25).pg),
        const SizedBox(height: 6),
        for (final x in _Sec.values) ...[
          KeyedSubtree(
            key: _stripKeys[x],
            child: GameStrip(
            key: ValueKey('gp_sec_${x.name}'),
            color: _colors[x]!,
            title: s.t('gp_g_${x.name}'),
            sub: _current(s, look, st, x),
            height: Plain.h(42),
            tilt: false,
            lead: Icon(_icons[x], color: _colors[x], size: 20),
            trailing: DropArrow(open: _open == x, color: _colors[x]),
            onTap: () => _toggle(x),
          )),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: _open == x ? Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 4), child: _panel(st, look, x)) : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 6),
        ],
      ]),
    );
  }

  Widget _panel(AppState st, ProfileLook look, _Sec x) {
    final s = st.s;
    final g = _group(x);
    if (g != null) {
      return Wrap(key: ValueKey('gp_panel_${x.name}'), spacing: 8, runSpacing: 8, children: [
        for (final o in LookCatalog.of(g)) _OptionTile(group: g, option: o, state: look.stateOf(g, o), onTap: () => _tap(g, o)),
      ]);
    }
    if (x == _Sec.tagline) {
      return Column(key: const ValueKey('gp_panel_tagline'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GlowFocus(
          child: TextField(
            key: const ValueKey('gp_tagline'),
            controller: _tag,
            maxLength: ProfileLook.maxTagline,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'[\r\n]'))],
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            decoration: InputDecoration(hintText: s.t('gp_tag_hint')),
            onChanged: look.setTagline,
          ),
        ),
        Wrap(spacing: 6, runSpacing: 2, children: [
          for (final k in LookCatalog.taglinePresets)
            OpChip(
              key: ValueKey('gp_$k'),
              label: s.t(k),
              selected: look.tagline == s.t(k),
              fontSize: 13,
              onTap: () {
                _tag.text = s.t(k);
                look.setTagline(s.t(k));
              },
            ),
        ]),
      ]);
    }
    return Row(key: const ValueKey('gp_panel_exam'), children: [
      Expanded(child: OpChip(key: const ValueKey('gp_exam_show'), label: s.t('gp_show'), icon: Icons.visibility_rounded, selected: look.showExam, expand: true, onTap: () => look.setShowExam(true))),
      const SizedBox(width: 8),
      Expanded(child: OpChip(key: const ValueKey('gp_exam_hide'), label: s.t('gp_hide'), icon: Icons.visibility_off_rounded, selected: !look.showExam, expand: true, onTap: () => look.setShowExam(false))),
    ]);
  }
}

/// एक विकल्प: रंग/आइकन का नमूना + नाम; बंद हो तो ताला + "LV n" या सिक्के
class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.group, required this.option, required this.state, required this.onTap});
  final LookGroup group;
  final LookOption option;
  final LookState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final o = option;
    final active = state == LookState.active;
    final locked = state == LookState.needLevel;
    final colors = o.colors.isEmpty ? null : o.colors;
    Widget swatch;
    switch (group) {
      case LookGroup.frame:
        final c = colors ?? tierColors(PlayerBadgeData.me(st).tier);
        swatch = Center(
          child: Container(
            width: 30,
            height: 32,
            padding: const EdgeInsets.all(3),
            decoration: ShapeDecoration(shape: const PlayerHexShape(), gradient: OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c)),
            child: ClipPath(clipper: const PlayerHexClip(), child: Container(color: G.s1, child: MyPhotoOr(size: 24, fallback: Integrations.avatar(level: st.coins.levelIndex, size: 24, equipped: st.coins.equippedSet, animate: false)))),
          ),
        );
      case LookGroup.hexStyle:
      case LookGroup.subject:
        final c = colors?.first ?? G.gold1;
        swatch = Center(child: Icon(o.icon ?? Icons.star_rounded, color: c, size: 24));
      case LookGroup.banner:
      case LookGroup.card:
        swatch = DecoratedBox(decoration: BoxDecoration(gradient: OpLinear(colors: colors!.length == 1 ? [colors.first, colors.first] : colors)));
    }
    final badge = switch (state) {
      LookState.needLevel => _Corner(icon: Icons.lock_rounded, text: s.f('gp_lv', {'n': o.minLevel + 1}), color: G.muted),
      LookState.buy => _Corner(coin: true, text: '${o.price}', color: G.gold1),
      LookState.active => const _Corner(icon: Icons.check_rounded, color: G.green),
      LookState.unlocked => null,
    };
    final tile = Container(
      width: 74,
      height: Plain.h(44),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 7, side: BorderSide(color: active ? G.gold1 : const Duo(0x33FFFFFF, 0x3314192E, 0x3317212F), width: active ? 2.2 : 1.1)),
        color: const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF),
        shadows: active ? [OpGlow(color: G.gold2.withValues(alpha: .5), blurRadius: 8)] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        Opacity(opacity: locked ? .45 : 1, child: swatch),
        if (badge != null) Positioned(right: 2, bottom: 2, child: badge),
      ]),
    );
    return Semantics(
      button: true,
      selected: active,
      label: s.t(o.nameKey),
      child: OpGesture(
        key: ValueKey('gp_opt_${o.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 74,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            tile,
            const SizedBox(height: 2),
            Text(s.t(o.nameKey), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(11.5, w: FontWeight.w700, c: (active ? G.gold1 : G.text).pg, h: 1.15)),
          ]),
        ),
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({required this.color, this.icon, this.text, this.coin = false});
  final Color color;
  final IconData? icon;
  final String? text;
  final bool coin;
  @override
  Widget build(BuildContext context) => Container(
        height: 16,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: const ShapeDecoration(shape: SlantBorder(slant: 4), color: Duo(0xDD0B0F22, 0xFFFFFDF6, 0xDDFFFFFF)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (coin) const GoldCoin(size: 11),
          if (icon != null) Icon(icon, size: 11, color: color),
          if (text != null) ...[const SizedBox(width: 2), Text(text!, style: numStyle(10, color: color))],
        ]),
      );
}
