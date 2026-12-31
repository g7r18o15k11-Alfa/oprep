import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../strings.dart';
import '../ui/common.dart';
import '../ui/theme.dart';
import '../wordrain/rain_course.dart';

/// Colour for a markup role: subject blue, verb green, helping verb orange, key word lime.
Color roleColor(String role) => switch (role) {
  's' => AC.blue,
  'v' => AC.green,
  'h' => AC.orange,
  'k' => AC.lime,
  _ => AC.text,
};

/// A colour-coded example sentence.
class LessonExample extends StatelessWidget {
  const LessonExample(this.markup, {super.key, this.style});
  final String markup;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final st = style ?? body.copyWith(fontSize: 16, height: 1.5);
    return Text.rich(
      TextSpan(
        style: st,
        children: [
          for (final (t, r) in lessonSpans(markup))
            TextSpan(
              text: t,
              style: r.isEmpty
                  ? null
                  : TextStyle(
                      color: roleColor(r),
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.underline,
                      decorationColor: roleColor(r).withValues(alpha: 0.6),
                      decorationThickness: 2,
                    ),
            ),
        ],
      ),
    );
  }
}

/// Legend: कर्ता / क्रिया / सहायक क्रिया / मुख्य शब्द.
class RoleLegend extends StatelessWidget {
  const RoleLegend({super.key, required this.lang});
  final String lang;
  @override
  Widget build(BuildContext context) {
    final s = ArcadeStrings(lang);
    Widget dot(String role, String key) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: roleColor(role), shape: BoxShape.circle), // oval-ok: सूचक-बिंदु
        ),
        const SizedBox(width: 4),
        Text(
          s.t(key),
          style: tiny.copyWith(color: AC.muted, fontWeight: FontWeight.w700),
        ),
      ],
    );
    return Wrap(spacing: 12, runSpacing: 4, children: [dot('s', 'wr.subject'), dot('v', 'wr.verb'), dot('h', 'wr.helping'), dot('k', 'wr.key')]);
  }
}

/// One learn card ("सीखें"): the rule in plain words and colour-coded examples.
class LessonCard extends StatelessWidget {
  const LessonCard({super.key, required this.lesson, required this.lang, this.index, this.color = AC.lime});
  final RainLesson lesson;
  final String lang;
  final int? index;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(14),
      border: color.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (index != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.2), shape: BoxShape.circle), // oval-ok: क्रमांक-गोला
                  child: Text('${index! + 1}', style: numStyle(15, color: color)),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(lesson.title(lang), style: h2.copyWith(color: Plain.title(color))),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.lightbulb_rounded, color: AC.yellow, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lesson.rule(lang), style: body.copyWith(height: 1.45)),
                    // English game in a Hindi app: one short Hindi help line under the English rule
                    if (lesson.note(lang) != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        lesson.note(lang)!,
                        key: const ValueKey('rule_note_hi'),
                        style: small.copyWith(color: AC.muted, height: 1.4),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ArcadeStrings(lesson.content == 'en' ? 'en' : lang).t('wr.examples'),
            style: tiny.copyWith(color: AC.muted, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          for (final e in lesson.examples)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: ShapeDecoration(shape: ChamferShape(cut: 6), color: AC.card2),
                child: LessonExample(e),
              ),
            ),
          // grammar roles only for grammar lessons; English game → English labels (subject / verb / helping verb)
          if (lesson.content != null) ...[const SizedBox(height: 6), RoleLegend(lang: lesson.content == 'en' ? 'en' : lang)],
        ],
      ),
    );
  }
}

/// "नियम-पुस्तिका": every lesson of the course, opened from the pause menu (timer stopped).
class RuleBookView extends StatelessWidget {
  const RuleBookView({super.key, required this.lessons, required this.lang, required this.onClose});
  final List<RainLesson> lessons;
  final String lang;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    final s = ArcadeStrings(lang);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
          child: Row(
            children: [
              RoundIcon(icon: Icons.arrow_back_rounded, label: s.t('btn.resume'), bg: Colors.transparent, onTap: onClose),
              Icon(Icons.menu_book_rounded, color: AC.blue.pg),
              const SizedBox(width: 8),
              Expanded(child: Text(ArcadeStrings(lessons.isNotEmpty && lessons.first.content == 'en' ? 'en' : lang).t('wr.ruleBook'), style: h2.pg)),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: lessons.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => LessonCard(lesson: lessons[i], lang: lang, index: i, color: i.isEven ? AC.lime : AC.blue),
          ),
        ),
      ],
    );
  }
}
