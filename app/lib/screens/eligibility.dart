import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/profile.dart';
import '../engine/eligibility.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';
import 'onboarding.dart';

/// सारी परीक्षाओं के info.json नियमों से योग्यता
Future<List<EligResult>> eligibilityFor(AppState st, Profile p) async {
  final out = <EligResult>[];
  for (final e in appExams) {
    try {
      final info = await st.repo.info(e);
      out.addAll(evaluateAll(info.eligibility, p));
    } catch (_) {/* परीक्षा की जानकारी न खुले तो छोड़ें */}
  }
  return out;
}

class EligibilityScreen extends StatelessWidget {
  const EligibilityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('elig_title')),
      // दौर 2 (जाँच-रिपोर्ट #2): पहले `!hasData → Loading()` बिना त्रुटि-शाखा → AsyncBody (लोडिंग / त्रुटि + दोबारा कोशिश / ख़ाली)
      body: AsyncBody<List<EligResult>>(
        id: 'elig',
        load: () => eligibilityFor(st, st.profile),
        isEmpty: (rs) => rs.isEmpty,
        emptyText: s.t('pz_elig_empty'),
        emptyIcon: Icons.fact_check_outlined,
        builder: (context, rs) {
          final n = rs.where((r) => r.eligible).length;
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
            EligSummary(count: n, total: rs.length),
            const SizedBox(height: 4),
            KitNote(s.t('elig_basis'), icon: Icons.gavel_rounded),
            for (final r in rs) EligCard(r: r),
            const SizedBox(height: 4),
            GameBtn(
              key: const ValueKey('elig_edit_profile'),
              label: s.t('edit_profile'),
              icon: Icons.edit_rounded,
              kind: GameBtnKind.dark,
              height: Plain.h(42),
              onTap: () => Navigator.push(context, page(const ProfileEditScreen())),
            ),
          ]);
        },
      ),
    );
  }
}

class EligSummary extends StatelessWidget {
  const EligSummary({super.key, required this.count, required this.total});
  final int count, total;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    // गेम-रूप: गहरा हरा भराव + हरी किनार, बड़ा हरा अंक (पहले पूरा चमकीला हरा डिब्बा, काले अक्षर)
    // दौर 2: पतली पट्टी (पहले 40 px अंक वाला ऊँचा डिब्बा)
    return OpCard(
      key: const ValueKey('elig_summary'),
      color: C.greenBg,
      edge: C.jobs,
      glow: true,
      pad: const EdgeInsets.fromLTRB(14, 6, 12, 6),
      child: Row(children: [
        Text('$count', style: numStyle(30, color: C.jobs)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(s.f('elig_count', {'n': count, 't': total}), style: ts(15, w: FontWeight.w800, h: 1.25)),
        ),
      ]),
    );
  }
}

class EligCard extends StatelessWidget {
  const EligCard({super.key, required this.r});
  final EligResult r;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final (color, bg, icon, label) = r.eligible
        ? (C.greenText, C.greenBg, Icons.check_circle_rounded, s.t('el_yes'))
        : r.failed
            ? (C.redText, C.redBg, Icons.cancel_rounded, s.t('el_no'))
            : (C.yellowText, C.yellowBg, Icons.help_rounded, s.t('el_incomplete'));
    // दौर 2: ऊँचा कार्ड + गोल टैग → बाएँ रंगीन किनार वाली कॉम्पैक्ट एक-रंग पट्टी; नतीजा तिरछे टैग में
    final edge = r.eligible ? C.green : (r.failed ? C.red : C.yellow);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const ChamferShape(cut: 9),
          color: Color.alphaBlend(edge.withValues(alpha: .07), const Duo(0xFF111628, 0xFFFFFDF6, 0xFFFFFFFF)),
        ),
        child: Stack(children: [
          Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 3, color: edge)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, color: color, size: 20)),
                const SizedBox(width: 8),
                Expanded(child: Text(r.label(st.lang), style: ts(14.5, w: FontWeight.w800, h: 1.25))),
              ]),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                OpTag(label, fg: color, bg: bg, size: 11.5),
                if (r.secondary || r.physicalSecondary) const SecondaryTag(),
              ]),
              const SizedBox(height: 4),
              for (final c in r.checks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1.5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(
                      switch (c.state) { Check.pass => Icons.check_rounded, Check.fail => Icons.close_rounded, Check.unknown => Icons.remove_rounded },
                      size: 16,
                      color: switch (c.state) { Check.pass => C.green, Check.fail => C.red, Check.unknown => C.yellow },
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_checkText(s, c), style: ts(13, h: 1.3))),
                  ]),
                ),
              for (final n in r.notes(st.lang))
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('• $n', style: ts(12, c: C.muted, h: 1.3)),
                ),
              if (r.sources.isNotEmpty)
                Wrap(spacing: 10, runSpacing: 0, children: [
                  for (final e in r.sources.entries)
                    InkWell(
                      onTap: () => openLink(context, e.value),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text('${s.t('source')}: ${s.t('src_${e.key}')} ↗', style: const TextStyle(fontSize: 12, color: C.blue, fontWeight: FontWeight.w600)),
                      ),
                    ),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _checkText(dynamic s, EligCheck c) {
    final args = Map<String, Object>.of(c.args);
    if (args['need'] is String && c.key == 'el_edu') args['need'] = s.t('edu_${args['need']}');
    return s.f(c.key, args) as String;
  }
}
