import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show PracticeQuestion, PracticeRequest, kCommissionQTypes;

import '../content/essentials.dart';
import '../core/app_state.dart';
import '../core/essentials_store.dart' show EssentialsStore;
import 'package:oprep_style/oprep_style.dart' show DropArrow, OpenBuilder;
import '../engine/leitner.dart';
import '../engine/qfilter.dart';
import '../widgets/common.dart';
import '../widgets/study_zone.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show MusicStyle, ProgressHue;
import 'package:oprep_style/oprep_style.dart' show OpBtn, OpBtnKind, OpCard, OpTag, ChamferShape, SlantBorder, G;

import 'arcade.dart' show arcadeConfig, appGameMusic;
import 'game_practice.dart' show GamePractice;

/// OP Essentials — "किट पक्की करो, एडवांस प्लेयर बनो"
/// किट-ग्रिड → किट (स्तर-वार डेक) → डेक: सीखें (तालिका) → फ़्लैशकार्ड → तेज़ परीक्षा। Leitner दोहराव, सिक्के KitPrices से।

String _examFor(AppState st) =>
    st.examAvailable(st.exam) ? st.exam : st.profile.exams.firstWhere(st.examAvailable, orElse: () => st.exam);

/// पढ़ाई / सिक्के-hub से खोलें; [kit] हो तो सीधे वह किट
Future<void> openEssentials(BuildContext context, {String? kit}) async {
  final st = AppScope.read(context);
  final exam = _examFor(st);
  final cat = await st.repo.essentials(exam);
  if (!context.mounted) return;
  if (!cat.ready) {
    toast(context, st.s.t('arcade_soon'));
    return;
  }
  if (kit != null && cat.kit(kit) != null) {
    await Navigator.push(context, page(KitScreen(exam: exam, kitId: kit)));
  } else {
    await Navigator.push(context, page(EssentialsScreen(exam: exam)));
  }
}

String badgeKey(KitBadge b) => switch (b) { KitBadge.start => 'badge_start', KitBadge.pakka => 'badge_pakka', KitBadge.advanced => 'badge_advanced' };
Color badgeColor(KitBadge b) => switch (b) { KitBadge.start => C.muted, KitBadge.pakka => C.kit, KitBadge.advanced => C.gold };
IconData badgeIcon(KitBadge b) => switch (b) {
      KitBadge.start => Icons.eco_rounded,
      KitBadge.pakka => Icons.verified_rounded,
      KitBadge.advanced => Icons.workspace_premium_rounded,
    };

IconData kitIcon(String id) => switch (id) {
      'maths' => Icons.calculate_rounded,
      'reasoning' => Icons.extension_rounded,
      'english' => Icons.abc_rounded,
      'hindi' => Icons.translate_rounded,
      'science' => Icons.science_rounded,
      'polity' => Icons.account_balance_rounded,
      'history' => Icons.history_edu_rounded,
      'bihar' => Icons.location_city_rounded,
      'computer' => Icons.computer_rounded,
      'geography' => Icons.public_rounded,
      _ => Icons.lightbulb_rounded,
    };

class BadgeChip extends StatelessWidget {
  const BadgeChip({super.key, required this.badge});
  final KitBadge badge;
  // v0.5.1: गोल गोली नहीं — तिरछा टैग
  @override
  Widget build(BuildContext context) => OpTag(AppScope.of(context).s.t(badgeKey(badge)), fg: badgeColor(badge), icon: badgeIcon(badge), size: 12);
}

/// "200 · अभी मुफ़्त" / "मुफ़्त"
String levelPriceLabel(AppState st, KitLevel l) {
  final p = KitPrices.price(l);
  if (p == 0) return st.s.t('free');
  return KitPrices.trialAllFree ? st.s.f('ess_price_now', {'n': p}) : st.s.f('ess_price', {'n': p});
}

class EssentialsScreen extends StatelessWidget {
  const EssentialsScreen({super.key, required this.exam});
  final String exam;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final cat = st.repo.essentialsIfLoaded(exam);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('ess_title'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
        // v0.5.1 (निदेशक: "पूरा पेज ऊपर से नीचे नए तरीके से"): परिचय एक पतली कटे-कोने वाली पट्टी में
        OpCard(
          key: const ValueKey('ess_intro'),
          edge: C.kit.withValues(alpha: .6),
          pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(children: [
            const Icon(Icons.bolt_rounded, color: C.kit, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('ess_tag'), style: ts(14.5, w: FontWeight.w800, c: C.kit, h: 1.2)),
                Text(s.t('ess_help'), maxLines: 3, overflow: TextOverflow.ellipsis, style: tiny.copyWith(color: C.muted)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        if (st.level == StudentLevel.beginner && cat.plan.isNotEmpty) ...[StartPlanCard(exam: exam, cat: cat), const SizedBox(height: 12)],
        Padding(padding: const EdgeInsets.only(bottom: 8), child: GoldStrip(s.t('essx_kits'), icon: Icons.grid_view_rounded, size: 15)),
        // दो-दो की पंक्तियाँ, एक पंक्ति के दोनों डिब्बे बराबर ऊँचे
        for (var i = 0; i < cat.kits.length; i += 2)
          Padding(
            padding: EdgeInsets.only(bottom: i + 2 < cat.kits.length ? 8 : 0),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: KitTile(exam: exam, kit: cat.kits[i])),
                const SizedBox(width: 8),
                Expanded(child: i + 1 < cat.kits.length ? KitTile(exam: exam, kit: cat.kits[i + 1]) : const SizedBox()),
              ]),
            ),
          ),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.info_outline_rounded, size: 14, color: C.faint),
          const SizedBox(width: 6),
          Expanded(child: Text(s.f('ess_coins_rule', {'c': KitPrices.cardPakka, 'd': KitPrices.deckPakka}), style: tiny)),
        ]),
      ]),
    );
  }
}

