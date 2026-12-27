/// लाइट = "सादा रूप" (निदेशक, 27 दिसं 2026): केवल सफ़ेद, नीला, लाल, हरा, काला (और इन्हीं के हल्के रूप);
/// 6 के गोल कोने; कोई चमक, ढाल (gradient), 3D या कटे कोने नहीं। डार्क वैसा ही।
///
/// पन्ने ये टुकड़े सीधे Flutter वालों की जगह इस्तेमाल करें, लाइट अपने-आप सादी हो जाती है:
/// `LinearGradient` → [OpLinear], `RadialGradient` → [OpRadial], `SweepGradient` → [OpSweep],
/// `BoxShadow` → [OpGlow], `Shadow` → [OpTextGlow], `BorderRadius.circular` → [opRadius], अकेला रंगीन `Color` → [Duo]।
/// tools/plain_light.py यह बदलाव अपने-आप करता है; app/test/plain_light_test.dart छूटा हुआ पकड़ता है।
library;

export 'src/duo.dart';
export 'src/plain.dart';
export 'src/widgets.dart' show OpGesture, TouchSlop;
