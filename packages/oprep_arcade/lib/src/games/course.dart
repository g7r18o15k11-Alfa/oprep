import 'package:oprep_style/plain.dart';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../core/progress.dart';
import '../drill/drill.dart';
import '../drill/drill_sources.dart';
import '../drill/engine.dart';
import '../math/curriculum.dart';
import '../strings.dart';
import '../ui/common.dart';
import '../ui/env.dart';
import '../ui/learning.dart';
import '../ui/shell.dart';
import '../ui/theme.dart';
import '../wordrain/rain_course.dart';
import 'drill_play.dart';
import 'rule_book.dart';

/// One node of a level map: a learn card + a drill source. Reusable for any subject
/// (grammar, maths, later GK facts or reasoning).
class CourseLevel {
  const CourseLevel({
    required this.id,
    required this.lesson,
    required this.source,
    this.mixed = false,
    this.numeric = false,
    this.items,
    this.builder = false,
    this.stages = 1,
    this.stageSource,
  });

  /// v0.3.2: stages inside the level (गणित-बारिश: 5 — 2.1 … 2.5), each a harder slice of the band and ~1 s faster.
  final int stages;
  final DrillSource Function(int stage, bool numpad)? stageSource;
  final String id;
  final RainLesson lesson;

  /// Builds the source; [numpad] asks for integer answers only.
  final DrillSource Function(bool numpad) source;
  final bool mixed;

  /// Integer answers → the number-pad mode is offered.
  final bool numeric;

  /// Item count for the map (null = not shown).
  final int? items;

  /// A type-b (falling sentence-builder) level.
  final bool builder;
}

/// A level map ("course"): ordered levels with stars stored under [trackId].
class CourseSpec {
  const CourseSpec({
    required this.trackId,
    required this.label,
    required this.levels,
    this.speakOnCorrect = false,
    this.accent = AC.lime,
    this.reviewed = true,
    this.content,
  });

  /// Game language (`en` English grammar / `hi` Hindi grammar); null = app language (maths).
  /// v0.3.2: an English game shows its map labels and learn-page headings in English.
  final String? content;
  final String trackId;
  final String label;
  final List<CourseLevel> levels;
  final bool speakOnCorrect;
  final Color accent;
  final bool reviewed;
}

/// Picks each item from one of several sources (mixed levels).
class MixedSource extends DrillSource {
  MixedSource({required this.id, required this.titleHi, String? titleEn, required this.subject, required this.parts, this.numeric = false})
    : titleEn = titleEn ?? titleHi;
  @override
  final String id;
  final String titleHi, titleEn;
  @override
  final String subject;
  final List<DrillSource> parts;
  @override
  final bool numeric;
  @override
  String title(String lang) => lang == 'en' ? titleEn : titleHi;
  @override
  Future<List<DrillItem>> items({required int count, required String lang, required Random rnd, int tier = 2}) async {
    final out = <DrillItem>[];
    for (var k = 0; k < count; k++) {
      final p = parts[rnd.nextInt(parts.length)];
      out.addAll(await p.items(count: 1, lang: lang, rnd: rnd, tier: tier));
    }
    return out;
  }
}

// ----------------------------------------------------------------------------- courses

/// शब्द-बारिश courses (English, हिंदी व्याकरण).
CourseSpec wordRainCourse(String contentLang, String ui) {
  final levels = rainLevels(contentLang);
  return CourseSpec(
    trackId: 'wr.$contentLang',
    content: contentLang,
    label: ArcadeStrings(ui).t(contentLang == 'en' ? 'wr.english' : 'wr.hindi'),
    speakOnCorrect: true,
    accent: contentLang == 'en' ? AC.blue : AC.pink,
    reviewed: kWordRainReviewed,
    levels: [
      for (var i = 0; i < levels.length; i++)
        CourseLevel(
          id: levels[i].id,
          lesson: levels[i].lesson.withContent(contentLang),
          mixed: levels[i].mixed,
          builder: levels[i].isBuilder,
          items: levels[i].irregular
              ? irregularVerbs().length * 2
              : levels[i].isBuilder
              ? builderItems(levels[i].builder, ui: ui, tier: 3).length
              : rainLevelItems(levels[i]).length,
          source: (_) => RainLevelSource(levels[i], index: i, ui: ui),
        ),
    ],
  );
}