/// किट का छोटा कटे-कोने वाला कार्ड: चिह्न + नाम, गिनती, नीचे रंग बदलती पतली पट्टी
class KitTile extends StatelessWidget {
  const KitTile({super.key, required this.exam, required this.kit});
  final String exam;
  final EssKit kit;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final decks = st.repo.essentialsIfLoaded(exam).decksOf(kit.id);
    final pct = st.ess.kitProgress(decks);
    final badge = kitBadge(decks, st.ess.state);
    final name = kit.name(st.lang).replaceAll(RegExp(r'\s*(Essential Kit|Essentials?)\s*$', caseSensitive: false), '').trim();
    return OpCard(
      key: ValueKey('kit_${kit.id}'),
      edge: C.kit.withValues(alpha: .45),
      pad: const EdgeInsets.fromLTRB(9, 8, 9, 8),
      onTap: () => Navigator.push(context, page(KitScreen(exam: exam, kitId: kit.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _IconTile(icon: kitIcon(kit.id), color: C.kit, size: 32),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isEmpty ? kit.name(st.lang) : name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, h: 1.15)),
              Text(decks.length == 1 ? s.t('ess_deck1') : s.f('ess_decks', {'n': decks.length}), style: tiny),
            ]),
          ),
        ]),
        if (badge != KitBadge.start) ...[const SizedBox(height: 4), FittedBox(fit: BoxFit.scaleDown, child: BadgeChip(badge: badge))],
        const Spacer(),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Bar(value: pct, height: 4)),
          const SizedBox(width: 6),
          Text(s.f('ess_pct', {'p': (pct * 100).round()}), style: ts(11.5, w: FontWeight.w800, c: C.kit)),
        ]),
      ]),
    );
  }
}

/// कटे कोने वाला छोटा रंगीन चिह्न-खाना
class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color, this.size = 34});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: size / 4, side: BorderSide(color: color.withValues(alpha: .55))),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withValues(alpha: Duo.light ? .12 : .30), color.withValues(alpha: Duo.light ? .04 : .08)]),
        ),
        child: Icon(icon, color: color, size: size * .58),
      );
}

/// "नए हैं? यहाँ से शुरू करें" — REPORT §2 का 2-हफ़्ते का क्रम (शुरुआत-स्तर)।
/// v0.5.1: सुनहरी पट्टी वाली हेडिंग, "दिन 1–3" तिरछे टैग पर, डेक = तिरछे पतले chip (गोल ActionChip नहीं)।
class StartPlanCard extends StatelessWidget {
  const StartPlanCard({super.key, required this.exam, required this.cat});
  final String exam;
  final EssentialsCatalog cat;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return OpCard(
      key: const ValueKey('ess_start_plan'),
      edge: C.kit.withValues(alpha: .7),
      pad: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GoldStrip(s.t('ess_start_t'), icon: Icons.flag_rounded, size: 15),
        const SizedBox(height: 4),
        Text(s.t('ess_start_s'), style: tiny.copyWith(color: C.muted)),
        for (final (pi, p) in cat.plan.indexed) ...[
          const SizedBox(height: 10),
          // Day 1/2/3: छूने पर खुलें-बंद (पहला दिन खुला; पूरा हो चुका दिन अपने-आप बंद)
          OpenBuilder(
            key: ValueKey('plan_day_${p.days}'),
            initial: pi == cat.plan.indexWhere((q) => !q.deckIds.every((id) => cat.deck(id) == null || deckDone(st, cat.deck(id)!))).clamp(0, cat.plan.length - 1),
            builder: (context, open, setOpen) {
              final ds = [for (final id in p.deckIds) ?cat.deck(id)];
              final nDone = ds.where((d) => deckDone(st, d)).length;
              final all = ds.isNotEmpty && nDone == ds.length;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setOpen(!open),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Row(children: [
                      OpTag(s.f('ess_days', {'d': p.days}), fg: all ? G.green : C.kit, icon: all ? Icons.check_circle_rounded : Icons.calendar_today_rounded, size: 12.5),
                      const SizedBox(width: 8),
                      Text('$nDone/${ds.length}', style: numStyle(12.5, color: all ? G.green : C.muted)),
                      const SizedBox(width: 8),
                      Expanded(child: Container(height: 1, color: (all ? G.green : C.kit).withValues(alpha: .3))),
                      const SizedBox(width: 6),
                      DropArrow(open: open, color: all ? G.green : C.kit, size: 24),
                    ]),
                  ),
                ),
                if (open) ...[
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final d in ds) _PlanChip(d: d, done: deckDone(st, d), onTap: () => Navigator.push(context, page(DeckScreen(exam: exam, deckId: d.id)))),
                  ]),
                ],
              ]);
            },
          ),
        ],
      ]),
    );
  }
}

