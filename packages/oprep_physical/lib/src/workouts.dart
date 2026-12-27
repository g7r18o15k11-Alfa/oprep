// Workout suggestions for the weakest PET event.
// STATUS: DRAFT written by Claude — the ALFA director will finalise this list (decision in project memory).
// Keep `WorkoutLibrary.draft = true` until the director approves; the UI shows a "ड्राफ़्ट" banner.

import 'models.dart';

/// Bilingual text.
class L {
  const L(this.hi, this.en);
  final String hi;
  final String en;
  String of(String lang) => lang == 'en' ? en : hi;
}

class Exercise {
  const Exercise(this.name, this.dose);
  final L name;

  /// Sets × reps / time / distance.
  final L dose;
}

class Workout {
  const Workout({
    required this.id,
    required this.event,
    required this.title,
    required this.goal,
    required this.main,
    required this.safety,
    required this.frequency,
    this.extraWarmup = const [],
  });

  final String id;
  final PetEvent event;
  final L title;
  final L goal;

  /// Event-specific warm-up added after the common warm-up.
  final List<L> extraWarmup;
  final List<Exercise> main;
  final L safety;
  final L frequency;

  List<L> get warmup => [...WorkoutLibrary.commonWarmup, ...extraWarmup];
}

class WorkoutLibrary {
  WorkoutLibrary._();

  /// true until the director finalises the list.
  // v0.3.1 (UX audit P1): अंदर की "ड्राफ़्ट" पंक्ति छात्रों को नहीं दिखती।
  static const bool draft = false;

  static const commonWarmup = [
    L('5–8 मिनट हल्की जॉगिंग या जगह पर दौड़', '5–8 min easy jog or spot-jogging'),
    L('हाथ घुमाना, कमर घुमाना — 10-10 बार', 'Arm circles, hip circles — 10 each'),
    L('पैर आगे-पीछे और दाएँ-बाएँ झुलाना — हर पैर 10 बार', 'Leg swings front-back and side-to-side — 10 per leg'),
    L('हाई-नी और बट-किक — 2 × 20 मीटर', 'High knees and butt kicks — 2 × 20 m'),
  ];

  static const commonSafety = L(
    'दर्द, चक्कर या सीने में दबाव हो तो तुरंत रुकें। चोट या बीमारी में पहले डॉक्टर से पूछें। पानी पीते रहें। PET टेस्ट से एक दिन पहले भारी कसरत न करें — रविवार आराम।',
    'Stop at once if you feel pain, dizziness or chest tightness. With an injury or illness, ask a doctor first. Keep drinking water. No hard training the day before the PET test — Sunday is rest.',
  );

