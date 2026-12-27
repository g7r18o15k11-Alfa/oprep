import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../widgets/photo_avatar.dart' show PersonPhotoOr;
import '../widgets/share_card.dart';

import '../cloud/cloud_service.dart';
import '../cloud/doc_store.dart' show CloudError, cloudErrorKey;
import '../cloud/inbox_service.dart';
import '../cloud/notify_service.dart' show NotifyService;
import '../cloud/sync_logic.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../engine/schedule.dart';
import '../integrations.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/community_ui.dart';
import '../widgets/player/player.dart' show PageTitle;
import 'report_block.dart' show showReportSheet;
import '../widgets/sensitive.dart';
import '../widgets/rewards.dart';
import 'shell.dart';

export 'friends.dart' show FriendsScreen;
import 'person_sheet.dart' show openBoardPerson;

/// Google login का कार्ड (onboarding के अंत में, सेटिंग में, समुदाय में)। login वैकल्पिक है।
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.cloud;
    if (!c.available) {
      return Box(
        child: Row(children: [
          const Icon(Icons.cloud_off_rounded, color: C.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(s.t('cl_unavailable_s'), style: small)),
        ]),
      );
    }
    if (c.status == CloudStatus.signedIn) {
      return Box(
        key: const ValueKey('account_signed_in'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.verified_user_rounded, color: C.notes),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('@${c.username ?? ''}', style: h3),
                if (c.email != null) Sensitive(child: Text(c.email!, key: const ValueKey('acct_email'), style: small, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ]),
          if (!compact) ...[
            const SizedBox(height: 8),
            Text(
              c.lastBackupAt == null ? s.t('cl_backup_never') : s.f('cl_backup_at', {'t': _fmt(c.lastBackupAt!)}),
              style: tiny,
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _Act(icon: Icons.cloud_upload_rounded, label: s.t('cl_backup'), onTap: () async {
                final e = await c.backupNow();
                if (context.mounted) toast(context, s.t(e ?? 'cl_backup_done'));
              }),
              _Act(icon: Icons.cloud_download_rounded, label: s.t('cl_restore'), onTap: () async {
                final ok = await confirm(context, s.t('cl_restore_q'), s.t('cl_restore_b'), s.t('cl_restore'));
                if (!ok) return;
                final r = await c.restore();
                if (context.mounted) toast(context, s.f('cl_restore_done', {'n': r.down}));
              }),
              _Act(icon: Icons.logout_rounded, label: s.t('cl_signout'), onTap: () async {
                // login अनिवार्य: बाहर निकलते ही इस फ़ोन का डेटा हटता है (दूसरा खाता यहाँ पुराना डेटा न मिलाए) — पहले backup
                if (c.requireLogin) {
                  if (!await confirm(context, s.t('cl_signout_q'), s.t('cl_signout_b'), s.t('cl_signout'))) return;
                  final e = await c.signOut(wipe: true);
                  if (e != null && context.mounted) toast(context, s.t(e));
                } else {
                  await c.signOut();
                }
              }),
            ]),
          ],
        ]),
      );
    }
    final needsName = c.status == CloudStatus.needsUsername;
    // फ़ोन-जाँच 3, F2.1 (निदेशक, 20 दिसं): बॉर्डर और चमकीला (Google-नीली चमक + धीमी चमक-लकीर); "वैकल्पिक…" अपनी पट्टी में;
    // फ़ायदे पंक्तियों में (हर दो पंक्ति के बीच divider); डेटा-disclaimer 3D पट्टी-बॉक्स के अंदर। कोई ओवल नहीं।
    const edge = accountEdge;
    final lite = GfxScope.lite(context);
    const shape = ChamferShape(cut: 12, side: BorderSide(color: edge, width: 2));
    final why = [
      ('cl_why_board', Icons.emoji_events_rounded, G.gold2),
      ('cl_why_groups', Icons.groups_rounded, G.cyan),
      ('cl_why_backup', Icons.cloud_done_rounded, G.green),
    ];
    final card = Container(
      key: const ValueKey('account_login'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: const OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFF14295A, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0C1430, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF0A0F22, 0xFFFFFDF6, 0xFFFFFFFF)], stops: [0, .55, 1]),
        shadows: lite ? null : [OpGlow(color: edge.withValues(alpha: .55), blurRadius: 18), OpGlow(color: edge.withValues(alpha: .25), blurRadius: 4, spreadRadius: 1)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          // Google का "G" — सफ़ेद कटे-कोने का खाना (गोल नहीं)
          Container(
            width: 42,
            height: Plain.h(42),
            decoration: ShapeDecoration(
              shape: const ChamferShape(cut: 8),
              color: Colors.white,
              shadows: lite ? null : [OpGlow(color: edge.withValues(alpha: .7), blurRadius: 10)],
            ),
            alignment: Alignment.center,
            child: const Text('G', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Duo(0xFF4285F4, 0xFF4285F4, 0xFF1457B8), fontFamily: 'SpaceGrotesk', height: 1.1)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(s.t(needsName ? 'cl_pick_name' : 'cl_join_t'),
                key: const ValueKey('acct_title'),
                maxLines: 2,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 19, color: C.hi, height: 1.15, shadows: lite || Duo.light ? null : [OpTextGlow(color: edge.withValues(alpha: .9), blurRadius: 10)])),
          ),
        ]),
        // "वैकल्पिक — बिना लॉग-इन भी पूरा ऐप चलता है" — हरी तिरछी पट्टी; login अनिवार्य (PR 12) हो तो यह वाक्य झूठा, इसलिए नहीं
        if (!c.requireLogin) const SizedBox(height: 8),
        if (!c.requireLogin) Container(
          key: const ValueKey('acct_optional'),
          constraints: const BoxConstraints(minHeight: 30),
          padding: const EdgeInsets.fromLTRB(10, 4, 14, 4),
          decoration: ShapeDecoration(
            shape: SlantBorder(slant: 8, side: BorderSide(color: G.green.withValues(alpha: .8), width: 1.2)),
            gradient: OpLinear(colors: [G.deep(G.green, .45), const Duo(0xFF0D1A1A, 0xFFE7F3F3, 0xFFE6EEFA)]),
          ),
          child: Row(children: [
            const Icon(Icons.check_circle_rounded, size: 16, color: Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036)),
            const SizedBox(width: 6),
            Expanded(child: Text(s.t('cl_optional'), style: ts(12.5, w: FontWeight.w700, c: const Duo(0xFFD5FFE8, 0xFF036D33, 0xFF0F7036), h: 1.25))),
          ]),
        ),
        if (!compact) ...[
          const SizedBox(height: 8),
          // फ़ायदे: एक-एक पंक्ति (रंगीन आइकन-खाना + पाठ), हर दो पंक्ति के बीच पतली रेखा
          Container(
            key: const ValueKey('acct_why'),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: ShapeDecoration(
              shape: ChamferShape(cut: 8, side: BorderSide(color: C.hi.withValues(alpha: .10))),
              color: const Duo(0x66050914, 0x66F3ECDA, 0x66F3F6FA),
            ),
            child: Column(children: [
              for (final (i, (k, icon, col)) in why.indexed) ...[
                if (i > 0) Divider(key: ValueKey('acct_div_$i'), height: 1, thickness: 1, color: edge.withValues(alpha: .28)),
                Padding(
                  key: ValueKey('acct_why_$k'),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: ShapeDecoration(shape: ChamferShape(cut: 5, side: BorderSide(color: col.withValues(alpha: .8))), color: G.deep(col, .45)),
                      child: Icon(icon, size: 16, color: G.lift(col, .25)),
                    ),
                    const SizedBox(width: 9),
                    Expanded(child: Text(s.t(k), style: ts(14, w: FontWeight.w700, c: G.text, h: 1.25))),
                  ]),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 8),
          const _PrivacyStrip(),
        ],
        const SizedBox(height: 10),
        PrimaryButton(
          key: const ValueKey('google_login'),
          label: s.t(needsName ? 'cl_pick_name' : 'cl_join'),
          icon: needsName ? Icons.alternate_email_rounded : Icons.login_rounded,
          onPressed: c.busy ? null : () => googleLogin(context),
        ),
      ]),
    );
    // किनार पर धीमी चमक-लकीर (गति-बजट: एक ही लूप; lite/कम-एनिमेशन में स्थिर)
    return ShimmerSweep(period: const Duration(milliseconds: 5200), strength: .12, shape: shape, child: card);
  }

  /// "Google से जुड़ें" कार्ड की चमकीली किनार (Google-नीला)
  static const accountEdge = Duo(0xFF4FA3FF, 0xFF055DBD, 0xFF1457B8);

  static String _fmt(DateTime t) => '${t.day}/${t.month} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// डेटा-disclaimer की 3D पट्टी-बॉक्स: ऊपर हल्की चमक-धार, नीचे गहरा होंठ (उभरा हुआ), बाएँ हरी 🔒 पट्टी
