import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show PracticeQuestion, PracticeRequest;

import '../content/essentials.dart';
import '../core/app_state.dart';
import '../engine/leitner.dart';
import '../engine/qfilter.dart';
import '../widgets/common.dart';
import '../widgets/study_zone.dart';
import 'arcade.dart' show arcadeConfig;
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
  @override
  Widget build(BuildContext context) {
    final c = badgeColor(badge);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(999), border: Border.all(color: c.withValues(alpha: .5))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(badgeIcon(badge), size: 14, color: c),
        const SizedBox(width: 4),
        Text(AppScope.of(context).s.t(badgeKey(badge)), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c)),
      ]),
    );
  }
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
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        // v0.3.6: परिचय अपने डिब्बे में
        InfoBox(
          tone: C.kit,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('ess_tag'), style: const TextStyle(fontSize: 16, color: C.kit, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(s.t('ess_help'), style: small),
          ]),
        ),
        const SizedBox(height: 12),
        if (st.level == StudentLevel.beginner && cat.plan.isNotEmpty) ...[StartPlanCard(exam: exam, cat: cat), const SizedBox(height: 14)],
        // दो-दो की पंक्तियाँ, एक पंक्ति के दोनों डिब्बे बराबर ऊँचे (पहले नाम 1/2 पंक्ति होने से ऊबड़-खाबड़)
        for (var i = 0; i < cat.kits.length; i += 2)
          Padding(
            padding: EdgeInsets.only(bottom: i + 2 < cat.kits.length ? 10 : 0),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: KitTile(exam: exam, kit: cat.kits[i])),
                const SizedBox(width: 10),
                Expanded(child: i + 1 < cat.kits.length ? KitTile(exam: exam, kit: cat.kits[i + 1]) : const SizedBox()),
              ]),
            ),
          ),
        const SizedBox(height: 14),
        InfoBox(child: Text(s.f('ess_coins_rule', {'c': KitPrices.cardPakka, 'd': KitPrices.deckPakka}), style: tiny, textAlign: TextAlign.center)),
      ]),
    );
  }
}

class KitTile extends StatelessWidget {
  const KitTile({super.key, required this.exam, required this.kit});
  final String exam;
  final EssKit kit;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final decks = st.repo.essentialsIfLoaded(exam).decksOf(kit.id);
    final pct = kitPakka(decks, st.ess.state);
    final badge = kitBadge(decks, st.ess.state);
    // छोटा डिब्बा (समीक्षा 06): नाम में "Essential Kit" दोहराया नहीं (शीर्ष पर है), "शुरुआत" बिल्ला सब पर एक-सा था
    // इसलिए सिर्फ़ "पक्का/एडवांस" पर दिखे; फालतू ख़ाली ऊँचाई नहीं
    final name = kit.name(st.lang).replaceAll(RegExp(r'\s*(Essential Kit|Essentials?)\s*$', caseSensitive: false), '').trim();
    return Box(
      key: ValueKey('kit_${kit.id}'),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      onTap: () => Navigator.push(context, page(KitScreen(exam: exam, kitId: kit.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: C.kitBg, borderRadius: BorderRadius.circular(9)),
            child: Icon(kitIcon(kit.id), color: C.kit, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isEmpty ? kit.name(st.lang) : name,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.2)),
              Text(decks.length == 1 ? s.t('ess_deck1') : s.f('ess_decks', {'n': decks.length}), style: tiny),
            ]),
          ),
        ]),
        if (badge != KitBadge.start) ...[const SizedBox(height: 6), FittedBox(fit: BoxFit.scaleDown, child: BadgeChip(badge: badge))],
        const Spacer(),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Bar(value: pct, height: 5)),
          const SizedBox(width: 8),
          Text(s.f('ess_pct', {'p': (pct * 100).round()}), style: const TextStyle(fontSize: 12.5, color: C.kit, fontWeight: FontWeight.w700)),
        ]),
      ]),
    );
  }
}

/// "नए हैं? यहाँ से शुरू करें" — REPORT §2 का 2-हफ़्ते का क्रम (शुरुआत-स्तर)
class StartPlanCard extends StatelessWidget {
  const StartPlanCard({super.key, required this.exam, required this.cat});
  final String exam;
  final EssentialsCatalog cat;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Box(
      key: const ValueKey('ess_start_plan'),
      color: C.kitBg,
      border: C.kit,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.flag_rounded, color: C.kit),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('ess_start_t'), style: h3)),
        ]),
        const SizedBox(height: 2),
        Text(s.t('ess_start_s'), style: small),
        for (final p in cat.plan) ...[
          const SizedBox(height: 10),
          Text(s.f('ess_days', {'d': p.days}), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.kit)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final id in p.deckIds)
              if (cat.deck(id) case final d?)
                ActionChip(
                  avatar: Icon(deckDone(st, d) ? Icons.check_circle_rounded : Icons.circle_outlined, size: 16, color: C.kit),
                  label: Text(d.title(st.lang), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  backgroundColor: C.card,
                  side: const BorderSide(color: C.line),
                  onPressed: () => Navigator.push(context, page(DeckScreen(exam: exam, deckId: d.id))),
                ),
          ]),
        ],
      ]),
    );
  }
}

