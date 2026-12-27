import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/l10n.dart' show S;
import '../core/theme.dart';
import 'gfx/game.dart' show ChamferShape, FitTwoLines, SlantBorder, G;
import 'gfx/coin_counter.dart' show CoinCounter;
import 'gfx/gfx.dart';

export '../core/theme.dart';
export 'gfx/gfx.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState notifier, required super.child}) : super(notifier: notifier);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
  static String maybeLang(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()?.notifier?.lang ?? 'hi';
}

/// कार्ड — छूने पर लहर, गोल किनारे।
class Box extends StatelessWidget {
  const Box({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = C.card,
    this.border = C.fieldLine, // v0.3.6: दिखने वाला किनारा (पहले C.line, 1.48:1)
    this.radius = 18,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = opRadius(radius);
    // v0.3.1: आम कार्ड "नकली काँच" — पीछे की aurora हल्की झलके (lite में ठोस)
    final fill = color == C.card ? (GfxScope.lite(context) ? C.card : const Duo(0xD9151A23, 0xFFFFFDF6, 0xD9FFFFFF)) : color;
    final border = Plain.on && this.border != null ? Plain.line : this.border;
    // गेम-रूप (19 दिसं): आम कार्ड (default गोलाई) के कोने कटे; छोटे/गोल (chip, pill) वैसे ही
    if (radius == 18) {
      final shape = ChamferShape(cut: 10, side: border == null ? BorderSide.none : BorderSide(color: border));
      return Material(
        color: fill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, customBorder: shape, child: Padding(padding: padding, child: child)),
      );
    }
    return Material(
      color: fill,
      borderRadius: r,
      child: InkWell(
        onTap: onTap,
        borderRadius: r,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(borderRadius: r, border: border == null ? null : Border.all(color: border)),
          child: child,
        ),
      ),
    );
  }
}

/// चुनाव वाला बटन (भाषा, परीक्षा, फ़िल्टर…) — कम-से-कम 44 px ऊँचा
class Choice extends StatelessWidget {
  const Choice({super.key, required this.label, required this.selected, required this.onTap, this.pill = false, this.icon, this.many = false});
  final String label;
  final bool selected;

  /// एक से ज़्यादा चुने जा सकते हैं: सफ़ेद थीम में चुना हुआ हरा (चालू)
  final bool many;
  final bool pill;
  final IconData? icon;
  final VoidCallback? onTap;

  /// v0.3.1: चुना = सुनहरा हल्का भराव + सुनहरी किनार + ✓ (नींबू-हरा सिर्फ़ मुख्य बटन के लिए)
  @override
  Widget build(BuildContext context) {
    final fg = selected ? (Plain.on ? Plain.white : C.gold) : C.text;
    final ic = icon ?? (selected ? Icons.check_rounded : null);
    return Semantics(
      selected: selected,
      button: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: Plain.h(44)),
        // दौर 2 (जाँच-रिपोर्ट #18): पहले `Box(radius: pill ? 999 : 12)` — गोल-कोने/पूरा ओवल (pill) बटन, जो ओवल-जाँच (regex)
        // से भी छूट जाता था। अब हर Choice तिरछा आयत (SlantBorder); [pill] केवल थोड़ी चौड़ी भीतरी जगह।
        child: Material(
          color: Plain.on ? (selected ? (many ? Plain.green : Plain.blue) : Plain.white) : (selected ? C.tint(C.gold, .20) : C.fieldFill),
          shape: SlantBorder(slant: 8, side: BorderSide(color: selected ? (many ? C.tick : C.gold) : C.fieldLine, width: selected ? 1.6 : 1.2)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: pill ? 16 : 13, vertical: Plain.on ? 5 : 9),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (ic != null) ...[Icon(ic, size: 18, color: selected ? (Plain.on ? Plain.white : C.gold) : C.muted), const SizedBox(width: 6)],
                  Flexible(
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: fg, height: 1.2)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
      {super.key, required this.label, required this.onPressed, this.outline = false, this.icon, this.compact = false, this.disabledReason, this.color});
  final String label;
  final VoidCallback? onPressed;
  final bool outline, compact;
  final IconData? icon;
  final String? disabledReason;

  /// tonal बटन का रंग (null = हल्का सफ़ेद)
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!outline) return PrimaryBtn(label, icon: icon, onPressed: onPressed, disabledReason: disabledReason);
    return TonalBtn(label, color: color ?? const Duo(0xFFD5DBE5, 0xFF3A425E, 0xFF56657A), icon: icon, onPressed: onPressed);
  }
}

