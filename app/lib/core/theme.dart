import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder, ChamferInputBorder, ChamferShape, Duo, G;

export 'package:oprep_style/oprep_style.dart' show Duo;

/// OPrep के रंग — गहरा पृष्ठभूमि + नींबू-हरा "OP" रंग (v0.1 वाली थीम, निदेशक को पसंद)।
class C {
  static const bg = Duo(0xFF0B0E14, 0xFFF3ECDA, 0xFFFFFFFF);

  /// पूरे पन्ने की पृष्ठभूमि: लाइट में भी गहरी (पट्टियाँ हल्की)
  static const page = Duo(0xFF0B0E14, 0xFF0B0E14, 0xFFFFFFFF);
  static const card = Duo(0xFF151A23, 0xFFFFFDF6, 0xFFFFFFFF);
  static const card2 = Duo(0xFF0F131A, 0xFFFBF5E6, 0xFFF3F6FA);
  /// v0.3.6: किनारे/रेखाएँ दिखें — पन्ने पर 3.46:1, कार्ड पर 3.12:1 (पहले #2A3140 = 1.48:1, लगभग अदृश्य)
  static const line = Duo(0xFF5E687E, 0xFF9A8C60, 0xFFD5DCE6);
  static const lime = Duo(0xFFC9F24D, 0xFF437000, 0xFF1457B8);
  static const limeDark = Duo(0xFF1C2410, 0xFFE6F3CB, 0xFFE6EEFA);
  static const text = Duo(0xFFF2F4F7, 0xFF14192E, 0xFF17212F);
  static const muted = Duo(0xFFA7AFBC, 0xFF4F5874, 0xFF56657A);
  static const faint = Duo(0xFF7F8796, 0xFF626A86, 0xFF66758A);
  static const nav = Duo(0xFF0E121A, 0xFFFFFDF6, 0xFFFFFFFF);
  static const green = Duo(0xFF4ADE80, 0xFF14753B, 0xFF157A3C);
  static const greenText = Duo(0xFF7EE2A0, 0xFF14753B, 0xFF0F7036);
  static const greenBg = Duo(0xFF0F1F15, 0xFFE1F3E5, 0xFFE6F4EB);
  static const yellow = Duo(0xFFFACC15, 0xFF8A5E00, 0xFF1457B8);
  static const yellowText = Duo(0xFFF5D06B, 0xFF7A5200, 0xFF123F86);
  static const yellowBg = Duo(0xFF211B0A, 0xFFFFF2C9, 0xFFE6EEFA);
  static const red = Duo(0xFFF87171, 0xFFC62828);
  static const redText = Duo(0xFFFF9A9A, 0xFFB3261E, 0xFFC02020);
  static const redBg = Duo(0xFF220E10, 0xFFFDE6E3, 0xFFFDEBEA);
  static const orangeBg = Duo(0xFF2A1A0C, 0xFFFFE8D1, 0xFFE6EEFA);
  static const orange = Duo(0xFFFFB36B, 0xFFA84B00, 0xFF1457B8);
  static const blue = Duo(0xFF7AB8FF, 0xFF1D5FB8, 0xFF1457B8);
  static const blueBg = Duo(0xFF0E1A2A, 0xFFE2EDFB, 0xFFE6EEFA);

  /// नाम "सुनहरे अक्षरों" में (निदेशक का फ़ैसला)
  static const gold = Duo(0xFFF5C451, 0xFF875800, 0xFF1457B8);

  /// चुने हुए का ✔: सुनहरा; सफ़ेद थीम में हरा (हरा = चालू)
  static const tick = Duo(0xFFF5C451, 0xFF875800, 0xFF157A3C);
  static const goldDeep = Duo(0xFFD99A1E, 0xFF875800, 0xFF1457B8);
  static const goldLight = Duo(0xFFFFE6A3, 0xFF6B4500, 0xFF123F86);