const _mathTracks = ['add', 'sub', 'mul', 'div', 'sqcube', 'pct'];

/// गणित-बारिश: every Math Gym level of the basic tracks (the gym's own generators), with a
/// mixed level after the four operations.
CourseSpec mathRainCourse(String ui) {
  final s = ArcadeStrings(ui);
  final levels = <CourseLevel>[];
  for (final id in _mathTracks) {
    final t = gymTrack(id);
    for (var l = 0; l < t.levels.length; l++) {
      final numeric = id != 'pct';
      final rnd = Random(l * 7 + id.length);
      final ex = [for (var k = 0; k < 2; k++) t.levels[l].gen(rnd)];
      levels.add(
        CourseLevel(
          id: 'mr.$id.$l',
          numeric: numeric,
          lesson: RainLesson(
            titleHi: trackLevelTitle(ArcadeStrings('hi').t('gym.track.$id'), ArcadeStrings('hi').t('gym.lv.$id.$l')),
            titleEn: trackLevelTitle(ArcadeStrings('en').t('gym.track.$id'), ArcadeStrings('en').t('gym.lv.$id.$l')),
            ruleHi: _rule('hi', id),
            ruleEn: _rule('en', id),
            examples: [for (final f in ex) '[k:${_strip(f.prompt(ui))}] = [v:${f.answer.show(ui)}]'],
          ),
          source: (pad) => GymLevelSource(id, l, numericOnly: pad && numeric),
          stages: StageRules.stages,
          stageSource: (st, pad) => GymLevelSource(id, l, numericOnly: pad && numeric, stage: st, stages: StageRules.stages),
        ),
      );
    }
    if (id == 'div') {
      levels.add(
        CourseLevel(
          id: 'mr.mix4',
          mixed: true,
          numeric: true,
          lesson: RainLesson(
            titleHi: 'मिश्रित: चारों संक्रियाएँ',
            titleEn: 'Mixed: all four operations',
            ruleHi: 'जोड़, घटाव, गुणा, भाग एक साथ — पहले चिह्न देखो, फिर तेज़ी से हल करो।',
            ruleEn: 'Add, subtract, multiply and divide together — read the sign first, then solve fast.',
            examples: const ['[k:48 + 37] = [v:85]', '[k:72 ÷ 8] = [v:9]'],
          ),
          source: (pad) => MixedSource(
            id: 'mr.mix4${pad ? '.pad' : ''}',
            titleHi: s.t('wr.mixed'),
            subject: 'math',
            numeric: true,
            parts: [
              for (final o in ['add', 'sub', 'mul', 'div']) GymLevelSource(o, 1, numericOnly: pad),
            ],
          ),
        ),
      );
    }
  }
  return CourseSpec(trackId: 'mr.math', label: s.t('mr.basics'), levels: levels, accent: AC.yellow);
}

String _strip(String p) => p.replaceAll(' = ?', '').replaceAll('[', '(').replaceAll(']', ')');

String _rule(String lang, String id) {
  final s = ArcadeStrings(lang);
  final r = s.t('gym.rule.$id');
  return r == 'gym.rule.$id' ? s.t('gd.math_rain') : r;
}

// ----------------------------------------------------------------------------- screens

/// Level map for one or two courses (tabs), with an optional number-pad toggle.
class CourseHome extends StatefulWidget {
  const CourseHome({super.key, required this.env, required this.courses, required this.title, this.padToggle = false, this.accent = AC.lime});
  final ArcadeEnv env;
  final List<CourseSpec> courses;
  final String title;
  final bool padToggle;
  final Color accent;
  @override
  State<CourseHome> createState() => CourseHomeState();
}

