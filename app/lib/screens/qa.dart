import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/photo_avatar.dart' show PersonPhotoOr;
import '../widgets/coach_marks.dart';

import '../cloud/cloud_service.dart';
import '../cloud/qa_logic.dart';
import '../cloud/qa_service.dart';
import '../cloud/sync_logic.dart' show maskMessage;
import '../content/models.dart';
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../widgets/sensitive.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';

/// सवाल-जवाब: कोई भी (login) पूछे; 60%+ सही उत्तर वाले जवाब दें; 3 योग्य छात्र या पूछने वाला "सही" कहे तो ✅ सत्यापित।
/// कोई सीधा संदेश (DM) नहीं। फ़ोन नंबर/लिंक/गाली अपने-आप छिपते हैं। हर पोस्ट/जवाब पर शिकायत; 3 पर अपने-आप छिपे।
QaService qaOf(BuildContext context) => QaService.of(AppScope.read(context).cloud);

String _ago(BuildContext context, DateTime? at) {
  final st = AppScope.of(context);
  if (at == null) return '';
  final (k, n) = qaAgo(at, st.now);
  return st.s.f(k == 'qa_ago_day' && n == 1 ? 'qa_ago_day1' : k, {'n': n});
}

String subjectName(BuildContext context, String exam, String id) {
  final st = AppScope.of(context);
  if (id == 'all') return st.s.t('qa_all');
  return st.repo.manifestIfLoaded(exam)?.subject(id)?.name(st.lang) ?? id;
}

/// योग्य नहीं — निदेशक का वाक्य + अभी के आँकड़े
class QaGateNote extends StatelessWidget {
  const QaGateNote({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final qa = QaService.of(st.cloud);
    final g = qa.gate;
    final stats = qa.stats;
    if (g == QaGate.ok) return CommHint(s.f('qa_can_answer', {'p': stats.pct}), icon: Icons.verified_rounded, color: G.green);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CommHint(s.t('qa_gate'), icon: Icons.lock_clock_rounded, color: G.amber),
      CommHint(
        g == QaGate.fewCoins ? s.f('qa_gate_coins', {'n': QaRules.minEarned}) : s.f('qa_gate_now', {'p': stats.pct, 'n': stats.attempted, 'm': QaRules.minAttempts}),
        icon: Icons.insights_rounded,
        color: G.amber,
      ),
    ]);
  }
}

class QaScreen extends StatefulWidget {
  const QaScreen({super.key, this.initial, this.exam, this.phase});

  /// screenshot-टेस्ट: पृष्ठभूमि की गति रोकें
  final double? phase;

  /// घंटी/सूचना से: यही परीक्षा
  final String? exam;

  /// टेस्ट/golden: सर्वर की जगह तय सूची
  final List<QaQuestion>? initial;
  @override
  State<QaScreen> createState() => QaScreenState();
}

class QaScreenState extends State<QaScreen> {
  late String exam = Flavor.lockedExam ?? widget.exam ?? AppScope.read(context).exam;
  String subj = 'all';
  Future<List<QaQuestion>?>? _f;

  @override
  void initState() {
    super.initState();
    maybeShowTour(context, 'qa'); // v0.3.3
    _load();
    if (widget.initial == null) {
      final qa = qaOf(context);
      unawaited(qa.ensureUser());
      unawaited(qa.checkMyAnswers().then((n) {
        if (n > 0 && mounted) toast(context, AppScope.read(context).s.f('qa_coins_got', {'n': n}));
      }));
    }
  }

  void _load({bool refresh = false}) {
    if (widget.initial != null) {
      _f = Future.value([for (final q in widget.initial!) if (q.exam == exam && (subj == 'all' || q.subj == subj)) q]);
      return;
    }
    final st = AppScope.read(context);
    unawaited(st.repo.manifest(exam).then((_) {
      if (mounted) setState(() {});
    }, onError: (_) {}));
    _f = qaOf(context).list(exam: exam, subj: subj, refresh: refresh);
  }

  /// v0.3.4: दूसरों के संदेश — रिकॉर्डिंग शुरू होने पर एक बार सूचना
  @override
  Widget build(BuildContext context) => OthersMessagesNotice(child: Builder(builder: _buildScreen));