  // ---- v0.3.1 अर्थ वाले रंग (ux_audit REPORT §11.1) — हर रंग का एक ही मतलब।
  // नींबू-हरा (lime) सिर्फ़ स्क्रीन का एक मुख्य बटन। सुनहरा = हेडिंग, नाम, सिक्के।
  static const surface2 = Duo(0xFF1C2330, 0xFFF4EBD3, 0xFFF3F6FA);
  static const notes = Duo(0xFF5B9DFF, 0xFF1D5FB8, 0xFF157A3C); // नोट्स, पढ़ाई टैब
  static const ol = Duo(0xFF2DD4BF, 0xFF0B746A, 0xFF1457B8); // वन-लाइनर, स्टडी रूम
  static const mcq = Duo(0xFFA78BFA, 0xFF6B46C9, 0xFF1457B8); // MCQ, मेरी प्रगति
  static const mock = Duo(0xFFFF6B8A, 0xFFC2264B, 0xFF1457B8); // पेपर/मॉक/बॉस, साथी, लीडरबोर्ड
  static const games = Duo(0xFFE879F9, 0xFFA21CAF, 0xFF1457B8); // आर्केड, ब्रेक
  static const physical = Duo(0xFFFF9F43, 0xFFAB4C00, 0xFF1457B8); // PET, 🔥 "N बार", combo
  static const easy = Duo(0xFF4ADE80, 0xFF14753B, 0xFF157A3C); // आसान / सही
  static const medium = Duo(0xFFFBBF24, 0xFF8A5E00, 0xFF1457B8); // मध्यम / ध्यान
  static const hard = Duo(0xFFF87171, 0xFFC62828); // कठिन / ग़लत
  static const kit = Duo(0xFF34D3A0, 0xFF0B7350, 0xFF157A3C); // OP Essential Kit (अपना अलग रंग)
  static const jobs = Duo(0xFF4ADE80, 0xFF14753B, 0xFF157A3C);
  static const ca = Duo(0xFF38BDF8, 0xFF0A6794, 0xFF1457B8); // करंट अफ़ेयर्स

  // ---- v0.3.6 "हर हिस्सा अपने डिब्बे में" (निदेशक, 1 दिसंबर 2026; ux_simplify/PLAN.md)
  /// भरने वाले खाने (TextField, dropdown) का भराव — पन्ने से साफ़ अलग (पहले #0F131A = पन्ने जैसा, 1.04:1)
  static const fieldFill = Duo(0xFF1A2130, 0xFFFFFFFF);

  /// खाने/डिब्बे का किनारा — पन्ने पर 3.95:1 (WCAG 1.4.11 ≥3:1; पहले C.line 1.48:1)
  static const fieldLine = Duo(0xFF66718A, 0xFF8C7F5A, 0xFFB9C4D3);

  /// डिब्बे (SectionBox/InfoBox) का भराव
  static const boxFill = Duo(0xFF161C27, 0xFFFFFDF6, 0xFFFFFFFF);

  /// सुनहरी पट्टी पर गहरे अक्षर (सुनहरे पर 11.4:1, गहरे सुनहरे पर 7.6:1)
  static const onGold = Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF);

  // अर्थ-रंगों के गहरे खाने (const जगहों के लिए; C.tint जैसा ही रूप)
  static const kitBg = Duo(0xFF0E241F, 0xFFDDF3EA, 0xFFE6EEFA);
  static const caBg = Duo(0xFF0C1E29, 0xFFDDEFF8, 0xFFE6EEFA);
  static const mcqBg = Duo(0xFF1A1630, 0xFFECE6FB, 0xFFE6EEFA);
  static const mockBg = Duo(0xFF2A1219, 0xFFFCE4EA, 0xFFE6EEFA);
  static const goldBg = Duo(0xFF2A2210, 0xFFFFF2C9, 0xFFE6EEFA);
  static const notesBg = Duo(0xFF0E1A2C, 0xFFE2EDFB, 0xFFE6EEFA);
  static const jobsBg = Duo(0xFF0F2016, 0xFFE1F3E5, 0xFFE6EEFA);

  /// कार्ड पर सबसे तेज़ अक्षर (डार्क सफ़ेद, लाइट स्याही); रंगीन भराव पर Colors.white
  static const hi = G.hi, hi70 = G.hi70, hi38 = G.hi38, hi24 = G.hi24;

  /// रंगीन भराव (lime, gold, अर्थ-रंग) पर अक्षर: डार्क में गहरा, लाइट में सफ़ेद
  static const onAccent = Duo(0xFF0B0E14, 0xFFFFFFFF);

  /// पृष्ठभूमि पर रंग का हल्का खाना (कार्ड/chip भराव)
  static Color tint(Color c, [double a = .16]) => Color.alphaBlend(c.withValues(alpha: a), bg);

  /// स्तर का रंग: 1 आसान हरा · 2 मध्यम पीला · 3 कठिन लाल
  static Color level(int df) => switch (df) { 1 => easy, 2 => medium, _ => hard };
}

