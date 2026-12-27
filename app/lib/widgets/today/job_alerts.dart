// v0.3.6 नई भर्ती का ध्यान-popup (निदेशक, 1 दिसंबर 2026): "आज" से नौकरी हटी, तो हर नई भर्ती जिसके आप योग्य हैं
// (पढ़ाई/आयु से — openJobsFor) ऐप खुलते ही एक बार popup में; अंतिम तिथि ≤3 दिन रह जाए तो एक बार और।
// साझा component widgets/attention_popup.dart (एक समय पर एक; लाइव मैच/onboarding में नहीं — AttentionHost तय करता है)।
// पहली बार (इस version पर) पहले से खुली भर्तियाँ "देखी हुई" मानी जाती हैं — एक साथ 6 popup न आएँ; उनमें से जिनकी
// अंतिम तिथि पास है, वे popup में आती हैं। बाकी सब मेनू → "नौकरी और फ़िज़िकल" में (गिनती के बिल्ले के साथ)।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../content/feeds.dart';
import '../../core/app_state.dart';
import '../../screens/current_affairs.dart' show fmtD;
import '../../screens/jobs.dart';
import '../attention_popup.dart';
import '../common.dart';
import '../gfx/game.dart';

class JobAlerts {
  static const storeKey = 'oprep_job_alerts_v1';

  /// "बस N दिन बचे" वाला दूसरा popup
  static const soonDays = 3;

  /// दोस्तों के न्योतों (10–30) से नीचे
  static const priority = 5;

  /// खुली, योग्य भर्तियाँ देखकर popup कतार में डालें। एक ही भर्ती पर "नई" एक बार, "जल्द बंद" एक बार।
  static void check(AppState st, {AttentionQueue? queue}) {
    if (!st.onboarded) return;
    final q = queue ?? AttentionQueue.instance;
    final open = openJobsFor(st);
    final m = st.store.read(storeKey);
    final seenNew = {...((m?['new'] as List?) ?? const []).cast<String>()};
    final seenSoon = {...((m?['soon'] as List?) ?? const []).cast<String>()};
    final first = m == null;
    var changed = first;
    for (final (j, _) in open) {
      final left = j.daysLeft(st.now);
      final soon = left != null && left <= soonDays;
      if (!seenNew.contains(j.id)) {
        seenNew.add(j.id);
        changed = true;
        if (!first || soon) {
          if (soon) seenSoon.add(j.id);
          q.show(_item(st, j, soon: soon));
        }
      } else if (soon && !seenSoon.contains(j.id)) {
        seenSoon.add(j.id);
        changed = true;
        q.show(_item(st, j, soon: true));
      }
    }
    if (changed) st.store.write(storeKey, {'new': seenNew.toList(), 'soon': seenSoon.toList()});
  }

  static AttentionItem _item(AppState st, Job j, {required bool soon}) {
    final s = st.s;
    final left = j.daysLeft(st.now) ?? 0;
    // गेम-रूप (mockup ②): इसी कार्ड में अभी की सारी खुली भर्तियाँ ⬅ पिछली / अगली ➜ से देखी जा सकती हैं
    final open = openJobsFor(st);
    final list = [...open, if (!open.any((x) => x.$1.id == j.id)) (j, jobFit(j, education: st.profile.education, dob: st.profile.dob))];
    final cur = VacancyCursor(list.indexWhere((x) => x.$1.id == j.id));
    return AttentionItem(
      id: 'job:${j.id}',
      priority: priority,
      accent: C.jobs,
      leading: const HexIcon(Icons.work_rounded, color: C.jobs, size: 52),
      title: soon ? (left == 0 ? s.t('ja_soon_today') : s.f('ja_soon_n', {'n': left})) : s.t('ja_new'),
      body: '${j.title}\n${j.org}',
      primaryLabel: s.t('ja_open'),
      primaryIcon: Icons.open_in_new_rounded,
      onPrimary: (c) => Navigator.push(c, page(JobDetailScreen(job: list[cur.i].$1))),
      linkLabel: s.t('ja_all'),
      onLink: (c) => Navigator.push(c, page(const JobsScreen())),
      closeTooltip: s.t('close'),
      content: (c, close) => VacancyCard(jobs: list, cursor: cur, close: close),
    );
  }
}

