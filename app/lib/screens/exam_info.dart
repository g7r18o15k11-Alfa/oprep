import 'package:oprep_style/plain.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/l10n.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';

/// नौकरी की पूरी जानकारी: हर भाग खुलने-बंद होने वाला (info.json से, हर तथ्य के स्रोत के साथ);
/// 🔊 सुनें — फ़ोन की अपनी आवाज़ (text-to-speech), कोई बाहरी आवाज़-फ़ाइल नहीं।
class ExamInfoScreen extends StatefulWidget {
  const ExamInfoScreen({super.key, required this.exam, this.syllabus = false, this.onOther});
  final String exam;

  /// "सिलेबस" से खुला: विषय और अध्याय सबसे ऊपर
  final bool syllabus;

  /// "दूसरी नौकरियाँ / दूसरे सिलेबस" बटन (मेनू से खुले पन्ने पर)
  final VoidCallback? onOther;
  @override
  State<ExamInfoScreen> createState() => _ExamInfoScreenState();
}

class _ExamInfoScreenState extends State<ExamInfoScreen> {
  FlutterTts? _tts;
  String? _speaking;

  static const order = [
    'current_status', 'eligibility', 'physical_standards', 'pet', 'written_exam', 'syllabus', 'selection_process',
    'posts_and_vacancies', 'vacancies', 'cutoffs', 'how_to_apply', 'official_website', 'bihar_aro_note',
  ];

  Future<void> _speak(String id, String text) async {
    try {
      _tts ??= FlutterTts();
      if (_speaking == id) {
        await _tts!.stop();
        setState(() => _speaking = null);
        return;
      }
      await _tts!.stop();
      // जानकारी का पाठ हिंदी में है — हिंदी आवाज़
      await _tts!.setLanguage('hi-IN');
      await _tts!.setSpeechRate(.45);
      _tts!.setCompletionHandler(() {
        if (mounted) setState(() => _speaking = null);
      });
      setState(() => _speaking = id);
      await _tts!.speak(text.length > 3900 ? text.substring(0, 3900) : text);
    } catch (_) {
      if (mounted) {
        setState(() => _speaking = null);
        toast(context, AppScope.read(context).s.t('tts_fail'));
      }
    }
  }

  @override
  void dispose() {
    _tts?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Scaffold(
      appBar: GoldTitleBar(title: st.examName(widget.exam)),
      // दौर 2 (जाँच-रिपोर्ट #2): पहले `!hasData → Loading()` बिना त्रुटि-शाखा (info.json न खुले तो अनंत चक्र) → AsyncBody
      body: AsyncBody<ExamInfo>(
        id: 'exam_info',
        load: () async {
          await st.repo.manifest(widget.exam);
          return st.repo.info(widget.exam);
        },
        isEmpty: (info) => info.sections.isEmpty && info.conflicts.isEmpty,
        emptyText: s.t('pz_info_empty'),
        builder: (context, info) {
          final man = st.repo.manifestIfLoaded(widget.exam);
          final secs = {
            ...info.sections,
            if (!info.sections.containsKey('syllabus') && man != null)
              'syllabus': {
                'value': {for (final x in man.subjects) x.name(st.lang): [for (final c in x.chapters) c.name(st.lang)]},
                'note': s.t('info_syl_note'),
              },
          };
          final keys = [
            if (widget.syllabus) 'syllabus',
            for (final k in [...order.where(secs.containsKey), ...secs.keys.where((k) => !order.contains(k))])
              if (!widget.syllabus || k != 'syllabus') k,
          ];
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
            // परिचय: पतला कटे-कोने वाला डिब्बा (पहले बड़ा InfoBox)
            OpCard(
              key: const ValueKey('exam_info_head'),
              edge: C.notes.withValues(alpha: .7),
              pad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(info.name('hi'), style: ts(16, w: FontWeight.w800, h: 1.25)),
                if (st.lang == 'en') Text(info.name('en'), style: ts(12.5, c: C.muted)),
                if (info.basis != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(info.basis!, style: ts(12.5, c: C.muted, h: 1.35))),
                const SizedBox(height: 3),
                Text(s.f('info_checked', {'d': info.checked}), style: tiny),
                if (st.lang == 'en') ...[const SizedBox(height: 2), Text(s.t('info_hindi_only'), style: tiny)],
              ]),
            ),
            const SizedBox(height: 8),
            if (widget.onOther != null) ...[
              GameBtn(key: const ValueKey('exam_info_other'), label: s.t(widget.syllabus ? 'info_other_syl' : 'info_other_job'), icon: Icons.swap_horiz_rounded, kind: GameBtnKind.dark, color: G.cyan, height: 40, onTap: widget.onOther),
              const SizedBox(height: 8),
            ],
            for (final k in keys)
              _Section(
                id: k,
                startOpen: widget.syllabus && k == 'syllabus',
                title: s.has('sec_$k') ? s.t('sec_$k') : _human(k),
                node: secs[k],
                speaking: _speaking == k,
                onSpeak: () => _speak(k, '${s.t('sec_$k')}. ${flatten(secs[k], s)}'),
              ),
            if (info.conflicts.isNotEmpty)
              _Section(id: 'conflicts', title: s.t('sec_conflicts'), node: info.conflicts, speaking: false, onSpeak: null),
          ]);
        },
      ),
    );
  }
}

String _human(String k) => k.replaceAll('_', ' ');

bool _isSecondary(Object? n) => n is Map && n['secondary'] == true;

