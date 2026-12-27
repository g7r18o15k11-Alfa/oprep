// "मेरी डायरी" (निदेशक, 27 दिसं 2026): हर पढ़ाई-पन्ने पर लिखे रफ़/नोट एक जगह; विषय-वार, अपने फ़ोल्डर, खोज, नया नोट।
// export/शेयर/प्रिंट कहीं नहीं (निदेशक का पक्का नियम)। भंडार: core/diary_store.dart।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show RoughPanel;

import '../content/models.dart' show Topic;
import '../core/app_state.dart';
import '../core/diary_store.dart';
import '../core/l10n.dart' show S;
import '../core/pro_access.dart';
import '../master/master_models.dart' show MSubjectRank, MasterNames;
import '../master/master_screens.dart' show MasterNoteScreen;
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/page_kit.dart';
import '../widgets/premium_gate.dart' show ensurePremium;
import '../widgets/rewards.dart' show EmptyState;
import 'notes.dart' show NotesScreen;
import 'question_peek.dart';

void openDiary(BuildContext context) => Navigator.push<void>(context, page(const DiaryScreen()));

/// एक पन्ने का सबसे लंबा टाइप किया पाठ (अक्षर)
const diaryMaxText = 20000;

/// विषय/टॉपिक का नाम अभी की भाषा में (नोट लिखते समय जो नाम था वह केवल तब जब सूची में न मिले)
String diarySubject(AppState st, DiaryNote n) {
  if (n.subject == null) return n.subjectName ?? '';
  for (final e in {?n.exam, st.exam}) {
    final x = st.repo.manifestIfLoaded(e)?.subject(n.subject!);
    if (x != null) return x.name(st.lang);
  }
  return MasterNames.of(n.subjectName ?? '', st.lang);
}

String? diaryTopic(AppState st, DiaryNote n) {
  final t = n.exam == null || n.topic == null ? null : st.repo.manifestIfLoaded(n.exam!)?.topicById[n.topic];
  return t?.name(st.lang) ?? (n.topicName == null ? null : MasterNames.of(n.topicName!, st.lang));
}

/// लिखा हुआ न सहेजा जा रहा हो तो वहीं लाल पंक्ति: डायरी भरी, फ़ोन में जगह नहीं, या यह पन्ना ([id]) भरा। सब ठीक = कुछ नहीं
class DiaryWarn extends StatelessWidget {
  const DiaryWarn({super.key, this.id});
  final String? id;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final d = st.diary;
    return ListenableBuilder(
      listenable: d,
      builder: (_, _) {
        final n = id == null ? null : d.note(id!);
        final k = d.full
            ? 'dy_full'
            : d.saveFailed
                ? 'dy_nospace'
                : (n != null && n.data.length >= diaryMaxText && n.page.text.length >= diaryMaxText ? 'dy_long' : null);
        if (k == null) return const SizedBox.shrink();
        return Padding(padding: const EdgeInsets.fromLTRB(4, 2, 8, 2), child: Text(st.s.t(k), key: ValueKey(k), style: ts(13, w: FontWeight.w800, c: C.redText, h: 1.25)));
      },
    );
  }
}

/// कौन-से नोट: खोज, विषय, फ़ोल्डर या मिटाए हुए
sealed class _Pick {
  const _Pick();
}

class _All extends _Pick {
  const _All();
}

class _Sub extends _Pick {
  const _Sub(this.id, this.name);
  final String id;

  /// समूह का नाम ('' = बिना विषय)
  final String name;
}

class _Fold extends _Pick {
  const _Fold(this.f);
  final DiaryFolder f;
}

class _Trash extends _Pick {
  const _Trash();
}

