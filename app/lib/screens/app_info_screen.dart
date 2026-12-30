import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/version.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';

/// साइड पैनल → "ऐप के बारे में": संस्करण, इस संस्करण में नया, सारे फीचर, पिछले संस्करण (एक ही पन्ना)।
/// ALFA Academy की बातें AboutScreen में हैं, यहाँ नहीं।
class AppInfoScreen extends StatelessWidget {
  const AppInfoScreen({super.key});

  static const _look = <String, (IconData, Color)>{
    'study': (Icons.menu_book_rounded, G.green),
    'test': (Icons.edit_note_rounded, G.blue),
    'job': (Icons.directions_run_rounded, G.orange),
    'game': (Icons.sports_esports_rounded, G.violet),
    'more': (Icons.tune_rounded, G.cyan),
  };

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), s = st.s;
    final en = st.lang == 'en';
    String t(Duet d) => en ? d.$2 : d.$1;
    final now = appLog.first;
    return Scaffold(
      backgroundColor: G.page,
      appBar: GoldTitleBar(title: s.t('ai_t')),
      body: SafeArea(
        top: false,
        child: ListView(key: const ValueKey('appinfo_list'), padding: const EdgeInsets.fromLTRB(10, 10, 10, 24), children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
            decoration: ShapeDecoration(
              shape: ChamferShape(cut: 12, side: BorderSide(color: G.gold2.withValues(alpha: .85), width: 1.4)),
              gradient: const OpLinear(colors: [Duo(0xFF3A2A00, 0xFFFBE9B8, 0xFFF3F6FA), Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)]),
            ),
            child: Row(children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: const ShapeDecoration(gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad), shape: ChamferShape(cut: 10)),
                child: Text('OP', style: numStyle(22, color: G.onGold)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('OPrep', style: numStyle(22, color: Plain.title(G.gold1))),
                  Text(appVersionLabel, key: const ValueKey('appinfo_version'), style: ts(14.5, w: FontWeight.w800, c: G.text, h: 1.3)),
                  Text(appLogDate(now.$3, en: en), style: ts(12.5, w: FontWeight.w600, c: G.muted, h: 1.3)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          _Card(icon: Icons.new_releases_rounded, color: G.gold2, title: s.t('ai_new'), lines: [for (final d in now.$4) t(d)]),
          for (final (h, id, l) in appFeatures) _Card(icon: _look[id]!.$1, color: _look[id]!.$2, title: t(h), lines: [for (final d in l) t(d)]),
          _Card(
            icon: Icons.history_rounded,
            color: const Duo(0xFF8FA3D9, 0xFF3A59AB, 0xFF56657A),
            title: s.t('ai_old'),
            groups: [for (final e in appLog.skip(1)) ('${e.$1}  ·  ${appLogDate(e.$3, en: en)}', [for (final d in e.$4) t(d)])],
          ),
        ]),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.color, required this.title, this.lines = const [], this.groups = const []});
  final IconData icon;
  final Color color;
  final String title;
  final List<String> lines;

  /// (उप-शीर्षक, पंक्तियाँ)
  final List<(String, List<String>)> groups;

  Widget _line(String x) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 5), child: Container(width: 8, height: 10, decoration: ShapeDecoration(shape: const SlantBorder(slant: 3), color: color))),
          const SizedBox(width: 8),
          Expanded(child: Text(x, style: ts(14, w: FontWeight.w600, c: G.text, h: 1.35))),
        ]),
      );

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 9, side: BorderSide(color: color.withValues(alpha: .6))),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.deep(color, .3), const Duo(0xF00C1022, 0xFFFFFDF6, 0xFFFFFFFF)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 19, color: G.lift(color, .3)),
            const SizedBox(width: 7),
            Expanded(child: Text(title, style: ts(15.5, w: FontWeight.w800, c: Plain.title(G.lift(color, .45)), h: 1.25))),
          ]),
          const SizedBox(height: 2),
          for (final x in lines) _line(x),
          for (final (h, l) in groups) ...[
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(h, style: ts(13, w: FontWeight.w800, c: G.muted, h: 1.3))),
            for (final x in l) _line(x),
          ],
        ]),
      );
}