/// पढ़कर सुनाने के लिए सादा पाठ
String flatten(Object? n, S s) {
  if (n == null) return '';
  if (n is String) return n;
  if (n is num || n is bool) return '$n';
  if (n is List) return n.map((e) => flatten(e, s)).where((e) => e.isNotEmpty).join('। ');
  if (n is Map) {
    if (n.containsKey('value')) return flatten(n['value'], s);
    return n.entries
        .where((e) => !const {'source_url', 'secondary', 'note', 'checked'}.contains(e.key))
        .map((e) => '${s.has('ik_${e.key}') ? s.t('ik_${e.key}') : _human('${e.key}')}: ${flatten(e.value, s)}')
        .join('। ');
  }
  return '$n';
}

class _Section extends StatelessWidget {
  const _Section({this.startOpen = false, required this.id, required this.title, required this.node, required this.speaking, required this.onSpeak});
  final bool startOpen;
  final String id, title;
  final Object? node;
  final bool speaking;
  final VoidCallback? onSpeak;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    // दौर 2: गोल (16) बड़ा कार्ड → कटे कोने की पतली एक-रंग पट्टी, बाएँ हरी किनार
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Color.alphaBlend(C.notes.withValues(alpha: .08), const Duo(0xFF111628, 0xFFFFFDF6, 0xFFFFFFFF)),
        clipBehavior: Clip.antiAlias,
        shape: const ChamferShape(cut: 8, side: BorderSide(color: Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFD5DCE6))),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: OpenBuilder(
           builder: (context, open, setOpen) => ExpansionTile(
            onExpansionChanged: setOpen,
            initiallyExpanded: startOpen,
            trailing: DropArrow(open: open, color: open ? C.notes : C.muted),
            key: PageStorageKey(id),
            tilePadding: const EdgeInsets.only(left: 12, right: 8),
            minTileHeight: Plain.h(44),
            dense: true,
            visualDensity: VisualDensity.compact,
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            iconColor: C.notes,
            collapsedIconColor: C.muted,
            title: Row(children: [
              Container(width: 3, height: 18, color: C.notes),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: ts(14.5, w: FontWeight.w800, h: 1.2))),
              if (onSpeak != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints.tightFor(width: 40, height: Plain.on ? 34 : 40),
                  tooltip: s.t('listen'),
                  onPressed: onSpeak,
                  icon: Icon(speaking ? Icons.stop_circle_rounded : Icons.volume_up_rounded, color: speaking ? C.yellow : C.notes),
                ),
            ]),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [_NodeView(node: node, depth: 0)],
          ),
          ),
        ),
      ),
    );
  }
}

/// info.json का कोई भी मान (पाठ / सूची / map) — स्रोत-लिंक और "secondary" बिल्ले के साथ
class _NodeView extends StatelessWidget {
  const _NodeView({required this.node, required this.depth});
  final Object? node;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final n = node;
    if (n == null) return const SizedBox();
    if (n is String || n is num || n is bool) {
      return Text('$n', style: const TextStyle(fontSize: 15, height: 1.5, color: C.text));
    }
    if (n is List) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final e in n)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: e is Map
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: const ShapeDecoration(color: C.card2, shape: ChamferShape(cut: 6, side: BorderSide(color: C.line))),
                    child: _NodeView(node: e, depth: depth + 1),
                  )
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 8, right: 8), child: Icon(Icons.circle, size: 5, color: C.notes)),
                    Expanded(child: _NodeView(node: e, depth: depth + 1)),
                  ]),
          ),
      ]);
    }
    if (n is Map) {
      // पत्ती: {value, source_url, secondary, note}
      if (n.containsKey('value') || n.containsKey('source_url')) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (n.containsKey('value')) _NodeView(node: n['value'], depth: depth + 1),
          if (n['note'] != null) ...[
            const SizedBox(height: 6),
            Text('${s.t('note')}: ${n['note']}', style: small),
          ],
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (_isSecondary(n)) const SecondaryTag(),
            if (n['source_url'] is String)
              InkWell(
                onTap: () => openLink(context, n['source_url'] as String),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('${s.t('source')} ↗', style: const TextStyle(fontSize: 12.5, color: C.blue, fontWeight: FontWeight.w700)),
                ),
              ),
          ]),
        ]);
      }
      // छोटी पंक्ति (जैसे अंक-खाँचा {समय, अंक}): एक लाइन में
      if (n.values.every((v) => v is String || v is num || v is bool) && n.length <= 5) {
        return Text.rich(TextSpan(children: [
          for (final (i, e) in n.entries.indexed) ...[
            if (i > 0) const TextSpan(text: '  ·  ', style: TextStyle(color: C.faint)),
            TextSpan(text: '${s.has('ik_${e.key}') ? s.t('ik_${e.key}') : _human('${e.key}')}: ', style: const TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
            TextSpan(text: '${e.value}'),
          ],
        ]), style: const TextStyle(fontSize: 14.5, height: 1.45, color: C.text));
      }
      // समूह: हर उप-key शीर्षक के साथ
      final entries = n.entries.where((e) => e.key != 'checked').toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.has('ik_${e.key}') ? s.t('ik_${e.key}') : _human('${e.key}'),
                  style: TextStyle(fontSize: depth == 0 ? 15 : 13.5, fontWeight: FontWeight.w800, color: depth == 0 ? C.notes : C.muted)),
              const SizedBox(height: 4),
              _NodeView(node: e.value, depth: depth + 1),
            ]),
          ),
      ]);
    }
    return Text('$n');
  }
}