class _PrivacyStrip extends StatelessWidget {
  const _PrivacyStrip();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const k = G.green;
    const shape = SlantBorder(slant: 8, both: false);
    return Container(
      key: const ValueKey('acct_privacy'),
      decoration: ShapeDecoration(
        shape: shape,
        color: const Duo(0xFF06231A, 0xFFE1FAF2, 0xFFE6EEFA),
        // 3D: नीचे गहरा होंठ
        shadows: [OpGlow(color: G.deep(k, .25), offset: const Offset(0, 3)), const OpGlow(color: Color(0x88000000), blurRadius: 6, offset: Offset(0, 4))],
      ),
      child: Container(
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 8, both: false, side: BorderSide(color: k.withValues(alpha: .55))),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [opShade(G.deep(k, .5), Colors.white, .08), G.deep(k, .30)]),
        ),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 5, color: k),
            const SizedBox(width: 8),
            const Padding(padding: EdgeInsets.only(top: 8), child: Icon(Icons.lock_rounded, size: 16, color: Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036))),
            const SizedBox(width: 7),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 7, 14, 8),
                child: Text(s.t('cl_privacy_line'), style: ts(12.5, w: FontWeight.w600, c: const Duo(0xFFCFF7E2, 0xFF126D3D, 0xFF0F7036), h: 1.4)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Act extends StatelessWidget {
  const _Act({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: C.notes, side: const BorderSide(color: C.line)),
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
}

/// login → (पहली बार) username → विलय
Future<void> googleLogin(BuildContext context) async {
  final st = AppScope.read(context);
  final c = st.cloud;
  if (c.status != CloudStatus.needsUsername) {
    final e = await c.signIn();
    if (e != null) {
      if (context.mounted && e != 'cl_cancelled') toast(context, st.s.t(e));
      return;
    }
  }
  if (c.status == CloudStatus.needsUsername && context.mounted) {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const UsernameSheet());
  }
}

class UsernameSheet extends StatefulWidget {
  /// [inline] = LoginGate के भीतर (पन्ना है, sheet नहीं): सहेजने पर बंद नहीं करना, गेट ख़ुद खुल जाता है
  const UsernameSheet({super.key, this.inline = false});
  final bool inline;
  @override
  State<UsernameSheet> createState() => UsernameSheetState();
}

class UsernameSheetState extends State<UsernameSheet> {
  final name = TextEditingController();
  late final district = TextEditingController(text: AppScope.read(context).profile.district ?? '');
  String? err;
  bool? free;
  Timer? _deb;

  @override
  void dispose() {
    _deb?.cancel();
    name.dispose();
    district.dispose();
    super.dispose();
  }

  void _changed(String v) {
    final u = v.trim().toLowerCase();
    setState(() {
      err = u.isEmpty ? null : usernameError(u);
      free = null;
    });
    _deb?.cancel();
    if (err == null && u.isNotEmpty) {
      _deb = Timer(const Duration(milliseconds: 500), () async {
        final f = await AppScope.read(context).cloud.usernameFree(u);
        if (mounted && name.text.trim().toLowerCase() == u) setState(() => free = f);
      });
    }
  }

  Future<void> _go() async {
    final st = AppScope.read(context);
    final e = await st.cloud.createAccount(name.text, district: district.text);
    if (!mounted) return;
    if (e != null) {
      setState(() => err = e);
      return;
    }
    if (!widget.inline) Navigator.pop(context);
    if (mounted) toast(context, st.s.f('cl_welcome', {'u': st.cloud.username ?? ''}));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t(widget.inline ? 'lg_name_t' : 'un_title'), style: h2.pg),
        const SizedBox(height: 4),
        Text(s.t('un_help'), style: small.pg),
        const SizedBox(height: 10),
        // v0.3.7 (निदेशक): असली पहचान छुपाने की साफ़ सलाह
        InfoBox(
          key: const ValueKey('un_privacy'),
          tone: C.yellow,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.privacy_tip_rounded, color: C.yellowText),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('s7_un_privacy'), style: ts(14, w: FontWeight.w700, c: C.yellowText, h: 1.35))),
          ]),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('un_field'),
          controller: name,
          onChanged: _changed,
          maxLength: 20,
          decoration: InputDecoration(
            prefixText: '@',
            labelText: s.t('un_label'),
            errorText: err == null ? null : s.t(err!),
            helperText: free == true ? s.t('un_free') : (free == false ? s.t('un_taken') : s.t('un_rule')),
            suffixIcon: free == true ? const Icon(Icons.check_circle_rounded, color: C.notes) : null,
          ),
        ),
        const SizedBox(height: 8),
        TextField(controller: district, maxLength: 40, decoration: InputDecoration(labelText: s.t('un_district'), helperText: s.t('un_district_h'))),
        const SizedBox(height: 10),
        Text(s.t('un_public'), style: tiny.pg),
        const SizedBox(height: 12),
        PrimaryButton(label: s.t('un_save'), onPressed: st.cloud.busy || err != null || name.text.trim().isEmpty ? null : _go),
      ]),
    );
  }
}

// ------------------------------------------------------------ लीडरबोर्ड

/// Home का छोटा कार्ड: top 3 + मेरी रैंक (+ बदलाव)। 60 मिनट cache।
/// लीडरबोर्ड — सबसे जोश वाली स्क्रीन (REPORT §13 + निदेशक): ऊपर के 3 का चबूतरा (सोना/चाँदी/काँसा, #1 पर चमक और
/// धड़कती ट्रॉफ़ी), #4 से गेम जैसी तिरछी "रैंक-पट्टियाँ" (उभरी किनार, धीमी चमक-लकीर, हर पंक्ति अलग समय पर),
/// नीचे अपनी पंक्ति हमेशा टिकी ("#13 से 40 सिक्के पीछे — 20 मिनट पढ़ो" + स्टडी रूम)। सिर्फ़ असली डेटा, कभी नमूना नहीं।
/// डेटा-तर्क वही (CloudService.board) — यह फ़ाइल सिर्फ़ रूप बदलती है।

/// अंतर (सिक्के) → कितने मिनट पढ़ाई (हर मिनट 2 सिक्के), कम-से-कम 1
int boardGapMinutes(int gapCoins) => gapCoins <= 0 ? 1 : (gapCoins / CoinRules.studyPerMin).ceil();

/// लेवल के हिसाब से अवतार-घेरे का रंग (§13)
Color levelRing(int level) => switch (level) {
      0 => const Duo(0xFFD98E4A, 0xFF874F1C, 0xFF1457B8),
      1 => const Duo(0xFFC9D1DC, 0xFF3A425E, 0xFF56657A),
      2 => const Duo(0xFFF5C451, 0xFF795707, 0xFF1457B8),
      3 => const Duo(0xFF9BE7FF, 0xFF036786, 0xFF1457B8),
      4 => const Duo(0xFF7AB8FF, 0xFF055BBD, 0xFF1457B8),
      5 => const Duo(0xFFA78BFA, 0xFF555E7A, 0xFF56657A),
      6 => const Duo(0xFFE879F9, 0xFFA208B9, 0xFF1457B8),
      _ => const Duo(0xFFFF6B8A, 0xFFBD052B, 0xFF1457B8),
    };

