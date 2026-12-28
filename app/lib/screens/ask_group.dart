// "ग्रुप में पूछो" (28 दिसं 2026): MCQ का उत्तर देखने के बाद वही प्रश्न अपने किसी ग्रुप की चैट में।
// प्रश्न और विकल्प जाते हैं, उत्तर नहीं। परीक्षा-मोड में और 18 से कम आयु वालों को यह बटन नहीं दिखता।
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cloud/chat_room.dart';
import '../cloud/cloud_service.dart';
import '../content/models.dart';
import '../widgets/chat_view.dart' show McqCard;
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import 'cloud_ui.dart' show googleLogin;
import 'groups.dart' show createGroupFlow;

/// चैट में जाने वाला पाठ: प्रश्न, फिर (A) (B) (C) (D)
String mcqForChat(Question q, String lang) {
  final show = q.showLang(lang);
  final o = q.options(show);
  return [q.text(show).trim(), for (var i = 0; i < o.length; i++) '(${String.fromCharCode(65 + i)}) ${o[i]}'].join('\n');
}

class AskGroupBtn extends StatelessWidget {
  const AskGroupBtn({super.key, required this.q, required this.lang});
  final Question q;
  final String lang;

  /// चित्र वाला प्रश्न पाठ से अधूरा जाएगा, इसलिए वहाँ बटन नहीं
  static bool shows(BuildContext context, Question q) {
    final c = AppScope.of(context).cloud;
    return c.available && !c.isMinor && q.img == null;
  }

  @override
  Widget build(BuildContext context) => IntrinsicWidth(
          child: GameBtn(
        key: ValueKey('ask_group_${q.id}'),
        label: AppScope.of(context).s.t('ag_btn'),
        icon: Icons.forum_rounded,
        kind: GameBtnKind.dark,
        color: G.green,
        height: 34,
        expand: false,
        onTap: () => askInGroup(context, q, lang),
      ));
}

Future<void> askInGroup(BuildContext context, Question q, String lang) async {
  final st = AppScope.read(context);
  if (!st.cloud.signedIn) return googleLogin(context);
  if (st.cloud.groups.isEmpty) await st.cloud.loadGroups();
  if (!context.mounted) return;
  final body = mcqForChat(q, lang);
  final r = await showCommSheet<(GroupInfo?, String)>(context, builder: (_) => _AskSheet(groups: st.cloud.groups, body: body));
  if (r == null || !context.mounted) return;
  final (g, note) = r;
  if (g == null) return createGroupFlow(context);
  final e = await st.cloud.sendTo(ChatRoom.group(g), note.trim().isEmpty ? st.s.t('ag_def') : note, q: body);
  if (context.mounted) toast(context, e == null ? st.s.f('ag_sent', {'g': g.name}) : st.s.t(e));
}

class _AskSheet extends StatefulWidget {
  const _AskSheet({required this.groups, required this.body});
  final List<GroupInfo> groups;
  final String body;
  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final note = TextEditingController();
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final k = CommPalette.of().strips[2];
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle(s.t('ag_t'), icon: Icons.forum_rounded),
          McqCard(widget.body, maxLines: 7),
          CommHint(s.t(widget.groups.isEmpty ? 'ag_none' : 'ag_note'), icon: Icons.info_rounded, color: G.cyan),
          if (widget.groups.isNotEmpty) ...[
            const SizedBox(height: 6),
            TextField(key: const ValueKey('ag_note'), controller: note, maxLength: 200, style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi), decoration: commInputDeco(s.t('ag_hint'), counter: '')),
            const SizedBox(height: 8),
          ],
          for (final g in widget.groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 5, right: 4),
              child: CommStrip(key: ValueKey('ag_${g.id}'), color: k, height: 40, lead: CommHexIcon(Icons.group_rounded, color: k, size: 26), title: g.name, trailing: Icon(Icons.send_rounded, size: 19, color: G.readable(k)), onTap: () => Navigator.pop(context, (g, note.text))),
            ),
          if (widget.groups.isEmpty)
            GameBtn(key: const ValueKey('ag_new'), label: s.t('gc_new_t'), icon: Icons.group_add_rounded, height: 38, onTap: () => Navigator.pop(context, (null, ''))),
        ]),
      ),
    );
  }
}
