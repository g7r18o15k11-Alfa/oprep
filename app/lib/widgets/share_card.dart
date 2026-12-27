// v0.3.3 शेयर-कार्ड: खेल की जीत, लेवल-अप, नया बिल्ला, लगातार दिनों का पड़ाव, लीडरबोर्ड रैंक।
// RepaintBoundary → PNG (1080×1350 पोस्ट, 1080×1920 स्टोरी) → फ़ोन की share sheet (share_plus)।
// निजता: सिर्फ़ सार्वजनिक जानकारी — username, अवतार, उपलब्धि। असली नाम, फ़ोन, मॉक/टेस्ट के अंक कभी नहीं।
// कार्ड ऐप का अपना चित्र है (कोई दूसरे खेल का पात्र/कला नहीं); फ़ाइल सिर्फ़ फ़ोन के अस्थायी folder में बनती है,
// ऐप उसे कहीं upload नहीं करता — छात्र ख़ुद जहाँ चाहे भेजे।
import 'package:oprep_style/plain.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../cloud/photo_service.dart' show PhotoPolicy;
import '../core/l10n.dart';
import '../screens/friends.dart' show friendAvatar;
import 'common.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder;

enum ShareKind { gameWin, levelUp, badge, streak, rank }

/// एक उपलब्धि (कार्ड पर क्या लिखा जाए) — l10n keys + मान
class ShareAch {
  const ShareAch._(this.kind, this.args, {this.icon = Icons.emoji_events_rounded, this.color = C.gold});
  final ShareKind kind;
  final Map<String, Object> args;
  final IconData icon;
  final Color color;

  factory ShareAch.gameWin({required String title, required int score, required String other}) =>
      ShareAch._(ShareKind.gameWin, {'t': title, 'p': score, 'u': other}, icon: Icons.sports_kabaddi_rounded, color: C.mock);
  factory ShareAch.levelUp({required String level}) => ShareAch._(ShareKind.levelUp, {'l': level}, icon: Icons.military_tech_rounded, color: C.gold);
  factory ShareAch.badge({required String name}) => ShareAch._(ShareKind.badge, {'b': name}, icon: Icons.workspace_premium_rounded, color: C.mcq);
  factory ShareAch.streak({required int days}) => ShareAch._(ShareKind.streak, {'n': days}, icon: Icons.local_fire_department_rounded, color: C.physical);
  factory ShareAch.rank({required int rank, required String exam}) => ShareAch._(ShareKind.rank, {'r': rank, 'e': exam}, icon: Icons.leaderboard_rounded, color: C.ol);

  String head(S s) => s.f('sc_${kind.name}_h', args);
  String big(S s) => s.f('sc_${kind.name}_big', args);
  String line(S s) => s.f('sc_${kind.name}_s', args);
}

/// पोस्ट (4:5) या स्टोरी (9:16) — तर्क-आकार 360 चौड़ा, ×3 = 1080
enum ShareSize { post, story }

Size logicalSize(ShareSize z) => z == ShareSize.post ? const Size(360, 450) : const Size(360, 640);
const sharePixelRatio = 3.0;