Widget _ringAvatar(BoardRow r, double size) => Container(
      padding: const EdgeInsets.all(2),
      decoration: Plain.on ? null : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: levelRing(r.level), width: 2)),
      child: ClipOval(child: PersonPhotoOr(uid: r.uid, size: size, fallback: Integrations.avatar(level: r.level, size: size, equipped: r.equipped.toSet(), animate: false, name: r.username))),
    );

/// Home / साथी टैब का झलक-कार्ड: छोटा चबूतरा + "तुम #14 ▲3" + XP-पट्टी + "पूरा बोर्ड ›"
class LeaderboardCard extends StatefulWidget {
  const LeaderboardCard({super.key, this.compact = false});

  /// v0.3.6 साथी टैब: पोडियम की जगह एक पतली पंक्ति (शीर्ष 3 के नाम + आपकी रैंक); पूरा पोडियम "पूरा बोर्ड" में
  final bool compact;
  @override
  State<LeaderboardCard> createState() => _LeaderboardCardState();
}

class _LeaderboardCardState extends State<LeaderboardCard> {
  Future<BoardView?>? _f;
  String? _forExam;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.cloud;
    // v0.5.1 (निदेशक): कम ऊँचा गेम-कार्ड — सुनहरी किनार, एक पतली शीर्ष-पंक्ति ("इस हफ़्ते के टॉप" · "पूरा बोर्ड ›")
    Widget shell(Widget child) => OpGesture(
          behavior: HitTestBehavior.opaque,
          onTap: c.signedIn ? () => HomeShell.goTab(context, 5) : null,
          child: GameCard(
            key: const ValueKey('lb_card'),
            border: G.gold2,
            pad: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.emoji_events_rounded, color: Plain.title(G.gold1), size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(s.t('lb_top_week'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15.5, w: FontWeight.w900, c: Plain.title(G.gold1), h: 1.15))),
                if (c.signedIn) Text(s.t('lb_full'), style: ts(13, w: FontWeight.w800, c: G.gold2, h: 1.15)),
              ]),
              const SizedBox(height: 8),
              child,
            ]),
          ),
        );
    if (!c.signedIn) {
      return shell(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t(c.available ? 'lb_login' : 'cl_unavailable_s'), style: small),
        if (c.available) ...[const SizedBox(height: 8), TonalBtn(s.t('cl_join'), color: C.mock, icon: Icons.login_rounded, onPressed: () => googleLogin(context))],
      ]));
    }
    if (_f == null || _forExam != st.exam) {
      _forExam = st.exam;
      _f = c.board(exam: st.exam, top: CloudBudget.homeTopN, ttl: CloudBudget.homeBoardTtl);
    }
    return shell(FutureBuilder<BoardView?>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 60, child: Loading());
        final b = snap.data;
        if (b == null) return Text(s.t(st.cloud.lastError ?? 'cl_offline'), style: small);
        if (b.rows.isEmpty) return Text(s.t('lb_empty'), style: small);
        final top = b.rows.take(3).toList();
        final me = b.myRank;
        final above = me == null ? null : b.rows.where((r) => r.rank == me - 1).firstOrNull;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.compact)
            Row(key: const ValueKey('lb_compact'), children: [
              for (final (i, r) in top.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Builder(builder: (context) {
                    final pal = [const Duo(0xFFF5B700, 0xFFF5B700, 0xFF1457B8), const Duo(0xFFB8C2D0, 0xFFB8C2D0, 0xFF1457B8), const Duo(0xFFCD7F32, 0xFFCD7F32, 0xFF1457B8)][(r.rank - 1).clamp(0, 2)];
                    final mine = r.uid == c.uid;
                    // छोटा फ़ोन: # और @ हटाकर वही जगह नाम को (नहीं तो केवल "@…" बचता था)
                    final tight = MediaQuery.sizeOf(context).width < 350;
                    return Container(
                      height: 34,
                      padding: EdgeInsets.fromLTRB(tight ? 6 : 8, 0, tight ? 8 : 12, 0),
                      decoration: ShapeDecoration(
                        shape: SlantBorder(slant: 8, both: false, side: BorderSide(color: mine ? G.gold1 : Plain.on ? Plain.line : pal, width: 1.4)),
                        gradient: OpLinear(colors: [G.deep(pal, .55), const Duo(0xFF121730, 0xFFFFFDF6, 0xFFFFFFFF)]),
                      ),
                      child: Row(children: [
                        Text(tight ? '${r.rank}' : '#${r.rank}', style: numStyle(14, color: G.readable(pal))),
                        SizedBox(width: tight ? 4 : 5),
                        Expanded(child: Text(tight ? r.username : '@${r.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w800, c: mine ? G.gold1 : G.text, h: 1.1))),
                      ]),
                    );
                  }),
                ),
              ],
            ])
          else
            Podium(rows: top, compact: true, meUid: c.uid, board: b),
          if (me != null && !top.any((r) => r.uid == c.uid)) ...[
            const SizedBox(height: 10),
            Row(children: [
              Text(s.f('lb_you_rank', {'r': me}), style: ts(18, w: FontWeight.w800, c: C.mock)),
              const SizedBox(width: 8),
              if ((b.delta ?? 0) != 0) RankDelta(d: b.delta!),
              const SizedBox(width: 8),
              if (above != null) Expanded(child: Text(s.f('lb_behind', {'r': above.rank, 'n': above.coins - b.myCoins}), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, w: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),
            HudBar(value: top.isEmpty ? 0 : (b.myCoins / top.first.coins).clamp(0, 1), color: C.mock, color2: C.gold, segments: 18, height: 10),
          ],
        ]);
      },
    ));
  }
}

/// ▲3 / ▼2 (पिछले हफ़्ते से)
class RankDelta extends StatelessWidget {
  const RankDelta({super.key, required this.d});
  final int d;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(d > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, size: 22, color: d > 0 ? C.easy : C.hard),
        Text('${d.abs()}', style: numStyle(14, color: d > 0 ? C.easy : C.hard)),
      ]);
}

/// पुराना नाम (साथी टैब/टेस्ट) — अपनी रैंक की एक पंक्ति
class MyRankLine extends StatelessWidget {
  const MyRankLine({super.key, required this.b});
  final BoardView b;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Row(children: [
      Text(s.f('lb_my_rank', {'r': b.myRank ?? '—'}), style: ts(16, w: FontWeight.w800, c: C.mock)),
      const SizedBox(width: 8),
      if ((b.delta ?? 0) != 0) RankDelta(d: b.delta!),
      const Spacer(),
      // v0.3.3 अपनी रैंक → शेयर-कार्ड
      if (b.myRank != null)
        IconButton(
          key: const ValueKey('rank_share'),
          tooltip: s.t('sc_share'),
          icon: const Icon(Icons.share_rounded, color: C.mock, size: 20),
          onPressed: () => shareAchievement(context, ShareAch.rank(rank: b.myRank!, exam: AppScope.read(context).examName(AppScope.read(context).exam))),
        ),
      CoinChip(b.myCoins),
    ]);
  }
}

/// ऊपर के 3 का चबूतरा: #1 बीच में ऊँचा (सोना, चमक, धड़कती ट्रॉफ़ी, किरणें), #2 चाँदी बाएँ, #3 काँसा दाएँ
class Podium extends StatelessWidget {
  const Podium({super.key, required this.rows, this.compact = false, this.meUid, this.board});
  final List<BoardRow> rows;

  /// प्रोफ़ाइल-कार्ड की तुलना-पंक्ति के लिए (मेरी रैंक/सिक्के)
  final BoardView? board;
  final bool compact;
  final String? meUid;