  static const List<Workout> all = [
    // ---------------- RUN ----------------
    Workout(
      id: 'run_intervals',
      event: PetEvent.run,
      title: L('अंतराल दौड़ (Intervals)', 'Interval running'),
      goal: L('रफ़्तार बढ़ाना — परीक्षा की गति से तेज़ दौड़ने की आदत', 'Build speed — get used to running faster than exam pace'),
      main: [
        Exercise(L('200 मीटर तेज़ दौड़', '200 m fast run'), L('6–8 बार; हर बार के बाद 200 मीटर धीमी जॉग/चलना', '6–8 reps; 200 m easy jog/walk after each')),
        Exercise(L('या: 400 मीटर परीक्षा-गति पर', 'or: 400 m at exam pace'), L('4–6 बार; बीच में 2 मिनट आराम', '4–6 reps; 2 min rest between')),
        Exercise(L('ठंडा होना: धीमी जॉग + स्ट्रेचिंग', 'Cool-down: easy jog + stretching'), L('5–10 मिनट', '5–10 min')),
      ],
      frequency: L('हफ़्ते में 1 बार (लगातार दो दिन नहीं)', 'Once a week (never on two days in a row)'),
      safety: L('तेज़ दौड़ से पहले वार्म-अप ज़रूरी। पिंडली या घुटने में दर्द हो तो रोकें।', 'Warm up fully before fast reps. Stop if shin or knee pain starts.'),
    ),
    Workout(
      id: 'run_long_slow',
      event: PetEvent.run,
      title: L('लंबी धीमी दौड़', 'Long slow run'),
      goal: L('दम (stamina) बढ़ाना', 'Build stamina'),
      main: [
        Exercise(L('बातचीत करने लायक धीमी गति से लगातार दौड़', 'Continuous run at a pace where you can still talk'), L('20–35 मिनट', '20–35 min')),
        Exercise(L('स्ट्रेचिंग — पिंडली, जाँघ, कूल्हे', 'Stretch calves, thighs, hips'), L('हर स्ट्रेच 20–30 सेकंड', '20–30 s per stretch')),
      ],
      frequency: L('हफ़्ते में 1 बार; हर हफ़्ते कुल दौड़ 10% से ज़्यादा न बढ़ाएँ', 'Once a week; increase weekly running by no more than 10%'),
      safety: L('गर्मी में सुबह/शाम दौड़ें, पानी साथ रखें।', 'In hot weather run early or late and carry water.'),
    ),
    Workout(
      id: 'run_breathing_form',
      event: PetEvent.run,
      title: L('साँस और दौड़ने का ढंग', 'Breathing and running form'),
      goal: L('कम थकान में बराबर गति', 'Even pace with less fatigue'),
      main: [
        Exercise(L('लय में साँस: 2 कदम साँस अंदर, 2 कदम बाहर', 'Rhythmic breathing: in for 2 steps, out for 2'), L('आसान दौड़ में 10 मिनट अभ्यास', 'Practise for 10 min of easy running')),
        Exercise(L('स्ट्राइड्स — कंधे ढीले, कोहनी लगभग 90°', 'Strides — relaxed shoulders, elbows about 90°'), L('4–6 × 80 मीटर, बीच में चलकर वापसी', '4–6 × 80 m, walk back between')),
      ],
      frequency: L('हफ़्ते में 2 बार, किसी भी दौड़ के बाद', 'Twice a week, after any run'),
      safety: L('साँस फूलने पर गति कम करें, ज़बरदस्ती न करें।', 'If you are gasping, slow down — do not force it.'),
    ),
    // ---------------- HIGH JUMP ----------------
    Workout(
      id: 'hj_plyo',
      event: PetEvent.highJump,
      title: L('प्लायोमेट्रिक (उछाल) अभ्यास', 'Plyometrics'),
      goal: L('टेक-ऑफ़ में ज़्यादा उछाल', 'More spring at take-off'),
      extraWarmup: [L('हल्की कूद (स्किपिंग) — 2 मिनट', 'Light skipping — 2 min')],
      main: [
        Exercise(L('स्क्वाट जंप', 'Squat jumps'), L('3 × 8', '3 × 8')),
        Exercise(L('टक जंप (घुटने छाती तक)', 'Tuck jumps'), L('3 × 6', '3 × 6')),
        Exercise(L('एक पैर पर फुदकना', 'Single-leg hops'), L('हर पैर 2 × 6', '2 × 6 per leg')),
        Exercise(L('नीचे बॉक्स/सीढ़ी पर कूद (30–45 से.मी.)', 'Low box/step jumps (30–45 cm)'), L('3 × 5', '3 × 5')),
      ],
      frequency: L('हफ़्ते में अधिकतम 2 बार; सेटों के बीच 60–90 सेकंड आराम', 'At most twice a week; 60–90 s rest between sets'),
      safety: L('नरम ज़मीन पर, पंजों पर धीरे उतरें; घुटने अंदर न मुड़ें।', 'Use soft ground and land softly on the balls of your feet; keep knees from caving in.'),
    ),
    Workout(
      id: 'hj_strength',
      event: PetEvent.highJump,
      title: L('पैरों की ताक़त', 'Leg strength'),
      goal: L('जाँघ, पिंडली और कूल्हों की ताक़त', 'Stronger thighs, calves and hips'),
      main: [
        Exercise(L('स्क्वाट (बिना वज़न)', 'Bodyweight squats'), L('3 × 12–15', '3 × 12–15')),
        Exercise(L('वॉकिंग लंज', 'Walking lunges'), L('हर पैर 3 × 10', '3 × 10 per leg')),
        Exercise(L('पंजों पर उठना (काफ़ रेज़)', 'Calf raises'), L('3 × 15', '3 × 15')),
        Exercise(L('ग्लूट ब्रिज', 'Glute bridge'), L('3 × 12', '3 × 12')),
        Exercise(L('दीवार के सहारे बैठना (वॉल सिट)', 'Wall sit'), L('3 × 30 सेकंड', '3 × 30 s')),
      ],
      frequency: L('हफ़्ते में 2 बार (प्लायोमेट्रिक वाले दिन नहीं)', 'Twice a week (not on plyometric days)'),
      safety: L('पीठ सीधी रखें, घुटने पंजों की सीध में।', 'Keep your back straight and knees in line with toes.'),
    ),
    Workout(
      id: 'hj_technique',
      event: PetEvent.highJump,
      title: L('ऊँची कूद की तकनीक', 'High-jump technique'),
      goal: L('सही रन-अप और टेक-ऑफ़', 'Correct run-up and take-off'),
      main: [
        Exercise(L('5–7 कदम का एक-सा रन-अप नापकर तय करें', 'Measure a consistent 5–7 step run-up'), L('5 बार केवल रन-अप', '5 run-ups only')),
        Exercise(L('बार से दूर वाले पैर से टेक-ऑफ़, कैंची (scissors) कूद नीची रस्सी पर', 'Take off from the foot farther from the bar; scissors jump over a low rope'), L('3 × 5 कूद', '3 × 5 jumps')),
        Exercise(L('हर हफ़्ते ऊँचाई 1–2 इंच बढ़ाएँ', 'Raise the height 1–2 inches a week'), L('सही तकनीक बने रहने तक', 'Only while technique stays correct')),
      ],
      frequency: L('हफ़्ते में 1–2 बार', '1–2 times a week'),
      safety: L('केवल गद्दे या रेत वाले गड्ढे पर कूदें; लोहे की छड़ नहीं, रस्सी/हल्की बार लगाएँ।', 'Jump only onto a mat or sand pit; use a rope or light bar, never a rigid metal rod.'),
    ),
    // ---------------- SHOT PUT ----------------
    Workout(
      id: 'sp_shoulder',
      event: PetEvent.shotPut,
      title: L('कंधे और बाँह की ताक़त', 'Shoulder and arm strength'),
      goal: L('धक्का देने (push) की ताक़त', 'Pushing power'),
      extraWarmup: [L('कंधे घुमाना आगे-पीछे — 15-15 बार', 'Shoulder rolls forward and back — 15 each')],
      main: [
        Exercise(L('पुश-अप', 'Push-ups'), L('3 × 10–15', '3 × 10–15')),
        Exercise(L('पाइक पुश-अप', 'Pike push-ups'), L('3 × 8', '3 × 8')),
        Exercise(L('बेंच डिप्स', 'Bench dips'), L('3 × 10', '3 × 10')),
        Exercise(L('पानी की बोतल/हल्के वज़न से ऊपर दबाना', 'Overhead press with water bottles / light weight'), L('3 × 12', '3 × 12')),
      ],
      frequency: L('हफ़्ते में 2 बार', 'Twice a week'),
      safety: L('कंधे में चुभन वाला दर्द हो तो रोकें; झटके से वज़न न उठाएँ।', 'Stop if you feel sharp shoulder pain; never jerk the weight.'),
    ),
    Workout(
      id: 'sp_core',
      event: PetEvent.shotPut,
      title: L('कोर (पेट-कमर) की ताक़त', 'Core strength'),
      goal: L('पैर-कमर की ताक़त गोले तक पहुँचाना', 'Transfer leg and hip power to the shot'),
      main: [
        Exercise(L('प्लैंक', 'Plank'), L('3 × 30–45 सेकंड', '3 × 30–45 s')),
        Exercise(L('साइड प्लैंक', 'Side plank'), L('हर तरफ़ 3 × 20–30 सेकंड', '3 × 20–30 s per side')),
        Exercise(L('रशियन ट्विस्ट', 'Russian twist'), L('हर तरफ़ 3 × 15', '3 × 15 per side')),
        Exercise(L('ग्लूट ब्रिज', 'Glute bridge'), L('3 × 12', '3 × 12')),
      ],
      frequency: L('हफ़्ते में 2–3 बार', '2–3 times a week'),
      safety: L('कमर झुकने न दें; साँस न रोकें।', 'Do not let your lower back sag; do not hold your breath.'),
    ),
    Workout(
      id: 'sp_technique',
      event: PetEvent.shotPut,
      title: L('गोला फेंक की तकनीक', 'Shot-put technique'),
      goal: L('फेंकना नहीं, धक्का देना (put)', 'Push the shot — do not throw it'),
      main: [
        Exercise(L('खड़े होकर: गोला गर्दन से सटा, कोहनी ऊँची, सीधा धक्का', 'Standing put: shot against the neck, elbow high, straight push'), L('3 × 5', '3 × 5')),
        Exercise(L('पैर और कमर घुमाकर पूरी ताक़त से धक्का (ग्लाइड अभ्यास)', 'Drive with legs and hips (glide drill)'), L('3 × 5', '3 × 5')),
        Exercise(L('परीक्षा वाले वज़न का गोला: पुरुष 16 पाउंड, महिला 12 पाउंड', 'Exam-weight shot: men 16 lb, women 12 lb'), L('हर सत्र में 10–15 फेंक, दूरी लिखें', '10–15 puts per session; note the distance')),
      ],
      frequency: L('हफ़्ते में 2 बार', 'Twice a week'),
      safety: L('फेंकने से पहले देखें कि सामने कोई न हो; गोला कभी किसी की ओर न फेंकें।', 'Check the landing area is clear before every put; never put towards anyone.'),
    ),
    // ---------------- LONG JUMP (Daroga, Home Guard) ----------------
    Workout(
      id: 'lj_technique',
      event: PetEvent.longJump,
      title: L('लंबी कूद: रन-अप और टेक-ऑफ़', 'Long jump: run-up and take-off'),
      goal: L('बोर्ड पर सही पैर और आगे की उड़ान', 'Hit the board and fly forward'),
      main: [
        Exercise(L('एक-सा रन-अप नापें; छोटे रन-अप से कूद', 'Measure a consistent run-up; short-approach jumps'), L('6–8 कूद', '6–8 jumps')),
        Exercise(L('बाउंडिंग (लंबे उछाल वाले कदम)', 'Bounding'), L('3 × 20 मीटर', '3 × 20 m')),
        Exercise(L('खड़े होकर लंबी कूद', 'Standing broad jump'), L('3 × 5', '3 × 5')),
      ],
      frequency: L('हफ़्ते में 1–2 बार', '1–2 times a week'),
      safety: L('केवल खुदी हुई नरम रेत वाले गड्ढे में उतरें।', 'Land only in a dug, soft sand pit.'),
    ),
    // ---------------- PULL-UPS (Agniveer) ----------------
    Workout(
      id: 'pull_progression',
      event: PetEvent.pullUps,
      title: L('पुल-अप बढ़ाने का क्रम', 'Pull-up progression'),
      goal: L('बीम पर ज़्यादा पुल-अप', 'More pull-ups on the beam'),
      extraWarmup: [L('कंधे घुमाना और लटककर कंधे ऊपर-नीचे (स्कैपुला) — 2 × 10', 'Shoulder rolls and scapular pulls on the bar — 2 × 10')],
      main: [
        Exercise(L('बार पर लटकना (डेड हैंग)', 'Dead hang'), L('3 × 20–30 सेकंड', '3 × 20–30 s')),
        Exercise(L('नेगेटिव पुल-अप: ठोड़ी बार के ऊपर से 3–5 सेकंड में धीरे नीचे', 'Negative pull-ups: lower slowly over 3–5 s from chin above bar'), L('3 × 5', '3 × 5')),
        Exercise(L('नीची बार/मज़बूत मेज़ के नीचे इनवर्टेड रो', 'Inverted rows under a low bar or sturdy table'), L('3 × 8–10', '3 × 8–10')),
        Exercise(L('पूरे पुल-अप (ठोड़ी बार के ऊपर, हाथ पूरे सीधे)', 'Full pull-ups (chin over bar, arms fully straight)'), L('2–3 के सेट, कुल 10–15', 'sets of 2–3, 10–15 total')),
      ],
      frequency: L('हफ़्ते में 2–3 बार, बीच में एक दिन आराम', '2–3 times a week with a rest day between'),
      safety: L('बार मज़बूत हो; झूलकर या झटके से न करें।', 'Make sure the bar is secure; do not swing or kip.'),
    ),
  ];

  static List<Workout> forEvent(PetEvent e) => [for (final w in all) if (w.event == e) w];
}
