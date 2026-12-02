import 'package:material_ui/material_ui.dart';

import '../content/feeds.dart';
import '../core/app_state.dart';
import '../core/l10n.dart';
import '../widgets/common.dart';
import 'current_affairs.dart' show fmtD;
import 'eligibility.dart';

/// छात्र के लिए खुली भर्तियाँ (पढ़ाई + जहाँ हो आयु); शक हो तो "जाँचें", छिपाएँ नहीं
List<(Job, JobFit)> openJobsFor(AppState st) {
  final f = st.feeds.jobs;
  if (f == null) return const [];
  final out = <(Job, JobFit)>[];
  for (final j in f.items) {
    if (!j.openOn(st.now)) continue;
    final fit = jobFit(j, education: st.profile.education, dob: st.profile.dob);
    if (fit != JobFit.no) out.add((j, fit));
  }
  out.sort((a, b) => a.$1.lastDate!.compareTo(b.$1.lastDate!));
  return out;
}

/// नौकरी सूचना — alfaacademy.in/data/jobs.json (बिना इंटरनेट APK की प्रति, तारीख़ के साथ)
class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});
  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  bool _onlyOpen = true;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final f = st.feeds.jobs;
    final all = f?.items ?? const <Job>[];
    final list = _onlyOpen ? [for (final (j, _) in openJobsFor(st)) j] : all;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('jobs_title'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        // v0.3.6: सूची की जानकारी और चुनाव एक डिब्बे में
        InfoBox(tone: C.jobs, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (f?.updated != null) Text(s.f('jobs_updated', {'d': fmtD(f!.updated!)}), style: small),
          if (f != null && !f.live) Tag(s.t('feed_offline'), color: C.yellowText, bg: C.yellowBg, icon: Icons.cloud_off_rounded),
          if (f != null && f.live) Tag(s.f('feed_live', {'d': f.fetchedAt == null ? '' : fmtD(f.fetchedAt!)}), color: C.greenText, bg: C.greenBg, icon: Icons.cloud_done_rounded),
        ]),
        const SizedBox(height: 10),
        // v0.3.3: Wrap — छोटी स्क्रीन/बड़े अक्षर पर दूसरा बटन नीचे आ जाए (पहले Row बाहर निकलती थी)
        Wrap(spacing: 8, runSpacing: 6, children: [
          Choice(label: s.t('jobs_open_for_me'), selected: _onlyOpen, pill: true, onTap: () => setState(() => _onlyOpen = true)),
          Choice(label: s.f('jobs_all', {'n': all.length}), selected: !_onlyOpen, pill: true, onTap: () => setState(() => _onlyOpen = false)),
        ]),
        const SizedBox(height: 6),
        Text(s.t('jobs_fit_rule'), style: tiny),
        ])),
        const SizedBox(height: 10),
        if (list.isEmpty) EmptyNote(s.t('jobs_none')),
        for (final j in list) ...[_JobTile(job: j), const SizedBox(height: 10)],
        const SizedBox(height: 6),
        PrimaryButton(
          outline: true,
          icon: Icons.verified_rounded,
          label: s.t('elig_title'),
          onPressed: () => Navigator.push(context, page(const EligibilityScreen())),
        ),
        const SizedBox(height: 8),
        InfoBox(child: Text(s.t('jobs_source'), style: tiny, textAlign: TextAlign.center)),
      ]),
    );
  }
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final left = job.daysLeft(st.now);
    final fit = jobFit(job, education: st.profile.education, dob: st.profile.dob);
    return Box(
      onTap: () => Navigator.push(context, page(JobDetailScreen(job: job))),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(job.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: 2),
        Text(job.org, style: small),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (job.posts != null) Tag(s.f('jobs_posts', {'n': job.posts!}), color: C.text, bg: C.card2),
          if (job.qual != null) Tag(job.qual!, color: C.text, bg: C.card2, icon: Icons.school_rounded),
          Tag(s.t('stage_${job.stage ?? 'other'}'), color: job.isApply ? C.jobs : C.muted, bg: job.isApply ? C.jobsBg : C.line),
          _fitTag(s, fit),
        ]),
        if (job.lastDate != null) ...[
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.event_rounded, size: 16, color: (left ?? -1) < 0 ? C.faint : ((left ?? 99) <= 3 ? C.red : C.orange)),
            const SizedBox(width: 6),
            Flexible(
                child: Text(
              (left ?? -1) < 0
                  ? s.f('jobs_closed_on', {'d': fmtD(job.lastDate!)})
                  : (left == 0 ? s.f('jobs_last_today', {'d': fmtD(job.lastDate!)}) : s.f('jobs_last_date', {'d': fmtD(job.lastDate!), 'n': left!})),
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: (left ?? -1) < 0 ? C.faint : ((left ?? 99) <= 3 ? C.redText : C.orange)),
            )),
          ]),
        ],
      ]),
    );
  }
}