  @override
  Widget build(BuildContext context) {
    BoardRow? at(int rank) => rows.where((r) => r.rank == rank).firstOrNull;
    final h = compact ? [74.0, 56.0, 46.0] : [118.0, 92.0, 78.0];
    Widget col(int rank, double blockH) {
      final r = at(rank);
      if (r == null) return const Expanded(child: SizedBox());
      final metal = Metal.forRank(rank);
      final ink = Plain.on ? (rank == 1 ? Plain.white : Plain.navy) : C.hi;
      final av = compact ? (rank == 1 ? 46.0 : 38.0) : (rank == 1 ? 66.0 : 54.0);
      final block = Container(
        height: blockH,
        decoration: Plain.on
            ? BoxDecoration(color: rank == 1 ? Plain.blue : Plain.tint2, borderRadius: const BorderRadius.vertical(top: Radius.circular(Plain.corner)))
            : ShapeDecoration(
          shape: ChamferBorder(cut: compact ? 8 : 12, corners: const [true, true, false, false], gradient: neonEdge(metal.main), width: 1.4),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            Color.lerp(metal.stops[0], metal.main, .35)!.withValues(alpha: .95),
            metal.main.withValues(alpha: .85),
            opShade(metal.stops[2], Colors.black, .35),
          ]),
        ),
        alignment: Alignment.topCenter,
        padding: EdgeInsets.only(top: compact ? 6 : 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('#$rank', style: numStyle(compact ? 20 : 30, color: ink).copyWith(shadows: const [OpTextGlow(color: Duo(0x88000000, 0x00000000), blurRadius: 4)])),
          if (!compact)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.toll_rounded, size: 16, color: ink),
              const SizedBox(width: 3),
              Text('${r.coins}', style: numStyle(16, color: ink)),
            ]),
        ]),
      );
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (rank == 1) Breathe(child: Icon(Icons.emoji_events_rounded, color: C.gold, size: compact ? 26 : 36, shadows: const [OpTextGlow(color: Duo(0xAAF5C451, 0xAAF5C451, 0xAA1457B8), blurRadius: 16)])),
          // v0.3.2: छूते ही प्रोफ़ाइल-कार्ड
          OpGesture(key: ValueKey('podium_${r.rank}'), onTap: () => openBoardPerson(context, r, board: board), child: _ringAvatar(r, av)),
          const SizedBox(height: 4),
          OpGesture(
            onTap: () => openBoardPerson(context, r, board: board),
            child: Text(r.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(compact ? 13 : 15, w: FontWeight.w800, c: compact ? (r.uid == meUid ? C.ol : C.text) : (r.uid == meUid ? C.ol : C.text).pg, h: 1.15)),
          ),
          if (!compact && (r.district ?? '').isNotEmpty) Text(r.district!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted.pg, h: 1.2)),
          const SizedBox(height: 4),
          rank == 1 ? ShimmerSweep(period: const Duration(seconds: 4), strength: .35, shape: ChamferBorder(cut: compact ? 8 : 12, corners: const [true, true, false, false]), child: block) : block,
        ]),
      );
    }

    return SizedBox(
      height: compact ? 186 : 268,
      child: Stack(children: [
        if (!compact) const Positioned.fill(child: LightRays(color: C.gold)),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          col(2, h[1]),
          const SizedBox(width: 8),
          col(1, h[0]),
          const SizedBox(width: 8),
          col(3, h[2]),
        ]),
      ]),
    );
  }
}

/// तिरछे सिरों वाली पट्टी का आकार (HUD-टैब जैसा, ~10°)
class RankBarShape extends OutlinedBorder {
  const RankBarShape({this.slant = 10, super.side});
  final double slant;
  Path _p(Rect r) => Plain.on ? Plain.box(r) : Path()
    ..moveTo(r.left + slant, r.top)
    ..lineTo(r.right, r.top)
    ..lineTo(r.right - slant, r.bottom)
    ..lineTo(r.left, r.bottom)
    ..close();
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _p(rect);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _p(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => RankBarShape(slant: slant * t);
  @override
  RankBarShape copyWith({BorderSide? side}) => RankBarShape(slant: slant, side: side ?? this.side);
}

/// उभरी (bevel) तिरछी पट्टी: अंदर ढाल, ऊपर रोशनी की किनार, नीचे छाया की किनार, धातु/रंग की नियॉन किनार
class _RankBarPainter extends CustomPainter {
  _RankBarPainter(this.c, this.slant, {this.me = false});
  final Color c;
  final double slant;
  final bool me;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    final p = RankBarShape(slant: slant)._p(r);
    if (Plain.on) {
      canvas.drawPath(p, Paint()..color = me ? Plain.tint : Plain.white);
      canvas.drawPath(Plain.box(r.deflate(.5)), Paint()..style = PaintingStyle.stroke..color = me ? Plain.blue : Plain.line);
      return;
    }
    canvas.drawPath(
        p,
        Paint()
          ..shader = OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            Color.alphaBlend(c.withValues(alpha: me ? .30 : .26), const Duo(0xFF1B2232, 0xFFF4EBD3, 0xFFF3F6FA)),
            Color.alphaBlend(c.withValues(alpha: me ? .14 : .10), const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF)),
            Color.alphaBlend(c.withValues(alpha: .06), const Duo(0xFF0C1018, 0xFFFFFDF6, 0xFFFFFFFF)),
          ], stops: const [0, .55, 1]).createShader(r));
    // ऊपर की रोशनी-किनार
    canvas.drawLine(Offset(slant + 2, 1.2), Offset(s.width - 2, 1.2), Paint()
      ..color = G.lift(c, .55).withValues(alpha: .65)
      ..strokeWidth = 1.4);
    // नीचे की छाया-किनार
    canvas.drawLine(Offset(2, s.height - 1.5), Offset(s.width - slant - 2, s.height - 1.5), Paint()
      ..color = Colors.black.withValues(alpha: .55)
      ..strokeWidth = 3);
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = me ? 1.8 : 1.2
          ..shader = OpLinear(colors: [c.withValues(alpha: .95), c.withValues(alpha: .25), c.withValues(alpha: .7)]).createShader(r));
  }

  @override
  bool shouldRepaint(_RankBarPainter o) => o.c != c || o.me != me;
}

/// गेम जैसी रैंक-पट्टी (#4 से; #1–#3 कहीं भी आएँ तो सोना/चाँदी/काँसा)। सामग्री सीधी, सिर्फ़ पट्टी तिरछी।
class BoardRowTile extends StatelessWidget {
  const BoardRowTile({super.key, required this.r, this.me = false, this.dense = false, this.delta, this.index = 0, this.board});
  final BoardRow r;
  final BoardView? board;
  final bool me, dense;

  /// ▲▼ (सिर्फ़ अपनी पंक्ति के लिए डेटा है)
  final int? delta;

  /// चमक-लकीर का समय इसी से अलग
  final int index;

  /// रैंक का रंग: 1 सोना · 2 चाँदी · 3 काँसा · बाकी स्टील-नीला; अपनी पंक्ति फ़िरोज़ी नियॉन
  static Color colorFor(int rank, bool me) => Plain.on ? Plain.blue : me ? C.ol : (rank <= 3 ? Metal.forRank(rank).main : const Duo(0xFF6F8BB5, 0xFF6F8BB5, 0xFF1457B8));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final c = colorFor(r.rank, me);
    final h = Plain.on ? 44.0 : (dense ? 52.0 : 60.0);
    const slant = 10.0;
    final bar = SizedBox(
      height: h,
      child: CustomPaint(
        painter: _RankBarPainter(c, slant, me: me),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(slant + 6, 0, slant + 8, 0),
          child: Row(children: [
            SizedBox(width: 40, child: Text('#${r.rank}', style: numStyle(r.rank <= 3 ? 19 : 17, color: r.rank <= 3 ? c : (me ? C.ol : C.text)))),
            _ringAvatar(r, Plain.on ? 30 : dense ? 32 : 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me ? s.f('lb_you_name', {'u': r.username}) : r.username,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w800, c: me ? C.ol : C.text, h: 1.2)),
                if ((r.district ?? '').isNotEmpty) Text(r.district!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, h: 1.25)),
              ]),
            ),
            if (delta != null && delta != 0) ...[RankDelta(d: delta!), const SizedBox(width: 6)],
            const Icon(Icons.toll_rounded, size: 17, color: C.gold),
            const SizedBox(width: 3),
            Text('${r.coins}', style: numStyle(16, color: C.gold)),
          ]),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: OpGesture(
        key: ValueKey('board_row_${r.uid}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => openBoardPerson(context, r, board: board),
        child: ShimmerSweep(
          period: const Duration(milliseconds: 5200),
          offset: (index * .137) % 1,
          strength: r.rank <= 3 ? .22 : .10,
          shape: const RankBarShape(slant: slant),
          child: bar,
        ),
      ),
    );
  }
}

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => LeaderboardScreenState();
}

