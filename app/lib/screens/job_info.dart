// v0.3.8 "नौकरी की पूरी जानकारी" (निदेशक, 1 दिसंबर 2026): ऊपर dropdown से नौकरी चुनें, नीचे आधिकारिक सूचना से
// निकाली जानकारी अपने-अपने डिब्बे में — पद, संस्था, योग्यता (आयु, पढ़ाई, निवास, शारीरिक माप), चयन, लिखित पैटर्न, PET,
// तिथियाँ, शुल्क, आवेदन, आधिकारिक वेबसाइट + सूचना-पत्र, "अंतिम जाँच"। डेटा: assets/info/jobs.json।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../data/job_info_data.dart';
import '../core/app_state.dart' show allExams;
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../widgets/info_ui.dart';
import '../widgets/social_ui.dart' show DropChoice;
import 'exam_info.dart';

class JobInfoScreen extends StatefulWidget {
  const JobInfoScreen({super.key, this.jobId});

  /// पहले से चुनी नौकरी (null = छात्र की परीक्षा वाली)
  final String? jobId;
  @override
  State<JobInfoScreen> createState() => _JobInfoScreenState();
}

class _JobInfoScreenState extends State<JobInfoScreen> {
  String? _id;
  late final Future<InfoData> _data = InfoData.load();

  /// छात्र की परीक्षा का अलग कार्ड यहाँ न हो तो उसी परीक्षा का जानकारी-पन्ना खुले, सिपाही का नहीं (जाँच, 26 दिसंबर 2026)
  bool _other = false;
  Set<String>? _known;

  void _learn(InfoData d) => _known = {for (final e in allExams) if (d.hasJob(e)) e};

  @override
  void initState() {
    super.initState();
    if (InfoData.cached case final d?) {
      _learn(d);
    } else {
      _data.then((d) {
        if (mounted) setState(() => _learn(d));
      });
    }
  }

