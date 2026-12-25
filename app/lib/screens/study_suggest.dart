import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/app_state.dart';
import '../core/coins.dart';
import '../engine/schedule.dart';
import 'essentials.dart';
import '../content/essentials.dart';
import '../core/pro_access.dart';
import '../widgets/common.dart';
import 'launchers.dart';
import 'oneliners.dart';
import 'shell.dart';
import 'test_runner.dart';
import 'topic.dart';
import '../master/master_ui.dart';
import '../widgets/gfx/game.dart';

/// "और खेलना है?" — छात्र की अपनी पढ़ाई से बने सुझाव (क्रम: मिशन → आज की ग़लतियाँ → अगला टॉपिक →
/// सबसे कमज़ोर टॉपिक → मॉक)। हर सुझाव के सिक्के और सीधा "अभी करें"।
class StudySuggestion {
  StudySuggestion(this.kind, this.title, this.reward, this.open);
  final String kind; // mission | mistakes | next_topic | weak | mock
  final String title, reward;
  final void Function(BuildContext context) open;
}

List<StudySuggestion> studySuggestions(AppState st) {
  final s = st.s;
  final out = <StudySuggestion>[];
  final exam = st.examAvailable(st.exam) ? st.exam : st.profile.exams.firstWhere(st.examAvailable, orElse: () => st.exam);
  final avail = st.examAvailable(exam);
  final man = st.repo.manifestIfLoaded(exam);

  // 1. मिशन के बाकी काम
  for (final m in st.mission(exam)) {
    if (m.done || (!avail && m.id != 'room')) continue;
    final left = m.target - m.progress;
    switch (m.id) {
      case 'notes':
        out.add(StudySuggestion('mission', s.f('sg_notes', {'n': left}), s.f('sg_coins', {'n': left * CoinRules.noteRead + CoinRules.missionTask}),
            (c) => HomeShell.goTab(c, 1)));
      case 'ol':
        out.add(StudySuggestion('mission', s.f('sg_ol', {'n': left}),
            s.f('sg_coins', {'n': (left / 25).ceil() * CoinRules.oneliners25 + CoinRules.missionTask}),
            (c) => Navigator.push(c, page(DailyOneLinersScreen(exam: exam)))));
      case 'quiz':
        out.add(StudySuggestion('mission', s.t('sg_quiz'), s.f('sg_coins_per', {'n': CoinRules.missionTask, 'c': CoinRules.quizCorrect}),
            (c) => startTest(c, () => Launch.dailyQuiz(st, exam))));
      case 'paper':
        out.add(StudySuggestion('mission', s.t('sg_paper'), s.f('sg_coins_per', {'n': CoinRules.dailyPaperDone, 'c': CoinRules.quizCorrect}),
            (c) => startTest(c, () => Launch.dailyPaper(st, exam))));
      case 'ess':
        out.add(StudySuggestion('mission', s.f('sg_ess', {'n': left}), s.f('sg_ess_coins', {'c': KitPrices.cardPakka, 'd': KitPrices.deckPakka}),
            (c) => openEssentials(c)));
      case 'room':
        out.add(StudySuggestion('mission', s.t('sg_room'), s.f('sg_per_min', {'c': CoinRules.studyPerMin}), (c) => HomeShell.goTab(c, 2)));
    }
  }
  // 1b. v0.3.2: फ़ास्ट-फ़ायर में कमज़ोर रहे Essentials डेक — "पहले ये याद कर लें"
  final cat = st.repo.essentialsIfLoaded(exam);
  for (final id in st.arcade.weakDecks) {
    final d = cat.deck(id);
    if (d == null) continue;
    out.add(StudySuggestion('study_first', s.f('sf_line', {'d': d.title(st.lang)}), s.f('sg_ess_coins', {'c': KitPrices.cardPakka, 'd': KitPrices.deckPakka}),
        (c) => Navigator.push(c, page(DeckScreen(exam: exam, deckId: d.id)))));
  }
  // 2. आज दोहराने वाली ग़लतियाँ
  final due = st.progress.dueMistakes(exam).length;
  if (due > 0 && avail) {
    out.add(StudySuggestion('mistakes', s.f('sg_mistakes', {'n': due}), s.f('sg_coins_per', {'n': CoinRules.mistakeFixed, 'c': CoinRules.quizCorrect}),
        (c) => startTest(c, () => Launch.mistakes(st, exam))));
  }
  // 3. अगला बिना पढ़ा टॉपिक (नोट्स वाला)
  Topic? next;
  if (man != null) {
    for (final t in man.subjects.expand((x) => x.topics)) {
      if (t.hasNotes && !st.progress.noteRead(exam, t.id) && (!ProAccess.strict || ProAccess.topicOpen(t))) {
        next = t;
        break;
      }
    }
  }
  if (next != null) {
    final t = next;
    out.add(StudySuggestion('next_topic', s.f('sg_next_topic', {'t': t.name(st.lang)}), s.f('sg_coins', {'n': CoinRules.noteRead + CoinRules.star}),
        (c) => Navigator.push(c, page(TopicScreen(exam: exam, topic: t)))));
  }
  // 4. सबसे कमज़ोर टॉपिक (<60%)
  final weak = st.progress.weakTopics(exam: exam);
  if (weak.isNotEmpty) {
    final w = weak.first;
    final name = man?.topicById[w.$2]?.name(st.lang) ?? w.$2;
    out.add(StudySuggestion('weak', s.f('sg_weak', {'t': name, 'p': (w.$3 * 100).round()}), s.f('sg_per_correct', {'c': CoinRules.quizCorrect}),
        (c) => startTest(c, () => Launch.weak(st, exam, w.$2))));
  }
  // 5. छूटा या अगला मॉक
  if (avail) {
    final since = st.profile.createdAt.isEmpty ? st.now : DateTime.parse(st.profile.createdAt);
    final missed = Schedule.missedSundays(st.now, since, (wk) => st.progress.mockForWeek(exam, wk) != null, limit: 1);
    if (missed.isNotEmpty) {
      out.add(StudySuggestion('mock', s.t('sg_missed_mock'), s.f('sg_coins', {'n': CoinRules.mockDone}),
          (c) => startTest(c, () => Launch.weeklyMock(st, exam, missed.first, late: true))));
    } else if (Schedule.mockWindowOpen(st.now) && st.progress.mockForWeek(exam, Schedule.weekKey(st.now)) == null) {
      out.add(StudySuggestion('mock', s.t('sg_weekly_mock'), s.f('sg_coins', {'n': CoinRules.mockDone}),
          (c) => startTest(c, () => Launch.weeklyMock(st, exam, Schedule.weekSunday(st.now)))));
    }
  }
  return out;
}

