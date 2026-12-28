// ब्लॉक और रिपोर्ट (निदेशक, 20 दिसं 2026):
// • सादा ब्लॉक — बिना कारण, बिना सबूत, बिना चेतावनी; उसी पल उस छात्र से दोस्ती/संदेश/चैलेंज बंद।
// • रिपोर्ट — कारण चुनना + क्या हुआ (लिखना) + ऐप का स्क्रीनशॉट (सबूत) तीनों ज़रूरी; लाल चेतावनी:
//   "किसी के बारे में झूठी रिपोर्ट करने पर आप ख़ुद ब्लॉक हो सकते हैं।" मक़सद: कई लोग मिलकर झूठी रिपोर्ट से
//   किसी को ब्लॉक न करा सकें — इसलिए बिना सबूत रिपोर्ट जाती ही नहीं।
//   चैट के संदेश पर सबूत संदेश ख़ुद है, वहाँ स्क्रीनशॉट नहीं माँगा जाता (28 दिसं)।
// सबूत फ़ोन में ही छोटा (≤ 60 KB JPEG) होकर reports/{id}.img में जाता है (firestore.rules में img/why)।
import 'package:oprep_style/plain.dart';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../cloud/cloud_service.dart';
import '../cloud/together_service.dart';
import '../widgets/common.dart';
import '../widgets/community_ui.dart';
import '../widgets/gfx/game.dart';
import '../widgets/photo_avatar.dart' show pickGalleryPhoto;

/// सबूत का स्क्रीनशॉट: लंबी भुजा ≤ 900 px, ≤ 60 KB JPEG (null = पढ़ा नहीं गया / बहुत भारी)
Uint8List? compressEvidence(Uint8List input) {
  img.Image? src;
  try {
    src = img.decodeImage(input);
  } catch (_) {
    src = null;
  }
  if (src == null) return null;
  src = img.bakeOrientation(src);
  for (final side in const [900, 720, 560, 420]) {
    final r = src.width >= src.height ? img.copyResize(src, width: src.width > side ? side : src.width) : img.copyResize(src, height: src.height > side ? side : src.height);
    for (final q in const [70, 58, 46, 36]) {
      final out = img.encodeJpg(r, quality: q);
      if (out.length <= 61440) return Uint8List.fromList(out);
    }
  }
  return null;
}

/// रिपोर्ट के कारण (कोड → स्ट्रिंग-कुंजी)
const reportReasons = ['abuse', 'harass', 'photo', 'fake', 'other'];

/// "ब्लॉक / रिपोर्ट" का लाल बटन दबाने पर: दो विकल्प — सादा ब्लॉक या रिपोर्ट। लौटाता है true = कुछ किया।
Future<bool> showBlockOrReport(BuildContext context, {required String uid, required String username, FriendRow? friend}) async {
  final s = AppScope.read(context).s;
  final r = await showCommSheet<String>(
    context,
    builder: (c) {
      final s = AppScope.of(c).s;
      return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle('@$username', icon: Icons.shield_rounded, color: G.red),
          Padding(
            padding: const EdgeInsets.only(bottom: 7, right: 4),
            child: CommStrip(
              key: const ValueKey('br_block'),
              color: G.red,
              height: Plain.h(50),
              lead: const CommHexIcon(Icons.block_rounded, color: G.red, size: 30),
              title: s.t('rb_block_t'),
              sub: s.t('rb_block_s'),
              trailing: const StripGo(color: G.red),
              onTap: () => Navigator.pop(c, 'block'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4, right: 4),
            child: CommStrip(
              key: const ValueKey('br_report'),
              color: G.orange,
              height: Plain.h(50),
              lead: const CommHexIcon(Icons.flag_rounded, color: G.orange, size: 30),
              title: s.t('rb_report_t'),
              sub: s.t('rb_report_s'),
              trailing: const StripGo(color: G.orange),
              onTap: () => Navigator.pop(c, 'report'),
            ),
          ),
        ]),
      ),
    );
    },
  );
  if (r == null || !context.mounted) return false;
  final st = AppScope.read(context);
  final row = friend ?? FriendRow(uid: uid, username: username, status: 'none');
  if (r == 'block') {
    await TogetherService.of(st.cloud).block(row);
    if (context.mounted) toast(context, s.t('fs_blocked'));
    return true;
  }
  final ok = await showReportSheet(context, targetName: username, kind: 'friend', target: uid);
  if (!ok || !context.mounted) return false;
  // रिपोर्ट भेजी = उस छात्र को ब्लॉक भी (पहले जैसा)
  await TogetherService.of(st.cloud).block(row);
  if (context.mounted) toast(context, s.t('fs_blocked_reported'));
  return true;
}

/// रिपोर्ट-शीट (कारण + क्या हुआ + स्क्रीनशॉट) — true = भेजी गई
Future<bool> showReportSheet(BuildContext context, {required String targetName, required String kind, required String target, String? gid, String? mid, String? quoted, Future<Uint8List?> Function()? pick}) async =>
    await showCommSheet<bool>(context, builder: (c) => ReportSheet(targetName: targetName, kind: kind, target: target, gid: gid, mid: mid, quoted: quoted, pick: pick)) == true;

class ReportSheet extends StatefulWidget {
  const ReportSheet({super.key, required this.targetName, required this.kind, required this.target, this.gid, this.mid, this.quoted, this.pick, this.initialImg, this.initialWhy, this.initialText});
  final String targetName, kind, target;
  final String? gid, mid, quoted;

  /// टेस्ट: picker की जगह
  final Future<Uint8List?> Function()? pick;

