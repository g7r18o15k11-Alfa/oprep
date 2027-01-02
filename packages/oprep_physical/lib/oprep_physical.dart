/// OPrep physical module (ALFA Academy): exam-wise PET rules engine, weekly PET test entry and trend,
/// GPS running watch, BMI / height–weight standards, and workout suggestions.
///
/// The host app owns storage, coins and records — this package only hands data back through callbacks.
library;

export 'src/bmi.dart'
    show Bmi, BmiCategory, BmiMethod, BmiResult, ArmyWeightStandard, BodyStandards, BodyStandardRow;
export 'src/clip_voice.dart' show ClipRunVoice, ClipPlayer;
export 'src/format.dart' show fmtClock, fmtFinish, fmtFtIn, fmtFeet, fmtDistance, fmtPace, tipText, examName, eventName, bandText;
export 'src/models.dart';
export 'src/pet_engine.dart';
export 'src/pet_rules.dart' show Band, EventRule, ExamPetRules, oneMileMeters, ftIn;
export 'src/physical_log.dart';
export 'src/practice_result.dart' show Celebration, celebrationsFor, practiceLine, looksWrong, petSanity;
export 'src/report/report_data.dart' show ReportFormat, ReportInput;
export 'src/report/report_pages.dart' show renderReportPages, reportPageWidth, reportPageHeight;
export 'src/report/report_poster.dart' show renderReportPoster, reportPosterWidth, reportPosterHeight;
export 'src/report/run_card.dart' show buildRunCard;
export 'src/run_coach.dart' show coachNameOf;
export 'src/run_settings.dart';
export 'src/run_target.dart' show RunTarget, PaceZone;
export 'src/run_tracker.dart';
export 'src/screens/bmi_screen.dart' show BmiScreen, monthlyWeights;
export 'src/screens/pet_entry_screen.dart' show PetEntryScreen;
export 'src/screens/physical_home.dart' show PhysicalHome, PhysicalPanel, petRecords;
export 'src/screens/photo_strip.dart' show PhotoBuilder, photoEvents, showPhotoSourceSheet;
export 'src/screens/rules_screen.dart' show PetRulesScreen, AllRulesScreen;
export 'src/screens/test_board.dart' show ProGate;
export 'src/widgets/emboss.dart' show Emboss;
export 'src/widgets/watch_ui.dart' show ActTone, ActionBtn, PageBack, Tap, WC, wRow, wSmall, wTitle;
export 'src/widgets/game.dart' show PlaceBtn, PlayerTag, StartBtn, GoldHead;
export 'src/widgets/mentor_card.dart' show MentorWay, MentorTopic, OnMentor;
export 'src/screens/run_history_screen.dart' show RunHistoryScreen, RunDetailScreen;
export 'src/screens/run_watch_screen.dart' show RunWatchScreen, RunWatchScreenState, bestExamTimeMs;
export 'src/screens/side_panel.dart' show PanelItem;
export 'src/screens/level_screen.dart' show LevelScreen, RunLevel;
export 'src/screens/start_choices.dart' show TalkModeScreen, TrialRun, defaultVoice;
export 'src/screens/warmup_screen.dart' show WarmupScreen;
export 'src/screens/technique_screen.dart' show TechniqueScreen;
export 'src/screens/workouts_screen.dart' show WorkoutsScreen;
export 'src/practice_run.dart' show PracticeRun;
export 'src/screens/measure_screen.dart' show MyTrack;
export 'src/coach_report.dart' show CoachBook;
export 'src/rule_book.dart';
export 'src/services.dart';
export 'src/strings.dart' show PStrings;
export 'src/theme.dart' show physicalTheme, themed, pAppBar, pAsk, pToast, PC;
export 'src/workouts.dart';
