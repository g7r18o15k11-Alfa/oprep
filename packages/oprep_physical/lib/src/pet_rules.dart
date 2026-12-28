// PET rules per exam & gender — taken ONLY from content/<exam>/info.json (checked 2026-11-28).
// Every rule carries the source_url given there. Do not edit numbers without updating info.json.
// Exception: Bihar Home Guard has no info.json; its numbers were read from the advert itself (see PetExam.homeguard).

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
    this.zeroBelow = false,
  });

  final PetEvent event;

  /// Best-first. For pass/fail events a single band with marks 0 = the pass standard.
  final List<Band> bands;
  final bool scored;
  final bool lowerIsBetter;

  /// Pass/fail events with no measurement (Agniveer 9 ft ditch, zig-zag balance).
  final bool boolean;

  /// Director's decision (daroga shot put; Sipahi and Home Guard count inches): distance counts in WHOLE feet only — inches never change marks.
  /// Values are floored to a multiple of 12 inches before scoring.
  final bool wholeFeet;

  /// A value outside every band gets 0 marks but is NOT a fail (Home Guard field events: "00 अंक", no pass mark).
  final bool zeroBelow;

  /// Race distance in metres (run only).
  final double? distanceMeters;

  /// strings.dart key describing the implement / distance (e.g. "16 पाउंड गोला").
  final String? implementKey;

  /// strings.dart key for an extra caveat (e.g. value beyond table not stated officially).
  final String? noteKey;
  final String source;

  int get maxMarks => scored ? bands.first.marks : 0;

  /// The minimum passing band (last in the list). With [zeroBelow]: the first band that gives marks.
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

  /// Sipahi, Home Guard: final merit list = PET total. Others: PET only qualifying.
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

/// Scanned advert (9 pages). The site is the one named in the advert (p. 4, para 05).
const _bhg = 'बिहार गृह रक्षा वाहिनी विज्ञापन सं. 01/2025 (https://onlinebhg.bihar.gov.in)';

/// 1 mile in metres. CSBC/BPSSC say "1 मील (1.6 कि.मी.)"; the GPS watch stops at the full mile.
const double oneMileMeters = 1609.344;

int ftIn(int ft, [int inch = 0]) => ft * 12 + inch;

/// Home Guard: more than [ft] feet = 1 mark, one more for each further foot passed, up to 5.
List<Band> _overFeet(int ft) => [for (var k = 5; k >= 1; k--) Band(ftIn(ft + k - 1).toDouble(), k, inclusive: false)];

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
          // CSBC विज्ञापन 01/2025 (पन्ना 6–7) के खाँचे, जैसे छपे हैं: "16 से 17 फ़ीट तक = 9",
          // "17 से ज़्यादा और 18 फ़ीट तक = 13" … "20 फ़ीट से ज़्यादा = 25"। इंच गिने जाते हैं:
          // ठीक 17 फ़ीट = 9, 17 फ़ीट 1 इंच = 13। (27-12-2026: पूरे-फ़ीट वाला पुराना नियम हटा।)
          EventRule(
            event: PetEvent.shotPut,
            source: _csbc,
            implementKey: m ? 'impl_16lb' : 'impl_12lb',
            bands: m
                ? [
                    Band(ftIn(20).toDouble(), 25, inclusive: false), // 20 फ़ीट से ज़्यादा
                    Band(ftIn(19).toDouble(), 21, inclusive: false),
                    Band(ftIn(18).toDouble(), 17, inclusive: false),
                    Band(ftIn(17).toDouble(), 13, inclusive: false),
                    Band(ftIn(16).toDouble(), 9), // 16 से 17 फ़ीट तक; 16 से कम असफल
                  ]
                : [
                    Band(ftIn(16).toDouble(), 25, inclusive: false),
                    Band(ftIn(15).toDouble(), 21, inclusive: false),
                    Band(ftIn(14).toDouble(), 17, inclusive: false),
                    Band(ftIn(13).toDouble(), 13, inclusive: false),
                    Band(ftIn(12).toDouble(), 9), // 12 से 13 फ़ीट तक; 12 से कम असफल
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
    case PetExam.homeguard:
      // Advert 01/2025, read from the scan on 27-12-2026. Third-gender candidates: women's standard (p. 4 note, p. 6).
      // p. 5 para 08: total 15 marks; run first, over time = out; 5 marks each for the three field events, 3 attempts.
      // p. 6 para 11: merit = total of high jump + long jump + shot put. No minimum marks are stated.
      return ExamPetRules(
        exam: exam,
        gender: gender,
        meritByPet: true,
        sources: const [_bhg],
        noteKeys: const ['note_homeguard_rules'],
        events: [
          // p. 6 para 09: "एक मील (1600 मीटर) … 06 मिनट से अधिक … असफल"; "800 मीटर … 05 मिनट से अधिक … असफल".
          EventRule(
            event: PetEvent.run,
            scored: false,
            lowerIsBetter: true,
            distanceMeters: m ? 1600 : 800,
            implementKey: m ? 'impl_1mile_1600' : 'impl_800m',
            source: _bhg,
            bands: [Band(m ? 360 : 300, 0)],
          ),
          // p. 6: men under 4 ft = 0; 4' = 1, 4'3" = 2, 4'6" = 3, 4'9" = 4, 5' = 5. Women: the same from 3 ft.
          EventRule(
            event: PetEvent.highJump,
            source: _bhg,
            zeroBelow: true,
            bands: [for (var k = 5; k >= 1; k--) Band((ftIn(m ? 4 : 3) + 3 * (k - 1)).toDouble(), k)],
          ),
          // p. 6: men "12 फीट तक" = 0, "12 से अधिक एवं 13 तक" = 1 … "16 से अधिक" = 5. Women: the same from 9 ft.
          EventRule(event: PetEvent.longJump, source: _bhg, zeroBelow: true, bands: _overFeet(m ? 12 : 9)),
          // p. 6: men (16 lb) "16 फीट तक" = 0, "16 से अधिक एवं 17 तक" = 1 … "20 से अधिक" = 5. Women (12 lb): from 10 ft.
          // The advert does not say whole feet, so inches count.
          EventRule(
            event: PetEvent.shotPut,
            source: _bhg,
            zeroBelow: true,
            implementKey: m ? 'impl_16lb' : 'impl_12lb',
            bands: _overFeet(m ? 16 : 10),
          ),
        ],
      );
  }
}