  /// टेस्ट/golden: पहले से भरा
  final Uint8List? initialImg;
  final String? initialWhy, initialText;
  @override
  State<ReportSheet> createState() => ReportSheetState();
}

class ReportSheetState extends State<ReportSheet> {
  late String? why = widget.initialWhy;
  late final text = TextEditingController(text: widget.initialText);
  late Uint8List? shot = widget.initialImg;
  bool busy = false;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  /// चैट के संदेश की रिपोर्ट: सबूत संदेश ख़ुद है (पाठ + उसकी पहचान सर्वर पर), इसलिए केवल कारण ज़रूरी
  bool get proven => widget.quoted != null;
  bool get ready => why != null && (proven || (text.text.trim().length >= 10 && shot != null));

  Future<void> _pick() async {
    final s = AppScope.read(context).s;
    final raw = await (widget.pick ?? pickGalleryPhoto)();
    if (raw == null || !mounted) return;
    setState(() => busy = true);
    final jpg = await compute(compressEvidence, raw);
    if (!mounted) return;
    setState(() {
      busy = false;
      shot = jpg;
    });
    if (jpg == null) toast(context, s.t('rb_shot_fail'));
  }

  Future<void> _send() async {
    final st = AppScope.read(context);
    final s = st.s;
    if (!ready || busy) return;
    setState(() => busy = true);
    final body = [if (proven) '“${widget.quoted}”', '@${widget.targetName}', if (text.text.trim().isNotEmpty) text.text.trim()].join('\n');
    final ok = await st.cloud.report(kind: widget.kind, target: widget.target, gid: widget.gid, mid: widget.mid, text: body, why: why, img: shot);
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) {
      toast(context, s.t(st.cloud.lastError ?? 'cl_offline'));
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final missing = [if (why == null) s.t('rb_need_why'), if (!proven && text.text.trim().length < 10) s.t('rb_need_text'), if (!proven && shot == null) s.t('rb_need_shot')];
    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('report_sheet'),
        padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CommSheetTitle(s.f('rb_title', {'u': widget.targetName}), icon: Icons.flag_rounded, color: G.red),
          // लाल चेतावनी (सबसे ऊपर, साफ़)
          CommRedWarning(s.t('rb_warn'), key: const ValueKey('rb_warn')),
          if (widget.quoted != null) ...[
            const SizedBox(height: 8),
            CommHint('“${widget.quoted}”', icon: Icons.format_quote_rounded, color: G.muted),
            CommHint(s.t('gc_rep_note'), icon: Icons.verified_rounded, color: G.green),
          ],
          CommSection(proven ? s.t('gc_rep_why') : s.t('rb_s1'), color: G.orange),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final r in reportReasons) CommPick(key: ValueKey('rb_why_$r'), label: s.t('rb_why_$r'), selected: why == r, color: G.orange, onTap: () => setState(() => why = r)),
          ]),
          CommSection(s.t(proven ? 'gc_rep_more' : 'rb_s2'), color: G.orange),
          TextField(
            key: const ValueKey('rb_text'),
            controller: text,
            maxLength: 400,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontFamily: 'Mukta', fontSize: 15, color: C.hi),
            decoration: InputDecoration(
              hintText: proven ? null : s.t('rb_text_hint'),
              hintStyle: const TextStyle(color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A)),
              counterStyle: const TextStyle(color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A), fontSize: 11),
              isDense: true,
              filled: true,
              fillColor: const Duo(0xFF111633, 0xFFF4EBD3, 0xFFF3F6FA),
              border: OutlineInputBorder(borderSide: BorderSide(color: G.orange.withValues(alpha: .4))),
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: G.orange.withValues(alpha: .4))),
              focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: G.orange, width: 1.5)),
            ),
          ),
          if (!proven) CommSection(s.t('rb_s3'), color: G.orange),
          if (proven)
            const SizedBox.shrink()
          else if (shot == null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: CommStrip(
                key: const ValueKey('rb_pick'),
                color: G.orange,
                height: Plain.h(46),
                lead: const CommHexIcon(Icons.add_photo_alternate_rounded, color: G.orange, size: 28),
                title: s.t('rb_pick'),
                sub: s.t('rb_pick_s'),
                trailing: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const StripGo(color: G.orange),
                onTap: busy ? null : _pick,
              ),
            )
          else
            CommCard(
              key: const ValueKey('rb_shot'),
              color: G.green,
              pad: const EdgeInsets.fromLTRB(8, 6, 6, 6),
              child: Row(children: [
                ClipRect(child: SizedBox(width: 46, height: 64, child: Image.memory(shot!, fit: BoxFit.cover))),
                const SizedBox(width: 10),
                Expanded(child: Text(s.f('rb_shot_ok', {'k': (shot!.length / 1024).ceil()}), style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 13, color: Duo(0xFF7CF5B0, 0xFF086D34, 0xFF0F7036)))),
                CommChipBtn(label: s.t('rb_change'), color: G.muted, filled: false, icon: Icons.refresh_rounded, onTap: _pick),
              ]),
            ),
          const SizedBox(height: 10),
          GameBtn(key: const ValueKey('rb_send'), label: s.t('rb_send'), icon: Icons.flag_rounded, kind: GameBtnKind.danger, height: 42, onTap: ready && !busy ? _send : null),
          if (missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(s.f('rb_missing', {'x': missing.join(', ')}), key: const ValueKey('rb_missing'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12, color: Duo(0xFFFFB4B4, 0xFFBD0505, 0xFFC02020))),
            ),
        ]),
      ),
    );
  }
}