class _PlanChip extends StatelessWidget {
  const _PlanChip({required this.d, required this.done, required this.onTap});
  final EssDeck d;
  final bool done;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final lang = AppScope.of(context).lang;
    final shape = SlantBorder(slant: 7, side: BorderSide(color: done ? G.green.withValues(alpha: .9) : G.green.withValues(alpha: .3), width: 1.2));
    return Semantics(
      button: true,
      label: d.title(lang),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            heightFactor: 1,
            widthFactor: 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: ShapeDecoration(
                shape: shape,
                gradient: LinearGradient(colors: done ? [G.green.withValues(alpha: Duo.light ? .16 : .42), const Duo(0xFF0E2A1C, 0xFFE4F6ED)] : [G.green.withValues(alpha: .12), G.s1]),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 17, color: done ? G.green : C.faint),
                const SizedBox(width: 6),
                Flexible(child: Text(d.title(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w700, h: 1.2))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

bool deckDone(AppState st, EssDeck d) => st.ess.deckComplete(d.id) || deckPakka(d, st.ess.state) >= 1;

class KitScreen extends StatelessWidget {
  const KitScreen({super.key, required this.exam, required this.kitId});
  final String exam, kitId;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final cat = st.repo.essentialsIfLoaded(exam);
    final kit = cat.kit(kitId)!;
    final decks = cat.decksOf(kitId);
    final pct = st.ess.kitProgress(decks);
    final badge = kitBadge(decks, st.ess.state);
    return Scaffold(
      appBar: AppBar(title: Text(kit.name(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
        OpCard(
          edge: C.kit.withValues(alpha: .6),
          pad: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            _IconTile(icon: kitIcon(kitId), color: C.kit, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(s.f('ess_pct', {'p': (pct * 100).round()}), style: numStyle(17, color: C.kit)),
                  const Spacer(),
                  BadgeChip(badge: badge),
                ]),
                const SizedBox(height: 5),
                Bar(value: pct, height: 5),
                const SizedBox(height: 4),
                Text(s.t('ess_badge_rule'), maxLines: 2, overflow: TextOverflow.ellipsis, style: tiny),
              ]),
            ),
          ]),
        ),
        for (final l in KitLevel.values)
          if (decks.any((d) => d.level == l)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
              child: StripRow(
                s.t('lvl_${l.name}'),
                size: 15,
                trailing: OpTag(levelPriceLabel(st, l), fg: KitPrices.price(l) == 0 ? C.greenText : C.gold, icon: KitPrices.price(l) == 0 ? Icons.lock_open_rounded : Icons.monetization_on_rounded),
              ),
            ),
            for (final d in decks.where((d) => d.level == l)) ...[_DeckRow(exam: exam, d: d), const SizedBox(height: 6)],
          ],
      ]),
    );
  }
}

/// v0.5.1: कम ऊँची (≈52dp) कटे-कोने वाली डेक-पट्टी — चिह्न, नाम, एक पंक्ति में गिनती + पतली पट्टी + %
class _DeckRow extends StatelessWidget {
  const _DeckRow({required this.exam, required this.d});
  final String exam;
  final EssDeck d;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final p = st.ess.deckProgress(d.id);
    final complete = deckDone(st, d);
    final today = st.ess.today;
    final due = d.cards.where((c) => st.ess.state(c.id) != null && isDue(st.ess.state(c.id), today) && st.ess.state(c.id)!.pakka == false).length;
    return OpCard(
      key: ValueKey('deck_${d.id}'),
      edge: complete ? G.green.withValues(alpha: .8) : C.kit.withValues(alpha: .35),
      fill: complete
          ? LinearGradient(colors: [G.green.withValues(alpha: Duo.light ? .14 : .34), const Duo(0xFF0E2A1C, 0xFFE4F6ED)])
          : LinearGradient(colors: [G.green.withValues(alpha: .13), G.s1], stops: const [0, .7]),
      pad: const EdgeInsets.fromLTRB(10, 7, 8, 7),
      onTap: () async {
        if (!st.ess.canOpen(d.kit, d.level)) {
          final ok = await confirm(context, s.f('ess_unlock_q', {'n': KitPrices.price(d.level)}), s.t('ess_unlock_b'), s.t('ess_unlock'));
          if (!ok || !st.ess.unlock(d.kit, d.level)) return;
        }
        if (context.mounted) Navigator.push(context, page(DeckScreen(exam: exam, deckId: d.id)));
      },
      child: Row(children: [
        _IconTile(icon: d.isTable ? Icons.table_chart_rounded : Icons.style_rounded, color: complete ? G.green : C.kit, size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.title(st.lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, h: 1.2)),
            const SizedBox(height: 3),
            Row(children: [
              Text(s.f('ess_cards', {'n': d.cards.length}), style: tiny),
              if (due > 0) ...[const SizedBox(width: 6), Text(s.f('ess_due', {'n': due}), style: ts(11.5, w: FontWeight.w700, c: C.orange))],
              const SizedBox(width: 8),
              Expanded(child: Bar(value: p, height: 4)),
              const SizedBox(width: 6),
              Text('${(p * 100).round()}%', style: numStyle(11.5, color: C.kit)),
            ]),
          ]),
        ),
        const SizedBox(width: 4),
        // ✔ बिंदी: तीनों काम होने पर हरी (भरी), वरना फीकी खाली
        Icon(complete ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, key: ValueKey('deck_dot_${d.id}'), color: complete ? G.green : C.faint, size: 22),
      ]),
    );
  }
}

