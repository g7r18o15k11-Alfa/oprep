import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/coach_marks.dart';

import '../cloud/cloud_service.dart';
import '../cloud/qa_logic.dart';
import '../cloud/qa_service.dart';
import '../cloud/sync_logic.dart' show maskMessage;
import '../content/models.dart';
import '../core/flavor.dart';
import '../widgets/common.dart';
import '../widgets/sensitive.dart';
import '../widgets/social_ui.dart';
import '../widgets/voice_button.dart';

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
    if (g == QaGate.ok) {
      return Row(children: [
        const Icon(Icons.verified_rounded, color: C.green, size: 18),
        const SizedBox(width: 6),
        Expanded(child: Text(s.f('qa_can_answer', {'p': stats.pct}), style: const TextStyle(color: C.greenText, fontWeight: FontWeight.w700, fontSize: 13.5))),
      ]);
    }
    return Box(
      color: C.yellowBg,
      border: const Color(0xFF4A3F12),
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lock_clock_rounded, color: C.yellowText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('qa_gate'), style: const TextStyle(color: C.yellowText, fontWeight: FontWeight.w700, height: 1.4)),
            const SizedBox(height: 4),
            Text(
              g == QaGate.fewCoins
                  ? s.f('qa_gate_coins', {'n': QaRules.minEarned})
                  : s.f('qa_gate_now', {'p': stats.pct, 'n': stats.attempted, 'm': QaRules.minAttempts}),
              style: small,
            ),
          ]),
        ),
      ]),
    );
  }
}

