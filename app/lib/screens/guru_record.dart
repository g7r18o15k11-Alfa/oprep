import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/guru_record.dart';
import '../core/guru_trend.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';

/// गुरुजी — "मेरा रिकॉर्ड": एक छात्र की पूरी तस्वीर एक पन्ने पर (चरण 1, निदेशक को दिखाने का पन्ना)।
/// सब आँकड़े [GuruRecord] से (असली गिनती, अनुमान नहीं)। केवल हिंदी — सिपाही में अंग्रेज़ी नहीं (निदेशक)।
Future<void> openGuruRecord(BuildContext context) => Navigator.push(context, page(const GuruRecordScreen()));

/// फ़ीचर की पहचान → छात्र को दिखने वाला नाम
const guruFeatureNames = <String, String>{
  'notes': 'नोट्स',
  'oneliners': 'वन-लाइनर',
  'test': 'MCQ / टेस्ट',
  'essentials': 'एसेंशियल किट',
  'studybot': 'Study Bot',
  'mindmap': 'माइंड मैप',
  'room': 'स्टडी रूम',
  'aiteacher': 'AI टीचर',
  'papergen': 'पूरे पेपर',
  'physical': 'फ़िज़िकल',
};

String guruKindName(String k) => switch (k) {
      'notes' => 'नोट्स',
      'oneliners' => 'वन-लाइनर',
      'test' => 'टेस्ट',
      'essentials' => 'एसेंशियल',
      _ => 'अन्य',
    };

class GuruRecordScreen extends StatefulWidget {
  const GuruRecordScreen({super.key, this.trend});

  /// टेस्ट: ट्रेंड पहले से दें (नहीं तो asset से लोड)
  final GuruTrend? trend;

  @override
  State<GuruRecordScreen> createState() => _GuruRecordScreenState();
}

class _GuruRecordScreenState extends State<GuruRecordScreen> {
  GuruTrend? _trend;