/// डेक की जानकारी-पंक्ति: स्रोत · जाँचा (तारीख़) · "तारीख़ जाँचें"
class DeckInfoLine extends StatelessWidget {
  const DeckInfoLine({super.key, required this.d});
  final EssDeck d;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      // समीक्षा 12 🔴1: डेवलपर-पंक्ति ("tools/build_maths.py…") छात्र को कभी नहीं; अपनी जाँच = छोटा बैज
      if (d.alfaChecked)
        OpTag(s.t('f12_alfa_checked'), key: const ValueKey('ess_alfa_checked'), fg: C.green, icon: Icons.verified_rounded)
      else if (d.studentSrcIn(s.lang) case final src?)
        Text(s.f('ess_source', {'s': src}), style: tiny),
      if (d.checkedOn != null) Text(s.f('ess_checked', {'d': d.checkedOn!}), style: tiny),
      if (d.hasChangeable) Tag(s.t('ess_check_date'), color: C.orange, bg: C.orangeBg, icon: Icons.event_rounded),
    ]);
  }
}

class DeckScreen extends StatelessWidget {
  const DeckScreen({super.key, required this.exam, required this.deckId});
  final String exam, deckId;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = st.repo.essentialsIfLoaded(exam).deck(deckId)!;
    final p = st.ess.deckProgress(d.id);
    final pakka = d.cards.where((c) => st.ess.state(c.id)?.pakka == true).length;
    final why = st.lang == 'en' ? d.whyEn : d.why; // अंग्रेज़ी न हो तो English में हिंदी वाक्य नहीं
    // v0.5.1 (निदेशक: "सीखें / फ़्लैश कार्ड / तेज़ परीक्षा के हॉरिज़ॉन्टल कार्ड ओल्ड मॉडल में"): पतले (≈56dp) कटे-कोने वाले
    // कार्ड, बाएँ क्रम-अंक का रंगीन खाना, हर काम का अपना रंग, दाएँ तिरछा "▶"
    Widget step(int n, IconData icon, String key, Color color, VoidCallback onTap, int bit) {
      final done = st.ess.hasStep(d.id, bit);
      if (done) color = G.green;
      return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OpCard(
            key: ValueKey('deck_step_$key'),
            onTap: onTap,
            edge: color.withValues(alpha: .65),
            edgeWidth: 1.4,
            fill: LinearGradient(colors: [color.withValues(alpha: Duo.light ? .13 : (done ? .34 : .16)), G.s1], stops: const [0, .6]),
            pad: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(children: [
              _IconTile(icon: icon, color: color, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('$n. ${s.t('ess_$key')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15.5, w: FontWeight.w800, h: 1.15)),
                  Text(s.t('essx_${key}_s'), maxLines: 1, overflow: TextOverflow.ellipsis, style: tiny.copyWith(color: C.muted)),
                ]),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: ShapeDecoration(shape: const SlantBorder(slant: 6), color: color),
                child: Icon(done ? Icons.check_rounded : Icons.play_arrow_rounded, size: 18, color: G.onFill(color)),
              ),
            ]),
          ),
        );
    }
    return Scaffold(
      appBar: AppBar(title: Text(d.title(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
        if (why != null)
          OpCard(
            edge: C.kit.withValues(alpha: .45),
            pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.tips_and_updates_rounded, color: C.kit, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(why, style: ts(14, h: 1.4))),
            ]),
          ),
        const SizedBox(height: 6),
        DeckInfoLine(d: d),
        const SizedBox(height: 10),
        Row(children: [
          OpTag(s.f('ess_steps_n', {'n': st.ess.deckComplete(d.id) ? 3 : st.ess.stepsDone(d.id)}), fg: st.ess.deckComplete(d.id) ? G.green : C.kit, icon: Icons.task_alt_rounded, size: 12.5),
          const SizedBox(width: 10),
          Expanded(child: Bar(value: p, height: 5)),
        ]),
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerLeft, child: OpTag(s.f('ess_pakka_n', {'n': pakka, 't': d.cards.length}), fg: C.muted, icon: Icons.verified_rounded, size: 12)),
        const SizedBox(height: 12),
        Padding(padding: const EdgeInsets.only(bottom: 8), child: GoldStrip(s.t('essx_steps'), icon: Icons.touch_app_rounded, size: 15)),
        step(1, Icons.table_chart_rounded, 'learn', C.kit, () => Navigator.push(context, page(LearnScreen(exam: exam, deckId: d.id))), EssentialsStore.stepLearn),
        step(2, Icons.style_rounded, 'flash', G.cyan, () => Navigator.push(context, page(FlashcardScreen(exam: exam, deckId: d.id))), EssentialsStore.stepFlash),
        // तेज़ परीक्षा = खेल (प्रश्न-बारिश, याद-कार्ड का छोटा timer) — INTEGRATION_v2 §4.6
        step(3, Icons.bolt_rounded, 'test', G.orange, () => openEssQuickGame(context, d), EssentialsStore.stepTest),
      ]),
    );
  }
}

// ------------------------------------------------------------ 1. सीखें (तालिका)

/// समूह-टैग ("table-7") से खंड; नहीं तो एक ही तालिका
List<(String?, List<EssCard>)> learnGroups(EssDeck d) {
  final re = RegExp(r'^[a-z]+-(\d+)$');
  final all = d.cards.every((c) => c.tags.length > 1 && re.hasMatch(c.tags[1]));
  if (!all) return [(null, d.cards)];
  final out = <String, List<EssCard>>{};
  for (final c in d.cards) {
    out.putIfAbsent(c.tags[1], () => []).add(c);
  }
  return [for (final e in out.entries) (e.key, e.value)];
}