bool deckDone(AppState st, EssDeck d) => st.ess.decksDone.contains(d.id) || deckPakka(d, st.ess.state) >= 1;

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
    final pct = kitPakka(decks, st.ess.state);
    final badge = kitBadge(decks, st.ess.state);
    return Scaffold(
      appBar: AppBar(title: Text(kit.name(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Box(
          child: Row(children: [
            Icon(kitIcon(kitId), color: C.kit, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.f('ess_pct', {'p': (pct * 100).round()}), style: numStyle(20, color: C.kit)),
                const SizedBox(height: 6),
                Bar(value: pct, height: 6),
                const SizedBox(height: 6),
                Text(s.t('ess_badge_rule'), style: tiny),
              ]),
            ),
            const SizedBox(width: 10),
            BadgeChip(badge: badge),
          ]),
        ),
        for (final l in KitLevel.values)
          if (decks.any((d) => d.level == l)) ...[
            SectionTitle(s.t('lvl_${l.name}'), trailing: Text(levelPriceLabel(st, l), style: TextStyle(color: KitPrices.price(l) == 0 ? C.greenText : C.gold, fontWeight: FontWeight.w800))),
            for (final d in decks.where((d) => d.level == l)) ...[_DeckRow(exam: exam, d: d), const SizedBox(height: 8)],
          ],
      ]),
    );
  }
}

