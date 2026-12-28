// शिक्षक के ग्रुप की चैट: साधारण ग्रुप वाली ही चैट (ChatView), बस कमरा और ऊपर की पट्टी यहाँ की
import 'package:material_ui/material_ui.dart';

import '../cloud/chat_room.dart';
import '../screens/groups.dart' show ChatHeader;
import '../widgets/chat_view.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/premium_gate.dart' show ensurePremium;
import '../widgets/sensitive.dart' show OthersMessagesNotice;
import '../widgets/common.dart';
import 'tutor_service.dart';
import 'tutor_text.dart';

class TutorChatScreen extends StatelessWidget {
  const TutorChatScreen({super.key, required this.b, required this.myName, this.phase});
  final Batch b;

  /// शिक्षक का नाम या छात्र का इस ग्रुप वाला नाम; नियम इससे अलग नाम नहीं मानता
  final String myName;
  final double? phase;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), t = TutorText.of(st), sv = TutorService.of(st.cloud);
    final mine = b.owner == st.cloud.uid;
    return OthersMessagesNotice(
      child: Scaffold(
        backgroundColor: G.page,
        body: CommBackdrop(
          phase: phase,
          child: SafeArea(
            child: Column(children: [
              ChatHeader(title: b.name, sub: mine ? st.examName(b.exam) : t.t('by', {'t': b.tname})),
              Expanded(
                // छात्र को शिक्षक के पैक की तारीख़ नहीं दिखती; पैक ख़त्म हो तो उसका संदेश सर्वर रोकता है
                child: ChatView(room: ChatRoom.batch(id: b.id, title: b.name, owner: b.owner, myName: myName, say: b.say, active: !mine || sv.canTeach)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// ग्रुप के पन्ने पर चैट की पट्टी (शिक्षक और छात्र, दोनों के पन्ने पर एक जैसी)
class TutorChatStrip extends StatelessWidget {
  const TutorChatStrip({super.key, required this.b, required this.myName});
  final Batch b;
  final String myName;

  Future<void> _open(BuildContext context) async {
    // छात्र: PRO ख़त्म हो तो चैट भी रुकती है (नियम भी यही जाँचता है)
    if (b.owner != AppScope.read(context).cloud.uid && !await ensurePremium(context)) return;
    if (context.mounted) await Navigator.push(context, page(TutorChatScreen(b: b, myName: myName)));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: GameStrip(
          key: const ValueKey('tu_chat'),
          color: G.cyan,
          height: 38,
          lead: const Icon(Icons.forum_rounded, size: 20, color: G.cyan),
          title: TutorText.of(AppScope.of(context)).t('chat'),
          trailing: const StripGo(color: G.cyan),
          onTap: () => _open(context),
        ),
      );
}