  /// निदेशक का क्रम: पद → संस्था → योग्यता → चयन → लिखित → PET → तिथियाँ → शुल्क → आवेदन
  static const order = ['posts', 'body', 'age', 'education', 'domicile', 'physical', 'selection', 'written', 'pet', 'status', 'fee', 'apply'];
  static const icons = {
    'posts': Icons.groups_rounded,
    'body': Icons.account_balance_rounded,
    'age': Icons.cake_rounded,
    'education': Icons.school_rounded,
    'domicile': Icons.home_work_rounded,
    'physical': Icons.straighten_rounded,
    'selection': Icons.stairs_rounded,
    'written': Icons.edit_note_rounded,
    'pet': Icons.directions_run_rounded,
    'status': Icons.event_rounded,
    'fee': Icons.payments_rounded,
    'apply': Icons.how_to_reg_rounded,
  };
  static const tones = {'physical': C.physical, 'pet': C.physical, 'status': C.jobs, 'fee': C.mock};

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.lang;
    if (!_other && _id == null && widget.jobId == null && Flavor.lockedExam == null && !(_known ?? const {}).contains(st.exam)) {
      if (_known == null) return const Scaffold(body: Loading());
      return ExamInfoScreen(exam: st.exam, onOther: () => setState(() => _other = true));
    }
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('c8_dr_jobinfo'))),
      body: FutureBuilder<InfoData>(
        future: _data,
        initialData: InfoData.cached,
        builder: (context, snap) {
          final d = snap.data;
          if (d == null) return const Loading();
          // सिपाही-ऐप: सिर्फ़ सिपाही की नौकरी, कोई dropdown नहीं
          final locked = Flavor.lockedExam;
          final id = locked != null ? d.jobFor(locked) : _id ?? widget.jobId ?? d.jobFor(st.exam);
          final job = d.job(id);
          final body = InfoPart(id: 'body', rows: [InfoRow(job.body)], src: job.site);
          final groups = job.groups(order);
          // "संस्था" डेटा में अलग हिस्सा नहीं — पद के ठीक बाद अपना डिब्बा
          final bi = groups.indexWhere((g) => g.$1 == 'posts');
          groups.insert(bi < 0 ? 0 : bi + 1, ('body', [body]));
          var k = 0;
          return ListView(key: const ValueKey('ji_list'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (locked == null) ...[
              DropChoice<String>(
                key: const ValueKey('ji_drop'),
                label: s.t('c8_ji_pick'),
                value: job.id,
                icon: Icons.work_rounded,
                items: [for (final j in d.jobs) (j.id, j.name.of(lang))],
                onChanged: (v) => setState(() => _id = v),
              ),
              const SizedBox(height: Bx.gap),
              if (_id == null && widget.jobId == null && !d.hasJob(st.exam)) NotCheckedNote(exam: st.exam, showing: job.name.of(lang)),
            ],
            _Header(job: job, lang: lang),
            for (final (gid, parts) in groups)
              SectionBox(
                key: ValueKey('ji_sec_$gid'),
                title: s.t('c8_sec_$gid'),
                icon: icons[gid],
                tone: tones[gid] ?? C.gold,
                offset: (k++ % 6) * .12,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  for (final (i, p) in parts.indexed) ...[
                    if (i > 0) const Divider(height: 18, thickness: 1, color: Bx.divider),
                    InfoPartView(p, lang: lang),
                  ],
                ]),
              ),
            SectionBox(
              key: const ValueKey('ji_sec_links'),
              title: s.t('c8_sec_links'),
              icon: Icons.link_rounded,
              tone: C.blue,
              child: BoxRows(children: [
                _LinkRow(icon: Icons.language_rounded, title: s.t('c8_link_site'), url: job.site, key: const ValueKey('ji_site')),
                _LinkRow(
                  icon: Icons.picture_as_pdf_rounded,
                  title: s.t(job.secondary ? 'c8_link_pdf_sec' : 'c8_link_pdf'),
                  sub: job.notice.of(lang),
                  url: job.pdf,
                  key: const ValueKey('ji_pdf'),
                ),
              ]),
            ),
            const SizedBox(height: Bx.gap),
            InfoBox(
              key: const ValueKey('ji_checked'),
              tone: C.muted,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.fact_check_rounded, size: 18, color: C.gold),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.f('c8_checked', {'d': infoDate(job.checked, s.t)}), style: ts(14.5, w: FontWeight.w800, c: C.text))),
                ]),
                const SizedBox(height: 4),
                Text(s.t('c8_checked_s'), style: small),
                if (job.parts.any((p) => p.secondary)) ...[const SizedBox(height: 4), Text(s.t('c8_checked_sec'), style: small)],
              ]),
            ),
            const SizedBox(height: Bx.gap),
            PrimaryButton(
              key: const ValueKey('ji_more'),
              label: s.t('c8_ji_more'),
              icon: Icons.article_rounded,
              outline: true,
              onPressed: () => Navigator.push(context, page(ExamInfoScreen(exam: job.exam))),
            ),
          ]);
        },
      ),
    );
  }
}

/// ऊपर का डिब्बा: नौकरी का नाम + आधिकारिक सूचना (+ दूसरे स्रोत की चेतावनी)
class _Header extends StatelessWidget {
  const _Header({required this.job, required this.lang});
  final JobInfo job;
  final String lang;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return GoldPanel(
      key: const ValueKey('ji_head'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(job.name.of(lang), style: ts(19, w: FontWeight.w800, c: Plain.title(C.goldLight), h: 1.25)),
        const SizedBox(height: 6),
        Text(s.t('c8_ji_notice'), style: ts(12.5, w: FontWeight.w800, c: C.muted)),
        Text(job.notice.of(lang), style: ts(15, w: FontWeight.w700, c: C.text, h: 1.35)),
        if (job.secondary) ...[
          const SizedBox(height: 10),
          InfoBox(
            key: const ValueKey('ji_sec_warn'),
            tone: C.orange,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.warning_amber_rounded, color: C.orange, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(s.t('c8_ji_sec_warn'), style: ts(13.5, w: FontWeight.w600, c: C.text, h: 1.4))),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({super.key, required this.icon, required this.title, required this.url, this.sub});
  final IconData icon;
  final String title, url;
  final String? sub;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => openLink(context, url),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Icon(icon, color: C.blue, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: ts(15, w: FontWeight.w800, c: C.text, h: 1.25)),
                  if (sub != null) Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, w: FontWeight.w600, h: 1.3)),
                  Text(infoHost(url), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.blue, w: FontWeight.w700)),
                ]),
              ),
              const Icon(Icons.open_in_new_rounded, color: C.muted, size: 18),
            ]),
          ),
        ),
      );
}