class CourseHomeState extends State<CourseHome> {
  ArcadeEnv get env => widget.env;
  int _tab = 0;
  bool _pad = false;

  CourseSpec get _course => widget.courses[_tab];

  Future<void> open(int i) async {
    final lv = _course.levels[i];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseLessonPage(env: env, course: _course, index: i, numpad: _pad && lv.numeric),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final c = _course;
    final tp = env.progress.peek(c.trackId) ?? TrackProgress();
    var current = c.levels.indexWhere((l) => tp.starsAt(c.levels.indexOf(l)) == 0);
    if (current < 0) current = c.levels.length - 1;
    const colors = [AC.lime, AC.teal, AC.blue, AC.purple, AC.pink, AC.orange, AC.yellow];
    return ArcadeScaffold(
      title: widget.title,
      subtitle: c.label,
      accent: c.accent,
      actions: [...env.recordAction(context), SoundButton(on: env.soundOn, onToggle: () => setState(env.toggleSound), labelOn: s.t('sound.on'), labelOff: s.t('sound.off'))],
      body: Column(
        children: [
          if (widget.courses.length > 1 || widget.padToggle)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
              child: _Segmented(
                labels: widget.courses.length > 1 ? [for (final x in widget.courses) x.label] : [s.t('ff.options'), s.t('ff.numpad')],
                icons: widget.courses.length > 1 ? const [Icons.abc_rounded, Icons.translate_rounded] : const [Icons.touch_app_rounded, Icons.dialpad_rounded],
                selected: widget.courses.length > 1 ? _tab : (_pad ? 1 : 0),
                color: c.accent,
                onSelect: (i) => setState(() => widget.courses.length > 1 ? _tab = i : _pad = i == 1),
              ),
            ),
          // "जाँच बाकी" अंदर की टिप्पणी है — छात्र को नहीं दिखती (समीक्षा 06); झंडा `reviewed` सिर्फ़ हमारे लिए
          Expanded(
            child: WindingPath(
              rowHeight: 86,
              nodes: [
                for (var i = 0; i < c.levels.length; i++)
                  PathNode(
                    color: c.levels[i].mixed
                        ? AC.gold
                        : c.levels[i].builder
                        ? AC.teal
                        : colors[i % colors.length],
                    glyph: c.levels[i].mixed ? s.t('wr.mixGlyph') : '${i + 1}',
                    title: c.levels[i].lesson.title(env.lang),
                    subtitle: [
                      // नीचे की छोटी पंक्ति ऐप की भाषा में (हिंदी में "Word order"/"Mixed" नहीं)
                      if (c.levels[i].mixed) s.t('wr.mixed'),
                      if (c.levels[i].builder) s.t('wb.level'),
                      if (c.levels[i].items != null) s.f('wr.items', {'n': c.levels[i].items}),
                      if (_pad && !c.levels[i].numeric) s.t('ff.options'),
                    ].join(' · '),
                    stars: tp.starsAt(i),
                    current: i == current,
                    onTap: () => open(i),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.labels, required this.icons, required this.selected, required this.onSelect, required this.color});
  final List<String> labels;
  final List<IconData> icons;
  final int selected;
  final ValueChanged<int> onSelect;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: ShapeDecoration(
      shape: ChamferShape(cut: 10, side: BorderSide(color: AC.line)),
      color: AC.card,
    ),
    // समीक्षा 10 (#2): 320 पर "English grammar" बगल वाले टैब के चिह्न से सट जाता था — तंग जगह (हर टैब < 150) में चिह्न नहीं,
    // और हर टैब के पाठ के दोनों ओर थोड़ी जगह।
    child: LayoutBuilder(
      builder: (context, box) {
        final showIcon = labels.isEmpty || box.maxWidth / labels.length >= 150;
        return Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: OpGesture(
                  onTap: () => onSelect(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                    decoration: ShapeDecoration(shape: ChamferShape(cut: 6), color: i == selected ? color : Colors.transparent),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (showIcon) ...[Icon(icons[i], size: 18, color: i == selected ? AC.bg : AC.muted), const SizedBox(width: 6)],
                        // समीक्षा 09: 320 पर "English gramm…" कटता था — कटने की जगह थोड़ा छोटा होकर पूरा
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              style: body.copyWith(color: i == selected ? AC.bg : AC.muted, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// The "सीखें" card before a level, then the rain. Levels with stages (गणित-बारिश) show the stage map (1–5 with ✓ and
/// stars); a cleared stage unlocks the next ("अगला गेम →"), an easy clear starts it by itself ("लेवल अप! 2.3 →"),
/// the last stage unlocks the next level.
class CourseLessonPage extends StatefulWidget {
  const CourseLessonPage({super.key, required this.env, required this.course, required this.index, this.numpad = false, this.stage});
  final ArcadeEnv env;
  final CourseSpec course;
  final int index;
  final bool numpad;

  /// Stage to show selected (null = the first not yet cleared).
  final int? stage;

  /// Progress of the stages of a level: `TrackProgress` under this id (stars per stage, `unlocked`).
  static String stageTrack(CourseSpec c, CourseLevel lv) => '${c.trackId}.st.${lv.id}';

  CourseLevel get _lv => course.levels[index];
  bool get _staged => _lv.stages > 1 && _lv.stageSource != null;

  /// The drill config for a stage (callbacks included — also used by tests/goldens).
  DrillPlayConfig config({int stage = 0}) {
    final st = stage;
    final nextTitle = !_staged ? null : (st + 1 < _lv.stages ? StageRules.label(index, st + 1) : (index + 1 < course.levels.length ? '${index + 2}' : null));
    return DrillPlayConfig(
      recordKey: '${_lv.id}${_staged ? '.s$st' : ''}${numpad ? '.pad' : ''}',
      title: _staged ? '${_lv.lesson.title(env.lang)} · ${StageRules.label(index, st)}' : _lv.lesson.title(env.lang),
      subtitle: course.label,
      skin: DrillSkin.rain,
      numpad: numpad,
      timer: DrillTimerMode.fall,
      fallLevel: _staged ? st : 0,
      speedKey: course.trackId,
      speakOnCorrect: course.speakOnCorrect,
      lessons: [for (final l in course.levels) l.lesson],
      accent: course.accent,
      stageResult: _staged ? (run) => _stageEnd(st, run) : null,
      openNext: _staged && nextTitle != null ? (ctx) => _openNext(ctx, st) : null,
      nextTitle: nextTitle,
    );
  }

  /// Stage round over: stars + unlock on the stage track; the last stage also counts for the level.
  StageOutcome _stageEnd(int st, DrillRun run) {
    final out = StageRules.outcome(run);
    final tp = env.progress.track(stageTrack(course, _lv));
    LevelRules.applyTest(tp, level: st, levelCount: _lv.stages, correct: run.correct, total: run.answered, totalMs: run.totalMs, score: run.score);
    if (out != StageOutcome.stay && st + 1 < _lv.stages && tp.unlocked < st + 1) tp.unlocked = st + 1;
    if (out != StageOutcome.stay && st + 1 == _lv.stages) {
      LevelRules.applyTest(
        env.progress.track(course.trackId),
        level: index,
        levelCount: course.levels.length,
        correct: run.correct,
        total: run.answered,
        totalMs: run.totalMs,
        score: run.score,
      );
    }
    env.checkMission(testFinished: true);
    env.commit();
    return out;
  }

  void _openNext(BuildContext ctx, int st) {
    if (st + 1 < _lv.stages) {
      Navigator.of(ctx).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DrillPlayPage(
            env: env,
            source: _lv.stageSource!(st + 1, numpad),
            config: config(stage: st + 1),
          ),
        ),
      );
    } else if (index + 1 < course.levels.length) {
      Navigator.of(ctx).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => CourseLessonPage(env: env, course: course, index: index + 1, numpad: numpad && course.levels[index + 1].numeric),
        ),
      );
    }
  }

  @override
  State<CourseLessonPage> createState() => CourseLessonPageState();
}

class CourseLessonPageState extends State<CourseLessonPage> {
  ArcadeEnv get env => widget.env;
  CourseSpec get course => widget.course;
  int get index => widget.index;
  CourseLevel get lv => course.levels[index];
  bool get staged => lv.stages > 1 && lv.stageSource != null;
  late int stage = widget.stage ?? _firstOpenStage();

  int _firstOpenStage() {
    if (!staged) return 0;
    final tp = env.progress.peek(CourseLessonPage.stageTrack(course, lv)) ?? TrackProgress();
    for (var i = 0; i < lv.stages; i++) {
      if (tp.starsAt(i) == 0) return i.clamp(0, tp.unlocked);
    }
    return lv.stages - 1;
  }

  bool _open(int st) => st == 0 || (env.progress.peek(CourseLessonPage.stageTrack(course, lv))?.unlocked ?? 0) >= st;

  String get _speedKey => course.trackId;

  DrillPlayConfig config(int st) => widget.config(stage: st);

  void _roundEnd(DrillRun run) {
    final tp = env.progress.track(course.trackId);
    LevelRules.applyTest(tp, level: index, levelCount: course.levels.length, correct: run.correct, total: run.answered, totalMs: run.totalMs, score: run.score);
    env.checkMission(testFinished: true);
    env.commit();
  }

  void _play() {
    final src = staged ? lv.stageSource!(stage, widget.numpad) : lv.source(widget.numpad);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => DrillPlayPage(env: env, source: src, config: config(stage), onRoundEnd: staged ? null : _roundEnd),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final speed = FallRules.read(env.progress.best, _speedKey);
    // समीक्षा 08: शीर्षक ऐप की भाषा में ("सीखें", जैसा बटन पर) — अंग्रेज़ी सिर्फ़ पाठ/उदाहरणों में
    return ArcadeScaffold(
      title: s.t('wr.learn'),
      subtitle: '${course.label} · ${s.f('gym.level', {'n': index + 1})}',
      accent: course.accent,
      actions: env.recordAction(context),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
        children: [
          if (staged) ...[
            StageMap(env: env, course: course, level: index, stages: lv.stages, selected: stage, isOpen: _open, onSelect: (i) => setState(() => stage = i)),
            const SizedBox(height: 12),
          ],
          LessonCard(lesson: lv.lesson, lang: env.lang, color: course.accent),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.water_drop_rounded, color: AC.blue.pg, size: 18),
              const SizedBox(width: 6),
              // गणित-बारिश में "वाक्य/शब्द" वाली पंक्ति नहीं (content null = गणित)
              Expanded(child: Text(s.t(course.content == null ? 'how.math_rain.2' : 'how.word_rain.2'), style: small.pg)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.shield_rounded, color: AC.teal.pg, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text('${s.f('ff.round', {'n': DrillRules.roundSize})} · ${s.t('wr.pass')}', style: small.pg)),
            ],
          ),
          const SizedBox(height: 12),
          // 🐢 धीमी / सामान्य / ⚡ तेज़ — remembered per game, also in the pause menu / top bar
          Text(
            s.t('rs.title'),
            style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800).pg,
          ),
          const SizedBox(height: 6),
          SpeedChoice(
            value: speed,
            strings: s,
            onChanged: (v) => setState(() {
              FallRules.write(env.progress.best, _speedKey, v);
              env.commit();
            }),
          ),
          const SizedBox(height: 16),
          PillButton(
            key: const ValueKey('course_play'),
            label: staged ? '${s.t('wr.play')} · ${StageRules.label(index, stage)}' : s.t('wr.play'),
            icon: widget.numpad ? Icons.dialpad_rounded : Icons.water_drop_rounded,
            onTap: _open(stage) ? _play : null,
          ),
        ],
      ),
    );
  }
}

/// Stage map inside a level: numbered circles with ✓ and stars (topic-palette style).
class StageMap extends StatelessWidget {
  const StageMap({
    super.key,
    required this.env,
    required this.course,
    required this.level,
    required this.stages,
    required this.selected,
    required this.isOpen,
    required this.onSelect,
  });
  final ArcadeEnv env;
  final CourseSpec course;
  final int level, stages, selected;
  final bool Function(int) isOpen;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final s = env.s;
    final tp = env.progress.peek(CourseLessonPage.stageTrack(course, course.levels[level])) ?? TrackProgress();
    return Panel(
      key: const ValueKey('stage_map'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.t('st.map'),
            style: small.copyWith(color: AC.muted, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < stages; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    label: '${s.f('st.stage', {'n': StageRules.label(level, i)})}${isOpen(i) ? '' : ' · ${s.t('st.locked')}'}',
                    excludeSemantics: true,
                    child: OpGesture(
                      key: ValueKey('stage_$i'),
                      onTap: isOpen(i) ? () => onSelect(i) : null,
                      child: Column(
                        children: [
                          Container(
                            width: 44,
                            height: Plain.h(44),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle, // oval-ok: पड़ाव-क्रमांक का गोला
                              color: tp.starsAt(i) > 0 ? AC.green.withValues(alpha: 0.22) : (i == selected ? course.accent.withValues(alpha: 0.22) : AC.card2),
                              border: Border.all(
                                color: i == selected ? course.accent : (tp.starsAt(i) > 0 ? AC.green : AC.line),
                                width: i == selected ? 2.2 : 1.2,
                              ),
                            ),
                            child: !isOpen(i)
                                ? const Icon(Icons.lock_rounded, size: 18, color: AC.faint)
                                : tp.starsAt(i) > 0
                                ? const Icon(Icons.check_rounded, size: 22, color: AC.green)
                                : Text(StageRules.label(level, i), style: numStyle(14, color: i == selected ? course.accent : AC.text)),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [for (var k = 0; k < 3; k++) Icon(Icons.star_rounded, size: 11, color: k < tp.starsAt(i) ? AC.gold : Plain.on ? Plain.edge : AC.line)],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// शब्द-बारिश (catalog game).
class WordRainScreen extends StatelessWidget {
  const WordRainScreen({super.key, required this.env});
  final ArcadeEnv env;
  @override
  Widget build(BuildContext context) => GameShell(
    env: env,
    child: CourseHome(env: env, title: env.s.t('g.word_rain'), courses: [wordRainCourse('en', env.lang), wordRainCourse('hi', env.lang)]),
  );
}

/// गणित-बारिश (catalog game).
class MathRainScreen extends StatelessWidget {
  const MathRainScreen({super.key, required this.env});
  final ArcadeEnv env;
  @override
  Widget build(BuildContext context) => GameShell(
    env: env,
    child: CourseHome(env: env, title: env.s.t('g.math_rain'), courses: [mathRainCourse(env.lang)], padToggle: true),
  );
}

/// "भाग · लेवल" — पर लेवल-नाम में भाग का शब्द पहले से हो ("प्रतिशत ⇔ भिन्न तालिका", "3-अंक जोड़") तो सिर्फ़ लेवल-नाम
/// (समीक्षा 08: "प्रतिशत · प्रतिशत ⇔ भिन्न तालिका" जैसा दोहराव नहीं)
String trackLevelTitle(String track, String level) {
  final t = track.trim().toLowerCase();
  final words = level.toLowerCase().split(RegExp(r'\s+'));
  return words.contains(t) ? level : '$track · $level';
}
