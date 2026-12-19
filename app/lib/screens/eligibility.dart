import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/profile.dart';
import '../engine/eligibility.dart';
import '../widgets/common.dart';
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
      appBar: AppBar(title: Text(s.t('elig_title'))),
      body: FutureBuilder<List<EligResult>>(
        future: eligibilityFor(st, st.profile),
        builder: (context, snap) {
          if (!snap.hasData) return const Loading();
          final rs = snap.data!;
          final n = rs.where((r) => r.eligible).length;
          return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            EligSummary(count: n, total: rs.length),
            const SizedBox(height: 8),
            InfoBox(child: Text(s.t('elig_basis'), style: small)),
            const SizedBox(height: 12),
            for (final r in rs) ...[EligCard(r: r), const SizedBox(height: 12)],
            const SizedBox(height: 6),
            PrimaryButton(
              label: s.t('edit_profile'),
              outline: true,
              icon: Icons.edit_rounded,
              onPressed: () => Navigator.push(context, page(const ProfileEditScreen())),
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
    return Box(
      color: C.greenBg,
      border: C.jobs,
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      child: Row(children: [
        Text('$count', style: numStyle(40, color: C.jobs)),
        const SizedBox(width: 14),
        Expanded(
          child: Text(s.f('elig_count', {'n': count, 't': total}),
              style: const TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w800, height: 1.25)),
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
    return Box(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Expanded(child: Text(r.label(st.lang), style: h3)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Tag(label, color: color, bg: bg),
          if (r.secondary || r.physicalSecondary) const SecondaryTag(),
        ]),
        const SizedBox(height: 8),
        for (final c in r.checks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                switch (c.state) { Check.pass => Icons.check_rounded, Check.fail => Icons.close_rounded, Check.unknown => Icons.remove_rounded },
                size: 18,
                color: switch (c.state) { Check.pass => C.green, Check.fail => C.red, Check.unknown => C.yellow },
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(_checkText(s, c), style: const TextStyle(fontSize: 14, color: C.text, height: 1.35))),
            ]),
          ),
        for (final n in r.notes(st.lang))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('• $n', style: small),
          ),
        if (r.sources.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final e in r.sources.entries)
              InkWell(
                onTap: () => openLink(context, e.value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('${s.t('source')}: ${s.t('src_${e.key}')} ↗', style: const TextStyle(fontSize: 12.5, color: C.blue, fontWeight: FontWeight.w600)),
                ),
              ),
          ]),
        ],
      ]),
    );
  }

  static String _checkText(dynamic s, EligCheck c) {
    final args = Map<String, Object>.of(c.args);
    if (args['need'] is String && c.key == 'el_edu') args['need'] = s.t('edu_${args['need']}');
    return s.f(c.key, args) as String;
  }
}