/// वैकेंसी कार्ड में अभी कौन-सी भर्ती दिख रही है (popup बंद होने के बाद "पूरी जानकारी" उसी की खुले)
class VacancyCursor {
  VacancyCursor(this.i);
  int i;
}

/// "नई वैकेंसी!" कार्ड (गेम-रूप, निदेशक 19 दिसं 2026 — mockup ②): लाल चमकती पट्टी पर बड़ा शीर्षक · डिब्बा 1 = भर्ती का नाम +
/// पद/योग्यता/आयु chips · डिब्बा 2 = तारीख़ें (अंतिम तिथि लाल, कितने दिन बाकी) + "✔ आप योग्य हैं" · सुनहरा "पूरी जानकारी देखें ▶" ·
/// नीचे तीन बटन ⬅ पिछली | ☰ सभी वैकेंसी | अगली ➜ (इसी कार्ड में) · हीरे-बिंदु = कौन-सी · खुलते समय pop-in।
class VacancyCard extends StatefulWidget {
  const VacancyCard({super.key, required this.jobs, required this.cursor, required this.close});
  final List<(Job, JobFit)> jobs;
  final VacancyCursor cursor;
  final void Function(String result) close;
  @override
  State<VacancyCard> createState() => _VacancyCardState();
}

class _VacancyCardState extends State<VacancyCard> {
  int get i => widget.cursor.i;
  int _dir = 1;

  void _go(int d) {
    final n = i + d;
    if (n < 0 || n >= widget.jobs.length) return;
    setState(() {
      _dir = d;
      widget.cursor.i = n;
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final still = GfxScope.still(context);
    final (job, fit) = widget.jobs[i];
    final title = s.t('ja_new');
    final bandShape = const ChamferShape(cut: 10);
    Widget band = Container(
      constraints: BoxConstraints(minHeight: Plain.h(46)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: ShapeDecoration(
        shape: bandShape,
        gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.danger1, G.danger2]),
        shadows: [OpGlow(color: G.danger2.withValues(alpha: .55), blurRadius: 14)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.notifications_active_rounded, color: G.gold1, size: 20),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title.toUpperCase(),
                key: const ValueKey('attn_title'),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Mukta',
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: C.hi,
                  height: 1.15,
                  letterSpacing: .6,
                  shadows: [OpTextGlow(color: Duo(0x88000000, 0x00000000), offset: Offset(0, 1.5), blurRadius: 2)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    band = ShimmerSweep(period: const Duration(milliseconds: 2600), strength: .5, shape: bandShape, child: band);

    final body = AnimatedSwitcher(
      duration: Duration(milliseconds: still ? 0 : 240),
      transitionBuilder: (w, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: Offset(.12 * _dir, 0), end: Offset.zero).animate(a),
          child: w,
        ),
      ),
      child: _VacancyBody(key: ValueKey('vac_${job.id}'), job: job, fit: fit),
    );

    final n = widget.jobs.length;
    Widget card = GameCard(
      pad: EdgeInsets.zero,
      cut: 12,
      fill: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF161B36, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0B0F20, 0xFFFFFDF6, 0xFFFFFFFF)]),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          band,
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                body,
                const SizedBox(height: 10),
                GameBtn(key: const ValueKey('attn_primary'), label: s.t('ga_vac_full'), kind: GameBtnKind.gold, fontSize: 16, height: 44, onTap: () => widget.close('primary')),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _NavBtn(key: const ValueKey('vac_prev'), label: s.t('ga_vac_prev'), color: G.cyan, onTap: i > 0 ? () => _go(-1) : null),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: _NavBtn(key: const ValueKey('attn_link'), label: s.t('ga_vac_all'), color: G.gold2, onTap: () => widget.close('link')),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: _NavBtn(key: const ValueKey('vac_next'), label: s.t('ga_vac_next'), color: G.cyan, onTap: i < n - 1 ? () => _go(1) : null),
                    ),
                  ],
                ),
                if (n > 1) ...[
                  const SizedBox(height: 4),
                  Center(
                    key: const ValueKey('vac_dots'),
                    child: n <= 9
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var k = 0; k < n; k++)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3.5),
                                  child: Transform.rotate(
                                    angle: math.pi / 4,
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      width: k == i ? 8 : 6,
                                      height: k == i ? 8 : 6,
                                      decoration: BoxDecoration(
                                        color: k == i ? G.gold2 : G.line,
                                        boxShadow: k == i ? [OpGlow(color: G.gold2.withValues(alpha: .7), blurRadius: 6)] : null,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          )
                        : Text(
                            '${i + 1} / $n',
                            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: 12, color: G.gold1),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    // खुलते समय pop-in (lite/कम-एनिमेशन में सीधा)
    if (!still) {
      card = TweenAnimationBuilder<double>(
        tween: Tween(begin: .82, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (_, v, c) => Transform.scale(scale: v, child: c),
        child: card,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            key: const ValueKey('attn_close'),
            style: TextButton.styleFrom(minimumSize: const Size(120, 48), foregroundColor: G.muted),
            onPressed: () => widget.close('close'),
            child: Text(
              s.t('ga_vac_close'),
              style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 14.5, color: G.muted),
            ),
          ),
        ),
      ],
    );
  }
}