/// छोटा टैग (जल्द / Firebase जुड़ने पर / Pro / secondary source)
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = C.muted, this.bg = C.line, this.icon});
  final String text;
  final Color color, bg;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(color: Duo.light && bg == C.line ? const Duo(0xFFEDE4CC, 0xFFEDE4CC, 0xFFE6EEFA) : bg, shape: const SlantBorder(slant: 5)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
        Flexible(child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color, height: 1.3))),
      ]),
    );
  }
}

/// समीक्षा 09: English चुनने पर भी सामग्री हिंदी में (करंट अफ़ेयर्स, नौकरी) — मास्टर बैंक वाला वही "Hindi only" टैग।
/// हिंदी में कुछ नहीं दिखाता।
class HindiOnlyTag extends StatelessWidget {
  const HindiOnlyTag({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    if (st.lang != 'en') return const SizedBox.shrink();
    return Tag(st.s.t('mb_hindi_only'), key: const ValueKey('hindi_only_tag'), color: C.notes, bg: C.tint(C.notes, .16), icon: Icons.translate_rounded);
  }
}

class SoonTag extends StatelessWidget {
  const SoonTag({super.key});
  @override
  Widget build(BuildContext context) => Tag(AppScope.of(context).s.t('soon'));
}

class FirebaseTag extends StatelessWidget {
  const FirebaseTag({super.key});
  @override
  Widget build(BuildContext context) =>
      Tag(AppScope.of(context).s.t('when_firebase'), color: C.yellowText, bg: C.yellowBg, icon: Icons.cloud_off_rounded);
}

/// "Pro · अभी सीमित समय के लिए मुफ़्त" (ट्रायल में सब खुला)
class ProTag extends StatelessWidget {
  const ProTag({super.key});
  @override
  Widget build(BuildContext context) =>
      Tag(AppScope.of(context).s.t('pro_free'), color: C.gold, bg: const Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA), icon: Icons.workspace_premium_rounded);
}

class SecondaryTag extends StatelessWidget {
  const SecondaryTag({super.key});
  @override
  Widget build(BuildContext context) =>
      Tag(AppScope.of(context).s.t('secondary_src'), color: C.orange, bg: C.orangeBg, icon: Icons.info_outline_rounded);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  /// v0.3.1: हर सेक्शन-हेडिंग सुनहरी (चमक के साथ) — REPORT G2
  @override
  Widget build(BuildContext context) => GoldHeading(text, size: 18, trailing: trailing, padding: const EdgeInsets.fromLTRB(0, 18, 0, 8));
}

/// गोल प्रगति-चक्र (बीच में कुछ भी)
class Ring extends StatelessWidget {
  const Ring({super.key, required this.value, required this.size, required this.child, this.stroke = 10, this.color = C.lime});
  final double value, size, stroke;
  final Color color;
  final Widget child;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(
            value: value.clamp(0, 1).toDouble(),
            strokeWidth: stroke,
            strokeCap: StrokeCap.round,
            backgroundColor: C.line,
            color: color,
          ),
          Center(child: child),
        ]),
      );
}

class Bar extends StatelessWidget {
  const Bar({super.key, required this.value, this.color, this.height = 7});
  final double value, height;

  /// null = प्रगति के साथ रंग बदले (लाल→नारंगी→पीला→हरा→आसमानी)
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 1).toDouble();
    return ClipRRect(
      borderRadius: opRadius(99), // oval-ok: प्रगति-पट्टी (बटन नहीं)
      child: LinearProgressIndicator(value: v, minHeight: height, backgroundColor: C.line, color: color ?? ProgressHue.at(v)),
    );
  }
}

class Stars extends StatelessWidget {
  const Stars({super.key, required this.got, required this.max, this.size = 16, this.onPage = false});
  final int got, max;

  /// सीधे पन्ने की पृष्ठभूमि पर (लाइट थीम में वह गहरी है)
  final bool onPage;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < math.max(max, 1); i++)
          Icon(i < got ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: onPage ? (i < got ? C.gold.pg : C.faint.pg) : (i < got ? C.gold : (i < max ? C.faint : C.line))),
      ]);
}

/// सिक्का आइकन + संख्या
/// ऊपर की पट्टी का सिक्का-काउंटर (CoinBurst यहीं उड़कर आता है)
final coinChipKey = GlobalKey(debugLabel: 'coinChip');