  Widget _buildScreen(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final man = st.repo.manifestIfLoaded(exam);
    final exams = [...st.profile.exams.where(st.examAvailable), if (!st.profile.exams.contains(exam)) exam];
    final pal = CommPalette.of();
    // v0.3.7 (निदेशक): एक ही पन्ना — ऊपर सीधा पूछने का डिब्बा, नीचे सवाल। नियॉन स्क्वॉड (20 दिसं): PlayerBar → शीर्षक → औज़ार।
    return CommPage(
      title: s.t('qa_title'),
      icon: Icons.forum_rounded,
      voiceId: 'qa',
      voiceIntro: true,
      phase: widget.phase,
      toolsLeft: CommChipBtn(key: const ValueKey('qa_refresh'), label: s.t('refresh'), icon: Icons.refresh_rounded, color: pal.accent, filled: false, onTap: () => setState(() => _load(refresh: true))),
      children: [
        QaComposer(
          key: ValueKey('qa_composer_$exam'),
          exam: exam,
          exams: exams,
          subj: subj == 'all' ? null : subj,
          onExam: (e) => setState(() {
            exam = e;
            subj = 'all';
            _load();
          }),
          onPosted: () => setState(() => _load(refresh: true)),
        ),
        const SizedBox(height: 8),
        const QaGateNote(),
        CommSection(s.f('s7_qa_list_t', {'e': st.examName(exam)}), color: pal.strips[4]),
        SizedBox(
          height: Plain.h(40),
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final id in ['all', for (final x in man?.subjects ?? const <Subject>[]) if (x.q > 0) x.id])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: CommPick(
                  key: ValueKey('qa_f_$id'),
                  label: subjectName(context, exam, id),
                  selected: id == subj,
                  color: pal.strips[4],
                  onTap: () => setState(() {
                    subj = id;
                    _load();
                  }),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<QaQuestion>?>(
          future: _f,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(20), child: Loading());
            final l = snap.data;
            if (l == null) return CommHint(s.t(qaOf(context).lastListError ?? 'cl_offline'), icon: Icons.cloud_off_rounded, color: G.muted);
            if (l.isEmpty) return CommHint(s.t('qa_none'), icon: Icons.help_outline_rounded, color: G.muted);
            return Column(children: [for (final q in l) QaQuestionTile(q: q, onChanged: () => setState(() => _load(refresh: true)))]);
          },
        ),
      ],
    );
  }
}

class QaQuestionTile extends StatelessWidget {
  const QaQuestionTile({super.key, required this.q, this.onChanged});
  final QaQuestion q;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final pal = CommPalette.of();
    final k = q.ok ? G.green : pal.strips[4];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OpGesture(
          key: ValueKey('qa_q_${q.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            await Navigator.push(context, page(QaQuestionScreen(q: q)));
            onChanged?.call();
          },
          child: CommCard(
            color: k,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: CommTag(subjectName(context, q.exam, q.subj), color: pal.strips[2])),
                if (q.ok) ...[const SizedBox(width: 5), CommTag(s.t('qa_verified'), color: G.green, icon: Icons.verified_rounded, solid: true)],
                const Spacer(),
                if (q.img) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.photo_rounded, size: 16, color: G.muted)),
                Text(_ago(context, q.at), style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: G.faint)),
              ]),
              const SizedBox(height: 6),
              Text(q.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w700, color: C.hi, height: 1.35)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Text(q.deletedUser ? s.t('ch_deleted_user') : '@${q.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: G.lift(pal.accent, .3), fontWeight: FontWeight.w800))),
                Icon(Icons.forum_rounded, size: 15, color: G.lift(k, .3)),
                const SizedBox(width: 4),
                Text(q.ans == 1 ? s.t('qa_n_answer1') : s.f('qa_n_answers', {'n': q.ans}), style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w700, color: G.lift(k, .3))),
              ]),
            ]),
          ),
        ),
    );
  }
}

// ------------------------------------------------------------ पूछना

/// अलग पन्ना (पुराने रास्तों/टेस्ट के लिए) — अब वही एक डिब्बा [QaComposer]
class QaAskScreen extends StatelessWidget {
  const QaAskScreen({super.key, required this.exam, this.subj, this.initialText, this.initialPhoto});
  final String exam;
  final String? subj;