String diaryDate(AppState st, int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms), n = st.now;
  final days = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days <= 0) return st.s.t('today');
  return '${d.day}/${d.month}${d.year == n.year ? '' : '/${d.year}'}';
}

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});
  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _list(_Pick p) => Navigator.push<void>(context, page(_DiaryList(pick: p)));

  Future<void> _folderName([DiaryFolder? f]) async {
    final d = AppScope.read(context).diary;
    final name = await showDialog<String>(context: context, builder: (_) => _NameBox(initial: f?.name ?? '', title: f == null ? 'dy_new_f' : 'dy_rename'));
    if (name == null || name.trim().isEmpty) return;
    f == null ? d.addFolder(name) : d.renameFolder(f, name);
  }

  Future<void> _folderMenu(DiaryFolder f) async {
    final s = AppScope.read(context).s;
    final d = AppScope.read(context).diary;
    final v = await _sheet(context, [(Icons.edit_rounded, s.t('dy_rename'), 'r', false), (Icons.folder_delete_rounded, s.t('dy_del_f'), 'd', true)]);
    if (!mounted) return;
    if (v == 'r') return _folderName(f);
    if (v == 'd' && await confirm(context, f.name, s.t('dy_del_f_q'), s.t('dy_del_f'))) d.deleteFolder(f);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = st.diary;
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('dy_t')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([d, _q]),
          builder: (context, _) {
            final q = _q.text.trim();
            final all = d.all;
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  key: const ValueKey('dy_search'),
                  controller: _q,
                  style: ts(15),
                  decoration: InputDecoration(
                    hintText: s.t('dy_search'),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: q.isEmpty ? null : IconButton(tooltip: s.t('close'), icon: const Icon(Icons.close_rounded, size: 20), onPressed: _q.clear),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: DiaryWarn()),
              Expanded(
                child: q.isNotEmpty
                    ? _notes(context, d.search(q))
                    : ListView(key: const ValueKey('dy_home'), padding: const EdgeInsets.fromLTRB(12, 2, 12, 16), children: [
                        if (all.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: EmptyState(illo: 'notes', text: s.t('dy_empty'))),
                        if (all.isNotEmpty) KitRow(key: const ValueKey('dy_all'), icon: Icons.auto_stories_rounded, title: s.t('dy_all'), sub: s.f('dy_n', {'n': all.length}), color: G.gold2, onTap: () => _list(const _All())),
                        KitHead(
                          s.t('dy_folders'),
                          color: G.cyan,
                          trailing: TextButton.icon(
                            key: const ValueKey('dy_new_f'),
                            onPressed: _folderName,
                            icon: Icon(Icons.create_new_folder_rounded, size: 18, color: C.gold.pg),
                            label: Text(s.t('dy_new_f'), style: ts(13, w: FontWeight.w800, c: C.gold).pg),
                          ),
                        ),
                        for (final f in d.folders)
                          KitRow(
                            key: ValueKey('dy_f_${f.id}'),
                            icon: Icons.folder_rounded,
                            title: f.name,
                            sub: s.f('dy_n', {'n': d.inFolder(f.id).length}),
                            color: G.cyan,
                            onTap: () => _list(_Fold(f)),
                            trailing: IconButton(tooltip: s.t('dy_more'), icon: const Icon(Icons.more_vert_rounded, size: 20, color: C.muted), onPressed: () => _folderMenu(f)),
                          ),
                        if (all.isNotEmpty) KitHead(s.t('dy_subjects'), color: Plain.id(G.green)),
                        for (final x in d.subjects((n) => diarySubject(st, n)))
                          KitRow(
                            key: ValueKey('dy_s_${x.id}'),
                            icon: Icons.menu_book_rounded,
                            title: x.name.isEmpty ? s.t('dy_other') : x.name,
                            sub: s.f('dy_n', {'n': x.count}),
                            color: Plain.id(G.green),
                            onTap: () => _list(_Sub(x.id, x.name)),
                          ),
                        if (d.trash.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          KitRow(key: const ValueKey('dy_trash'), icon: Icons.delete_outline_rounded, title: s.t('dy_trash'), sub: s.t('dy_trash_s'), subLines: 2, color: G.red, onTap: () => _list(const _Trash())),
                        ],
                      ]),
              ),
              _Foot(onNew: () => openDiaryNote(context, d.create())),
            ]);
          },
        ),
      ),
    );
  }
}