/// पूरे ऐप का navigator (overlay के लिए)
final navigatorKey = GlobalKey<NavigatorState>();

class CoinChip extends StatelessWidget {
  const CoinChip(this.amount, {super.key, this.big = false, this.wallet = false});

  /// बटुआ-chip (हेडर/My Progress): छूने पर "सिक्के कहाँ लगाएँ" hub
  const CoinChip.wallet(this.amount, {super.key, this.big = false}) : wallet = true;
  final int amount;
  final bool big, wallet;

  /// main.dart सेट करता है (hub स्क्रीन यहाँ import किए बिना)
  static void Function(BuildContext context)? openHub;

  @override
  Widget build(BuildContext context) {
    // F1 (निदेशक, फ़ोन-जाँच 3): हर पन्ने के ऊपर का बटुआ — अलग डिब्बा नहीं; घूमता बड़ा सिक्का + बड़ी गिनती (PlayerBar जैसा)
    if (wallet) {
      return Semantics(
        label: AppScope.of(context).s.t('coin_hub_title'),
        child: CoinCounter(
          text: compactCoins(amount, AppScope.maybeLang(context)),
          coinSize: big ? 28 : 24,
          fontSize: big ? 21 : 18,
          onTap: openHub == null ? null : () => openHub!(context),
        ),
      );
    }
    final chip = Container(
      padding: EdgeInsets.symmetric(horizontal: big ? 12 : 10, vertical: big ? 7 : 5),
      decoration: const ShapeDecoration(color: Duo(0xFF2A2210, 0xFFF5F0E5, 0xFFF3F6FA), shape: SlantBorder(slant: 7, side: BorderSide(color: C.goldDeep))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.toll_rounded, color: C.gold, size: big ? 20 : 16),
        const SizedBox(width: 4),
        Text(compactCoins(amount, AppScope.maybeLang(context)), style: numStyle(big ? 17 : 14, color: C.gold)),
      ]),
    );
    if (!wallet || openHub == null) return chip;
    return Semantics(
      button: true,
      label: AppScope.of(context).s.t('coin_hub_title'),
      child: InkWell(
        customBorder: const SlantBorder(slant: 7),
        onTap: () => openHub!(context),
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: Plain.h(44)), child: Center(widthFactor: 1, child: chip)),
      ),
    );
  }
}

class StatusDot extends StatelessWidget {
  const StatusDot(this.color, {super.key, this.size = 12});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle /* oval-ok: स्थिति-बिंदु */, color: color, boxShadow: [OpGlow(color: color.withValues(alpha: .5), blurRadius: 6)]),
      );
}

/// लोड होती सामग्री के लिए
class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: C.gold)));
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key, this.icon = Icons.hourglass_empty_rounded});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Box(
        child: Row(children: [
          Icon(icon, color: C.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(color: C.muted, fontSize: 15, height: 1.4))),
        ]),
      );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<void> openLink(BuildContext context, String url) async {
  final msg = AppScope.read(context).s.t('link_fail');
  bool ok;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) toast(context, msg);
}

Future<bool> confirm(BuildContext context, String title, String bodyText, String yes) async {
  final s = AppScope.read(context).s;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: h2),
      content: Text(bodyText, style: const TextStyle(fontSize: 16, color: C.muted)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('cancel'), style: const TextStyle(color: C.muted))),
        // दौर 2: रंग = अर्थ — मुख्य बटन सुनहरा (पहले नींबू-हरा)
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: G.goldB, foregroundColor: G.onGold),
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes, style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// [links]: (लेबल, URL) — पाठ के नीचे दबाने लायक़ पंक्तियाँ (जैसे निजता नीति, शर्तें — Play User Data नीति: ऐप के अंदर लिंक)
Future<void> infoSheet(BuildContext context, String title, String text, {String? button, VoidCallback? onButton, List<(String, String)> links = const []}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: h2),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(fontSize: 16, color: C.muted, height: 1.45)),
            if (links.isNotEmpty) const SizedBox(height: 14),
            for (final (label, url) in links)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Box(
                  key: ValueKey('info_link_$url'),
                  onTap: () => openLink(c, url),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    const Icon(Icons.open_in_new_rounded, color: C.gold),
                    const SizedBox(width: 12),
                    Expanded(child: Text(label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.text, height: 1.3))),
                    const Icon(Icons.chevron_right_rounded, color: C.muted),
                  ]),
                ),
              ),
            if (button != null) ...[
              const SizedBox(height: 18),
              PrimaryButton(label: button, onPressed: () {
                Navigator.pop(c);
                onButton?.call();
              }),
            ],
          ],
        ),
      ),
    ),
  );
}