  /// टेस्ट/golden
  final String? initialText;
  final Uint8List? initialPhoto;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return CommPage(title: s.t('qa_ask'), icon: Icons.edit_note_rounded, children: [
      QaComposer(exam: exam, subj: subj, initialText: initialText, initialPhoto: initialPhoto, onPosted: () => Navigator.pop(context, true)),
    ]);
  }
}

/// फ़ोटो चुनना = Android का सिस्टम Photo Picker (Android 13+; 11–12 पर Google Play का backport; उससे पुराने पर
/// documents UI — ACTION_OPEN_DOCUMENT)। ऐप को कोई storage/media अनुमति नहीं चाहिए, फ़ोन की बाकी फ़ोटो ऐप नहीं देखता।
/// कैमरा = फ़ोन का कैमरा-ऐप (ACTION_IMAGE_CAPTURE)। manifest में CAMERA पहले से है (v0.3.4 रिकॉर्डिंग का चेहरा-गोला), इसलिए
/// image_picker उसी पुरानी अनुमति को (न दी हो तो) पूछता है — कोई नई अनुमति नहीं जुड़ती (कुल 15 ही)।
void usePhotoPicker() {
  final p = ImagePickerPlatform.instance;
  if (p is ImagePickerAndroid) p.useAndroidPhotoPicker = true;
}

/// v0.3.7 सवाल पूछने का एक डिब्बा: परीक्षा ⌄ · विषय ⌄ · "अपना सवाल यहाँ लिखें" · गैलरी/कैमरा · भेजें — कोई दूसरा क़दम नहीं
class QaComposer extends StatefulWidget {
  const QaComposer({super.key, required this.exam, this.exams = const [], this.subj, this.onExam, this.onPosted, this.initialText, this.initialPhoto});
  final String exam;
  final List<String> exams;
  final String? subj;
  final ValueChanged<String>? onExam;
  final VoidCallback? onPosted;
  final String? initialText;
  final Uint8List? initialPhoto;
  @override
  State<QaComposer> createState() => QaComposerState();
}

class QaComposerState extends State<QaComposer> {
  late final text = TextEditingController(text: widget.initialText ?? '');
  String? subj;
  Uint8List? photo;
  bool busy = false, compressing = false;