class QaScreen extends StatefulWidget {
  const QaScreen({super.key, this.initial, this.exam});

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
    Widget chipRow(List<Widget> kids) => SizedBox(
          height: 44,
          child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: kids.length, separatorBuilder: (_, _) => const SizedBox(width: 8), itemBuilder: (_, i) => kids[i]),
        );
    // v0.3.7 (निदेशक): एक ही पन्ना — ऊपर सीधा पूछने का डिब्बा (परीक्षा ⌄ · विषय ⌄ · लिखें · फ़ोटो · भेजें), नीचे सवाल।
    return Scaffold(
      appBar: AppBar(title: Text(s.t('qa_title')), actions: [
        const VoiceReplayButton('qa', intro: true),
        IconButton(tooltip: s.t('refresh'), onPressed: () => setState(() => _load(refresh: true)), icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _load(refresh: true)),
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 28), children: [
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
          const SizedBox(height: 12),
          const QaGateNote(),
          SectionBox(
            title: s.f('s7_qa_list_t', {'e': st.examName(exam)}),
            icon: Icons.forum_rounded,
            tone: C.physical,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              chipRow([
                for (final id in ['all', for (final x in man?.subjects ?? const <Subject>[]) if (x.q > 0) x.id])
                  Choice(label: subjectName(context, exam, id), selected: id == subj, pill: true, onTap: () => setState(() {
                        subj = id;
                        _load();
                      })),
              ]),
              const SizedBox(height: 10),
              FutureBuilder<List<QaQuestion>?>(
                future: _f,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const Loading();
                  final l = snap.data;
                  if (l == null) return EmptyNote(s.t(qaOf(context).lastListError ?? 'cl_offline'), icon: Icons.cloud_off_rounded);
                  if (l.isEmpty) return EmptyNote(s.t('qa_none'), icon: Icons.help_outline_rounded);
                  return Column(children: [for (final q in l) QaQuestionTile(q: q, onChanged: () => setState(() => _load(refresh: true)))]);
                },
              ),
            ]),
          ),
        ]),
      ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        onTap: () async {
          await Navigator.push(context, page(QaQuestionScreen(q: q)));
          onChanged?.call();
        },
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Tag(subjectName(context, q.exam, q.subj), color: C.notes, bg: C.notesBg),
            if (q.ok) ...[const SizedBox(width: 6), Tag(s.t('qa_verified'), color: C.greenText, bg: C.greenBg, icon: Icons.verified_rounded)],
            const Spacer(),
            if (q.img) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.photo_rounded, size: 18, color: C.muted)),
            Text(_ago(context, q.at), style: tiny),
          ]),
          const SizedBox(height: 8),
          Text(q.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4)),
          const SizedBox(height: 8),
          Row(children: [
            Text(q.deletedUser ? s.t('ch_deleted_user') : '@${q.name}', style: const TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w700)),
            const Spacer(),
            const Icon(Icons.forum_outlined, size: 16, color: C.muted),
            const SizedBox(width: 4),
            Text(q.ans == 1 ? s.t('qa_n_answer1') : s.f('qa_n_answers', {'n': q.ans}), style: small),
          ]),
        ]),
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
    return Scaffold(
      appBar: AppBar(title: Text(s.t('qa_ask'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 28), children: [
        QaComposer(exam: exam, subj: subj, initialText: initialText, initialPhoto: initialPhoto, onPosted: () => Navigator.pop(context, true)),
      ]),
    );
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
    return SectionBox(
      key: const ValueKey('qa_composer'),
      title: s.t('s7_qa_ask_t'),
      icon: Icons.edit_note_rounded,
      tone: C.notes,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // पूरी चौड़ाई के दो dropdown (320 dp पर भी परीक्षा/विषय का पूरा नाम)
        // सिपाही-ऐप: परीक्षा तय है — परीक्षा का dropdown नहीं
        if (!Flavor.isConstable) ...[
          DropChoice<String>(
            key: const ValueKey('qa_exam'),
            label: s.t('s7_qa_exam_l'),
            value: widget.exam,
            icon: Icons.school_rounded,
            accent: C.notes,
            items: [for (final e in exams) (e, st.examName(e))],
            onChanged: (e) => widget.onExam?.call(e),
          ),
          const SizedBox(height: 8),
        ],
        DropChoice<String>(
          key: const ValueKey('qa_subj'),
          label: s.t('s7_qa_subj_l'),
          value: subj ?? '',
          icon: Icons.menu_book_rounded,
          accent: C.notes,
          items: [if (subj == null) ('', s.t('s7_qa_subj_pick')), for (final x in subjects) (x.id, x.name(st.lang))],
          onChanged: (v) => setState(() => subj = v.isEmpty ? null : v),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('qa_text'),
          controller: text,
          minLines: 3,
          maxLines: 8,
          maxLength: QaRules.questionMax,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: s.t('s7_qa_write'), alignLabelWithHint: true),
        ),
        if (photo != null)
          InfoBox(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(photo!, width: 64, height: 64, fit: BoxFit.cover, gaplessPlayback: true)),
              const SizedBox(width: 10),
              Expanded(child: Text(s.f('qa_photo_ready', {'kb': (photo!.length / 1024).ceil()}), style: small)),
              IconButton(tooltip: s.t('delete'), onPressed: () => setState(() => photo = null), icon: const Icon(Icons.close_rounded, color: C.muted)),
            ]),
          )
        else
          LayoutBuilder(builder: (context, box) {
            final g = TonalBtn(s.t('qa_gallery'),
                key: const ValueKey('qa_gallery'), color: C.ol, icon: Icons.photo_library_rounded, onPressed: compressing ? null : () => _pick(ImageSource.gallery));
            final c = TonalBtn(s.t('qa_camera'),
                key: const ValueKey('qa_camera'), color: C.mcq, icon: Icons.photo_camera_rounded, onPressed: compressing ? null : () => _pick(ImageSource.camera));
            // पूरे वाक्य वाले लेबल: तंग जगह पर एक के नीचे एक
            if (box.maxWidth < 380) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [g, c]);
            return Row(children: [Expanded(child: g), const SizedBox(width: 8), Expanded(child: c)]);
          }),
        if (compressing) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.t('qa_photo_making'), style: small)),
        const SizedBox(height: 6),
        Text(s.t('qa_rule_mask'), style: tiny),
        const SizedBox(height: 8),
        PrimaryBtn(
          s.t('qa_send'),
          key: const ValueKey('qa_send'),
          icon: Icons.send_rounded,
          disabledReason: subj == null ? s.t('s7_qa_need_subj') : null,
          onPressed: busy || compressing || subj == null || text.text.trim().length < QaRules.questionMin ? null : _send,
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

  Future<void> _report({QaAnswer? a}) async {
    final s = AppScope.read(context).s;
    final why = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(s.t(a == null ? 'qa_report_q' : 'qa_report_a'), style: h2)),
          for (final r in QaService.reportReasons) ListTile(title: Text(s.t('qa_why_$r')), onTap: () => Navigator.pop(c, r)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (why == null || !mounted) return;
    final e = await qaOf(context).report(q: widget.q, a: a, why: why);
    if (!mounted) return;
    toast(context, s.t(e ?? 'qa_reported'));
    _reload();
  }

  Future<void> _block(String uid) async {
    final s = AppScope.read(context).s;
    final ok = await confirm(context, s.t('qa_block_q'), s.t('qa_block_b'), s.t('qa_block'));
    if (!ok || !mounted) return;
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
    return Scaffold(
      appBar: AppBar(title: Text(s.t('qa_title')), actions: [
        if (!mine && !q.deletedUser)
          PopupMenuButton<String>(
            onSelected: (v) => v == 'r' ? _report() : _block(q.uid),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'r', child: Text(s.t('qa_report'))),
              PopupMenuItem(value: 'b', child: Text(s.t('qa_block'))),
            ],
          ),
      ]),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [
            // v0.3.7 (निदेशक): जवाब का बटन बंद क्यों — सबसे ऊपर साफ़ चेतावनी
            if (!qa.eligible) ...[const QaAnswerRuleBox(), const SizedBox(height: 10)],
            Box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // 320 dp / लंबे परीक्षा-नाम पर भी (पंक्ति टूटे, कटे नहीं)
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Tag(subjectName(context, q.exam, q.subj), color: C.notes, bg: C.notesBg),
                  Tag(st.examName(q.exam), color: C.muted, bg: C.card2),
                  Text(_ago(context, q.at), style: tiny),
                ]),
                const SizedBox(height: 10),
                Text(q.text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.45)),
                if (q.img) ...[
                  const SizedBox(height: 10),
                  _photoBox(),
                ],
                const SizedBox(height: 10),
                Text(q.deletedUser ? s.t('ch_deleted_user') : s.f('qa_asked_by', {'u': q.name}), style: small),
              ]),
            ),
            SectionTitle(s.t('qa_answers')),
            FutureBuilder<List<QaAnswer>>(
              future: _f,
              builder: (context, snap) {
                if (!snap.hasData) return const Loading();
                final l = snap.data!;
                if (l.isEmpty) return EmptyNote(s.t('qa_no_answers'), icon: Icons.forum_outlined);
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
                      onReport: () => _report(a: a),
                      onBlock: () => _block(a.uid),
                    ),
                ]);
              },
            ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(color: C.card2, border: Border(top: BorderSide(color: C.line))),
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: qa.eligible
                ? Row(children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('qa_answer_field'),
                        controller: text,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: QaRules.answerMax,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(counterText: '', hintText: s.t('qa_answer_hint'), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      key: const ValueKey('qa_answer_send'),
                      style: IconButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.bg, minimumSize: const Size(48, 48)),
                      onPressed: busy || text.text.trim().length < QaRules.answerMin ? null : _answer,
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ])
                : Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(s.t('s7_qa_locked'), style: const TextStyle(color: C.yellowText, fontSize: 13.5, height: 1.4))),
          ),
        ),
      ]),
    );
  }

  Widget _photoBox() {
    final s = AppScope.of(context).s;
    if (_photo == null) {
      return Box(
        key: const ValueKey('qa_photo_tap'),
        color: C.card2,
        onTap: () => setState(() => _photo = qaOf(context).photo(widget.q.id)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(children: [
          const Icon(Icons.image_rounded, color: C.notes),
          const SizedBox(width: 10),
          Expanded(child: Text(s.t('qa_photo_tap'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _photo,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 120, child: Loading());
        final b = snap.data;
        if (b == null) return Text(s.t('qa_photo_gone'), style: small);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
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
  const _AnswerTile({required this.a, required this.q, required this.voted, required this.onVote, required this.onMark, required this.onReport, required this.onBlock});
  final QaAnswer a;
  final QaQuestion q;
  final bool voted;
  final VoidCallback onVote, onMark, onReport, onBlock;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final me = st.cloud.uid;
    final qa = QaService.of(st.cloud);
    final own = a.uid == me;
    final asker = q.uid == me;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        color: a.ok ? C.greenBg : C.card,
        border: a.ok ? const Color(0xFF1F3A28) : C.line,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(a.deletedUser ? s.t('ch_deleted_user') : '@${a.name}', style: TextStyle(fontWeight: FontWeight.w800, color: a.deletedUser ? C.faint : C.ol)),
            const SizedBox(width: 8),
            Text(_ago(context, a.at), style: tiny),
            const Spacer(),
            if (a.ok) Tag(s.t('qa_verified'), color: C.greenText, bg: const Color(0xFF16301F), icon: Icons.verified_rounded),
            if (!own && !a.deletedUser)
              SizedBox(
                width: 36,
                height: 36,
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert_rounded, size: 18, color: C.muted),
                  onSelected: (v) => v == 'r' ? onReport() : onBlock(),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'r', child: Text(s.t('qa_report'))),
                    PopupMenuItem(value: 'b', child: Text(s.t('qa_block'))),
                  ],
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(a.text, style: const TextStyle(fontSize: 15.5, height: 1.5)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(
                a.byAsker ? s.t('qa_by_asker') : s.f('qa_votes', {'n': a.votes, 'm': QaRules.verifyVotes}),
                style: TextStyle(fontSize: 12.5, color: a.ok ? C.greenText : C.muted),
              ),
            ),
            if (asker && !own && !a.ok)
              TextButton.icon(onPressed: onMark, icon: const Icon(Icons.task_alt_rounded, size: 18), label: Text(s.t('qa_mark'))),
            if (!asker && !own && qa.eligible && !voted && !a.ok)
              TextButton.icon(onPressed: onVote, icon: const Icon(Icons.thumb_up_alt_outlined, size: 18), label: Text(s.t('qa_vote'))),
            if (voted) Padding(padding: const EdgeInsets.only(left: 6), child: Text(s.t('qa_you_voted'), style: tiny)),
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
    return InfoBox(
      key: const ValueKey('qa_rule60'),
      tone: C.yellow,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.warning_amber_rounded, color: C.yellowText, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.f('s7_qa_rule60', {'p': stats.pct}), style: ts(15, w: FontWeight.w800, c: C.yellowText, h: 1.35)),
            if (g == QaGate.fewAttempts) Text(s.f('qa_gate_now', {'p': stats.pct, 'n': stats.attempted, 'm': QaRules.minAttempts}), style: small),
            if (g == QaGate.fewCoins) Text(s.f('qa_gate_coins', {'n': QaRules.minEarned}), style: small),
          ]),
        ),
      ]),
    );
  }
}

/// समुदाय-कार्ड से
void openQa(BuildContext context) => Navigator.push(context, page(const QaScreen()));

/// टेस्ट
QaService qaFor(CloudService c) => QaService.of(c);