/// नीचे: "नया नोट" और भरोसे की एक पंक्ति
class _Foot extends StatelessWidget {
  const _Foot({required this.onNew});
  final VoidCallback onNew;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        GameBtn(key: const ValueKey('dy_new'), label: s.t('dy_new'), icon: Icons.edit_note_rounded, onTap: onNew),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.lock_rounded, size: 13, color: C.muted.pg),
          const SizedBox(width: 4),
          Flexible(child: Text(s.t('dy_safe'), key: const ValueKey('dy_safe'), textAlign: TextAlign.center, style: tiny.pg)),
        ]),
      ]),
    );
  }
}

Widget _notes(BuildContext context, List<DiaryNote> l, {bool trash = false}) {
  final s = AppScope.of(context).s;
  if (l.isEmpty) return Center(child: Text(s.t('dy_none'), style: small));
  return ListView.builder(
    key: const ValueKey('dy_list'),
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
    itemCount: l.length,
    itemBuilder: (_, i) => DiaryNoteRow(note: l[i], trash: trash),
  );
}

class DiaryNoteRow extends StatelessWidget {
  const DiaryNoteRow({super.key, required this.note, this.trash = false});
  final DiaryNote note;
  final bool trash;

  static String titleOf(S s, DiaryNote n) {
    if (n.title.isNotEmpty) return n.title;
    final t = n.text;
    if (t.isNotEmpty) return t.replaceAll('\n', ' ');
    return n.about ?? n.topicName ?? s.t('dy_drawn');
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = st.diary;
    final where = [
      if (d.folder(note.folder) case final f?) f.name,
      if (diarySubject(st, note) case final n when n.isNotEmpty) n,
      if (diaryTopic(st, note) case final n? when n != titleOf(s, note)) n,
    ].join(' · ');
    final icon = switch (note.kind) { 'q' => Icons.task_alt_rounded, 'free' => Icons.edit_note_rounded, 'pdf' => Icons.picture_as_pdf_rounded, _ => Icons.menu_book_rounded };
    return KitRow(
      key: ValueKey('dy_note_${note.id}'),
      icon: icon,
      title: titleOf(s, note),
      sub: '${diaryDate(st, note.at)}${where.isEmpty ? '' : ' · $where'}',
      color: note.kind == 'q' ? G.mcq : G.gold2,
      onTap: trash ? null : () => openDiaryNote(context, note),
      trailing: !trash
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(key: ValueKey('dy_back_${note.id}'), tooltip: s.t('dy_restore'), icon: const Icon(Icons.restore_rounded, color: C.greenText), onPressed: () => d.restore(note)),
              IconButton(
                key: ValueKey('dy_gone_${note.id}'),
                tooltip: s.t('dy_forever'),
                icon: const Icon(Icons.delete_forever_rounded, color: C.redText),
                onPressed: () async {
                  if (await confirm(context, titleOf(s, note), s.t('dy_forever_q'), s.t('dy_forever'))) d.deleteForever(note);
                },
              ),
            ]),
    );
  }
}