class LeaderboardScreenState extends State<LeaderboardScreen> {
  /// 0 इस हफ़्ते · 1 अब तक · 2 मेरा ज़िला · 3 मेरा ग्रुप
  int tab = 0;
  bool get weekly => tab != 1;
  Future<BoardView?>? _f;

  /// सूची में अपनी पंक्ति अभी स्क्रीन पर दिख रही है? तब नीचे की टिकी पट्टी में वही पंक्ति दोबारा नहीं —
  /// सिर्फ़ "#13 से 40 सिक्के पीछे…" + स्टडी रूम (दो एक जैसी फ़िरोज़ी पंक्तियाँ पास-पास नहीं)।
  final ValueNotifier<bool> meOnScreen = ValueNotifier(false);
  final _meKey = GlobalKey(debugLabel: 'lb_me_in_list');
  final _listKey = GlobalKey(debugLabel: 'lb_list');

  bool _checkQueued = false;

  /// layout के बीच नहीं — frame के बाद एक बार जाँचें
  void _queueCheck() {
    if (_checkQueued) return;
    _checkQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      if (mounted) _checkMe();
    });
  }

  void _checkMe() {
    final me = _meKey.currentContext?.findRenderObject() as RenderBox?;
    final list = _listKey.currentContext?.findRenderObject() as RenderBox?;
    var on = false;
    if (me != null && list != null && me.attached && list.attached && me.hasSize && list.hasSize) {
      final top = me.localToGlobal(Offset.zero).dy, bottom = top + me.size.height;
      final lt = list.localToGlobal(Offset.zero).dy, lb = lt + list.size.height;
      on = bottom > lt + 8 && top < lb - 8;
    }
    if (meOnScreen.value != on) meOnScreen.value = on;
  }

  @override
  void dispose() {
    meOnScreen.dispose();
    super.dispose();
  }

  void _load({bool refresh = false}) {
    final st = AppScope.read(context);
    _f = st.cloud.board(exam: st.exam, weekly: weekly, ttl: refresh ? const Duration(minutes: 1) : CloudBudget.commBoardTtl);
  }

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    if (st.cloud.signedIn && st.cloud.groups.isEmpty) st.cloud.loadGroups();
  }

  String _countdown(AppState st) {
    final left = Schedule.nextLeaderboardRefresh(st.now).difference(st.now);
    return st.s.f('lb_new_week_in', {'d': left.inDays, 'h': left.inHours % 24});
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (_f == null) _load();
    final district = st.profile.district ?? '';
    final groupUids = {for (final g in st.cloud.groups) ...g.members};
    final tabs = [
      (0, s.t('lb_week')),
      (1, s.t('lb_all')),
      if (district.isNotEmpty) (2, s.t('lb_district')),
      if (groupUids.isNotEmpty) (3, s.t('lb_group')),
    ];
    return Scaffold(
      backgroundColor: C.page,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Plain.on ? Plain.blue : null,
        iconTheme: Plain.on ? const IconThemeData(color: Plain.blue) : null,
        actionsIconTheme: Plain.on ? const IconThemeData(color: Plain.blue) : null,
        title: GoldText(s.t('leaderboard'), size: 22),
        actions: [
          Container(
            key: const ValueKey('lb_countdown'),
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: ShapeDecoration(shape: ChamferBorder(cut: 7, corners: const [true, true, true, true], gradient: neonEdge(C.ol), width: 1.2), color: C.tint(C.ol, .12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.timer_rounded, size: 15, color: C.ol),
              const SizedBox(width: 4),
              Text(_countdown(st), style: ts(12.5, w: FontWeight.w800, c: C.ol, h: 1.1)),
            ]),
          ),
          IconButton(tooltip: s.t('refresh'), onPressed: () => setState(() => _load(refresh: true)), icon: Icon(Icons.refresh_rounded, color: Duo.golden ? G.gold1.pg : null)),
        ],
      ),
      body: Aurora(
        colors: Hues.friends,
        particles: true,
        child: FutureBuilder<BoardView?>(
          future: _f,
          builder: (context, snap) {
            final b = snap.data;
            final loading = snap.connectionState != ConnectionState.done;
            var rows = b?.rows ?? const <BoardRow>[];
            if (tab == 2) rows = rows.where((r) => r.district == district).toList();
            if (tab == 3) rows = rows.where((r) => groupUids.contains(r.uid)).toList();
            // ज़िला/ग्रुप: उसी सूची में नई क्रम-संख्या
            if (tab >= 2) rows = [for (final (i, r) in rows.indexed) BoardRow(uid: r.uid, username: r.username, district: r.district, level: r.level, equipped: r.equipped, coins: r.coins, studyMin: r.studyMin, rank: i + 1)];
            _queueCheck();
            final pinned = st.boardVisible && b?.myRank != null;
            return NotificationListener<ScrollNotification>(
              onNotification: (_) {
                _queueCheck();
                return false;
              },
              child: ListView(
                  key: _listKey,
                  // नीचे की टिकी पट्टी जितनी जगह — आख़िरी पंक्ति/निचली पंक्ति कभी उसके पीछे न छिपे
                  padding: EdgeInsets.fromLTRB(14, 4, 14, pinned ? _MyRow.height : 20),
                  children: [
              GameTabs(
                key: const ValueKey('lb_tabs'),
                labels: [for (final t in tabs) t.$2],
                index: tabs.indexWhere((t) => t.$1 == tab).clamp(0, tabs.length - 1),
                color: C.mock,
                onTap: (i) => setState(() {
                  final was = weekly;
                  tab = tabs[i].$1;
                  if (weekly != was) _load();
                }),
              ),
              const SizedBox(height: 6),
              Text(weekly ? s.t('lb_week_note2') : s.t('lb_all_note'), style: tiny.pg),
              if (tab >= 2) Text(s.t('lb_filter_note'), style: tiny),
              const StudyingNowChip(),
              if (loading) const Loading(),
              if (!loading && b == null) EmptyState(illo: 'locked', text: s.t(st.cloud.lastError ?? 'cl_offline')),
              if (!loading && b != null && rows.isEmpty) EmptyState(illo: 'friends', text: s.t('lb_empty')),
              if (rows.isNotEmpty) ...[
                Podium(rows: rows.take(3).toList(), meUid: st.cloud.uid, board: b),
                const SizedBox(height: 12),
                for (final (i, r) in rows.skip(3).indexed)
                  BoardRowTile(
                      key: r.uid == st.cloud.uid ? _meKey : null,
                      r: r,
                      me: r.uid == st.cloud.uid,
                      index: i,
                      delta: r.uid == st.cloud.uid && weekly ? b?.delta : null,
                      board: b),
                const SizedBox(height: 6),
                Text(s.t('lb_fair'), key: const ValueKey('lb_fair'), style: tiny, textAlign: TextAlign.center),
              ],
            ]));
          },
        ),
      ),
      bottomNavigationBar: FutureBuilder<BoardView?>(
          future: _f,
          builder: (context, snap) =>
              ValueListenableBuilder<bool>(valueListenable: meOnScreen, builder: (context, on, _) => _MyRow(b: snap.data, weekly: weekly, compact: on))),
    );
  }
}