class _DeckRow extends StatelessWidget {
  const _DeckRow({required this.exam, required this.d});
  final String exam;
  final EssDeck d;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final p = deckPakka(d, st.ess.state);
    final today = st.ess.today;
    final due = d.cards.where((c) => st.ess.state(c.id) != null && isDue(st.ess.state(c.id), today) && st.ess.state(c.id)!.pakka == false).length;
    return Box(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () async {
        if (!st.ess.canOpen(d.kit, d.level)) {
          final ok = await confirm(context, s.f('ess_unlock_q', {'n': KitPrices.price(d.level)}), s.t('ess_unlock_b'), s.t('ess_unlock'));
          if (!ok || !st.ess.unlock(d.kit, d.level)) return;
        }
        if (context.mounted) Navigator.push(context, page(DeckScreen(exam: exam, deckId: d.id)));
      },
      child: Row(children: [
        Icon(d.isTable ? Icons.table_chart_rounded : Icons.style_rounded, color: C.kit),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.title(st.lang), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.3)),
            const SizedBox(height: 4),
            Row(children: [
              Text(s.f('ess_cards', {'n': d.cards.length}), style: tiny),
              if (due > 0) ...[const SizedBox(width: 8), Text(s.f('ess_due', {'n': due}), style: const TextStyle(fontSize: 12, color: C.orange, fontWeight: FontWeight.w700))],
              const SizedBox(width: 10),
              Expanded(child: Bar(value: p, height: 4)),
              const SizedBox(width: 6),
              Text('${(p * 100).round()}%', style: numStyle(12, color: C.kit)),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: C.muted),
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
      if (d.src != null) Text(s.f('ess_source', {'s': d.src!}), style: tiny),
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
    final p = deckPakka(d, st.ess.state);
    final pakka = d.cards.where((c) => st.ess.state(c.id)?.pakka == true).length;
    final why = st.lang == 'en' && d.whyEn != null ? d.whyEn : d.why;
    Widget step(int n, IconData icon, String key, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Box(
            key: ValueKey('deck_step_$key'),
            onTap: onTap,
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: C.kitBg, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: C.kit),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$n. ${s.t('ess_$key')}', style: h3),
                  Text(s.t('ess_${key}_s'), style: small),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(d.title(st.lang), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        if (why != null)
          Box(
            color: C.kitBg,
            border: const Color(0xFF34421A),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.tips_and_updates_rounded, color: C.kit, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(why, style: const TextStyle(fontSize: 14.5, height: 1.45))),
            ]),
          ),
        const SizedBox(height: 8),
        DeckInfoLine(d: d),
        const SizedBox(height: 14),
        Row(children: [
          Text(s.f('ess_pakka_n', {'n': pakka, 't': d.cards.length}), style: const TextStyle(fontWeight: FontWeight.w800, color: C.kit)),
          const SizedBox(width: 10),
          Expanded(child: Bar(value: p, height: 6)),
        ]),
        const SizedBox(height: 14),
        step(1, Icons.table_chart_rounded, 'learn', () => Navigator.push(context, page(LearnScreen(exam: exam, deckId: d.id)))),
        step(2, Icons.style_rounded, 'flash', () => Navigator.push(context, page(FlashcardScreen(exam: exam, deckId: d.id)))),
        // तेज़ परीक्षा = खेल (प्रश्न-बारिश, याद-कार्ड का छोटा timer) — INTEGRATION_v2 §4.6
        step(3, Icons.timer_rounded, 'test', () => openEssQuickGame(context, d)),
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

    Widget block(String? title, List<EssCard> cards, {bool dense = false}) => Container(
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null)
              Container(
                color: C.kitBg,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

    return Scaffold(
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

class FlashcardScreenState extends State<FlashcardScreen> {
  late final AppState st = AppScope.read(context);
  late final EssDeck d = st.repo.essentialsIfLoaded(widget.exam).deck(widget.deckId)!;
  late final List<EssCard> cards = studyOrder(d, st.ess.state, st.ess.today).take(widget.size).toList();
  int i = 0;
  bool flipped = false;
  int right = 0, newPakka = 0, coins = 0;

  void flip() => setState(() => flipped = !flipped);

  void answer(bool remembered) {
    final r = st.ess.record(d, cards[i], remembered);
    setState(() {
      if (remembered) right++;
      if (r.newPakka) {
        newPakka++;
        coins += KitPrices.cardPakka;
      }
      if (r.deckDone) coins += KitPrices.deckPakka;
      i++;
      flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final lang = st.lang;
    final done = i >= cards.length;
    return Scaffold(
      appBar: AppBar(title: Text('${s.t('ess_flash')} · ${d.title(lang)}', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: StudyZone(
        kind: KitPrices.studyZoneKind,
        child: done
            ? _Summary(title: s.t('ess_done_t'), line: s.f('ess_done_s', {'r': right, 't': cards.length, 'n': newPakka, 'c': coins}), deckDone: st.ess.decksDone.contains(d.id))
            : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                Row(children: [
                  Text('${i + 1}/${cards.length}', style: numStyle(15, color: C.kit)),
                  const SizedBox(width: 12),
                  Expanded(child: Bar(value: (i + 1) / cards.length, height: 6)),
                ]),
                const SizedBox(height: 16),
                GestureDetector(
                  key: const ValueKey('flashcard'),
                  onTap: flip,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _CardFace(key: ValueKey('$i-$flipped'), card: cards[i], back: flipped, lang: lang),
                  ),
                ),
                const SizedBox(height: 16),
                if (!flipped)
                  PrimaryButton(label: s.t('ess_show'), icon: Icons.flip_rounded, outline: true, onPressed: flip)
                else
                  Row(children: [
                    Expanded(
                      child: _AnsBtn(key: const ValueKey('ess_forgot'), label: s.t('ess_forgot'), icon: Icons.close_rounded, color: C.red, onTap: () => answer(false)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AnsBtn(key: const ValueKey('ess_remembered'), label: s.t('ess_remembered'), icon: Icons.check_rounded, color: C.green, onTap: () => answer(true)),
                    ),
                  ]),
                const SizedBox(height: 12),
                Text(s.t('ess_leitner_help'), style: tiny, textAlign: TextAlign.center),
              ]),
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace({super.key, required this.card, required this.back, required this.lang});
  final EssCard card;
  final bool back;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final st = AppScope.of(context).ess.state(card.id);
    return Container(
      constraints: const BoxConstraints(minHeight: 260),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: back ? C.kitBg : C.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: back ? C.kit : C.line, width: back ? 1.5 : 1),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(children: [
          if (st?.pakka == true) Tag(s.t('badge_pakka'), color: C.kit, bg: C.bg, icon: Icons.verified_rounded),
          const Spacer(),
          if (card.changeable) Tag(s.t('ess_check_date'), color: C.orange, bg: C.orangeBg, icon: Icons.event_rounded),
        ]),
        const SizedBox(height: 18),
        Text(back ? card.back(lang) : card.front(lang),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: back ? 24 : 26, fontWeight: FontWeight.w800, color: back ? C.kit : C.text, height: 1.4)),
        if (back) ...[
          const SizedBox(height: 12),
          Text(card.front(lang), textAlign: TextAlign.center, style: small),
        ],
        const SizedBox(height: 18),
        if (!back) Text(s.t('ess_tap_flip'), style: tiny),
      ]),
    );
  }
}

class _AnsBtn extends StatelessWidget {
  const _AnsBtn({super.key, required this.label, required this.icon, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color, width: 1.5),
            backgroundColor: color.withValues(alpha: .10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFamily: 'Mukta'),
          ),
          onPressed: onTap,
          icon: Icon(icon),
          label: Text(label),
        ),
      );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.title, required this.line, required this.deckDone});
  final String title, line;
  final bool deckDone;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 30),
      const Icon(Icons.celebration_rounded, size: 56, color: C.kit),
      const SizedBox(height: 12),
      Text(title, style: h2, textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text(line, style: body, textAlign: TextAlign.center),
      if (deckDone) ...[
        const SizedBox(height: 10),
        Text(s.f('ess_deck_done', {'c': KitPrices.deckPakka}), style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
      ],
      const SizedBox(height: 24),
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
  try {
    await GamePractice.opener(
      context,
      config: arcadeConfig(context, st, essDeck: d),
      request: PracticeRequest(id: 'ess:${d.id}', titleHi: d.title('hi'), titleEn: d.title('en'), questions: qs),
    );
  } finally {
    st.tracker.exit(KitPrices.studyZoneKind);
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
