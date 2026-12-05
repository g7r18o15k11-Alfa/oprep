// PET rules per exam & gender — taken ONLY from content/<exam>/info.json (checked 2026-11-28).
// Every rule carries the source_url given there. Do not edit numbers without updating info.json.

import 'models.dart';

/// One mark band. Bands are listed best-first; the first band that contains the value wins.
class Band {
  const Band(this.limit, this.marks, {this.inclusive = true});

  /// Seconds (run), inches (jumps/throws) or count (pull-ups).
  final double limit;
  final int marks;

  /// true: value may equal the limit ("तक" / "minimum"). false: strictly beyond ("से कम" / "से ज़्यादा").
  final bool inclusive;

  bool contains(num v, {required bool lowerIsBetter}) => lowerIsBetter
      ? (inclusive ? v <= limit : v < limit)
      : (inclusive ? v >= limit : v > limit);
}

class EventRule {
  const EventRule({
    required this.event,
    required this.bands,
    required this.source,
    this.scored = true,
    this.lowerIsBetter = false,
    this.distanceMeters,
    this.implementKey,
    this.noteKey,
    this.boolean = false,
    this.wholeFeet = false,
  });

  final PetEvent event;

  /// Best-first. For pass/fail events a single band with marks 0 = the pass standard.
  final List<Band> bands;
  final bool scored;
  final bool lowerIsBetter;

  /// Pass/fail events with no measurement (Agniveer 9 ft ditch, zig-zag balance).
  final bool boolean;

  /// Director's decision (shot put): distance counts in WHOLE feet only — inches never change marks.
  /// Values are floored to a multiple of 12 inches before scoring.
  final bool wholeFeet;

  /// Race distance in metres (run only).
  final double? distanceMeters;

  /// strings.dart key describing the implement / distance (e.g. "16 पाउंड गोला").
  final String? implementKey;

  /// strings.dart key for an extra caveat (e.g. value beyond table not stated officially).
  final String? noteKey;
  final String source;

  int get maxMarks => scored ? bands.first.marks : 0;

  /// The minimum passing band (last in the list).
  Band get passBand => bands.last;
}

class ExamPetRules {
  const ExamPetRules({
    required this.exam,
    required this.gender,
    required this.events,
    required this.sources,
    this.region = PetRegion.general,
    this.meritByPet = false,
    this.unavailableKey,
    this.noteKeys = const [],
    this.secondary = false,
  });

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final List<EventRule> events;

  /// Sipahi: final merit list = PET total. Others: PET only qualifying.
  final bool meritByPet;

  /// When non-null, there is no usable PET for this exam/gender (strings.dart key explains why).
  final String? unavailableKey;
  final List<String> noteKeys;
  final List<String> sources;

  /// info.json marks the underlying fact as coming from a secondary (non-official) source.
  final bool secondary;

  bool get available => unavailableKey == null && events.isNotEmpty;
  bool get scored => events.any((e) => e.scored);
  int get maxTotal => events.fold(0, (s, e) => s + e.maxMarks);
  EventRule? rule(PetEvent e) {
    for (final r in events) {
      if (r.event == e) return r;
    }
    return null;
  }

  EventRule? get run => rule(PetEvent.run);
}

const _csbc = 'https://csbc.bihar.gov.in/Advt/Advt-01-2025-Constables.pdf';
const _bpssc = 'https://bpssc.bihar.gov.in/Notices/Advt.%2005-2025.pdf';
const _ssc = 'https://cdn.s3waas.gov.in/s3e5841df2166dd424a57127423d276bbe/uploads/2025/12/17646730408096.pdf';
const _army =
    'https://joinindianarmy.nic.in/writereaddata/Portal/BRAVO_NotificationPDF/RECRUITMENT_NOTIFICATION__INDIAN_ARMY__ARO_KATIHAR_RTG_YR_2027.pdf';
const _armyWmp =
    'https://www.joinindianarmy.nic.in/writereaddata/Portal/BRAVO_NotificationPDF/RALLY_NOTIFICATION_OF_BIHAR_AND_JHARKHAND_FOR_AVWMP_FOR_YEAR_2027.pdf';
const _rrb = 'https://globaldrishti.in/pdfs/rrb-ntpc-cen-06-2026-notification.pdf';

/// 1 mile in metres. CSBC/BPSSC say "1 मील (1.6 कि.मी.)"; the GPS watch stops at the full mile.
const double oneMileMeters = 1609.344;