/// नीचे टिकी अपनी पंक्ति: "#14 · तुम · ▲3 · 1100" + "#13 से सिर्फ़ 40 सिक्के पीछे — 20 मिनट पढ़ो!" + स्टडी रूम
class _MyRow extends StatelessWidget {
  const _MyRow({required this.b, required this.weekly, this.compact = false});
  final BoardView? b;
  final bool weekly;

  /// अपनी पंक्ति सूची में स्क्रीन पर दिख रही है → यहाँ सिर्फ़ अंतर की पंक्ति + स्टडी रूम
  final bool compact;

  /// पूरी पट्टी की लगभग ऊँचाई (सूची का निचला padding)
  static const height = 150.0;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final v = b;
    if (!st.boardVisible) {
      return SafeArea(child: Padding(padding: const EdgeInsets.all(14), child: Text(s.t('lb_hidden_note'), style: small, textAlign: TextAlign.center)));
    }
    if (v == null || v.myRank == null) return const SizedBox.shrink();
    final me = BoardRow(uid: st.cloud.uid ?? '', username: st.cloud.username ?? '', district: st.profile.district, level: st.coins.levelIndex, equipped: st.coins.equippedSet.toList(), coins: v.myCoins, rank: v.myRank!);
    final above = v.rows.where((r) => r.rank == v.myRank! - 1).firstOrNull;
    final gap = above == null ? null : above.coins - v.myCoins;
    return Container(
      key: const ValueKey('lb_me'),
      decoration: BoxDecoration(color: const Duo(0xF50C1018, 0xF5FFFDF6, 0xF5FFFFFF), border: Border(top: BorderSide(color: C.ol.withValues(alpha: .5)))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!compact) BoardRowTile(r: me, me: true, dense: true, delta: weekly ? v.delta : null),
            Row(children: [
              Expanded(
                child: Text(
                  v.myRank == 1 ? s.t('lb_top_you') : (gap == null ? s.t('lb_keep_going') : s.f('lb_gap', {'r': above!.rank, 'n': gap, 'm': boardGapMinutes(gap)})),
                  style: ts(13.5, w: FontWeight.w800, c: C.gold, h: 1.3),
                ),
              ),
              const SizedBox(width: 8),
              PrimaryBtn(s.t('tab_room'), expand: false, icon: Icons.play_arrow_rounded, onPressed: () {
                Navigator.popUntil(context, (r) => r.isFirst);
                HomeShell.goTab(navigatorKey.currentContext ?? context, 2);
              }),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// गेम जैसे आड़े टैब (कटे कोने, चुना = रंगीन ढाल)
class GameTabs extends StatelessWidget {
  const GameTabs({super.key, required this.labels, required this.index, required this.onTap, this.color = C.mock});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        height: Plain.h(48),
        padding: const EdgeInsets.all(3),
        decoration: ShapeDecoration(shape: ChamferBorder(cut: 12, gradient: neonEdge(color), width: 1.3), color: const Duo(0xCC121722, 0xFFFFFDF6, 0xCCFFFFFF)),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                child: InkWell(
                  key: ValueKey('gt_$i'),
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: i == index
                        ? ShapeDecoration(
                            shape: const ChamferBorder(cut: 10, corners: [false, false, true, false]),
                            gradient: OpLinear(colors: [color, Color.lerp(color, C.physical, .5)!]),
                          )
                        : null,
                    child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w800, c: i == index ? C.onAccent : C.muted, h: 1.1)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// "अभी N छात्र पढ़ रहे हैं" (count(), 5 मिनट cache)
class StudyingNowChip extends StatefulWidget {
  const StudyingNowChip({super.key});
  @override
  State<StudyingNowChip> createState() => _StudyingNowChipState();
}

class _StudyingNowChipState extends State<StudyingNowChip> {
  Future<int?>? _f;
  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    if (!st.cloud.signedIn) return const SizedBox.shrink();
    _f ??= st.cloud.studyingNow();
    return FutureBuilder<int?>(
      future: _f,
      builder: (context, snap) {
        final n = snap.data;
        // 0 हो तो नहीं (हिम्मत न टूटे — REPORT C1–C3)
        if (n == null || n == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            const StatusDot(C.green, size: 10),
            const SizedBox(width: 8),
            Text(s.f('now_studying', {'n': n}), style: TextStyle(fontWeight: FontWeight.w700, color: C.greenText.pg)),
          ]),
        );
      },
    );
  }
}

// ------------------------------------------------------------ ग्रुप

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, this.phase});
  final double? phase;
  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

/// स्टडी ग्रुप (निदेशक, 20 दिसं): [PlayerBar] → "स्टडी ग्रुप" → 2 छोटे नियम → [नया ग्रुप][कोड से जुड़ें] → ग्रुपों की पट्टियाँ
class _GroupsScreenState extends State<GroupsScreen> {
  @override
  void initState() {
    super.initState();
    AppScope.read(context).cloud.loadGroups();
  }

  Future<void> _create() async {
    final st = AppScope.read(context);
    final s = st.s;
    final r = await showCommInput(context,
        title: s.t('gr_create'), icon: Icons.group_add_rounded, fields: [CommField(s.t('gr_name'), maxLength: 40), CommField(s.t('gr_topic'), maxLength: 60)], button: s.t('cx_gr_make'), buttonIcon: Icons.add_rounded);
    if (r == null || r.first.trim().isEmpty) return;
    final e = await st.cloud.createGroup(r[0], topic: r[1]);
    if (mounted && e != null) toast(context, s.t(e));
  }

  Future<void> _join() async {
    final st = AppScope.read(context);
    final s = st.s;
    final r = await showCommInput(context, title: s.t('gr_join'), icon: Icons.vpn_key_rounded, fields: [CommField(s.t('gr_code'), maxLength: 6, caps: true)], button: s.t('cx_gr_join_btn'), buttonIcon: Icons.login_rounded);
    if (r == null || r.first.trim().isEmpty) return;
    final e = await st.cloud.joinByCode(r.first);
    if (mounted) toast(context, s.t(e ?? 'gr_joined'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    final gs = st.cloud.groups;
    return CommPage(
      title: s.t('cx_groups'),
      icon: Icons.groups_rounded,
      phase: widget.phase,
      toolsLeft: gs.isEmpty ? null : Text(s.f('cx_gr_count', {'n': gs.length}), style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Duo.light ? G.readable(pal.strips[2]) : Color.lerp(pal.strips[2], Colors.white, .3))),
      children: [
        CommHint(s.t('cx_gr_h1'), icon: Icons.groups_rounded, color: pal.strips[2]),
        CommHint(s.t('cx_gr_h2'), icon: Icons.shield_rounded, color: G.orange),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: GameBtn(key: const ValueKey('gr_create_btn'), label: s.t('cx_gr_new'), icon: Icons.add_rounded, height: 42, loop: gs.isEmpty, onTap: _create)),
          const SizedBox(width: 8),
          Expanded(child: GameBtn(key: const ValueKey('gr_join_btn'), label: s.t('cx_gr_code'), icon: Icons.vpn_key_rounded, kind: GameBtnKind.dark, color: pal.accent, height: 42, onTap: _join)),
        ]),
        if (gs.isNotEmpty) CommSection(s.t('cx_gr_mine'), color: pal.strips[2], count: gs.length),
        for (final g in gs)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: CommStrip(
              key: ValueKey('gr_row_${g.id}'),
              color: pal.strips[2],
              height: 52,
              lead: CommHexIcon(Icons.groups_rounded, color: pal.strips[2], size: 30),
              title: g.name,
              sub: [s.f('gr_members_n', {'n': g.members.length}), if (g.topic.isNotEmpty) g.topic].join(' · '),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (g.host == st.cloud.uid) ...[GoldTag(s.t('gr_host'), size: 10), const SizedBox(width: 6)],
                StripGo(color: pal.strips[2]),
              ]),
              onTap: () => Navigator.push(context, page(GroupChatScreen(group: g))),
            ),
          ),
        if (gs.isEmpty) ...[
          const SizedBox(height: 22),
          Center(child: CommHexIcon(Icons.group_add_rounded, color: pal.strips[2], size: 56)),
          const SizedBox(height: 8),
          Text(s.t('cx_gr_none'), key: const ValueKey('gr_none'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15.5, color: C.hi)),
        ],
      ],
    );
  }
}