/// कार्ड का चित्र (ऐप की अपनी डिज़ाइन-भाषा: गहरा पृष्ठ, सुनहरी चमक, अर्थ-रंग)
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.ach, required this.size, required this.username, required this.level, required this.equipped, this.photo = false});

  /// अपनी फ़ोटो दिखाएँ? यह चित्र फ़ोन से बाहर जाता है, इसलिए केवल 18+ (वरना कार्टून)
  final bool photo;
  final ShareAch ach;
  final ShareSize size;
  final String username;
  final int level;
  final List<String> equipped;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final sz = logicalSize(size);
    final story = size == ShareSize.story;
    final c = ach.color;
    // Material: अपने-आप में पूरा चित्र (किसी Scaffold के बिना भी सही अक्षर-शैली)
    return Material(
        type: MaterialType.transparency,
        child: SizedBox(
      width: sz.width,
      height: sz.height,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF141B2A, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF0B0E14, 0xFFFFFDF6, 0xFFFFFFFF), Duo(0xFF07090D, 0xFFF3ECDA, 0xFFF3F6FA)]),
        ),
        child: Stack(children: [
          // अर्थ-रंग की रोशनी
          Positioned(
            top: story ? 90 : 40,
            left: -60,
            right: -60,
            child: Container(
              height: 300,
              decoration: BoxDecoration(gradient: OpRadial(colors: [c.withValues(alpha: .38), c.withValues(alpha: 0)])),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _GridPainter(c))),
          Padding(
            padding: EdgeInsets.fromLTRB(22, story ? 46 : 22, 22, story ? 40 : 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text('OPrep', style: ts(22, w: FontWeight.w800, c: Plain.title(C.gold))),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: ShapeDecoration(shape: SlantBorder(slant: 6, side: BorderSide(color: c.withValues(alpha: .8))), color: c.withValues(alpha: .14)),
                  child: Text(ach.head(s), style: ts(12.5, w: FontWeight.w800, c: c)),
                ),
              ]),
              const Spacer(),
              Center(
                child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.gold, width: 3), boxShadow: [OpGlow(color: c.withValues(alpha: .5), blurRadius: 28)]), // oval-ok: गोल अवतार (शेयर-चित्र)
                    child: friendAvatar(level, equipped, story ? 120 : 100, mine: photo),
                  ),
                  Positioned(
                    right: -10,
                    bottom: -6,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: const Duo(0xFF0B0E14, 0xFFFFFDF6, 0xFFFFFFFF), border: Border.all(color: c, width: 2)), // oval-ok: गोल अवतार (शेयर-चित्र)
                      child: Icon(ach.icon, color: c, size: 26),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Text(username.isEmpty ? 'OPrep' : '@$username', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19, w: FontWeight.w800)),
              SizedBox(height: story ? 26 : 14),
              ShaderMask(
                shaderCallback: (r) => const OpLinear(colors: [Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF157A3C), Duo(0xFFF5C451, 0xFFF5C451, 0xFF157A3C), Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF157A3C)]).createShader(r),
                child: Text(ach.big(s), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(story ? 32 : 28, w: FontWeight.w800, c: Plain.title(C.hi), h: 1.15)),
              ),
              const SizedBox(height: 8),
              Text(ach.line(s), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(15, c: C.text, h: 1.35)),
              const Spacer(),
              Container(height: 1, color: C.line),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text('OPrep · ALFA Academy', style: ts(13, w: FontWeight.w800, c: C.muted))),
                Text('oprep.in', style: ts(15, w: FontWeight.w800, c: C.gold)),
              ]),
            ]),
          ),
        ]),
      ),
    ));
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = c.withValues(alpha: .07)
      ..strokeWidth = 1;
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => o.c != c;
}

/// कार्ड देखें → पोस्ट/स्टोरी चुनें → शेयर
Future<void> shareAchievement(BuildContext context, ShareAch a) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShareCardScreen(ach: a)));

/// फ़ाइल बनाकर share sheet खोलने वाला (टेस्ट में बदला जा सकता है)
typedef ShareFiles = Future<void> Function(List<XFile> files, String text);
ShareFiles shareFiles = (files, text) async {
  await SharePlus.instance.share(ShareParams(files: files, text: text));
};

class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key, required this.ach});
  final ShareAch ach;
  @override
  State<ShareCardScreen> createState() => ShareCardScreenState();
}

class ShareCardScreenState extends State<ShareCardScreen> {
  final _key = GlobalKey();
  ShareSize size = ShareSize.post;
  bool busy = false;

  /// PNG bytes (1080 चौड़ा)
  Future<List<int>?> capture() async {
    final b = _key.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary) return null;
    final img = await b.toImage(pixelRatio: sharePixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _share() async {
    final s = AppScope.read(context).s;
    setState(() => busy = true);
    try {
      final png = await capture();
      if (png == null) throw StateError('no image');
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/oprep_share_${size.name}.png');
      await f.writeAsBytes(png, flush: true);
      await shareFiles([XFile(f.path, mimeType: 'image/png')], s.t('sc_text'));
    } catch (_) {
      if (mounted) toast(context, s.t('sc_fail'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final sz = logicalSize(size);
    return Scaffold(
      appBar: AppBar(title: BarTitle(s.t('sc_title'))),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              Expanded(child: Choice(label: s.t('sc_post'), selected: size == ShareSize.post, pill: true, onTap: () => setState(() => size = ShareSize.post))),
              const SizedBox(width: 8),
              Expanded(child: Choice(label: s.t('sc_story'), selected: size == ShareSize.story, pill: true, onTap: () => setState(() => size = ShareSize.story))),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FittedBox(
                child: RepaintBoundary(
                  key: _key,
                  child: SizedBox(
                    width: sz.width,
                    height: sz.height,
                    child: ShareCard(
                      ach: widget.ach,
                      size: size,
                      username: st.cloud.username ?? '',
                      level: st.coins.levelIndex,
                      equipped: st.coins.equippedSet.toList(),
                      photo: PhotoPolicy.adult(st),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Text(s.t('sc_privacy'), textAlign: TextAlign.center, style: tiny),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: PrimaryBtn(busy ? s.t('sc_making') : s.t('sc_share'), key: const ValueKey('sc_share_btn'), icon: Icons.share_rounded, onPressed: busy ? null : _share),
          ),
        ]),
      ),
    );
  }
}