  @override
  void initState() {
    super.initState();
    subj = widget.subj;
    photo = widget.initialPhoto;
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final s = AppScope.read(context).s;
    usePhotoPicker();
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 2048, maxHeight: 2048, imageQuality: 92);
      if (f == null) return;
      setState(() => compressing = true);
      final raw = await f.readAsBytes();
      final out = await compute(compressPhoto, raw);
      if (!mounted) return;
      setState(() {
        compressing = false;
        photo = out;
      });
      if (out == null) toast(context, s.t('qa_photo_fail'));
    } catch (_) {
      if (!mounted) return;
      setState(() => compressing = false);
      toast(context, s.t(src == ImageSource.camera ? 's7_qa_cam_fail' : 'qa_photo_fail'));
    }
  }

  Future<void> _send() async {
    final st = AppScope.read(context);
    final s = st.s;
    if (subj == null) {
      toast(context, s.t('qa_pick_subj'));
      return;
    }
    final m = maskMessage(text.text);
    setState(() => busy = true);
    final e = await qaOf(context).ask(exam: widget.exam, subj: subj!, text: text.text, photo: photo);
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      toast(context, s.f(e.$1, {'s': e.$2}));
      return;
    }
    toast(context, s.t(m.phone || m.abuse ? 'qa_posted_masked' : 'qa_posted'));
    text.clear();
    setState(() => photo = null);
    widget.onPosted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final man = st.repo.manifestIfLoaded(widget.exam);
    final subjects = [for (final x in man?.subjects ?? const <Subject>[]) if (x.q > 0) x];
    final exams = widget.exams.isEmpty ? [widget.exam] : widget.exams;
    final pal = CommPalette.of();
    final k = pal.accent;
    final ready = !busy && !compressing && subj != null && text.text.trim().length >= QaRules.questionMin;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 5, left: 2),
          child: Text(t, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: Plain.title(G.lift(k, .45)), height: 1.1)),
        );
    Widget picks(Key key, List<Widget> kids) => SizedBox(height: Plain.h(38), child: ListView(key: key, scrollDirection: Axis.horizontal, children: [for (final w in kids) Padding(padding: const EdgeInsets.only(right: 6), child: w)]));
    return CommCard(
      key: const ValueKey('qa_composer'),
      color: k,
      pad: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CommHexIcon(Icons.edit_note_rounded, color: k, size: 26),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('s7_qa_ask_t'), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi, height: 1.1))),
        ]),
        const SizedBox(height: 8),
        // सिपाही-ऐप: परीक्षा तय है — परीक्षा का चुनाव नहीं
        if (!Flavor.isConstable && exams.length > 1) ...[
          label(s.t('s7_qa_exam_l')),
          picks(const ValueKey('qa_exam'), [
            for (final e in exams) CommPick(key: ValueKey('qa_exam_$e'), label: st.examName(e), icon: Icons.school_rounded, selected: e == widget.exam, color: pal.strips[3], onTap: e == widget.exam ? null : () => widget.onExam?.call(e)),
          ]),
          const SizedBox(height: 6),
        ],
        label(s.t('s7_qa_subj_l')),
        picks(const ValueKey('qa_subj'), [
          for (final x in subjects) CommPick(key: ValueKey('qa_subj_${x.id}'), label: x.name(st.lang), selected: subj == x.id, color: pal.strips[2], onTap: () => setState(() => subj = x.id)),
        ]),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('qa_text'),
          controller: text,
          minLines: 3,
          maxLines: 8,
          maxLength: QaRules.questionMax,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi, height: 1.35),
          decoration: commInputDeco(s.t('s7_qa_write'), color: k),
        ),
        if (photo != null)
          CommCard(
            color: G.green,
            pad: const EdgeInsets.fromLTRB(6, 6, 4, 6),
            child: Row(children: [
              ClipPath(clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 6)), child: Image.memory(photo!, width: 52, height: 52, fit: BoxFit.cover, gaplessPlayback: true)),
              const SizedBox(width: 10),
              Expanded(child: Text(s.f('qa_photo_ready', {'kb': (photo!.length / 1024).ceil()}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: 12.5, color: Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036)))),
              CommChipBtn(label: '', tooltip: s.t('delete'), icon: Icons.close_rounded, color: G.muted, filled: false, onTap: () => setState(() => photo = null)),
            ]),
          )
        else
          Row(children: [
            Expanded(child: GameBtn(key: const ValueKey('qa_gallery'), label: s.t('cx_qa_gallery'), icon: Icons.photo_library_rounded, kind: GameBtnKind.dark, color: pal.strips[2], height: 40, onTap: compressing ? null : () => _pick(ImageSource.gallery))),
            const SizedBox(width: 8),
            Expanded(child: GameBtn(key: const ValueKey('qa_camera'), label: s.t('cx_qa_camera'), icon: Icons.photo_camera_rounded, kind: GameBtnKind.dark, color: pal.strips[4], height: 40, onTap: compressing ? null : () => _pick(ImageSource.camera))),
          ]),
        if (compressing) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('qa_photo_making'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: G.muted))),
        const SizedBox(height: 8),
        CommHint(s.t('qa_rule_mask'), icon: Icons.shield_rounded, color: G.green),
        GameBtn(key: const ValueKey('qa_send'), label: s.t('qa_send'), icon: Icons.send_rounded, height: 42, loop: ready, onTap: ready ? _send : null),
        if (subj == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(s.t('s7_qa_need_subj'), key: const ValueKey('qa_send_why'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w700, color: Duo(0xFFFFD27A, 0xFF815703, 0xFF1457B8))),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------ एक सवाल + जवाब

class QaQuestionScreen extends StatefulWidget {
  const QaQuestionScreen({super.key, required this.q, this.initialAnswers, this.initialPhoto});
  final QaQuestion q;

  /// टेस्ट/golden
  final List<QaAnswer>? initialAnswers;
  final Uint8List? initialPhoto;
  @override
  State<QaQuestionScreen> createState() => QaQuestionScreenState();
}

class QaQuestionScreenState extends State<QaQuestionScreen> {
  late Future<List<QaAnswer>> _f = widget.initialAnswers != null ? Future.value(widget.initialAnswers!) : qaOf(context).answers(widget.q.id);
  final text = TextEditingController();
  Future<Uint8List?>? _photo;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPhoto != null) _photo = Future.value(widget.initialPhoto);
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void _reload() {
    if (widget.initialAnswers != null) return;
    setState(() => _f = qaOf(context).answers(widget.q.id));
  }

  /// ब्लॉक / रिपोर्ट — दो विकल्प (कम्युनिटी में हर जगह एक जैसा)
  Future<void> _mod(String uid, {QaAnswer? a}) async {
    final r = await showCommSheet<String>(
      context,
      builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CommSheetTitle('@${a?.name ?? widget.q.name}', icon: Icons.shield_rounded, color: G.red),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: CommStrip(
                key: const ValueKey('qa_mod_block'),
                color: G.red,
                height: Plain.h(50),
                lead: const CommHexIcon(Icons.block_rounded, color: G.red, size: 30),
                title: s.t('rb_block_t'),
                sub: s.t('cx_qa_block_s'),
                trailing: const StripGo(color: G.red),
                onTap: () => Navigator.pop(c, 'b'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: CommStrip(
                key: const ValueKey('qa_mod_report'),
                color: G.orange,
                height: Plain.h(50),
                lead: const CommHexIcon(Icons.flag_rounded, color: G.orange, size: 30),
                title: s.t(a == null ? 'cx_qa_rep_q' : 'cx_qa_rep_a'),
                sub: s.t('cx_qa_rep_s'),
                trailing: const StripGo(color: G.orange),
                onTap: () => Navigator.pop(c, 'r'),
              ),
            ),
          ]),
        ),
      );
    },
    );
    if (r == null || !mounted) return;
    if (r == 'b') {
      await _block(uid);
    } else {
      await _report(a: a);
    }
  }

  /// रिपोर्ट: कारण ज़रूरी + लाल चेतावनी। सबूत = वही प्रश्न/उत्तर का पाठ, जो रिपोर्ट के साथ अपने-आप जाता है
  /// (qa_service: reports/{id}.text), इसलिए यहाँ अलग स्क्रीनशॉट नहीं।
  Future<void> _report({QaAnswer? a}) async {
    final s = AppScope.read(context).s;
    final why = await showCommSheet<String>(
      context,
      builder: (c) {
      final s = AppScope.of(c).s;
        String? pick;
        return StatefulBuilder(
          builder: (c, set) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CommSheetTitle(s.t(a == null ? 'cx_qa_rep_q' : 'cx_qa_rep_a'), icon: Icons.flag_rounded, color: G.red),
                const QaFalseReportWarning(),
                CommSection(s.t('rb_s1'), color: G.orange),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final r in QaService.reportReasons) CommPick(key: ValueKey('qa_why_$r'), label: s.t('qa_why_$r'), selected: pick == r, color: G.orange, onTap: () => set(() => pick = r)),
                ]),
                const SizedBox(height: 8),
                CommHint(s.t('cx_qa_rep_proof'), icon: Icons.verified_user_rounded, color: G.muted),
                const SizedBox(height: 4),
                GameBtn(key: const ValueKey('qa_rep_send'), label: s.t('rb_send'), icon: Icons.flag_rounded, kind: GameBtnKind.danger, height: 42, onTap: pick == null ? null : () => Navigator.pop(c, pick)),
              ]),
            ),
          ),
        );
      },
    );
    if (why == null || !mounted) return;
    final e = await qaOf(context).report(q: widget.q, a: a, why: why);
    if (!mounted) return;
    toast(context, s.t(e ?? 'qa_reported'));
    _reload();
  }

  Future<void> _block(String uid) async {
    final s = AppScope.read(context).s;
    await qaOf(context).block(uid);
    if (!mounted) return;
    toast(context, s.t('qa_blocked'));
    if (uid == widget.q.uid) {
      Navigator.pop(context);
    } else {
      _reload();
    }
  }

  Future<void> _answer() async {
    final st = AppScope.read(context);
    final s = st.s;
    final m = maskMessage(text.text);
    setState(() => busy = true);
    final e = await qaOf(context).answer(widget.q, text.text);
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      toast(context, s.f(e.$1, {'s': e.$2}));
      return;
    }
    text.clear();
    toast(context, s.t(m.phone || m.abuse ? 'qa_answered_masked' : 'qa_answered'));
    _reload();
  }

  /// v0.3.4: दूसरों के संदेश — रिकॉर्डिंग शुरू होने पर एक बार सूचना
  @override
  Widget build(BuildContext context) => OthersMessagesNotice(child: Builder(builder: _buildScreen));

  Widget _buildScreen(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final q = widget.q;
    final qa = QaService.of(st.cloud);
    final mine = q.uid == st.cloud.uid;
    final pal = CommPalette.of();
    final canSend = !busy && text.text.trim().length >= QaRules.answerMin;
    return CommPage(
      title: s.t('qa_title'),
      icon: Icons.forum_rounded,
      toolsLeft: !mine && !q.deletedUser
          ? CommChipBtn(key: const ValueKey('qa_mod_q'), label: s.t('fs_block'), icon: Icons.shield_rounded, color: G.red, filled: false, onTap: () => _mod(q.uid))
          : null,
      bottom: qa.eligible
          ? Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('qa_answer_field'),
                  controller: text,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: QaRules.answerMax,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi),
                  decoration: commInputDeco(s.t('qa_answer_hint'), color: G.green, counter: ''),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 92, child: GameBtn(key: const ValueKey('qa_answer_send'), label: s.t('cx_qa_answer_go'), icon: Icons.send_rounded, kind: GameBtnKind.accent, color: G.green, height: 42, onTap: canSend ? _answer : null)),
            ])
          : CommHint(s.t('cx_qa_locked'), icon: Icons.lock_rounded, color: G.amber),
      children: [
        // v0.3.7 (निदेशक): जवाब का बटन बंद क्यों — सबसे ऊपर साफ़ चेतावनी
        if (!qa.eligible) ...[const QaAnswerRuleBox(), const SizedBox(height: 4)],
        CommCard(
          key: const ValueKey('qa_q_card'),
          color: pal.strips[4],
          pad: const EdgeInsets.fromLTRB(12, 9, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // 320 dp / लंबे परीक्षा-नाम पर भी (पंक्ति टूटे, कटे नहीं)
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              CommTag(subjectName(context, q.exam, q.subj), color: pal.strips[2]),
              CommTag(st.examName(q.exam), color: G.muted),
              Text(_ago(context, q.at), style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: G.faint)),
            ]),
            const SizedBox(height: 8),
            Text(q.text, style: const TextStyle(fontFamily: 'Mukta', fontSize: 16.5, fontWeight: FontWeight.w700, color: C.hi, height: 1.4)),
            if (q.img) ...[
              const SizedBox(height: 8),
              _photoBox(),
            ],
            const SizedBox(height: 8),
            Text(q.deletedUser ? s.t('ch_deleted_user') : s.f('qa_asked_by', {'u': q.name}), style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w700, color: G.lift(pal.accent, .3))),
          ]),
        ),
        CommSection(s.t('qa_answers'), color: G.green),
        FutureBuilder<List<QaAnswer>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData) return const Padding(padding: EdgeInsets.all(20), child: Loading());
            final l = snap.data!;
            if (l.isEmpty) return CommHint(s.t('qa_no_answers'), icon: Icons.forum_outlined, color: G.muted);
            return Column(children: [
              for (final a in l)
                _AnswerTile(
                  a: a,
                  q: q,
                  voted: qa.voted.contains('${q.id}/${a.uid}'),
                  onVote: () async {
                    final e = await qa.vote(q, a);
                    if (!context.mounted) return;
                    toast(context, s.t(e ?? 'qa_voted_ok'));
                    _reload();
                  },
                  onMark: () async {
                    final e = await qa.markCorrect(q, a);
                    if (!context.mounted) return;
                    toast(context, s.t(e ?? 'qa_marked'));
                    _reload();
                  },
                  onMod: () => _mod(a.uid, a: a),
                ),
            ]);
          },
        ),
      ],
    );
  }

  Widget _photoBox() {
    final s = AppScope.of(context).s;
    if (_photo == null) {
      return OpGesture(
        key: const ValueKey('qa_photo_tap'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _photo = qaOf(context).photo(widget.q.id)),
        child: CommHint(s.t('qa_photo_tap'), icon: Icons.image_rounded, color: CommPalette.of().strips[2]),
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _photo,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 120, child: Loading());
        final b = snap.data;
        if (b == null) return CommHint(s.t('qa_photo_gone'), icon: Icons.image_not_supported_rounded, color: G.muted);
        return ClipPath(
          clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 10)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: InteractiveViewer(maxScale: 4, child: Image.memory(b, fit: BoxFit.contain, gaplessPlayback: true)),
          ),
        );
      },
    );
  }
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({required this.a, required this.q, required this.voted, required this.onVote, required this.onMark, required this.onMod});
  final QaAnswer a;
  final QaQuestion q;
  final bool voted;
  final VoidCallback onVote, onMark, onMod;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final me = st.cloud.uid;
    final qa = QaService.of(st.cloud);
    final own = a.uid == me;
    final asker = q.uid == me;
    final pal = CommPalette.of();
    final k = a.ok ? G.green : pal.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CommCard(
        key: ValueKey('qa_ans_${a.uid}'),
        color: k,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            HexAvatar(size: 28, ring: k, child: PersonPhotoOr(uid: a.uid, size: 60, fallback: LetterFace(a.name, color: commColorFor(a.name)))),
            const SizedBox(width: 7),
            Expanded(child: Text(a.deletedUser ? s.t('ch_deleted_user') : '@${a.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13.5, color: a.deletedUser ? G.faint : G.lift(k, .3)))),
            if (a.ok) CommTag(s.t('qa_verified'), color: G.green, icon: Icons.verified_rounded, solid: true),
            if (!own && !a.deletedUser) CommChipBtn(key: ValueKey('qa_mod_${a.uid}'), label: '', tooltip: s.t('fs_block'), icon: Icons.flag_rounded, color: G.red, filled: false, onTap: onMod),
          ]),
          const SizedBox(height: 4),
          Text(a.text, style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: Duo(0xFFE9ECFF, 0xFF3A425E, 0xFF56657A), height: 1.45)),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: Text(
                '${a.byAsker ? s.t('qa_by_asker') : s.f('qa_votes', {'n': a.votes, 'm': QaRules.verifyVotes})} · ${_ago(context, a.at)}',
                style: TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w700, color: a.ok ? const Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036) : G.muted),
              ),
            ),
            if (asker && !own && !a.ok) CommChipBtn(label: s.t('qa_mark'), icon: Icons.task_alt_rounded, color: G.green, onTap: onMark),
            if (!asker && !own && qa.eligible && !voted && !a.ok) CommChipBtn(label: s.t('qa_vote'), icon: Icons.thumb_up_alt_rounded, color: pal.accent, filled: false, onTap: onVote),
            if (voted) Padding(padding: const EdgeInsets.only(left: 6), child: CommTag(s.t('qa_you_voted'), color: pal.accent, icon: Icons.check_rounded)),
          ]),
        ]),
      ),
    );
  }
}