class GroupChatScreen extends StatefulWidget {
  const GroupChatScreen({super.key, required this.group, this.initial, this.initialMembers, this.phase});
  final GroupInfo group;

  /// टेस्ट/golden: listener की जगह तय संदेश
  final List<ChatMsg>? initial;

  /// टेस्ट/golden: "आज की आग" के लिए तय सदस्य
  final List<MemberRow>? initialMembers;
  final double? phase;
  @override
  State<GroupChatScreen> createState() => GroupChatScreenState();
}

class GroupChatScreenState extends State<GroupChatScreen> {
  final text = TextEditingController();
  late final Stream<List<ChatMsg>> _stream = widget.initial != null ? Stream.value(widget.initial!) : AppScope.read(context).cloud.messages(widget.group);
  late final Future<List<MemberRow>> _mem = widget.initialMembers != null ? Future.value(widget.initialMembers!) : AppScope.read(context).cloud.members(widget.group);

  @override
  void initState() {
    super.initState();
    // v0.3.7: यह चैट खुली है — इसके संदेशों पर ऊपर का पत्ता नहीं, घंटी में पढ़े हुए
    NotifyService.openChatGid = widget.group.id;
    final gid = widget.group.id;
    InboxService.of(AppScope.read(context)).markWhere((i) => i.go['gid'] == gid && (i.kind == InboxKind.group));
  }

  @override
  void dispose() {
    if (NotifyService.openChatGid == widget.group.id) NotifyService.openChatGid = null;
    text.dispose();
    super.dispose();
  }

  /// v0.3.8: कोई इंतज़ार नहीं — लिखा पाठ तुरंत ख़ाली (अगला लिख सकें), भेजना पीछे; न जाए तो पाठ वापस
  Future<void> _send() async {
    final st = AppScope.read(context);
    final raw = text.text;
    if (raw.trim().isEmpty) return;
    final m = maskMessage(raw);
    text.clear();
    final e = await st.cloud.send(widget.group, raw);
    if (!mounted) return;
    if (e == null) {
      if (m.phone || m.abuse) toast(context, st.s.t('ch_masked'));
    } else {
      if (text.text.isEmpty) text.text = raw;
      toast(context, st.s.f(e, {'s': st.cloud.secondsToNextMessage()}));
    }
    setState(() {});
  }

  Future<void> _report(ChatMsg m) async {
    final st = AppScope.read(context);
    final s = st.s;
    // रिपोर्ट = कारण + सबूत (निदेशक, 20 दिसं) — संदेश का पाठ अपने-आप सबूत में
    final ok = await showReportSheet(context, targetName: m.name, kind: 'message', target: m.uid, gid: widget.group.id, mid: m.id, quoted: m.text);
    if (ok && mounted) toast(context, s.t('ch_reported'));
  }

  void _members() => showCommSheet<void>(context, builder: (_) => MembersSheet(group: widget.group));

  /// v0.3.4: दूसरों के संदेश — रिकॉर्डिंग शुरू होने पर एक बार सूचना
  @override
  Widget build(BuildContext context) => OthersMessagesNotice(child: Builder(builder: _buildScreen));

  Widget _buildScreen(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    return Scaffold(
      backgroundColor: G.page,
      body: CommBackdrop(
        phase: widget.phase,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 12, 0),
              child: Column(children: [
                const CommTopBar(),
                PageTitle(widget.group.name),
                // आज की आग + सदस्य-बटन (कम ऊँचाई; नियम एक पंक्ति में नीचे)
                FutureBuilder<List<MemberRow>>(
                  future: _mem,
                  builder: (context, snap) {
                    final ms = snap.data ?? const <MemberRow>[];
                    final done = ms.where((m) => m.todayMin > 0).length;
                    final n = ms.isEmpty ? widget.group.members.length : ms.length;
                    return Row(children: [
                      Expanded(child: GroupFire(done: done, total: n)),
                      const SizedBox(width: 8),
                      CommChipBtn(key: const ValueKey('gr_members_btn'), label: s.f('gr_members_n', {'n': widget.group.members.length}), color: pal.accent, filled: false, icon: Icons.people_alt_rounded, onTap: _members),
                    ]);
                  },
                ),
                CommHint(s.t('cx_chat_rule'), icon: Icons.shield_rounded, color: G.orange),
              ]),
            ),
            Expanded(
              child: StreamBuilder<List<ChatMsg>>(
                stream: _stream,
                builder: (context, snap) {
                  final ms = snap.data;
                  if (ms == null) return snap.hasError ? EmptyNote(s.t(snap.error is CloudError ? cloudErrorKey(snap.error! as CloudError) : 'cl_offline'), icon: Icons.cloud_off_rounded) : const Loading();
                  if (ms.isEmpty) return EmptyNote(s.t('ch_empty_room'), icon: Icons.forum_outlined);
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    itemCount: ms.length,
                    itemBuilder: (context, i) => _Bubble(m: ms[i], mine: ms[i].uid == st.cloud.uid, onReport: () => _report(ms[i])),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('chat_field'),
                    controller: text,
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 4,
                    style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s.t('ch_hint'),
                      hintStyle: const TextStyle(color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A)),
                      isDense: true,
                      filled: true,
                      fillColor: const Duo(0xE6111633, 0xFFF4EBD3, 0xE6F3F6FA),
                      border: OutlineInputBorder(borderSide: BorderSide(color: pal.accent.withValues(alpha: .4))),
                      enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: pal.accent.withValues(alpha: .4))),
                      focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: pal.accent, width: 1.5)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(width: 52, child: GameBtn(key: const ValueKey('chat_send'), label: '', icon: Icons.send_rounded, height: 42, onTap: _send)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// "ग्रुप की आज की आग": आज कितने सदस्य पढ़ चुके (presence से) — सब पढ़ें तो आग पूरी सुनहरी।
/// (कई दिन की लगातार गिनती के लिए सर्वर पर रोज़ का निशान चाहिए — अभी केवल आज, कुछ गढ़ा नहीं।)
class GroupFire extends StatelessWidget {
  const GroupFire({super.key, required this.done, required this.total});
  final int done, total;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final v = total == 0 ? 0.0 : done / total;
    final full = total > 0 && done >= total;
    final k = full ? G.gold2 : G.orange;
    return Container(
      key: const ValueKey('gr_fire'),
      height: Plain.h(36),
      padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 8, side: BorderSide(color: k.withValues(alpha: .8), width: 1.2)),
        gradient: OpLinear(colors: [G.deep(k, .45), const Duo(0xE60E1226, 0xFFFFFDF6, 0xE6FFFFFF)]),
        shadows: full ? [OpGlow(color: k.withValues(alpha: .5), blurRadius: 10)] : null,
      ),
      child: Row(children: [
        Icon(Icons.local_fire_department_rounded, size: 20, color: k),
        const SizedBox(width: 5),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.f(full ? 'cx_fire_full' : 'cx_fire', {'a': done, 'b': total}), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.lift(k, .35), height: 1.1)),
            const SizedBox(height: 3),
            Container(
              height: 4,
              color: C.hi.withValues(alpha: .10),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(widthFactor: v.clamp(0, 1), child: Container(decoration: BoxDecoration(gradient: OpLinear(colors: [G.orange, k]), boxShadow: [OpGlow(color: k, blurRadius: 4)]))),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, required this.mine, required this.onReport});
  final ChatMsg m;
  final bool mine;
  final VoidCallback onReport;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final pal = CommPalette.of();
    final name = m.deletedUser ? s.t('ch_deleted_user') : '@${m.name}';
    final k = mine ? pal.accent : commColorFor(m.name);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: mine || m.deletedUser ? null : onReport,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.fromLTRB(11, 6, 11, 6),
          decoration: ShapeDecoration(
            shape: ChamferShape(cut: 8, side: BorderSide(color: k.withValues(alpha: .55), width: 1)),
            gradient: OpLinear(colors: mine ? [G.deep(k, .45), G.deep(k, .30)] : [const Duo(0xF0151A36, 0xF0F4EBD3, 0xF0F3F6FA), const Duo(0xF0101428, 0xF0FFFDF6, 0xF0FFFFFF)]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!mine) Text(name, style: TextStyle(fontFamily: 'Mukta', fontSize: 12, fontWeight: FontWeight.w800, color: m.deletedUser ? C.faint : G.lift(k, .2), height: 1.2)),
            Text(m.text, style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi, height: 1.35)),
            if (m.at != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text('${m.at!.hour.toString().padLeft(2, '0')}:${m.at!.minute.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 10.5, color: Duo(0xFF8A94B8, 0xFF515C85, 0xFF56657A))),
              ),
          ]),
        ),
      ),
    );
  }
}