/// निजता नीति · उपयोग की शर्तें · खाता मिटाने का वेब-पन्ना (alfaacademy.in) — मेनू की "निजता" और About
const privacyUrl = 'https://www.alfaacademy.in/oprep-privacy.html';
const termsUrl = 'https://www.alfaacademy.in/oprep-terms.html';
const deleteAccountUrl = 'https://www.alfaacademy.in/oprep-delete-account.html';
List<(String, String)> legalLinks(S s) => [(s.t('legal_privacy'), privacyUrl), (s.t('legal_terms'), termsUrl), (s.t('legal_delete'), deleteAccountUrl)];

/// खंड H: हर पन्ने का एक द्वार — प्रो-ताले वाला पन्ना (नोट्स/वन-लाइनर) बंद हो तो उसकी जगह ताले-पन्ना
/// (widgets/premium_gate.dart → proPageGuard; main.dart में जुड़ता है)। null लौटे = पन्ना जस का तस।
Widget? Function(Widget w)? pageGuard;

Route<T> page<T>(Widget w) {
  final g = pageGuard?.call(w) ?? w;
  return MaterialPageRoute<T>(builder: (_) => g);
}

/// अपने-आप (सूचना, घड़ी, service) बंद होने वाला popup/शीट: केवल अपना पन्ना हटाओ। फ़ोन के बैक बटन से पहले ही बंद हो चुका हो
/// तो कुछ नहीं; नहीं तो दूसरा pop नीचे का मुख्य पन्ना हटा देता था (स्वतंत्र जाँच, 27 दिसं 2026)। ऊपर कोई और पन्ना खुला हो तो वह बचा रहता है।
void closeOwnPage<T extends Object?>(BuildContext context, [T? result]) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  route.isCurrent ? Navigator.of(context).pop(result) : Navigator.of(context).removeRoute(route, result);
}

String fmtHM(AppState st, int seconds) {
  final m = seconds ~/ 60;
  final h = m ~/ 60, mm = m % 60;
  return h > 0 ? st.s.f('h_min', {'h': h, 'm': mm}) : st.s.f('only_min', {'m': mm});
}

String fmtClock(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// सिक्के छोटे रूप में (REPORT H8): 12,34,500 → "12.3 लाख" / "1.2M"; 1 लाख से कम पूरे अंक
String compactCoins(int n, String lang) {
  if (n < 100000) return '$n';
  if (lang == 'en') return n >= 1000000 ? '${(n / 1e6).toStringAsFixed(1)}M' : '${(n / 1e3).toStringAsFixed(0)}K';
  return n >= 10000000 ? '${(n / 1e7).toStringAsFixed(1)} करोड़' : '${(n / 1e5).toStringAsFixed(1)} लाख';
}

String fmtNum(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');

/// v0.3.2: पढ़ने वाले पन्नों के ऊपर "A−" / "A+" (सीमा पर बंद; बदलते ही छोटा संदेश "अक्षर का नाप: 15")
class ReadSizeButtons extends StatelessWidget {
  const ReadSizeButtons({super.key, this.compact = false});

  /// चरण A: नोट्स-पाठक की एक-पंक्ति पट्टी में पतले (34dp, तिरछे) बटन
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    void step(int d) {
      if (st.stepReadSize(d)) {
        final v = ReadSize.steps[st.readSize];
        toast(context, s.f('read_size_now', {'n': v == v.roundToDouble() ? v.toInt() : v}));
      }
    }

    if (compact) {
      Widget cb(String label, String tip, bool on, int d, Key key) => Tooltip(
            message: tip,
            child: Semantics(
              button: true,
              enabled: on,
              label: tip,
              excludeSemantics: true,
              child: OpGesture(
                key: key,
                behavior: HitTestBehavior.opaque,
                onTap: on ? () => step(d) : null,
                child: SizedBox(
                  width: 34,
                  height: Plain.h(44),
                  child: Center(
                    child: Container(
                      width: 32,
                      height: Plain.on ? 26 : 30,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        shape: SlantBorder(slant: 5, side: BorderSide(color: on ? const Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6) : C.faint, width: 1.2)),
                        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF1A2140, 0xFFF4EBD3, 0xFFF3F6FA)]),
                      ),
                      child: Text(label, style: TextStyle(fontFamily: 'Mukta', fontSize: d < 0 ? 12.5 : 14, fontWeight: FontWeight.w800, color: on ? C.hi : C.faint, height: 1)),
                    ),
                  ),
                ),
              ),
            ),
          );
      return Row(mainAxisSize: MainAxisSize.min, children: [
        cb('A−', s.t('read_smaller'), ReadSize.canSmaller(st.readSize), -1, const ValueKey('read_smaller')),
        cb('A+', s.t('read_bigger'), ReadSize.canBigger(st.readSize), 1, const ValueKey('read_bigger')),
      ]);
    }

    // v0.3.8 (निदेशक): दो अलग, साफ़ बटन — गहरा भराव + किनारा (सुनहरी पट्टी पर भी साफ़ दिखें)
    Widget btn(String label, String tip, bool on, int d, Key key) => Tooltip(
          message: tip,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: on ? const Duo(0xFF1B1408, 0xFFF7F0E3, 0xFFF3F6FA) : const Duo(0x991B1408, 0x99F7F0E3, 0x99F3F6FA),
              shape: RoundedRectangleBorder(borderRadius: opRadius(10), side: Plain.on ? BorderSide.none : BorderSide(color: on ? C.goldLight : C.faint, width: 1.4)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: key,
                onTap: on ? () => step(d) : null,
                child: SizedBox(
                  width: Plain.on ? 38 : 46,
                  height: Plain.on ? Plain.strip : 40,
                  child: Center(child: Text(label, style: TextStyle(fontSize: Plain.on ? 14 : (d < 0 ? 15 : 18), fontWeight: FontWeight.w800, color: on ? C.goldLight : C.faint))),
                ),
              ),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn('A−', s.t('read_smaller'), ReadSize.canSmaller(st.readSize), -1, const ValueKey('read_smaller')),
      btn('A+', s.t('read_bigger'), ReadSize.canBigger(st.readSize), 1, const ValueKey('read_bigger')),
    ]);
  }
}