/// स्क्रीन [after] तक खुली रहे तो [onFire] (एक बार) — "सीखें" पन्ना देख लिया गिनने के लिए
class _AfterOpen extends StatefulWidget {
  const _AfterOpen({required this.after, required this.onFire, required this.child});
  final Duration after;
  final VoidCallback onFire;
  final Widget child;
  @override
  State<_AfterOpen> createState() => _AfterOpenState();
}

class _AfterOpenState extends State<_AfterOpen> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer(widget.after, widget.onFire);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, required this.exam, required this.deckId});
  final String exam, deckId;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = st.repo.essentialsIfLoaded(exam).deck(deckId)!;
    final lang = st.lang;
    final groups = learnGroups(d);
    // छोटे दो-कॉलम खंड (जैसे पहाड़े): चौड़ाई के हिसाब से 2 प्रति पंक्ति
    final compact = groups.length > 1 && groups.every((g) => g.$2.every((c) => c.front(lang).length <= 10 && c.back(lang).length <= 8));
    Widget rowOf(EssCard c, {bool dense = false}) {
      final ch = c.changeable;
      return Container(
        padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 14, vertical: dense ? 6 : 10),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: dense ? 5 : 6, child: Text(c.front(lang), style: TextStyle(fontSize: dense ? 14.5 : 15, height: 1.35))),
          const SizedBox(width: 8),
          Expanded(
            flex: dense ? 3 : 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(c.back(lang),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: dense ? 15 : 15, fontWeight: FontWeight.w800, color: ch ? C.orange : C.kit, height: 1.35)),
              if (ch) Text(s.t('ess_check_date'), style: const TextStyle(fontSize: 11, color: C.orange)),
            ]),
          ),
        ]),
      );
    }

    // v0.5.1: पहाड़ा-तालिका वही, बस डिब्बा कटे-कोने वाला (बाकी पन्नों जैसा)
    Widget block(String? title, List<EssCard> cards, {bool dense = false}) => Container(
          decoration: ShapeDecoration(
            shape: ChamferShape(cut: 10, side: BorderSide(color: C.kit.withValues(alpha: .35), width: 1.2)),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null)
              Container(
                decoration: BoxDecoration(gradient: LinearGradient(colors: [C.kit.withValues(alpha: .30), C.kit.withValues(alpha: .06)])),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.kit)),
              ),
            for (final c in cards) rowOf(c, dense: dense),
          ]),
        );
    String? groupTitle(String? tag, List<EssCard> cards) {
      if (tag == null) return null;
      final n = RegExp(r'(\d+)$').firstMatch(tag)?.group(1);
      final word = cards.first.tags.first;
      return lang == 'en' && tag.startsWith('table') ? 'Table of $n' : '$word $n';
    }

    return _AfterOpen(
      after: const Duration(seconds: 6),
      onFire: () => st.ess.markStep(d.id, EssentialsStore.stepLearn),
      child: Scaffold(
      appBar: AppBar(title: Text('${s.t('ess_learn')} · ${d.title(lang)}', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: StudyZone(
        kind: KitPrices.studyZoneKind,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          DeckInfoLine(d: d),
          const SizedBox(height: 10),
          if (compact)
            LayoutBuilder(builder: (context, bc) {
              final w = (bc.maxWidth - 10) / 2;
              return Wrap(spacing: 10, runSpacing: 10, children: [
                for (final g in groups) SizedBox(width: w, child: block(groupTitle(g.$1, g.$2), g.$2, dense: true)),
              ]);
            })
          else
            for (final g in groups) ...[block(groupTitle(g.$1, g.$2), g.$2), const SizedBox(height: 10)],
          const SizedBox(height: 12),
          PrimaryButton(
            label: s.t('ess_flash'),
            icon: Icons.style_rounded,
            onPressed: () => Navigator.pushReplacement(context, page(FlashcardScreen(exam: exam, deckId: deckId))),
          ),
        ]),
      ),
    ),
    );
  }
}

// ------------------------------------------------------------ 2. फ़्लैशकार्ड

class FlashcardScreen extends StatefulWidget {
  const FlashcardScreen({super.key, required this.exam, required this.deckId, this.size = 20});
  final String exam, deckId;
  final int size;
  @override
  State<FlashcardScreen> createState() => FlashcardScreenState();
}

/// v0.5.1 (निदेशक: "फ़्लैश कार्ड एकदम बेकार-सा, सिंपल है। कोई इफ़ेक्ट्स नहीं। कोई म्यूज़िक नहीं"):
/// असली 3D पलट (perspective), याद था = हरी / नहीं = लाल चमक, रंग बदलती प्रगति-रेखा, "लगातार n" लड़ी, और शांत
/// एकाग्रता-संगीत (MusicStyle.focus, code से बना — कोई फ़ाइल नहीं): पन्ना खुलते ही, छोड़ते ही बंद; 🎵 बटन (याद रहता है)।
class FlashcardScreenState extends State<FlashcardScreen> with TickerProviderStateMixin {
  late final AppState st = AppScope.read(context);
  late final EssDeck d = st.repo.essentialsIfLoaded(widget.exam).deck(widget.deckId)!;
  late final List<EssCard> cards = studyOrder(d, st.ess.state, st.ess.today).take(widget.size).toList();
  int i = 0;
  int right = 0, newPakka = 0, coins = 0, streak = 0;
  late final AnimationController _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  Color _glowColor = C.green;

  bool get flipped => _flip.value >= .5;
  bool get musicOn => st.arcade.progress.studyMusicOn;

  bool _wasFlipped = false;