class MembersSheet extends StatefulWidget {
  const MembersSheet({super.key, required this.group});
  final GroupInfo group;
  @override
  State<MembersSheet> createState() => _MembersSheetState();
}

class _MembersSheetState extends State<MembersSheet> {
  late Future<List<MemberRow>> _f = AppScope.read(context).cloud.members(widget.group);

  Future<void> _invite() async {
    final st = AppScope.read(context);
    final s = st.s;
    final r = await showCommInput(context, title: s.t('gr_invite'), icon: Icons.person_add_alt_1_rounded, fields: [CommField(s.t('un_label'), prefix: '@ ')], button: s.t('gr_invite'), buttonIcon: Icons.send_rounded);
    if (r == null || r.first.trim().isEmpty) return;
    final e = await st.cloud.inviteByUsername(widget.group, r.first);
    if (mounted) toast(context, s.t(e ?? 'gr_invited'));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final pal = CommPalette.of();
    final host = widget.group.host == st.cloud.uid;
    return SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), children: [
        CommSheetTitle(s.t('gr_members'), icon: Icons.people_alt_rounded),
        Row(children: [
          Expanded(
            child: Row(children: [
              Text(s.t('gr_code'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: Duo(0xFFA9B2D6, 0xFF555E7A, 0xFF56657A))),
              const SizedBox(width: 6),
              GoldTag(widget.group.code, size: 14),
            ]),
          ),
          if (host) CommChipBtn(label: s.t('gr_invite'), color: pal.accent, icon: Icons.person_add_alt_1_rounded, onTap: _invite),
        ]),
        const SizedBox(height: 4),
        FutureBuilder<List<MemberRow>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData) return const SizedBox(height: 120, child: Loading());
            return Column(children: [
              for (final m in snap.data!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: CommStrip(
                    color: m.online ? G.green : commColorFor(m.username),
                    height: Plain.h(50),
                    hot: m.online,
                    lead: HexAvatar(size: 32, ring: levelRing(m.level), online: m.online, glow: false, child: PersonPhotoOr(uid: m.uid, size: 60, fallback: Integrations.avatar(level: m.level, size: 60, animate: false))),
                    title: '@${m.username}',
                    sub: [s.t(m.online ? 'gr_online' : 'gr_offline'), if (m.todayMin > 0) s.f('cx_today_min', {'m': m.todayMin})].join(' · '),
                    trailing: host && m.uid != st.cloud.uid
                        ? CommChipBtn(
                            label: s.t('gr_remove'),
                            color: G.red,
                            filled: false,
                            icon: Icons.person_remove_rounded,
                            onTap: () async {
                              await st.cloud.removeMember(widget.group, m.uid);
                              setState(() => _f = st.cloud.members(widget.group));
                            },
                          )
                        : null,
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 6),
        GameBtn(
          label: s.t('gr_leave'),
          kind: GameBtnKind.danger,
          icon: Icons.logout_rounded,
          height: Plain.h(40),
          onTap: () async {
            final ok = await confirm(context, s.t('gr_leave_q'), s.t(host ? 'gr_leave_host_b' : 'gr_leave_b'), s.t('gr_leave'));
            if (!ok) return;
            await st.cloud.leaveGroup(widget.group);
            if (context.mounted) Navigator.of(context)..pop()..pop();
          },
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------ मित्र

// v0.3.2: मित्र-सूची, मित्र-पत्रक और साथ-पढ़ाई — friends.dart

// ------------------------------------------------------------ खाता और डेटा मिटाना

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  State<DeleteAccountScreen> createState() => DeleteAccountScreenState();
}

class DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool understood = false;
  bool running = false;
  String? error;

  Future<void> run() async {
    final st = AppScope.read(context);
    final s = st.s;
    final ok = await confirm(context, s.t('del_q'), s.t('del_b'), s.t('delete'));
    if (!ok || !mounted) return;
    setState(() {
      running = true;
      error = null;
    });
    final e = await st.cloud.deleteAccount();
    if (!mounted) return;
    if (e != null) {
      setState(() {
        running = false;
        error = e;
      });
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final online = st.cloud.signedIn;
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('del_title'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        // F2.3 (निदेशक, 20 दिसं): ऊपर साफ़ "⚠ खतरा" चेतावनी (लाल तिरछी पट्टी)
        Container(
          key: const ValueKey('del_danger'),
          height: Plain.h(40),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: const ShapeDecoration(
            shape: SlantBorder(slant: 10, side: BorderSide(color: G.dangerLip)),
            gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.danger1, G.danger2]),
          ),
          child: Row(children: [
            Expanded(child: Text(s.t('f2_al_danger'), maxLines: 1, style: ts(17, w: FontWeight.w900, c: Colors.white, h: 1.1))),
          ]),
        ),
        Text(s.t(online ? 'del_intro_cloud' : 'del_intro_local'), style: body.pg),
        const SizedBox(height: 12),
        Box(
          color: C.redBg,
          border: const Duo(0xFF3A1F22, 0xFFF3E8E9, 0xFFFDEBEA),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('del_what'), style: const TextStyle(fontWeight: FontWeight.w800, color: C.redText)),
            const SizedBox(height: 6),
            for (final k in [if (online) ...['del_w_profile', 'del_w_progress', 'del_w_board', 'del_w_groups', 'del_w_friends', 'del_w_qa', 'del_w_login'], 'del_w_phone'])
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.remove_circle_outline_rounded, size: 16, color: C.redText)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(s.t(k), style: const TextStyle(fontSize: 14, height: 1.4))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        if (online) Text(s.t('del_messages'), style: small.pg),
        const SizedBox(height: 6),
        Text(s.t('del_web'), style: tiny.pg),
        const SizedBox(height: 14),
        CheckboxListTile(
          key: const ValueKey('del_understand'),
          contentPadding: EdgeInsets.zero,
          value: understood,
          onChanged: running ? null : (v) => setState(() => understood = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          side: Duo.golden ? BorderSide(color: C.text.pg, width: 2) : null,
          title: Text(s.t('del_understand'), style: TextStyle(fontSize: 14.5, color: C.text.pg)),
        ),
        if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t(error!), style: TextStyle(color: C.redText.pg))),
        if (running)
          Row(children: [
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3, color: C.red)),
            const SizedBox(width: 12),
            Text(s.t('del_running'), style: small.pg),
          ])
        else
          FilledButton.icon(
            key: const ValueKey('del_go'),
            style: FilledButton.styleFrom(backgroundColor: C.red, foregroundColor: Colors.white, disabledBackgroundColor: Duo.golden ? const Duo(0xFFD9C7C0, 0xFFD9C7C0, 0xFFD5DCE6) : null, disabledForegroundColor: Duo.golden ? C.text : null, minimumSize: const Size.fromHeight(52)),
            onPressed: understood ? run : null,
            icon: const Icon(Icons.delete_forever_rounded),
            label: Text(s.t('del_title')),
          ),
      ]),
    );
  }
}