int ftIn(int ft, [int inch = 0]) => ft * 12 + inch;

ExamPetRules petRulesFor(PetExam exam, PetGender gender, {PetRegion region = PetRegion.general}) {
  final m = gender == PetGender.male;
  switch (exam) {
    case PetExam.sipahi:
      // info.json → sipahi.sections.pet (CSBC Advt 01/2025): run 50 + shot put 25 + high jump 25 = 100.
      return ExamPetRules(
        exam: exam,
        gender: gender,
        meritByPet: true,
        sources: const [_csbc],
        noteKeys: const ['note_sipahi_rules'],
        events: [
          EventRule(
            event: PetEvent.run,
            lowerIsBetter: true,
            distanceMeters: m ? oneMileMeters : 1000,
            implementKey: m ? 'impl_1mile' : 'impl_1km',
            source: _csbc,
            bands: m
                ? const [
                    Band(300, 50, inclusive: false), // 5 मिनट से कम
                    Band(320, 40), // 5:00 से 5:20 तक
                    Band(340, 30), // 5:20 से अधिक और 5:40 तक
                    Band(360, 20), // 5:40 से अधिक और 6:00 तक; 6:00 से अधिक असफल
                  ]
                : const [
                    Band(240, 50, inclusive: false), // 4 मिनट से कम
                    Band(260, 40),
                    Band(280, 30),
                    Band(300, 20), // 5 मिनट से अधिक असफल
                  ],
          ),
          EventRule(
            event: PetEvent.highJump,
            source: _csbc,
            bands: m
                ? [Band(ftIn(5).toDouble(), 25), Band(ftIn(4, 8).toDouble(), 21), Band(ftIn(4, 4).toDouble(), 17), Band(ftIn(4).toDouble(), 13)]
                : [Band(ftIn(4).toDouble(), 25), Band(ftIn(3, 8).toDouble(), 21), Band(ftIn(3, 4).toDouble(), 17), Band(ftIn(3).toDouble(), 13)],
          ),
          // Advert bands ("17 से ज़्यादा और 18 फीट तक = 13" …) read in WHOLE feet, as decided by the
          // director (27-11-2026) and as on alfaacademy.in's calculator: male slabs [16,9],[18,13],[19,17],
          // [20,21],[21,25]; female [12,9],[14,13],[15,17],[16,21],[17,25]. Inches are ignored.
          EventRule(
            event: PetEvent.shotPut,
            source: _csbc,
            wholeFeet: true,
            implementKey: m ? 'impl_16lb' : 'impl_12lb',
            noteKey: 'note_shot_whole_feet',
            bands: m
                ? [
                    Band(ftIn(21).toDouble(), 25), // 21 फ़ीट या ज़्यादा
                    Band(ftIn(20).toDouble(), 21),
                    Band(ftIn(19).toDouble(), 17),
                    Band(ftIn(18).toDouble(), 13),
                    Band(ftIn(16).toDouble(), 9), // 16–17 फ़ीट; 16 से कम असफल
                  ]
                : [
                    Band(ftIn(17).toDouble(), 25),
                    Band(ftIn(16).toDouble(), 21),
                    Band(ftIn(15).toDouble(), 17),
                    Band(ftIn(14).toDouble(), 13),
                    Band(ftIn(12).toDouble(), 9), // 12–13 फ़ीट; 12 से कम असफल
                  ],
          ),
        ],
      );
    case PetExam.daroga:
      // info.json → daroga.sections.pet (BPSSC Advt 05/2025): qualifying only, no marks.
      return ExamPetRules(
        exam: exam,
        gender: gender,
        sources: const [_bpssc],
        noteKeys: const ['note_daroga_rules'],
        events: [
          EventRule(
            event: PetEvent.run,
            scored: false,
            lowerIsBetter: true,
            distanceMeters: m ? oneMileMeters : 1000,
            implementKey: m ? 'impl_1mile' : 'impl_1km',
            source: _bpssc,
            bands: [Band(m ? 390 : 360, 0)], // पुरुष 6:30, महिला 6:00
          ),
          EventRule(event: PetEvent.highJump, scored: false, source: _bpssc, bands: [Band(ftIn(m ? 4 : 3).toDouble(), 0)]),
          EventRule(event: PetEvent.longJump, scored: false, source: _bpssc, bands: [Band(ftIn(m ? 12 : 9).toDouble(), 0)]),
          EventRule(
            event: PetEvent.shotPut,
            scored: false,
            wholeFeet: true,
            source: _bpssc,
            noteKey: 'note_shot_whole_feet',
            implementKey: m ? 'impl_16lb' : 'impl_12lb',
            bands: [Band(ftIn(m ? 16 : 10).toDouble(), 0)],
          ),
        ],
      );
    case PetExam.sscgd:
      // info.json → sscgd.sections.pet: race only, qualifying. Ladakh region has its own standard.
      final ladakh = region == PetRegion.ladakh;
      final double dist = ladakh ? (m ? 1600 : 800) : (m ? 5000 : 1600);
      final double limit = ladakh ? (m ? 420 : 300) : (m ? 1440 : 510);
      return ExamPetRules(
        exam: exam,
        gender: gender,
        region: region,
        sources: const [_ssc],
        noteKeys: const ['note_sscgd_rules'],
        events: [
          EventRule(
            event: PetEvent.run,
            scored: false,
            lowerIsBetter: true,
            distanceMeters: dist,
            implementKey: switch (dist) { 5000 => 'impl_5km', 800 => 'impl_800m', _ => 'impl_1_6km' },
            source: _ssc,
            bands: [Band(limit, 0)],
          ),
        ],
      );
    case PetExam.agniveer:
      if (!m) {
        // Women Military Police, Bihar–Jharkhand RY 2027 (official, tools/info_pack/agniveer_2026.json):
        // 1.6 km ≤7:30 = 60, 7:31–8:00 = 48; pull-ups 5→40 … 1→16; 7 ft ditch and zig-zag pass only.
        return const ExamPetRules(
          exam: PetExam.agniveer,
          gender: PetGender.female,
          sources: [_armyWmp],
          noteKeys: ['note_agni_change'],
          events: [
            EventRule(
              event: PetEvent.run,
              lowerIsBetter: true,
              distanceMeters: 1600,
              implementKey: 'impl_1_6km',
              source: _armyWmp,
              noteKey: 'note_agni_run_beyond_f',
              bands: [Band(450, 60), Band(480, 48)],
            ),
            EventRule(
              event: PetEvent.pullUps,
              source: _armyWmp,
              noteKey: 'note_agni_pull_beyond_f',
              bands: [Band(5, 40), Band(4, 33), Band(3, 27), Band(2, 21), Band(1, 16)],
            ),
            EventRule(
                event: PetEvent.ditch, scored: false, boolean: true, implementKey: 'impl_7ft', source: _armyWmp, bands: [Band(1, 0)]),
            EventRule(event: PetEvent.zigzag, scored: false, boolean: true, source: _armyWmp, bands: [Band(1, 0)]),
          ],
        );
      }
      // Agniveer GD/Tradesmen, RO Danapur + ARO Katihar RY 2027 (official): run 60 + pull-ups 40.
      // Technical and Clerk/SKT only need to PASS the PFT (no marks) — note_agni_tech_clerk.
      return ExamPetRules(
        exam: exam,
        gender: gender,
        sources: const [_army],
        noteKeys: const ['note_agni_change', 'note_agni_tech_clerk'],
        events: const [
          EventRule(
            event: PetEvent.run,
            lowerIsBetter: true,
            distanceMeters: 1600,
            implementKey: 'impl_1_6km',
            source: _army,
            noteKey: 'note_agni_run_beyond',
            bands: [Band(330, 60), Band(345, 48), Band(360, 36), Band(375, 24)],
          ),
          EventRule(
            event: PetEvent.pullUps,
            source: _army,
            noteKey: 'note_agni_pull_beyond',
            bands: [Band(10, 40), Band(9, 33), Band(8, 27), Band(7, 21), Band(6, 16)],
          ),
          EventRule(event: PetEvent.ditch, scored: false, boolean: true, implementKey: 'impl_9ft', source: _army, bands: [Band(1, 0)]),
          EventRule(event: PetEvent.zigzag, scored: false, boolean: true, source: _army, bands: [Band(1, 0)]),
        ],
      );
    case PetExam.ntpc:
      // info.json → ntpc.sections.pet: "RRB NTPC में कोई PET नहीं" (secondary source).
      return ExamPetRules(
          exam: exam, gender: gender, events: const [], sources: const [_rrb], unavailableKey: 'ntpc_no_pet', secondary: true);
  }
}
