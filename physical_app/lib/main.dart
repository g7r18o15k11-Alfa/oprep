import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show CoachBook, PStrings, RuleBook;
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';
import 'home.dart';
import 'look.dart';
import 'onboarding.dart';
import 'ui.dart';
import 'voice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PStrings.brand = ('ALFA PET कोच', 'ALFA PET Coach'); // रिपोर्ट, दौड़ के चित्र और सूचना पर OPrep की जगह यही नाम
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  RuleBook.load(await rootBundle.loadString('assets/rules/pet_rules.json')); // छात्र की सहेजी परीक्षाएँ पढ़ने से पहले
  CoachBook.load(await rootBundle.loadString('assets/coach/coach_report.json'));
  runApp(AlfaPhysical(st: await AppState.create()));
}

class AlfaPhysical extends StatefulWidget {
  const AlfaPhysical({super.key, required this.st});
  final AppState st;
  @override
  State<AlfaPhysical> createState() => _AlfaPhysicalState();
}

class _AlfaPhysicalState extends State<AlfaPhysical> with WidgetsBindingObserver {
  final _hush = HushObserver();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) hush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        notifier: widget.st,
        child: LookScope(
          st: widget.st,
          child: Builder(builder: (context) {
            final st = AppScope.of(context);
            return MaterialApp(
              title: 'ALFA PET कोच',
              debugShowCheckedModeBanner: false,
              theme: appTheme(),
              themeAnimationDuration: Duration.zero, // थीम तुरंत बदले
              navigatorObservers: [_hush],
              // पतले बटन छूने में 44 के
              builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(value: lookOverlay(), child: TouchReach(child: child!)),
              home: st.nextStep == null ? const HomeScreen() : StartFlow(key: ValueKey('start_${st.nextStep}'), step: st.nextStep!),
            );
          }),
        ),
      );
}
