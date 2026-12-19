import 'package:material_ui/material_ui.dart';

/// गेम-रूप के रंग (C के ऊपर)। हर पट्टी-रंग का एक काम।
class G {
  static const bg = Color(0xFF07090F);
  static const s1 = Color(0xFF11162A);
  static const s2 = Color(0xFF1A2140);
  static const line = Color(0xFF2F3A66);
  static const muted = Color(0xFF9AA4C7);

  /// मुख्य अक्षर / हल्के अक्षर (packages के लिए)
  static const text = Color(0xFFEFF2FF);
  static const faint = Color(0xFF7A84A8);

  /// कार्ड का भराव (ऊपर→नीचे)
  static const cardGrad = [Color(0xFF151A33), Color(0xFF0D1122)];

  static const gold1 = Color(0xFFFFE27A);
  static const gold2 = Color(0xFFFFB300);
  static const gold3 = Color(0xFFE07B00);
  static const goldLip = Color(0xFFA85A00);
  static const onGold = Color(0xFF2A1700);
  static const goldGrad = [gold1, gold2, gold3];

  // 7 पट्टी-रंग (मिशन/सूची) — क्रम से
  static const red = Color(0xFFFF4D4D);
  static const orange = Color(0xFFFF9F1A);
  static const green = Color(0xFF2ECC71);
  static const cyan = Color(0xFF22C1E8);
  static const blue = Color(0xFF4D7CFF);
  static const violet = Color(0xFFB86BFF);
  static const amber = Color(0xFFFFC933);
  static const strips = [red, orange, green, cyan, blue, violet, amber];
  static Color strip(int i) => strips[i % strips.length];

  // सामग्री-प्रकार का एक रंग
  static const notes = Color(0xFF1F9D55);
  static const oneLiner = Color(0xFFD97706);
  static const mcq = Color(0xFF2563EB);
  static const pyq = Color(0xFF9333EA);
  static const ca = Color(0xFF0EA5E9);

  // ख़तरा/ग़लती
  static const danger1 = Color(0xFFFF6B6B);
  static const danger2 = Color(0xFFD91F2C);
  static const dangerLip = Color(0xFF7D0C15);

  // स्पेशल
  static const special1 = Color(0xFF9B35FF);
  static const special2 = Color(0xFFFF3DAE);

  /// रंग का गहरा रूप (पट्टी की पृष्ठभूमि में मिलाने को)
  static Color deep(Color c, [double k = .35]) => Color.lerp(c, const Color(0xFF0B0F1E), 1 - k)!;
}

