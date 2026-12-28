import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/label_en.dart';
import '../content/feeds.dart';
import '../core/app_state.dart';
import '../core/l10n.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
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
      appBar: AppBar(title: BarTitle(s.t('jobs_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
        children: [
          // v0.3.6: सूची की जानकारी और चुनाव एक डिब्बे में
          InfoBox(
            tone: C.jobs,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (f?.updated != null) Text(s.f('jobs_updated', {'d': fmtD(f!.updated!)}), style: small),
                    if (f != null && !f.live) Tag(s.t('feed_offline'), color: C.yellowText, bg: C.yellowBg, icon: Icons.cloud_off_rounded),
                    if (f != null && f.live) Tag(s.f('feed_live', {'d': f.fetchedAt == null ? '' : fmtD(f.fetchedAt!)}), color: C.greenText, bg: C.greenBg, icon: Icons.cloud_done_rounded),
                    if (!(f?.english ?? false)) const HindiOnlyTag(),
                  ],
                ),
                const SizedBox(height: 10),
                // v0.3.3: Wrap — छोटी स्क्रीन/बड़े अक्षर पर दूसरा बटन नीचे आ जाए (पहले Row बाहर निकलती थी)
                // समीक्षा 09: गोल गोली नहीं — ऐप के बाकी chip जैसा तिरछा (ChipX)
                Wrap(
                  spacing: 8,
                  children: [
                    ChipX(s.t('jobs_open_for_me'), key: const ValueKey('jobs_only_open'), selected: _onlyOpen, onTap: () => setState(() => _onlyOpen = true)),
                    ChipX(s.f('jobs_all', {'n': all.length}), key: const ValueKey('jobs_all'), selected: !_onlyOpen, onTap: () => setState(() => _onlyOpen = false)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(s.t('jobs_fit_rule'), style: tiny),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty) EmptyNote(s.t('jobs_none')),
          for (final j in list) ...[_JobTile(job: j), const SizedBox(height: 8)],
          const SizedBox(height: 6),
          PrimaryButton(outline: true, icon: Icons.verified_rounded, label: s.t('elig_title'), onPressed: () => Navigator.push(context, page(const EligibilityScreen()))),
          const SizedBox(height: 8),
          InfoBox(
            child: Text(s.t('jobs_source'), style: tiny, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// गेम-रूप की नौकरी-पट्टी (निदेशक 19 दिसं 2026): पतला GameCard, बाएँ रंगीन किनार (खुली = हरी, बंद = धुंधली),
/// नाम + विभाग · chips (पद/योग्यता/आयु) · लाल अंतिम तिथि (बाकी दिन) · चरण + "योग्य" का बिल्ला · ▶
class _JobTile extends StatelessWidget {
  const _JobTile({required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final left = job.daysLeft(st.now);
    final fit = jobFit(job, education: st.profile.education, dob: st.profile.dob);
    final open = job.openOn(st.now);
    final edge = open ? ((left ?? 99) <= 3 ? G.red : G.green) : G.line;
    return Semantics(
      button: true,
      child: OpGesture(
        key: ValueKey('job_${job.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(context, page(JobDetailScreen(job: job))),
        child: GameCard(
          border: open ? G.gold2.withValues(alpha: .7) : G.line,
          pad: EdgeInsets.zero,
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: ChamferShape()),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 5, color: edge),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'Mukta', fontSize: 15.5, fontWeight: FontWeight.w800, color: C.hi, height: 1.25),
                          ),
                          if (job.org.isNotEmpty)
                            Text(
                              job.org,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: G.muted, height: 1.3),
                            ),
                          const SizedBox(height: 6),
                          VacancyChips(
                            job: job,
                            extra: [
                              _GameChip(s.t('stage_${job.stage ?? 'other'}'), job.isApply ? G.cyan : G.muted),
                              _GameChip(
                                switch (fit) {
                                  JobFit.yes => '✔ ${s.t('fit_yes')}',
                                  JobFit.check => s.t('fit_check_q'),
                                  JobFit.no => '✕ ${s.t('fit_no')}',
                                },
                                switch (fit) {
                                  JobFit.yes => G.green,
                                  JobFit.check => G.amber,
                                  JobFit.no => G.red,
                                },
                              ),
                            ],
                          ),
                          if (job.lastDate != null) ...[const SizedBox(height: 6), VacancyDeadline(job: job, left: left, long: true)],
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Center(child: Icon(Icons.play_arrow_rounded, color: G.gold2, size: 22)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// छोटा तिरछा रंगीन chip (किनार + अक्षर उसी रंग में)
class _GameChip extends StatelessWidget {
  const _GameChip(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
    decoration: ShapeDecoration(
      shape: SlantBorder(slant: 5, side: BorderSide(color: color.withValues(alpha: .8), width: 1.1)),
      color: G.deep(color, .22),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12, color: G.lift(color, .25), height: 1.25),
    ),
  );
}

/// भर्ती के chips: पद (हरा) · योग्यता (आसमानी) · आयु (सुनहरा) — जो जानकारी हो वही
class VacancyChips extends StatelessWidget {
  const VacancyChips({super.key, required this.job, this.extra = const []});
  final Job job;
  final List<Widget> extra;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final j = job;
    final hasAge = j.ageMin != null || j.ageMaxText != null || j.ageMax != null;
    final age = '${j.ageMin == null ? '' : fmtNum(j.ageMin!)}–${j.ageMaxText ?? (j.ageMax == null ? '' : fmtNum(j.ageMax!))}';
    // "37–42" = अधिकतम आयु श्रेणी-अनुसार (अनारक्षित 37 … आरक्षित 42) — "18–37–42" समझ नहीं आता था (समीक्षा 06)
    final rng = j.ageMaxText == null ? null : RegExp(r'^\s*(\d+)\s*[–-]\s*(\d+)\s*$').firstMatch(j.ageMaxText!);
    final ageLabel = rng != null && j.ageMin != null
        ? s.f('ga_vac_age_rng', {'a': fmtNum(j.ageMin!), 'b': rng.group(1)!, 'c': rng.group(2)!})
        : s.f('ga_vac_age', {'a': age});
    return Wrap(
      spacing: 6,
      runSpacing: 5,
      children: [
        if (j.posts != null) _GameChip(s.f('jobs_posts', {'n': j.posts!}), G.green),
        if (j.qual != null) _GameChip(s.f('ga_vac_qual', {'q': s.lang == 'en' ? jobQualEn(j.qual!) : j.qual!}), G.cyan),
        if (hasAge) _GameChip(ageLabel, G.amber),
        ...extra,
      ],
    );
  }
}

/// अंतिम तिथि (लाल, ⏳) + कितने दिन बाकी; बंद हो चुकी = धुंधली
class VacancyDeadline extends StatelessWidget {
  const VacancyDeadline({super.key, required this.job, required this.left, this.long = false});
  final Job job;
  final int? left;

  /// सूची में: "अंतिम तिथि: …" पूरा वाक्य
  final bool long;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final d = fmtD(job.lastDate!);
    final closed = (left ?? -1) < 0;
    final String text;
    if (long) {
      text = closed ? s.f('jobs_closed_on', {'d': d}) : (left == 0 ? s.f('jobs_last_today', {'d': d}) : s.f('jobs_last_date', {'d': d, 'n': left!}));
    } else {
      text = closed ? d : (left == 0 ? s.f('ga_vac_today', {'d': d}) : s.f('ga_vac_left', {'d': d, 'n': left!}));
    }
    final c = closed ? G.muted : ((left ?? 99) <= 3 ? G.danger1 : const Duo(0xFFFF7A7A, 0xFFBD0505, 0xFFC02020));
    return Row(
      children: [
        Text(Plain.words('⏳ '), style: TextStyle(fontSize: 13, color: c)),
        Flexible(
          child: Text(
            text,
            style: TextStyle(fontFamily: 'Mukta', fontSize: 13.5, fontWeight: FontWeight.w800, color: c, height: 1.3),
          ),
        ),
      ],
    );
  }
}

Widget _fitTag(S s, JobFit fit) => switch (fit) {
  JobFit.yes => Tag(s.t('fit_yes'), color: C.greenText, bg: C.greenBg, icon: Icons.check_rounded),
  JobFit.check => Tag(s.t('fit_check_q'), color: C.yellowText, bg: C.yellowBg, icon: Icons.help_outline_rounded),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t(key), style: h3.copyWith(color: C.jobs.pg)),
                const SizedBox(height: 6),
                OnPaper(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children)),
              ],
            ),
          );
    Widget kv(String k, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(k, style: TextStyle(fontSize: 14, color: C.muted, height: 1.35)),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Text(v, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.35)),
          ),
        ],
      ),
    );
    Widget bullet(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, right: 8),
            child: Icon(Icons.circle, size: 5, color: C.jobs),
          ),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.45))),
        ],
      ),
    );
    final left = j.daysLeft(st.now);
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('jobs_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text(j.title, style: h2.pg),
          const SizedBox(height: 2),
          Text(j.org, style: small.pg),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag(s.t('stage_${j.stage ?? 'other'}'), color: j.isApply ? C.jobs : C.muted, bg: j.isApply ? C.jobsBg : C.line),
              _fitTag(s, jobFit(j, education: st.profile.education, dob: st.profile.dob)),
              if (j.lastDate != null && (left ?? -1) >= 0) Tag(left == 0 ? s.t('last_day_today') : s.f('days_left', {'n': left!}), color: C.orange, bg: C.orangeBg, icon: Icons.event_rounded),
            ],
          ),
          if (j.summary != null) ...[const SizedBox(height: 12), OnPaper(child: Text(j.summary!, style: const TextStyle(fontSize: 15.5, height: 1.5)))],
          section('jobs_key', [
            if (j.posts != null) kv(s.t('j_posts'), j.posts!),
            if (j.postName != null) kv(s.t('j_post_name'), j.postName!),
            if (j.qual != null) kv(s.t('j_qual'), s.lang == 'en' ? jobQualEn(j.qual!) : j.qual!),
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
          Text(s.t('jobs_verify'), style: tiny.pg, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