class _DiaryList extends StatelessWidget {
  const _DiaryList({required this.pick});
  final _Pick pick;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = st.diary;
    final p = pick;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final (String title, List<DiaryNote> l) = switch (p) {
          _All() => (s.t('dy_all'), d.all),
          _Sub() => (p.name.isEmpty ? s.t('dy_other') : p.name, [for (final n in d.all) if (diarySubject(st, n) == p.name) n]),
          _Fold() => (p.f.name, d.inFolder(p.f.id)),
          _Trash() => (s.t('dy_trash'), d.trash),
        };
        return Scaffold(
          appBar: GoldTitleBar(title: title),
          body: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(child: _notes(context, l, trash: p is _Trash)),
              if (p is! _Trash)
                _Foot(
                  onNew: () => openDiaryNote(
                    context,
                    d.create(folder: p is _Fold ? p.f.id : null, subject: p is _Sub && p.id.isNotEmpty ? p.id : null, subjectName: p is _Sub && p.name.isNotEmpty ? p.name : null),
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }
}

Future<void> openDiaryNote(BuildContext context, DiaryNote n) => Navigator.push<void>(context, page(DiaryNoteScreen(note: n)));

/// एक पन्ना: शीर्षक, विषय, फ़ोल्डर, टाइप और कलम; प्रश्न या टॉपिक पर जाने का बटन
class DiaryNoteScreen extends StatefulWidget {
  const DiaryNoteScreen({super.key, required this.note});
  final DiaryNote note;
  @override
  State<DiaryNoteScreen> createState() => _DiaryNoteScreenState();
}

class _DiaryNoteScreenState extends State<DiaryNoteScreen> {
  late final _title = TextEditingController(text: widget.note.title);

  /// हमेशा भंडार वाला ताज़ा रूप: पन्ना खुला रहते खाते से मिलान हो तो वस्तु बदल जाती है
  DiaryNote get n => AppScope.read(context).diary.note(widget.note.id) ?? widget.note;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _menu() async {
    final st = AppScope.read(context);
    final s = st.s;
    final d = st.diary;
    final v = await _sheet(context, [
      (Icons.drive_file_move_rounded, s.t('dy_move'), 'm', false),
      (Icons.category_rounded, s.t('dy_subject'), 's', false),
      (Icons.delete_outline_rounded, s.t('dy_del'), 'd', true),
    ]);
    if (!mounted || v == null) return;
    if (v == 'd') {
      if (!await confirm(context, DiaryNoteRow.titleOf(s, n), s.t('dy_del_q'), s.t('dy_del'))) return;
      d.delete(n);
      if (mounted) Navigator.pop(context);
    } else if (v == 'm') {
      final to = await _sheet(context, [
        (Icons.folder_off_rounded, s.t('dy_nofolder'), '-', false),
        for (final f in d.folders) (Icons.folder_rounded, f.name, f.id, false),
        (Icons.create_new_folder_rounded, s.t('dy_new_f'), '+', false),
      ]);
      if (!mounted || to == null) return;
      var id = to == '-' ? null : to;
      if (to == '+') {
        final name = await showDialog<String>(context: context, builder: (_) => const _NameBox(initial: '', title: 'dy_new_f'));
        if (name == null || name.trim().isEmpty) return;
        id = d.addFolder(name).id;
      }
      d.edit(n, (n) => n.folder = id);
    } else {
      final m = st.repo.manifestIfLoaded(st.exam);
      final to = await _sheet(context, [
        (Icons.remove_rounded, s.t('dy_other'), '-', false),
        for (final x in m?.subjects ?? const []) (Icons.menu_book_rounded, x.name(st.lang), x.id, false),
      ]);
      if (to == null) return;
      final sub = m?.subject(to);
      d.edit(n, (n) => n
        ..subject = sub?.id
        ..subjectName = sub?.name(st.lang));
    }
    if (mounted) setState(() {});
  }

  Future<void> _go() async {
    final st = AppScope.read(context);
    if (_master != null) return _goMaster(st);
    if (n.qid != null) return openQuestionPeek(context, exam: n.exam!, subject: n.subject ?? '', topic: n.topic, id: n.qid!);
    Topic? t;
    try {
      t = (await st.repo.manifest(n.exam!)).topicById[n.topic];
    } catch (_) {}
    if (!mounted) return;
    if (t == null) return toast(context, st.s.t('fv_gone'));
    if (!ProAccess.topicOpen(t) && !await ensurePremium(context, what: t.name)) return;
    if (mounted) await Navigator.push<void>(context, page(NotesScreen(exam: n.exam!, topic: t)));
  }

  /// मास्टर बैंक/NCERT नोट से लिखा पन्ना ('m:<नोट-id>')
  String? get _master => n.kind == 'note' && n.exam == null && n.id.startsWith('m:') ? n.id.substring(2) : null;

  /// वही नोट खोलो; ताला वही जो मास्टर बैंक की सूची में
  Future<void> _goMaster(AppState st) async {
    final id = _master;
    try {
      for (final sj in (await st.master.tree()).subjects) {
        for (final t in [for (final c in sj.chapters) ...c.topics]) {
          final r = [...t.notes, for (final x in t.subs) ...x.notes].where((r) => r.id == id).firstOrNull;
          if (r == null) continue;
          if (!mounted) return;
          if (!ProAccess.masterTopicOpen(sj.topicRank(t)) && !await ensurePremium(context, what: (l) => t.name(l))) return;
          if (mounted) await Navigator.push<void>(context, page(MasterNoteScreen(ref: r)));
          return;
        }
      }
    } catch (_) {}
    if (mounted) toast(context, st.s.t('fv_gone'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final d = st.diary;
    final canGo = _master != null || n.exam != null && (n.qid != null || (n.topic != null && n.kind != 'q'));
    final where = [if (d.folder(n.folder) case final f?) Plain.words('📁 ${f.name}'), if (diarySubject(st, n) case final x when x.isNotEmpty) x, ?diaryTopic(st, n)].join(' · ');
    final kb = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('dy_t'), actions: [
        IconButton(key: const ValueKey('dy_menu'), tooltip: s.t('dy_more'), icon: const Icon(Icons.more_vert_rounded, color: Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF)), onPressed: _menu),
      ]),
      body: SafeArea(
        top: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
            child: TextField(
              key: const ValueKey('dy_title'),
              controller: _title,
              maxLength: 80,
              style: ts(16, w: FontWeight.w800),
              decoration: InputDecoration(hintText: s.t('dy_title'), isDense: true, counterText: '', contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6)),
              onChanged: (v) => d.edit(n, (n) => n.title = v.trim()),
            ),
          ),
          if (where.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 2, 16, 2), child: Text(where, maxLines: 2, overflow: TextOverflow.ellipsis, style: tiny.pg)),
          if (!kb && n.about != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 2), child: Text(n.about!, maxLines: 2, overflow: TextOverflow.ellipsis, style: small.pg)),
          if (!kb && canGo)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
              child: GameBtn(key: const ValueKey('dy_go'), label: s.t(n.qid != null ? 'dy_go_q' : 'dy_go_t'), icon: Icons.open_in_new_rounded, kind: GameBtnKind.dark, color: G.cyan, height: 34, onTap: _go),
            ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: DiaryWarn(id: n.id)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 0, 6),
              child: RoughPanel(id: n.id, store: d, meta: {'folder': ?n.folder, 'subject': ?n.subject, 'subjectName': ?n.subjectName}, lang: st.lang, calculator: false, startTyping: n.text.isNotEmpty || n.data.isEmpty, maxText: diaryMaxText, hint: s.t('dy_hint'), onClose: () => Navigator.maybePop(context)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// नीचे से छोटी सूची; चुना मान या null
Future<String?> _sheet(BuildContext context, List<(IconData, String, String, bool)> rows) => showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF),
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: SafeArea(
          child: ListView(shrinkWrap: true, children: [
            for (final (i, t, v, red) in rows)
              ListTile(
                key: ValueKey('dy_pick_$v'),
                dense: true,
                leading: Icon(i, color: red ? C.redText : C.gold),
                title: Text(t, style: ts(15.5, w: FontWeight.w700, c: red ? C.redText : C.hi)),
                onTap: () => Navigator.pop(c, v),
              ),
          ]),
        ),
      ),
    );

class _NameBox extends StatefulWidget {
  const _NameBox({required this.initial, required this.title});
  final String initial, title;
  @override
  State<_NameBox> createState() => _NameBoxState();
}

class _NameBoxState extends State<_NameBox> {
  late final _c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    void ok() => Navigator.pop(context, _c.text);
    return AlertDialog(
      title: Text(s.t(widget.title), style: h2),
      content: TextField(key: const ValueKey('dy_name'), controller: _c, autofocus: true, maxLength: 40, decoration: InputDecoration(hintText: s.t('dy_name')), onSubmitted: (_) => ok()),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.t('cancel'), style: const TextStyle(color: C.muted))),
        FilledButton(
          key: const ValueKey('dy_name_ok'),
          style: FilledButton.styleFrom(backgroundColor: G.goldB, foregroundColor: G.onGold),
          onPressed: ok,
          child: Text(s.t('dy_save'), style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
