import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../engine/study_pick.dart';
import '../pdf/notes_pdf_repo.dart';
import '../screens/notes_pdf.dart';
import 'common.dart';
import 'gfx/game.dart';
import 'page_kit.dart';
import 'premium_gate.dart';

/// परीक्षा × विषय की एक विश्लेषण PDF (निदेशक, 26 दिसंबर 2026): विषय के हर टॉपिक का विश्लेषण और उसी के नीचे वन-लाइनर।
/// सूची की चाबी 'analysis/<परीक्षा>/<विषय-कोड>'; उस विषय की PDF सूची में न हो तो बटन नहीं दिखता।
class AnalysisPdfs {
  AnalysisPdfs._();

  /// जिस टॉपिक का मास्टर-कोड नहीं (दरोगा, सिपाही), उसका विषय
  static const _subject = {
    'history': 'HIS', 'geography': 'GEO', 'polity': 'POL', 'economy': 'ECO', 'physics': 'PHY', 'chemistry': 'CHE', 'bio': 'BIO', 'general_science': 'STC', //
    'bihar_gk': 'BHR', 'current_affairs': 'CA', 'maths': 'MAT', 'reasoning': 'REA', 'hindi': 'HIN', 'english': 'ENG', 'misc': 'SGK', 'comprehension': 'CMP',
  };

  /// इनकी अलग PDF न हो तो ये स्थैतिक GK वाली में हैं
  static const _inGk = {'ART', 'ENV', 'STC', 'LAW'};

  /// जिन परीक्षाओं में कई विषयों की एक ही PDF है (गिनती PDF के पहले पन्ने से मिलाई, 26 दिसंबर 2026)
  static final _joint = <String, Map<String, String>>{
    'capf': {'PHY': 'SCI', 'CHE': 'SCI', 'BIO': 'SCI', 'ENV': 'SCI', 'STC': 'SCI', 'MAT': 'GMA', 'REA': 'GMA', 'ART': 'HIS'},
    'bpsc': _bpsc,
    'bpsc_ldc': _bpsc,
    'bpsc_aedo': {'PHY': 'SCI', 'CHE': 'SCI', 'BIO': 'SCI', 'STC': 'SCI', 'ENV': 'GEO', 'SGK': 'CA', 'ART': 'HIS'},
    'bihar_civil_court': {
      for (final c in ['HIS', 'GEO', 'POL', 'ECO', 'BHR', 'PHY', 'CHE', 'BIO', 'STC', 'ENV', 'SGK', 'ART', 'CA']) c: 'GS', //
    },
    'alp': {'ENV': 'BIO', 'HIS': 'GAS', 'GEO': 'GAS', 'POL': 'GAS', 'ECO': 'GAS', 'SGK': 'GAS', 'ART': 'GAS', 'STC': 'GAS'},
  };

  static const _bpsc = {'PHY': 'SCI', 'CHE': 'SCI', 'BIO': 'SCI', 'STC': 'SCI', 'ENV': 'GEO', 'MAT': 'GMA', 'REA': 'GMA', 'SGK': 'CA', 'ART': 'CA'};

  static String _code(Topic t) => t.mt == null ? _subject[t.chapter.subject.id] ?? '' : (t.mt!.startsWith('STC-COM') ? 'COM' : t.mt!.split('-').first);

  /// चुनाव के कोड, ज़्यादा टॉपिक वाला पहले
  static List<String> codes(StudyPick p) {
    final n = <String, int>{};
    for (final t in p.topic != null ? [p.topic!] : [for (final c in p.chapter == null ? p.subject.chapters : [p.chapter!]) ...c.topics]) {
      final c = _code(t);
      if (c.isNotEmpty) n[c] = (n[c] ?? 0) + 1;
    }
    return n.keys.toList()..sort((a, b) => n[b]!.compareTo(n[a]!));
  }

  static String key(String exam, String code) => 'analysis/$exam/$code';

  static Future<List<String>> find(NotesPdfRepo repo, String exam, StudyPick p) async {
    final out = <String>{};
    for (final c in codes(p)) {
      // कंप्यूटर की अलग PDF केवल कुछ परीक्षाओं में; बाकी में वह विज्ञान-तकनीक (STC) के साथ है
      final base = c == 'COM' ? 'STC' : c;
      for (final k in [c, if (base != c) base, ?_joint[exam]?[base], if (_inGk.contains(base)) 'SGK']) {
        if (await repo.find(key(exam, k), 'hi') == null) continue;
        out.add(k);
        break;
      }
    }
    // पूरा विषय चुना हो तो विषय के अपने नाम वाली PDF भी (Group-D: कंप्यूटर का कोई अलग टॉपिक नहीं, पर PDF है)
    final own = _subject[p.subject.id];
    if (p.topic == null && p.chapter == null && own != null && await repo.find(key(exam, own), 'hi') != null) out.add(own);
    return out.toList();
  }
}

class AnalysisPdfButtons extends StatefulWidget {
  const AnalysisPdfButtons({super.key, required this.exam, required this.pick, this.repo});
  final String exam;
  final StudyPick pick;
  final NotesPdfRepo? repo;
  @override
  State<AnalysisPdfButtons> createState() => _AnalysisPdfButtonsState();
}

class _AnalysisPdfButtonsState extends State<AnalysisPdfButtons> {
  List<String> _codes = const [];

  @override
  void initState() {
    super.initState();
    unawaited(() async {
      final l = await AnalysisPdfs.find(widget.repo ?? NotesPdfRepo.instance, widget.exam, widget.pick);
      if (mounted && l.isNotEmpty) setState(() => _codes = l);
    }());
  }

  Future<void> _open(String code) async {
    final st = AppScope.read(context);
    String title(String l) => st.s.f('tt_pdf_of', {'s': st.s.t('tt_pdf_$code')});
    // पूरे विषय की PDF: मुफ़्त महीने के बाद PRO में
    if (!ProAccess.unlocked && !await ensurePremium(context, what: title) || !mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => NotesPdfScreen(pdf: (key: AnalysisPdfs.key(widget.exam, code), title: title(st.lang)), lang: 'hi', repo: widget.repo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_codes.isEmpty) return const SizedBox.shrink();
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(children: [
        for (final c in _codes)
          GameBtn(
            key: ValueKey('tt_pdf_$c'),
            label: s.f('tt_pdf', {'s': s.t('tt_pdf_$c')}),
            icon: Icons.picture_as_pdf_rounded,
            kind: GameBtnKind.danger,
            onTap: () => _open(c),
          ),
        KitNote(s.t('tt_pdf_s')),
      ]),
    );
  }
}
