import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../drill/mcq_prefs.dart';
import '../strings.dart';
import 'theme.dart';

/// एक पंक्ति के तिरछे चुनाव-बटन (दिखने में 34, छूने का क्षेत्र 40): सब एक ही पंक्ति में, जगह कम हो तो साथ-साथ छोटे
class OptionStrip<T> extends StatelessWidget {
  const OptionStrip({super.key, required this.icon, required this.label, required this.items, required this.value, required this.onChanged, this.trailing});
  final Widget? trailing;
  final IconData icon;
  final String label;
  final List<(T, String, Key)> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(children: [
        Icon(icon, size: 16, color: AC.gold),
        const SizedBox(width: 5),
        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(color: AC.text, fontWeight: FontWeight.w800, height: 1.15))),
        ?trailing,
      ]),
      Row(
        children: [
          for (final (v, name, key) in items)
            Expanded(
              flex: name.length > 6 ? 17 : 10,
              child: Semantics(
                button: true,
                selected: v == value,
                label: name,
                excludeSemantics: true,
                child: GestureDetector(
                  key: key,
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(v),
                  child: SizedBox(
                    height: 40,
                    child: Center(
                      child: Container(
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          gradient: v == value ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8)]) : null,
                          color: v == value ? null : const Duo(0xE6151A23, 0xFFFFFDF6, 0xE6FFFFFF),
                          shape: SlantBorder(slant: 7, side: BorderSide(color: v == value ? AC.gold : AC.line)),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(name, maxLines: 1, style: small.copyWith(fontSize: 14, color: v == value ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text, fontWeight: FontWeight.w900, height: 1.1)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// "हर प्रश्न का समय": [विषय अनुसार] 30 45 60 90 बिना घड़ी। [bySubject] = मिला-जुला सेट (पहला विकल्प दिखे)
class TimeChoiceRow extends StatelessWidget {
  const TimeChoiceRow({super.key, required this.s, required this.value, required this.bySubject, required this.onChanged, this.trailing});
  final Widget? trailing;
  final ArcadeStrings s;

  /// null = विषय अनुसार, 0 = बिना घड़ी
  final int? value;
  final bool bySubject;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => OptionStrip<int?>(
    icon: Icons.timer_rounded,
    label: s.t('mcqo.time'),
    value: value,
    onChanged: onChanged,
    trailing: trailing,
    items: [
      if (bySubject) (null, s.t('mcqo.auto'), const ValueKey('mcq_time_auto')),
      for (final t in McqPrefs.times) (t, t == 0 ? s.t('mcqo.off') : '$t', ValueKey('mcq_time_$t')),
    ],
  );
}

/// "♪ संगीत: चालू / बंद" का छोटा तिरछा बटन (दिखने में 30, छूने का क्षेत्र 40); चालू = सुनहरा
class MusicChip extends StatelessWidget {
  const MusicChip({super.key, required this.s, required this.on, required this.onTap});
  final ArcadeStrings s;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : AC.text;
    return Semantics(
      button: true,
      selected: on,
      label: '${s.t('mcqo.music')}: ${s.t(on ? 'mcqo.on' : 'mcqo.mOff')}',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('mcq_music'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(
                gradient: on ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8), Duo(0xFFFFC23A, 0xFFFFC23A, 0xFF1457B8)]) : null,
                color: on ? null : const Duo(0xE6151A23, 0xFFFFFDF6, 0xE6FFFFFF),
                shape: SlantBorder(slant: 6, side: BorderSide(color: on ? AC.gold : AC.line)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(on ? Icons.music_note_rounded : Icons.music_off_rounded, size: 16, color: fg),
                const SizedBox(width: 4),
                Text('${s.t('mcqo.music')} ${s.t(on ? 'mcqo.on' : 'mcqo.mOff')}', maxLines: 1, style: small.copyWith(color: fg, fontWeight: FontWeight.w900, height: 1.1)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