  @override
  void initState() {
    super.initState();
    // पलटने का एनिमेशन चलते समय बाहरी build() दोबारा नहीं चलता था (केवल कार्ड का AnimatedBuilder चलता था), इसलिए
    // निचला बटन "उत्तर देखें" ही रहता था और "याद है / याद नहीं" कभी नहीं आते थे — आधा पलटते ही पूरा पन्ना ताज़ा करो
    _flip.addListener(() {
      final f = flipped;
      if (f != _wasFlipped) {
        _wasFlipped = f;
        if (mounted) setState(() {});
      }
    });
    _startMusic();
  }

  void _startMusic() {
    if (musicOn) unawaited(appGameMusic(st).start(MusicStyle.focus, owner: this));
  }

  void toggleMusic() {
    final p = st.arcade.progress..studyMusicOn = !musicOn;
    st.arcade.setProgress(p);
    musicOn ? _startMusic() : appGameMusic(st).stop(owner: this);
    setState(() {});
  }

  @override
  void dispose() {
    appGameMusic(st).stop(owner: this);
    _flip.dispose();
    _glow.dispose();
    super.dispose();
  }

  void flip() {
    if (GfxScope.still(context)) {
      _flip.value = flipped ? 0 : 1;
      setState(() {});
    } else {
      flipped ? _flip.reverse() : _flip.forward();
    }
  }

  void answer(bool remembered) {
    final r = st.ess.record(d, cards[i], remembered);
    _glowColor = remembered ? C.green : C.red;
    if (!GfxScope.still(context)) _glow.forward(from: 0);
    setState(() {
      if (remembered) {
        right++;
        streak++;
      } else {
        streak = 0;
      }
      if (r.newPakka) {
        newPakka++;
        coins += KitPrices.cardPakka;
      }
      if (r.deckDone) coins += KitPrices.deckPakka;
      i++;
      _flip.value = 0;
    });
    // तीनों कामों में से "फ़्लैश कार्ड" पूरा (सारे कार्ड एक बार पलटे)
    if (i >= cards.length) st.ess.markStep(d.id, EssentialsStore.stepFlash);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final lang = st.lang;
    final done = i >= cards.length;
    return Scaffold(
      appBar: AppBar(
        title: Text('${s.t('ess_flash')} · ${d.title(lang)}', maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            key: const ValueKey('ess_music'),
            tooltip: s.t(musicOn ? 'essx_music_on' : 'essx_music_off'),
            icon: Icon(musicOn ? Icons.music_note_rounded : Icons.music_off_rounded, color: musicOn ? C.gold : C.muted),
            onPressed: toggleMusic,
          ),
        ],
      ),
      body: StudyZone(
        kind: KitPrices.studyZoneKind,
        child: done
            ? _Summary(title: s.t('ess_done_t'), line: s.f('ess_done_s', {'r': right, 't': cards.length, 'n': newPakka, 'c': coins}), deckDone: st.ess.decksDone.contains(d.id))
            : LayoutBuilder(
                builder: (context, box) => ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 20), children: [
                  Row(children: [
                    Flexible(flex: 3, child: Align(alignment: Alignment.centerLeft, child: GoldStrip(s.f('essx_card', {'i': i + 1, 'n': cards.length}), icon: Icons.style_rounded, size: 14.5, maxLines: 1))),
                    const SizedBox(width: 6),
                    if (streak >= 2) ...[
                      Flexible(flex: 2, child: OpTag(s.f('essx_streak', {'n': streak}), fg: C.orange, icon: Icons.local_fire_department_rounded)),
                      const SizedBox(width: 6),
                    ],
                    Flexible(flex: 2, child: OpTag(s.f('essx_known', {'n': right}), fg: C.green, icon: Icons.check_rounded)),
                  ]),
                  const SizedBox(height: 8),
                  _GradedBar(value: (i + (flipped ? 1 : .5)) / cards.length),
                  const SizedBox(height: 12),
                  GestureDetector(
                    key: const ValueKey('flashcard'),
                    behavior: HitTestBehavior.opaque,
                    onTap: flip,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_flip, _glow]),
                      builder: (_, _) {
                        final a = Curves.easeInOutCubic.transform(_flip.value) * pi;
                        final back = a > pi / 2;
                        final g = _glow.isAnimating ? 1 - _glow.value : 0.0;
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .0012)
                            ..rotateY(back ? a - pi : a),
                          child: _CardFace(
                            key: ValueKey('$i-$back'),
                            card: cards[i],
                            back: back,
                            lang: lang,
                            glow: g,
                            glowColor: _glowColor,
                            height: (box.maxHeight * .5).clamp(220.0, 320.0),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!flipped)
                    TonalBtn(s.t('ess_show'), key: const ValueKey('ess_show'), color: G.cyan, icon: Icons.flip_rounded, onPressed: flip)
                  else
                    Row(children: [
                      Expanded(child: _AnsBtn(key: const ValueKey('ess_forgot'), label: s.t('ess_forgot'), icon: Icons.close_rounded, danger: true, onTap: () => answer(false))),
                      const SizedBox(width: 10),
                      Expanded(child: _AnsBtn(key: const ValueKey('ess_remembered'), label: s.t('ess_remembered'), icon: Icons.check_rounded, danger: false, onTap: () => answer(true))),
                    ]),
                  const SizedBox(height: 10),
                  Text(s.t('ess_leitner_help'), style: tiny, textAlign: TextAlign.center),
                ]),
              ),
      ),
    );
  }
}