  @override
  void initState() {
    super.initState();
    _trend = widget.trend;
    if (_trend == null) {
      GuruTrend.load().then((t) {
        if (mounted) setState(() => _trend = t);
      }).catchError((_) {/* ट्रेंड न मिले तो वह खंड छूटे, बाकी पन्ना चले */});
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final r = GuruRecord.build(st, trend: _trend);
    final j = r.json;
    Map<String, Object?> sec(String k) => Map<String, Object?>.from(j[k] as Map);
    final goal = sec('goal'), rhythm = sec('rhythm'), study = sec('study');
    final media = sec('media'), phys = sec('physical'), bot = sec('studyBot'), trendInfo = sec('trend');
    final acc = r.accuracy;
    final dte = r.daysToExam;
    final name = r.name.trim().isEmpty ? 'छात्र' : r.name.trim();

    return Scaffold(
      key: const ValueKey('guru_record'),
      appBar: const GoldTitleBar(title: 'गुरुजी: मेरा रिकॉर्ड'),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), children: [
        KitHead('$name · ${_examName(r.exam)}'),
        _Grid([
          _T('परीक्षा तक', dte == null ? 'तारीख़ नहीं' : '$dte दिन', dte == null ? G.muted : G.gold2),
          _T('लगातार दिन', '${r.streak}', G.orange),
          _T('ग़ायब रहे', r.daysAway == 0 ? 'नहीं' : '${r.daysAway} दिन', r.daysAway >= 2 ? G.red : G.green),
          _T('7 दिन में खुला', '${rhythm['openDays7'] ?? 0} दिन', G.cyan),
        ]),
        const KitHead('पढ़ाई का समय'),
        _Grid([
          _T('आज', _hm(r.todayMin), G.green),
          _T('इस हफ़्ते', _hm(r.weekMin), G.cyan),
          _T('कुल', _hm(r.allMin), G.blue),
          // एक ही लक्ष्य: छात्र ने अपना रोज़ का समय दिया हो तो वही, नहीं तो ऐप का (4 घंटे)
          _T('लक्ष्य/दिन', _hm((goal['dailyMinutes'] as int?) ?? (rhythm['targetMin'] as int?) ?? 240), G.muted),
        ]),
        const KitHead('नोट्स और टॉपिक'),
        _Grid([
          // पुराने रिकॉर्ड (notesRead) और गुरुजी के नए संकेत में से बड़ा — गुरुजी से पहले पढ़े नोट भी गिनें
          _T('नोट्स पूरे', '${r.notesTotalRead > r.notesDone ? r.notesTotalRead : r.notesDone}', G.green),
          _T('आज के नोट्स', '${study['notesToday']}', G.cyan),
          _T('वन-लाइनर टॉपिक', '${study['oneLinersTopics']}', G.violet),
          _T('समय वाले टॉपिक', '${study['topicsTimed']}', G.blue),
          _T('मास्टर नोट पूरे', '${study['masterNotesDone'] ?? 0}', G.green),
          _T('मास्टर नोट समय', _hm(study['masterMin'] as int? ?? 0), G.cyan),
        ]),
        if (r.topTopics.any((t) => t['title'] != null))
          KitPanel(
            child: Column(children: [
              for (final t in r.topTopics.take(3).where((t) => t['title'] != null))
                KitRow(
                  icon: (t['notesDone'] == true) ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                  color: (t['notesDone'] == true) ? G.green : G.amber,
                  title: '${t['title']}',
                  sub: '${t['min']} मिनट${t['notesDone'] == true ? ' · नोट पूरा' : ''}',
                  plain: true,
                ),
            ]),
          ),
        const KitHead('अभ्यास'),
        _Grid([
          _T('हल प्रश्न', '${r.answered}', G.cyan),
          _T('सही (आख़िरी बार)', acc == null ? '—' : '${acc.round()}%', (acc ?? 0) >= 60 ? G.green : G.orange),
          _T('टेस्ट', '${r.tests}', G.blue),
          _T('ग़लती: खुली', '${r.mistakesOpen}', r.mistakesOpen > 0 ? G.red : G.green),
          _T('आज दोहरानी', '${r.mistakesDue}', r.mistakesDue > 0 ? G.orange : G.green),
          _T('पक्की हुई', '${r.pakka}', G.green),
        ]),
        if (r.weak.any((w) => w['title'] != null)) KitNote('कमज़ोर: ${r.weak.where((w) => w['title'] != null).map((w) => '${w['title']} ${w['masteryPct']}%').join(' · ')}', icon: Icons.warning_amber_rounded, color: G.orange),
        const KitHead('ऑडियो · वीडियो · Study Bot'),
        _Grid([
          _T('ऑडियो सुने', '${media['audioPlays']}', G.violet),
          _T('सुना समय', '${media['audioMin']} मि.', G.violet),
          _T('वीडियो दबे', '${media['videoTaps']}', G.blue),
          _T('Study Bot लगातार दिन', '${bot['streak'] ?? 0}', G.cyan),
        ]),
        const KitHead('फ़िज़िकल'),
        _Grid([
          _T('PET टेस्ट', '${phys['petTests']}', G.orange),
          _T('दौड़', '${phys['runs']}', G.orange),
          _T('वज़न', phys['weightKg'] == null ? '—' : '${(phys['weightKg'] as num).toStringAsFixed(1)} किग्रा', G.cyan),
        ]),
        const KitHead('अभी छुए नहीं'),
        r.untouched.isEmpty
            ? const KitNote('सारे फ़ीचर आज़मा लिए', icon: Icons.verified_rounded, color: G.green)
            : Wrap(spacing: 6, runSpacing: 6, children: [for (final f in r.untouched) _Chip(guruFeatureNames[f] ?? f)]),
        if (r.examMix.isNotEmpty) ...[
          KitHead('परीक्षा का ट्रेंड: 100 प्रश्नों में'),
          _Grid([
            for (final m in r.examMix)
              _T(_short('${m['subject']}'), '${(m['per100'] as num).toStringAsFixed(1)}${_arrow(m['per100'] as num, m['before100'] as num)}', G.gold2),
          ]),
          KitNote('ताज़ा ${trendInfo['from']}–${trendInfo['to']} की ${trendInfo['papers']} पाली के ${_n(trendInfo['questions'] as int)} प्रश्नों से। ▲ = पहले से ज़्यादा पूछा जा रहा है, ▼ = कम।', color: G.muted),
        ],
      ]),
    );
  }
}