/// वैकेंसी कार्ड के नीचे के तीन छोटे तिरछे बटन (पतले; अक्षर जगह में समा जाएँ)
class _NavBtn extends StatelessWidget {
  const _NavBtn({super.key, required this.label, required this.color, this.onTap});
  final String label;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: Plain.h(48),
          child: Center(
            child: Opacity(
              opacity: on ? 1 : .4,
              child: Container(
                height: Plain.h(38),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  shape: SlantBorder(slant: 8, side: BorderSide(color: color, width: 1.3)),
                  gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), G.s2]),
                  shadows: const [OpGlow(color: Duo(0xFF0B0F22, 0xFFFFFDF6, 0xFFFFFFFF), offset: Offset(0, 3))],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: Duo(0xFFDFE5FF, 0xFF3A425E, 0xFF56657A), height: 1.1),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// वैकेंसी कार्ड के दो डिब्बे (भर्ती + chips · तारीख़ें + योग्य) — वैकेंसी-सूची भी यही chips/तारीख़ें बाँटती है
class _VacancyBody extends StatelessWidget {
  const _VacancyBody({super.key, required this.job, required this.fit});
  final Job job;
  final JobFit fit;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final left = job.daysLeft(st.now);
    BoxDecoration box() => BoxDecoration(
      color: const Duo(0xFF0E1330, 0xFFFFFDF6, 0xFFFFFFFF),
      border: Border.all(color: G.line),
      borderRadius: opRadius(6),
    );
    Widget kv(String k, Widget v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              k,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Mukta', fontSize: 13, color: G.muted, height: 1.3),
            ),
          ),
          Expanded(child: v),
        ],
      ),
    );
    const val = TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 13.5, color: C.hi, height: 1.3);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
          decoration: box(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                job.title,
                key: const ValueKey('vac_title'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 16.5, color: C.hi, height: 1.25),
              ),
              if (job.org.isNotEmpty)
                Text(
                  job.org,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: G.muted, height: 1.3),
                ),
              const SizedBox(height: 6),
              VacancyChips(job: job),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: box(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (job.startDate != null) kv(s.t('ga_vac_start'), Text(fmtD(job.startDate!), style: val)),
              if (job.lastDate != null) kv(s.t('ga_vac_last'), VacancyDeadline(job: job, left: left)),
              kv(s.t('ga_vac_you'), Text(fit == JobFit.yes ? s.t('ga_vac_fit') : s.t('ga_vac_check'), style: val.copyWith(color: fit == JobFit.yes ? G.green : G.amber))),
            ],
          ),
        ),
      ],
    );
  }
}