/// रंग बदलती (लाल → हरा → आसमानी) पतली प्रगति-रेखा
class _GradedBar extends StatelessWidget {
  const _GradedBar({required this.value});
  final double value;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 7,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: C.hi.withValues(alpha: .08))),
            FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: ProgressHue.gradient(value)))),
            ),
          ]),
        ),
      );
}

class _CardFace extends StatelessWidget {
  const _CardFace({super.key, required this.card, required this.back, required this.lang, this.glow = 0, this.glowColor = C.green, this.height = 260});
  final EssCard card;
  final bool back;
  final String lang;
  final double glow, height;
  final Color glowColor;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final st = AppScope.of(context).ess.state(card.id);
    final c = back ? C.kit : G.cyan;
    final edge = glow > 0 ? Color.lerp(c, glowColor, glow)! : c.withValues(alpha: back ? 1 : .7);
    return Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: 18, side: BorderSide(color: edge, width: 1.8 + glow * 2)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: back ? [C.tint(C.kit, .28), const Duo(0xFF0B1418, 0xFFFFFDF6)] : const [Duo(0xFF1B2246, 0xFFF4EBD3), Duo(0xFF0D1122, 0xFFFFFDF6)],
        ),
        shadows: [
          BoxShadow(color: Color.lerp(c, Colors.black, .78)!, offset: const Offset(0, 7)),
          if (glow > 0) BoxShadow(color: glowColor.withValues(alpha: .55 * glow), blurRadius: 26, spreadRadius: 3),
        ],
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(children: [
          if (st?.pakka == true) OpTag(s.t('badge_pakka'), fg: C.kit, icon: Icons.verified_rounded),
          const Spacer(),
          if (card.changeable) Flexible(child: OpTag(s.t('ess_check_date'), fg: C.orange, icon: Icons.event_rounded)),
        ]),
        const SizedBox(height: 18),
        Text(back ? card.back(lang) : card.front(lang),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: back ? 26 : 26, fontWeight: FontWeight.w800, color: back ? C.kit : C.text, height: 1.35)),
        if (back) ...[
          const SizedBox(height: 10),
          Text(card.front(lang), textAlign: TextAlign.center, style: small),
        ],
        const SizedBox(height: 18),
        if (!back)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.touch_app_rounded, size: 16, color: G.cyan.withValues(alpha: .8)),
            const SizedBox(width: 6),
            Text(s.t('ess_tap_flip'), style: tiny),
          ]),
      ]),
    );
  }
}

/// तिरछे आयताकार उत्तर-बटन: नहीं = लाल (ग़लती), हाँ = हरा
class _AnsBtn extends StatelessWidget {
  const _AnsBtn({super.key, required this.label, required this.icon, required this.danger, required this.onTap});
  final String label;
  final IconData icon;
  final bool danger;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OpBtn(
        label: label,
        icon: icon,
        kind: danger ? OpBtnKind.danger : OpBtnKind.accent,
        color: danger ? null : const Color(0xFF16A34A),
        height: 44,
        fontSize: 14.5,
        maxLines: 2,
        onTap: onTap,
      );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.title, required this.line, required this.deckDone});
  final String title, line;
  final bool deckDone;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return ListView(padding: const EdgeInsets.all(20), children: [
      const SizedBox(height: 20),
      OpCard(
        edge: C.kit.withValues(alpha: .7),
        glow: true,
        pad: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(children: [
          const Icon(Icons.celebration_rounded, size: 46, color: C.kit),
          const SizedBox(height: 8),
          Text(title, style: h2, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(line, style: body, textAlign: TextAlign.center),
          if (deckDone) ...[
            const SizedBox(height: 8),
            OpTag(s.f('ess_deck_done', {'c': KitPrices.deckPakka}), fg: C.gold, icon: Icons.monetization_on_rounded, size: 13),
          ],
        ]),
      ),
      const SizedBox(height: 18),
      PrimaryButton(label: s.t('done'), onPressed: () => Navigator.pop(context)),
    ]);
  }
}

// ------------------------------------------------------------ 3. तेज़ परीक्षा

/// Essentials तेज़-परीक्षा खेल-मोड में: वही 10 कार्ड (buildQuiz — कमज़ोर/बाक़ी पहले, वही ग़लत विकल्प), याद-कार्ड
/// (`recall`) = छोटा timer (8 से → 3 से), परीक्षा-गति नहीं। हर उत्तर → `ess.record` (Leitner, नया पक्का कार्ड
/// +1 सिक्का एक बार, पूरा डेक +20 एक बार — arcadeHooks)। पढ़ाई-समय: खेल खुला रहने तक StudyTracker (StudyZone जैसा)।
Future<void> openEssQuickGame(BuildContext context, EssDeck d, {int size = 10, int? seed}) async {
  final st = AppScope.read(context);
  final lang = st.lang;
  final items = buildQuiz(d, lang, Random(seed ?? st.now.millisecondsSinceEpoch), st.ess.state, st.ess.today, n: size);
  if (items.length < 2) {
    toast(context, st.s.t('no_questions'));
    return;
  }
  final qs = [
    for (final it in items)
      PracticeQuestion(
        id: it.card.id,
        textHi: it.card.front(lang),
        textEn: it.card.front(lang),
        optionsHi: it.options,
        optionsEn: it.options,
        answer: it.answer,
        subject: d.kit.replaceAll('-essential-kit', ''),
        recall: true,
      ),
  ];
  st.tracker.enter(KitPrices.studyZoneKind);
  int seenNow() => d.cards.fold(0, (a, c) => a + (st.ess.state(c.id)?.seen ?? 0));
  final seenBefore = seenNow();
  try {
    await GamePractice.opener(
      context,
      config: arcadeConfig(context, st, essDeck: d),
      // दौर 2 (साझा MCQ-सेटअप): पहले `typeIds` नहीं दिया जाता था, इसलिए Essentials की तेज़ परीक्षा के सेटअप में
      // "किस तरह के प्रश्न?" का खंड ही नहीं बनता (practice.dart: `if (r.typeIds != null …)`) — बाकी हर MCQ से अलग।
      request: PracticeRequest(
        id: 'ess:${d.id}',
        titleHi: d.title('hi'),
        titleEn: d.title('en'),
        questions: qs,
        musicStyle: MusicStyle.chase,
        typeIds: kCommissionQTypes,
        hideEmptyTypes: true, // पहाड़ों जैसे डेक में कथन/सुमेलन आदि लागू ही नहीं: "जल्द" वाली पंक्तियाँ नहीं
      ),
    );
  } finally {
    st.tracker.exit(KitPrices.studyZoneKind);
    // तेज़ परीक्षा "की गई" = कम से कम 5 (या सारे) कार्ड का जवाब दिया
    if (seenNow() - seenBefore >= min(5, items.length)) st.ess.markStep(d.id, EssentialsStore.stepTest);
  }
}

