import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show SlantBorder, ChamferInputBorder, ChamferShape;

/// OPrep के रंग — गहरा पृष्ठभूमि + नींबू-हरा "OP" रंग (v0.1 वाली थीम, निदेशक को पसंद)।
class C {
  static const bg = Color(0xFF0B0E14);
  static const card = Color(0xFF151A23);
  static const card2 = Color(0xFF0F131A);
  /// v0.3.6: किनारे/रेखाएँ दिखें — पन्ने पर 3.46:1, कार्ड पर 3.12:1 (पहले #2A3140 = 1.48:1, लगभग अदृश्य)
  static const line = Color(0xFF5E687E);
  static const lime = Color(0xFFC9F24D);
  static const limeDark = Color(0xFF1C2410);
  static const text = Color(0xFFF2F4F7);
  static const muted = Color(0xFFA7AFBC);
  static const faint = Color(0xFF7F8796);
  static const nav = Color(0xFF0E121A);
  static const green = Color(0xFF4ADE80);
  static const greenText = Color(0xFF7EE2A0);
  static const greenBg = Color(0xFF0F1F15);
  static const yellow = Color(0xFFFACC15);
  static const yellowText = Color(0xFFF5D06B);
  static const yellowBg = Color(0xFF211B0A);
  static const red = Color(0xFFF87171);
  static const redText = Color(0xFFFF9A9A);
  static const redBg = Color(0xFF220E10);
  static const orangeBg = Color(0xFF2A1A0C);
  static const orange = Color(0xFFFFB36B);
  static const blue = Color(0xFF7AB8FF);
  static const blueBg = Color(0xFF0E1A2A);

  /// नाम "सुनहरे अक्षरों" में (निदेशक का फ़ैसला)
  static const gold = Color(0xFFF5C451);
  static const goldDeep = Color(0xFFD99A1E);
  static const goldLight = Color(0xFFFFE6A3);

  // ---- v0.3.1 अर्थ वाले रंग (ux_audit REPORT §11.1) — हर रंग का एक ही मतलब।
  // नींबू-हरा (lime) सिर्फ़ स्क्रीन का एक मुख्य बटन। सुनहरा = हेडिंग, नाम, सिक्के।
  static const surface2 = Color(0xFF1C2330);
  static const notes = Color(0xFF5B9DFF); // नोट्स, पढ़ाई टैब
  static const ol = Color(0xFF2DD4BF); // वन-लाइनर, स्टडी रूम
  static const mcq = Color(0xFFA78BFA); // MCQ, मेरी प्रगति
  static const mock = Color(0xFFFF6B8A); // पेपर/मॉक/बॉस, साथी, लीडरबोर्ड
  static const games = Color(0xFFE879F9); // आर्केड, ब्रेक
  static const physical = Color(0xFFFF9F43); // PET, 🔥 "N बार", combo
  static const easy = Color(0xFF4ADE80); // आसान / सही
  static const medium = Color(0xFFFBBF24); // मध्यम / ध्यान
  static const hard = Color(0xFFF87171); // कठिन / ग़लत
  static const kit = Color(0xFF34D3A0); // OP Essential Kit (अपना अलग रंग)
  static const jobs = Color(0xFF4ADE80);
  static const ca = Color(0xFF38BDF8); // करंट अफ़ेयर्स

  // ---- v0.3.6 "हर हिस्सा अपने डिब्बे में" (निदेशक, 1 दिसंबर 2026; ux_simplify/PLAN.md)
  /// भरने वाले खाने (TextField, dropdown) का भराव — पन्ने से साफ़ अलग (पहले #0F131A = पन्ने जैसा, 1.04:1)
  static const fieldFill = Color(0xFF1A2130);

  /// खाने/डिब्बे का किनारा — पन्ने पर 3.95:1 (WCAG 1.4.11 ≥3:1; पहले C.line 1.48:1)
  static const fieldLine = Color(0xFF66718A);

  /// डिब्बे (SectionBox/InfoBox) का भराव
  static const boxFill = Color(0xFF161C27);

  /// सुनहरी पट्टी पर गहरे अक्षर (सुनहरे पर 11.4:1, गहरे सुनहरे पर 7.6:1)
  static const onGold = Color(0xFF1A1205);

  // अर्थ-रंगों के गहरे खाने (const जगहों के लिए; C.tint जैसा ही रूप)
  static const kitBg = Color(0xFF0E241F);
  static const caBg = Color(0xFF0C1E29);
  static const mcqBg = Color(0xFF1A1630);
  static const mockBg = Color(0xFF2A1219);
  static const goldBg = Color(0xFF2A2210);
  static const notesBg = Color(0xFF0E1A2C);
  static const jobsBg = Color(0xFF0F2016);

  /// पृष्ठभूमि पर रंग का हल्का खाना (कार्ड/chip भराव)
  static Color tint(Color c, [double a = .16]) => Color.alphaBlend(c.withValues(alpha: a), bg);

  /// स्तर का रंग: 1 आसान हरा · 2 मध्यम पीला · 3 कठिन लाल
  static Color level(int df) => switch (df) { 1 => easy, 2 => medium, _ => hard };
}

ThemeData buildTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Mukta',
    // Mukta में → ↗ नहीं — SpaceGrotesk से
    fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'],
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.lime,
      onPrimary: C.bg,
      secondary: C.lime,
      onSecondary: C.bg,
      surface: C.card,
      onSurface: C.text,
      error: C.red,
    ),
    // गेम-रूप (19 दिसं): हर सादा AppBar एक जैसा — गहरा नीला, सुनहरा शीर्षक/←, नीचे सुनहरी बारीक रेखा
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0B0F1E),
      foregroundColor: Color(0xFFFFE27A),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 4,
      toolbarHeight: 54,
      iconTheme: IconThemeData(color: Color(0xFFFFE27A)),
      actionsIconTheme: IconThemeData(color: Color(0xFFFFE27A)),
      shape: Border(bottom: BorderSide(color: Color(0x99FFB300), width: 1.2)),
      titleTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFFFFE27A), letterSpacing: .2),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF11162A),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0x99FFB300))),
      contentTextStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w600, color: C.text),
    ),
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
    dialogTheme: const DialogThemeData(backgroundColor: C.card, shape: ChamferShape(cut: 14, side: BorderSide(color: Color(0xFF8A6A1E), width: 1.2))),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.card, shape: ChamferShape(cut: 16, side: BorderSide(color: Color(0xFF8A6A1E), width: 1.2))),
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
