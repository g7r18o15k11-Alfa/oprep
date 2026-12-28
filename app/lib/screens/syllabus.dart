// v0.3.8 "सिलेबस" (निदेशक, 1 दिसंबर 2026): ऊपर dropdown से परीक्षा चुनें; नीचे हर विषय अपने डिब्बे में —
// सुनहरी पट्टी पर विषय का नाम, नीचे टॉपिक की साफ़ सूची; आधार और आधिकारिक स्रोत ऊपर। डेटा: assets/info/syllabus.json।
import 'package:material_ui/material_ui.dart';

import '../data/job_info_data.dart';
import '../core/app_state.dart' show allExams;
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../widgets/info_ui.dart';
import '../widgets/social_ui.dart' show DropChoice;
import 'exam_info.dart';

class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({super.key, this.examId});

  /// पहले से चुनी परीक्षा (syllabus.json की id; null = छात्र की परीक्षा वाली)
  final String? examId;
  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  String? _id;
  late final Future<InfoData> _data = InfoData.load();

  /// छात्र की परीक्षा का अलग कार्ड यहाँ न हो तो उसी परीक्षा का जानकारी-पन्ना खुले, सिपाही का नहीं (जाँच, 26 दिसंबर 2026)
  bool _other = false;
  Set<String>? _known;

  void _learn(InfoData d) => _known = {for (final e in allExams) if (d.hasSyllabus(e)) e};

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

  static const _tones = [C.notes, C.ol, C.mcq, C.ca, C.kit, C.games, C.jobs, C.mock, C.physical];

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final lang = st.lang;
    if (!_other && _id == null && widget.examId == null && Flavor.lockedExam == null && !(_known ?? const {}).contains(st.exam)) {
      if (_known == null) return const Scaffold(body: Loading());
      return ExamInfoScreen(exam: st.exam, syllabus: true, onOther: () => setState(() => _other = true));
    }
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('c8_dr_syllabus'))),
      body: FutureBuilder<InfoData>(
        future: _data,
        initialData: InfoData.cached,
        builder: (context, snap) {
          final d = snap.data;
          if (d == null) return const Loading();
          // सिपाही-ऐप: सिर्फ़ सिपाही का सिलेबस, कोई dropdown नहीं
          final locked = Flavor.lockedExam;
          final syl = d.syl(locked != null ? d.syllabusFor(locked) : _id ?? widget.examId ?? d.syllabusFor(st.exam));
          return ListView(key: const ValueKey('sy_list'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (locked != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Bx.gap),
                child: Align(alignment: Alignment.centerLeft, child: ExamBadge(syl.name.of(lang), key: const ValueKey('sy_exam'))),
              ),
            if (locked == null)
              DropChoice<String>(
              key: const ValueKey('sy_drop'),
              label: s.t('c8_sy_pick'),
              value: syl.id,
              icon: Icons.menu_book_rounded,
              items: [for (final e in d.syllabus) (e.id, e.name.of(lang))],
              onChanged: (v) => setState(() => _id = v),
            ),
            if (locked == null && _id == null && widget.examId == null && !d.hasSyllabus(st.exam))
              Padding(padding: const EdgeInsets.only(top: Bx.gap), child: NotCheckedNote(exam: st.exam, showing: syl.name.of(lang))),
            SectionBox(
              key: const ValueKey('sy_basis'),
              title: s.t('c8_sy_basis'),
              icon: Icons.verified_rounded,
              trailing: Text(s.f('c8_sy_count', {'n': syl.subjects.length}), style: ts(13, w: FontWeight.w800, c: C.muted)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(syl.basis.of(lang), style: ts(15, c: C.text, h: 1.45)),
                if (syl.secondary) ...[const SizedBox(height: 8), const Align(alignment: Alignment.centerLeft, child: SecondaryNote())],
                SourceLine(syl.src, key: const ValueKey('sy_src')),
                Text(s.f('c8_checked', {'d': infoDate(syl.checked, s.t)}), style: small),
              ]),
            ),
            for (final (i, sub) in syl.subjects.indexed)
              SectionBox(
                key: ValueKey('sy_subj_$i'),
                title: sub.name.of(lang),
                tone: _tones[i % _tones.length],
                offset: (i % 6) * .12,
                sub: sub.questions?.of(lang),
                child: _Topics(sub.topics(lang)),
              ),
          ]);
        },
      ),
    );
  }
}

/// टॉपिक की साफ़ सूची — हर टॉपिक अपनी पंक्ति में, बीच में पतली रेखा
class _Topics extends StatelessWidget {
  const _Topics(this.items);
  final List<String> items;
  @override
  Widget build(BuildContext context) => BoxRows(children: [
        for (final t in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 3, right: 10), child: Icon(Icons.check_circle_rounded, size: 16, color: C.tick)),
              Expanded(child: Text(t, style: ts(15, w: FontWeight.w600, c: C.text, h: 1.4))),
            ]),
          ),
      ]);
}