/// आर्केड का onNeedMore (सिक्के कम / खेल-समय पूरा)
Future<void> showStudySuggestions(BuildContext context, {bool timeCap = false}) {
  final st = AppScope.read(context);
  final items = studySuggestions(st);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: const Duo(0xFF0D1122, 0xFFFFFDF6),
    builder: (sheet) {
      final s = AppScope.of(sheet).s;
      return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 0, 14, 16), children: [
          Text(s.t('sg_title'), maxLines: 2, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 19, color: G.gold1, height: 1.2)),
          if (timeCap) ...[
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerLeft, child: mbStat(s.t('sg_timecap'), fg: G.gold1, icon: Icons.timer_rounded)),
          ],
          const SizedBox(height: 10),
          if (items.isEmpty) EmptyNote(s.t('sg_none')),
          // निदेशक-फ़ीडबैक 19 दिसं (घ): बड़े डिब्बे + गोल हरा बटन → पतली गेम-पट्टी + तिरछा सुनहरा "अभी करें"
          for (final (i, it) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: MbStrip(
                color: G.strip(i),
                title: it.title,
                titleSize: 14.5,
                stats: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const GoldCoin(size: 14),
                    const SizedBox(width: 4),
                    Flexible(child: Text(it.reward, style: const TextStyle(fontFamily: 'Mukta', fontSize: 12.5, color: G.gold1, fontWeight: FontWeight.w700, height: 1.2))),
                  ]),
                ],
                trailing: OpBtn(
                  label: s.t('sg_do_now'),
                  expand: false,
                  height: 36,
                  fontSize: 13.5,
                  onTap: () {
                    Navigator.pop(sheet);
                    it.open(context);
                  },
                ),
              ),
            ),
        ]),
      ),
    );
    },
  );
}