/// शीर्षक-पट्टी (AppBar) पर अक्षर/आइकन
const barInk = Duo(0xFFEFF2FF, 0xFFFFFFFF);

ThemeData buildTheme() {
  return ThemeData(
    brightness: Duo.light ? Brightness.light : Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Mukta',
    // Mukta में → ↗ नहीं — SpaceGrotesk से
    fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'],
    scaffoldBackgroundColor: C.page,
    colorScheme: (Duo.light ? const ColorScheme.light() : const ColorScheme.dark()).copyWith(
      primary: C.lime,
      onPrimary: C.onAccent,
      secondary: C.lime,
      onSecondary: C.onAccent,
      surface: C.card,
      onSurface: C.text,
      error: C.red,
      // लाइट: घड़ी और तारीख़ चुनने की खिड़की में Material का बैंगनी/फ़िरोज़ी न आए
      primaryContainer: Plain.on ? Plain.blue : null,
      onPrimaryContainer: Plain.on ? Colors.white : null,
      tertiaryContainer: Plain.on ? const Color(0xFFE6EEFA) : null,
      onTertiaryContainer: Plain.on ? Plain.blue : null,
    ),
    timePickerTheme: Plain.on ? TimePickerThemeData(shape: RoundedRectangleBorder(borderRadius: opRadius(10))) : null,
    datePickerTheme: Plain.on ? DatePickerThemeData(shape: RoundedRectangleBorder(borderRadius: opRadius(10))) : null,
    // गेम-रूप (19 दिसं): हर सादा AppBar एक जैसा — गहरा नीला, सुनहरा शीर्षक/←, नीचे सुनहरी बारीक रेखा
    appBarTheme: AppBarTheme(
      backgroundColor: Duo(0xFF0B0F1E, 0xFFF5C451, 0xFF157A3C),
      foregroundColor: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 4,
      toolbarHeight: 48,
      iconTheme: IconThemeData(color: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF)),
      actionsIconTheme: IconThemeData(color: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF)),
      shape: Border(bottom: BorderSide(color: const Duo(0x99FFB300, 0x997C5803, 0xFF0F7036), width: 1.2)),
      titleTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 17, fontWeight: FontWeight.w800, color: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF), letterSpacing: .2),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Duo(0xFF11162A, 0xFFFFFDF6, 0xFFFFFFFF),
      behavior: SnackBarBehavior.floating,
      elevation: Plain.on ? 0 : null,
      actionTextColor: const Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8),
      shape: RoundedRectangleBorder(borderRadius: opRadius(10), side: const BorderSide(color: Duo(0x99FFB300, 0x997C5803, 0x991457B8))),
      contentTextStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w600, color: C.text),
    ),
    popupMenuTheme: Plain.on ? PopupMenuThemeData(elevation: 0, color: Plain.white, surfaceTintColor: Plain.white, shape: RoundedRectangleBorder(borderRadius: opRadius(6), side: const BorderSide(color: Plain.edge))) : null,
    // निदेशक (दूसरा फ़ीडबैक भाग 2, "स्थायी नियम" 2): पूरे ऐप में कोई ओवल/पिल बटन या chip नहीं — Material के हर बटन और
    // chip का default आकार (M3 में StadiumBorder) यहीं से तिरछे किनारे वाला आयत
    filledButtonTheme: const FilledButtonThemeData(style: ButtonStyle(shape: WidgetStatePropertyAll(SlantBorder(slant: 8)))),
    elevatedButtonTheme: const ElevatedButtonThemeData(style: ButtonStyle(shape: WidgetStatePropertyAll(SlantBorder(slant: 8)))),
    outlinedButtonTheme: const OutlinedButtonThemeData(style: ButtonStyle(shape: WidgetStatePropertyAll(SlantBorder(slant: 8)))),
    textButtonTheme: const TextButtonThemeData(style: ButtonStyle(shape: WidgetStatePropertyAll(SlantBorder(slant: 6)))),
    segmentedButtonTheme: const SegmentedButtonThemeData(style: ButtonStyle(shape: WidgetStatePropertyAll(SlantBorder(slant: 6)))),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(shape: SlantBorder(slant: 10)),
    chipTheme: const ChipThemeData(shape: SlantBorder(slant: 7)),
    // दौर 2 (जाँच-रिपोर्ट #17): हर स्टॉक AlertDialog / नीचे का sheet — M3 का बड़ा गोल (28) आकार नहीं, कटे कोने + पतली सुनहरी किनार
    dialogTheme: DialogThemeData(elevation: Plain.on ? 0 : null, backgroundColor: C.card, shape: const ChamferShape(cut: 14, side: BorderSide(color: Duo(0xFF8A6A1E, 0xFF8A6A1E, 0xFF1457B8), width: 1.2))),
    bottomSheetTheme: BottomSheetThemeData(elevation: Plain.on ? 0 : null, backgroundColor: C.card, shape: const ChamferShape(cut: 16, side: BorderSide(color: Duo(0xFF8A6A1E, 0xFF8A6A1E, 0xFF1457B8), width: 1.2))),
    dividerTheme: const DividerThemeData(color: C.line, thickness: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.nav,
      indicatorColor: C.limeDark,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Mukta',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
          color: s.contains(WidgetState.selected) ? C.lime : C.muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.fieldFill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: const TextStyle(color: C.faint),
      floatingLabelStyle: Duo.golden ? const TextStyle(color: Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8)) : null,
      helperStyle: Duo.golden ? const TextStyle(fontSize: 12, color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A)) : null,
      counterStyle: Duo.golden ? const TextStyle(fontSize: 12, color: Duo(0xFF7A84A8, 0xFF7A84A8, 0xFF66758A)) : null, // गहरे पन्ने और हल्के कार्ड, दोनों पर दिखे
      // दौर 2 (जाँच-रिपोर्ट #18): खाने गोल (14) नहीं — कटे कोने (ChamferInputBorder)
      // v0.3.6: हर खाना साफ़ दिखे — हल्का भराव + 1.5 px किनारा (3.95:1); focus = सुनहरा 2 px; ग़लती = लाल
      border: const ChamferInputBorder(borderSide: BorderSide(color: C.fieldLine, width: 1.5)),
      enabledBorder: const ChamferInputBorder(borderSide: BorderSide(color: C.fieldLine, width: 1.5)),
      focusedBorder: const ChamferInputBorder(borderSide: BorderSide(color: C.gold, width: 2)),
      errorBorder: const ChamferInputBorder(borderSide: BorderSide(color: C.hard, width: 2)),
      focusedErrorBorder: const ChamferInputBorder(borderSide: BorderSide(color: C.hard, width: 2)),
      errorStyle: const TextStyle(color: C.redText, fontSize: 13, fontWeight: FontWeight.w700),
    ),
  );
}

TextStyle numStyle(double size, {Color color = C.text}) => TextStyle(
      fontFamily: 'SpaceGrotesk',
      fontFamilyFallback: const ['Mukta', 'SpaceGrotesk', 'OPrepSymbols'],
      fontSize: size,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
      color: color,
      height: 1.1,
    );

const h1 = TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: C.text, height: 1.2);
const h2 = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.text, height: 1.25);
const h3 = TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: C.text, height: 1.3);
const body = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.text, height: 1.35);
const bodyRead = TextStyle(fontSize: 17, fontWeight: FontWeight.w400, color: C.text, height: 1.55);
const small = TextStyle(fontSize: 13, color: C.muted, height: 1.35);
const tiny = TextStyle(fontSize: 12, color: C.faint, height: 1.3);