class QuickTestScreen extends StatefulWidget {
  const QuickTestScreen({super.key, required this.exam, required this.deckId, this.size = 10, this.secondsPerQ = 15, this.seed});
  final String exam, deckId;
  final int size, secondsPerQ;
  final int? seed;
  @override
  State<QuickTestScreen> createState() => QuickTestScreenState();
}

class QuickTestScreenState extends State<QuickTestScreen> {
  late final AppState st = AppScope.read(context);
  late final EssDeck d = st.repo.essentialsIfLoaded(widget.exam).deck(widget.deckId)!;
  late final List<EssQuizItem> items =
      buildQuiz(d, st.lang, Random(widget.seed ?? st.now.millisecondsSinceEpoch), st.ess.state, st.ess.today, n: widget.size);
  int i = 0, right = 0, newPakka = 0, coins = 0;
  int? picked;
  late int left = widget.secondsPerQ;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || picked != null || i >= items.length) return;
      setState(() => left--);
      if (left <= 0) pick(-1); // समय ख़त्म = ग़लत
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void pick(int k) {
    if (picked != null || i >= items.length) return;
    final it = items[i];
    final ok = k == it.answer;
    final r = st.ess.record(d, it.card, ok);
    setState(() {
      picked = k;
      if (ok) right++;
      if (r.newPakka) {
        newPakka++;
        coins += KitPrices.cardPakka;
      }
      if (r.deckDone) coins += KitPrices.deckPakka;
    });
    if (i >= items.length - 1) st.ess.markStep(d.id, EssentialsStore.stepTest);
  }

  void next() => setState(() {
        i++;
        picked = null;
        left = widget.secondsPerQ;
      });

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final lang = st.lang;
    final done = i >= items.length;
    return Scaffold(
      appBar: AppBar(title: Text('${s.t('ess_test')} · ${d.title(lang)}', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: StudyZone(
        kind: KitPrices.studyZoneKind,
        child: done
            ? _Summary(title: s.f('ess_score', {'n': right, 't': items.length}), line: s.f('ess_done_s', {'r': right, 't': items.length, 'n': newPakka, 'c': coins}), deckDone: st.ess.decksDone.contains(d.id))
            : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                Row(children: [
                  Text('${i + 1}/${items.length}', style: numStyle(15, color: C.kit)),
                  const SizedBox(width: 12),
                  Expanded(child: Bar(value: (i + 1) / items.length, height: 6)),
                  const SizedBox(width: 12),
                  Icon(Icons.timer_rounded, size: 18, color: left <= 5 ? C.red : C.muted),
                  const SizedBox(width: 4),
                  Text(s.f('ess_time', {'s': max(0, left)}), style: numStyle(14, color: left <= 5 ? C.red : C.text)),
                ]),
                const SizedBox(height: 18),
                Box(
                  padding: const EdgeInsets.all(18),
                  child: Column(children: [
                    if (items[i].card.changeable) Align(alignment: Alignment.centerRight, child: Tag(s.t('ess_check_date'), color: C.orange, bg: C.orangeBg)),
                    Text(items[i].card.front(lang), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.4)),
                  ]),
                ),
                const SizedBox(height: 16),
                for (var k = 0; k < items[i].options.length; k++) ...[
                  _Opt(
                    key: ValueKey('ess_opt_$k'),
                    text: items[i].options[k],
                    state: picked == null ? 0 : (k == items[i].answer ? 1 : (k == picked ? 2 : 0)),
                    onTap: () => pick(k),
                  ),
                  const SizedBox(height: 10),
                ],
                if (picked != null) ...[
                  const SizedBox(height: 6),
                  PrimaryButton(label: s.t('next'), onPressed: next),
                ],
              ]),
      ),
    );
  }
}

class _Opt extends StatelessWidget {
  const _Opt({super.key, required this.text, required this.state, required this.onTap});
  final String text;
  final int state; // 0 सामान्य · 1 सही · 2 ग़लत
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (state) {
      1 => (C.greenBg, C.green, C.greenText),
      2 => (C.redBg, C.red, C.redText),
      _ => (C.card, C.line, C.text),
    };
    return Box(
      onTap: onTap,
      color: bg,
      border: border,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg, height: 1.35)),
      ),
    );
  }
}