Widget _fitTag(S s, JobFit fit) => switch (fit) {
      JobFit.yes => Tag(s.t('fit_yes'), color: C.greenText, bg: C.greenBg, icon: Icons.check_rounded),
      JobFit.check => Tag(s.t('fit_check'), color: C.yellowText, bg: C.yellowBg, icon: Icons.help_outline_rounded),
      JobFit.no => Tag(s.t('fit_no'), color: C.redText, bg: C.redBg, icon: Icons.close_rounded),
    };

class JobDetailScreen extends StatelessWidget {
  const JobDetailScreen({super.key, required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final j = job;
    Widget section(String key, List<Widget> children) => children.isEmpty
        ? const SizedBox()
        : Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t(key), style: h3.copyWith(color: C.jobs)),
              const SizedBox(height: 6),
              ...children,
            ]),
          );
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: Text(k, style: const TextStyle(fontSize: 14, color: C.muted, height: 1.35))),
            const SizedBox(width: 10),
            Expanded(flex: 4, child: Text(v, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.35))),
          ]),
        );
    Widget bullet(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 8, right: 8), child: Icon(Icons.circle, size: 5, color: C.jobs)),
            Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.45))),
          ]),
        );
    final left = j.daysLeft(st.now);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('jobs_title'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Text(j.title, style: h2),
        const SizedBox(height: 2),
        Text(j.org, style: small),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Tag(s.t('stage_${j.stage ?? 'other'}'), color: j.isApply ? C.jobs : C.muted, bg: j.isApply ? C.jobsBg : C.line),
          _fitTag(s, jobFit(j, education: st.profile.education, dob: st.profile.dob)),
          if (j.lastDate != null && (left ?? -1) >= 0) Tag(left == 0 ? s.t('last_day_today') : s.f('days_left', {'n': left!}), color: C.orange, bg: C.orangeBg, icon: Icons.event_rounded),
        ]),
        if (j.summary != null) ...[const SizedBox(height: 12), Text(j.summary!, style: const TextStyle(fontSize: 15.5, height: 1.5))],
        section('jobs_key', [
          if (j.posts != null) kv(s.t('j_posts'), j.posts!),
          if (j.postName != null) kv(s.t('j_post_name'), j.postName!),
          if (j.qual != null) kv(s.t('j_qual'), j.qual!),
          if (j.salary != null) kv(s.t('j_salary'), j.salary!),
          if (j.mode != null) kv(s.t('j_mode'), j.mode!),
          if (j.source != null) kv(s.t('j_source'), j.source!),
          if (j.startDate != null) kv(s.t('j_start'), fmtD(j.startDate!)),
          if (j.lastDate != null) kv(s.t('j_last'), fmtD(j.lastDate!)),
          for (final d in j.datesMore) kv(d.k, d.v),
        ]),
        section('j_age', [
          if (j.ageMin != null || j.ageMaxText != null || j.ageMax != null)
            kv(s.t('j_age_range'), '${j.ageMin == null ? '' : fmtNum(j.ageMin!)}–${j.ageMaxText ?? (j.ageMax == null ? '' : fmtNum(j.ageMax!))}'),
          if (j.ageOn != null) kv(s.t('j_age_on'), fmtD(j.ageOn!)),
          if (j.ageNote != null) Text(j.ageNote!, style: small),
        ]),
        section('j_fee', [for (final f in j.fee) kv(f.k, f.v)]),
        section('j_elig', [for (final e in j.eligibility) bullet(e)]),
        section('j_selection', [for (final e in j.selection) bullet(e)]),
        section('j_how', [for (final e in j.how) bullet(e)]),
        if (j.note != null) section('note', [Text(j.note!, style: small)]),
        const SizedBox(height: 18),
        PrimaryButton(icon: Icons.open_in_new_rounded, label: s.t('jobs_full'), onPressed: () => openLink(context, j.detailUrl)),
        const SizedBox(height: 8),
        Text(s.t('jobs_verify'), style: tiny, textAlign: TextAlign.center),
      ]),
    );
  }
}