/// AppBar का शीर्षक: जगह कम हो (छोटा फ़ोन, बड़े अक्षर, दाईं ओर बटन) तो दो पंक्ति या छोटा; "…" से कभी नहीं कटता।
class BarTitle extends StatelessWidget {
  const BarTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 40), // 48 की पट्टी में दो पंक्ति पर ऊपर की मात्राएँ न कटें
        child: FitTwoLines(text, style: DefaultTextStyle.of(context).style.copyWith(height: 1.15)),
      );
}

/// फ़ोन की घड़ी/बैटरी के चिह्न इस पट्टी के रंग पर दिखें (AppBar यह ख़ुद करता है, अपनी बनाई पट्टी नहीं)
class StatusIcons extends StatelessWidget {
  const StatusIcons({super.key, required this.dark, required this.child});
  final bool dark;
  final Widget child;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: const Color(0x00000000),
          statusBarIconBrightness: dark ? Brightness.dark : Brightness.light,
          statusBarBrightness: dark ? Brightness.light : Brightness.dark,
        ),
        child: child,
      );
}

/// v0.3.8 (निदेशक): पूरी चौड़ाई की सुनहरी शीर्ष-पट्टी (पाठक-स्क्रीन) — ← · शीर्षक (गहरे अक्षर) · दाईं ओर बटन
class GoldTitleBar extends StatelessWidget implements PreferredSizeWidget {
  const GoldTitleBar({super.key, required this.title, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Size get preferredSize => const Size.fromHeight(48);
  @override
  Widget build(BuildContext context) {
    const ink = Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF);
    return StatusIcons(
      dark: !Plain.on, // सुनहरी पट्टी पर काले चिह्न, हरी पर सफ़ेद
      child: Container(
      decoration: BoxDecoration(
        gradient: const OpLinear(colors: [Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF157A3C), Duo(0xFFF5C451, 0xFFF5C451, 0xFF157A3C), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF157A3C), Duo(0xFFF5C451, 0xFFF5C451, 0xFF157A3C)], stops: [0, .35, .7, 1]),
        border: Border(bottom: BorderSide(color: const Duo(0xFF7A5A12, 0xFF7A5A12, 0xFF0F7036), width: 1.4)), // सफ़ेद में हरी पट्टी, AppBar जैसी
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: Plain.h(48),
          child: Row(children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: ink),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: FitTwoLines(title, style: ts(17, w: FontWeight.w800, c: ink, h: 1.12)),
              ),
            ),
            ...actions,
            const SizedBox(width: 6),
          ]),
        ),
      ),
      ),
    );
  }
}