/// "जवाब देने के लिए आपके 60% से ज़्यादा उत्तर सही होने चाहिए — अभी आपके X%" (+ कम प्रश्न/सिक्के हों तो वह भी)
class QaAnswerRuleBox extends StatelessWidget {
  const QaAnswerRuleBox({super.key});
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final qa = QaService.of(st.cloud);
    final stats = qa.stats;
    final g = qa.gate;
    return Column(key: const ValueKey('qa_rule60'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CommHint(s.f('s7_qa_rule60', {'p': stats.pct}), icon: Icons.warning_amber_rounded, color: G.amber),
      if (g == QaGate.fewAttempts) CommHint(s.f('qa_gate_now', {'p': stats.pct, 'n': stats.attempted, 'm': QaRules.minAttempts}), icon: Icons.insights_rounded, color: G.amber),
      if (g == QaGate.fewCoins) CommHint(s.f('qa_gate_coins', {'n': QaRules.minEarned}), icon: Icons.toll_rounded, color: G.amber),
    ]);
  }
}

/// लाल चेतावनी — झूठी रिपोर्ट पर ख़ुद ब्लॉक (निदेशक, 20 दिसं)
class QaFalseReportWarning extends StatelessWidget {
  const QaFalseReportWarning({super.key});
  @override
  Widget build(BuildContext context) => CommRedWarning(AppScope.of(context).s.t('rb_warn'), key: const ValueKey('qa_rep_warn'));
}

/// समुदाय-कार्ड से
void openQa(BuildContext context) => Navigator.push(context, page(const QaScreen()));

/// टेस्ट
QaService qaFor(CloudService c) => QaService.of(c);