String _examName(String e) => const {'sipahi': 'सिपाही', 'daroga': 'दरोगा', 'ntpc': 'NTPC', 'sscgd': 'SSC GD', 'agniveer': 'अग्निवीर', 'bssc': 'BSSC', 'ssc_chsl': 'CHSL', 'ssc_cgl': 'CGL', 'capf': 'CAPF', 'rpf': 'RPF', 'alp': 'ALP', 'rrb_groupd': 'Group-D', 'ntpc_cbt2': 'NTPC CBT-2', 'ssc_mts': 'MTS', 'ssc_cpo': 'CPO', 'bpsc': 'BPSC', 'bpsc_ldc': 'BPSC LDC', 'bpsc_aedo': 'BPSC AEDO', 'bihar_civil_court': 'सिविल कोर्ट', 'nda': 'NDA', 'cds': 'CDS', 'upsc_prelims': 'UPSC', 'vidhan_parishad': 'विधान परिषद', 'patna_high_court': 'पटना हाई कोर्ट', 'bihar_fireman_homeguard': 'फ़ायरमैन, होमगार्ड', 'bssc_office_attendant': 'BSSC परिचारी', 'bssc_field_assistant': 'क्षेत्र सहायक', 'bssc_ldc_welfare': 'BSSC कल्याण, LDC', 'ssc_matric': 'SSC मैट्रिक', 'ssc_steno': 'SSC स्टेनो'}[e] ?? e;

/// ताज़ा बनाम पहले: 1 से ज़्यादा का अंतर हो तभी तीर (छोटे अंतर पर शोर नहीं)
String _arrow(num now, num before) => before <= 0 ? '' : (now - before >= 1 ? ' ▲' : (before - now >= 1 ? ' ▼' : ''));

/// 1500 → 1,500
String _n(int v) => v.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// विश्लेषण के लंबे विषय-नाम → छोटे खाने में पूरा दिखने लायक
String _short(String s) => const {
      'बिहार सामान्य ज्ञान': 'बिहार GK',
      'स्थिर सामान्य ज्ञान': 'स्थिर GK',
      'समसामयिकी (दिनांकित परत)': 'समसामयिकी',
      'भारतीय राजव्यवस्था': 'राजव्यवस्था',
      'रसायन विज्ञान': 'रसायन',
      'पर्यावरण और पारिस्थितिकी': 'पर्यावरण',
      'विज्ञान-प्रौद्योगिकी और कंप्यूटर': 'विज्ञान-तकनीक',
      'तर्कशक्ति (मानसिक क्षमता)': 'तर्कशक्ति',
    }[s] ??
    s;

String _hm(int min) => min < 60 ? '$min मि.' : '${min ~/ 60} घं. ${min % 60} मि.';

class _T {
  const _T(this.label, this.value, this.color);
  final String label, value;
  final Color color;
}

/// 2 खाने की चौड़ाई वाला जाल: हर खाना कटे कोनों वाली पट्टी (कोई अंडाकार नहीं), ऊँचाई कॉम्पैक्ट
class _Grid extends StatelessWidget {
  const _Grid(this.tiles);
  final List<_T> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 6) / 2;
      return Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tiles) SizedBox(width: w, height: Plain.h(44), child: _Tile(t))]);
    });
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.t);
  final _T t;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: ShapeDecoration(
          color: Color.alphaBlend(t.color.withValues(alpha: .10), const Duo(0xFF14102A, 0xFFFFFDF6, 0xFFFFFFFF)),
          shape: ChamferBorder(cut: 7, side: BorderSide(color: t.color.withValues(alpha: .55), width: 1)),
        ),
        child: Row(children: [
          Expanded(child: Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11.5, c: G.muted, h: 1.1))),
          const SizedBox(width: 6),
          Text(t.value, maxLines: 1, style: ts(15, w: FontWeight.w800, c: t.color, h: 1.1)),
        ]),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: ShapeDecoration(color: const Duo(0xFF1C1736, 0xFFF4EBD3, 0xFFF3F6FA), shape: ChamferBorder(cut: 5, side: BorderSide(color: G.gold2.withValues(alpha: .6)))),
        child: Text(text, style: ts(12.5, w: FontWeight.w700, c: G.gold1, h: 1.1)),
      );
}
