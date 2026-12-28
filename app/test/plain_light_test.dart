// सफ़ेद थीम (सादा रूप) टूटे नहीं (निदेशक, 27 दिसं 2026: "इसी नॉर्मल व्हाइट बैकग्राउंड, ब्लू, रेड, ग्रीन, ब्लैक, बस")।
// यहाँ कोड की जाँच; बने हुए पन्नों के पिक्सेल और आकार की जाँच look_switch_test.dart में (हर टैब, पन्ना, popup)।
// नया रंग/चमक/कटा कोना जुड़े तो: python3 tools/plain_light.py, या oprep_style/plain.dart के टुकड़े।
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/plain_web.dart';
import 'package:oprep_style/oprep_style.dart';

import 'plain_check.dart';

/// भुगतान के पन्ने: हमेशा अपने मंज़ूर सुनहरे रूप में
const _fixed = {'pay_screen.dart', 'pay_receipt.dart', 'pay_ui.dart', 'pro_plan_detail.dart', 'teacher_interest.dart'};

/// सादे रूप की परिभाषा, और पात्र/राक्षस के चित्र
const _own = {'plain.dart', 'duo.dart', 'warrior_painter.dart', 'monster_painter.dart'};

const _palette = {
  'FFFFFF', 'F3F6FA', 'D5DCE6', 'B9C4D3', '17212F', '56657A', '66758A', '000000', // सफ़ेद से काला
  '1457B8', '123F86', 'E6EEFA', 'DBE7F8', '7FA3DA', '4A7CCB', 'B9CDEB', // नीला (आख़िरी तीन केवल चार्ट)
  '157A3C', '0F7036', 'E6F4EB', 'C62828', 'C02020', 'FDEBEA', // हरा, लाल
};

/// धुंध (चमक) केवल इन जगहों पर, जो लाइट में चलती ही नहीं (Plain.on / GfxScope.lite पर बंद); संख्या बढ़े तो जाँचो।
/// sensitive.dart की धुंध निजी जानकारी छिपाती है।
const _blur = {
  'attract.dart': 1, 'room.dart': 1, 'coach_marks.dart': 1, 'app_drawer.dart': 1, 'fill_bar.dart': 1, 'sections.dart': 2, 'badges.dart': 1, //
  'rec_visuals.dart': 1, 'coin_burst.dart': 1, 'icons.dart': 3, 'sensitive.dart': 1, 'fx.dart': 5,
};

Iterable<File> _sources() => [
      for (final d in ['lib', '../packages/oprep_style/lib', '../packages/oprep_arcade/lib', '../packages/oprep_physical/lib', '../packages/oprep_avatar/lib'])
        ...Directory(d).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')),
    ];

void main() {
  String base(File f) => f.uri.pathSegments.last;
  int line(String s, int at) => '\n'.allMatches(s.substring(0, at)).length + 1;

  test('कोड: सफ़ेद थीम का हर रंग मंज़ूर सूची से', () {
    final bad = <String>[];
    final duo = RegExp(r'\bDuo\(\s*0x[0-9A-Fa-f]{8},(?:\s*0x[0-9A-Fa-f]{8},)?\s*0x[0-9A-Fa-f]{2}([0-9A-Fa-f]{6}),?\s*\)');
    for (final f in _sources()) {
      if (_fixed.contains(base(f)) || _own.contains(base(f))) continue;
      final s = f.readAsStringSync();
      final rows = s.split('\n');
      for (final m in duo.allMatches(s)) {
        if (rows[line(s, m.start) - 1].contains('plain-ok')) continue; // भुगतान पन्ने और पढ़ने के चुने रंग
        if (!_palette.contains(m[1]!.toUpperCase())) bad.add('${f.path}:${line(s, m.start)} ${m[0]}');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('कोड: सीधी ढाल, छाया, गोलाई नहीं; धुंध केवल गिनी हुई जगहों पर', () {
    final bad = <String>[];
    final raw = RegExp(r'\b(LinearGradient|RadialGradient|SweepGradient|BoxShadow|BorderRadius\.circular|StadiumBorder)\(');
    final corner = RegExp(r'\bRadius\.circular\((\d+)');
    final blur = <String, int>{};
    for (final f in _sources()) {
      final b = base(f);
      if (_fixed.contains(b) || _own.contains(b)) continue;
      final s = f.readAsStringSync();
      final L = s.split('\n');
      for (var i = 0; i < L.length; i++) {
        final code = L[i].trimLeft().startsWith('//') ? '' : L[i].split(' // ').first;
        if (raw.hasMatch(code) && !L[i].contains('plain-ok')) bad.add('${f.path}:${i + 1} ${L[i].trim()}');
        for (final m in corner.allMatches(code)) {
          if (int.parse(m[1]!) > 6 && !L[i].contains('plain-ok')) bad.add('${f.path}:${i + 1} ${L[i].trim()}');
        }
        if (RegExp(r'\b(MaskFilter|ImageFilter)\.blur\(').hasMatch(code)) blur[b] = (blur[b] ?? 0) + 1;
      }
    }
    for (final e in blur.entries) {
      if (e.value > (_blur[e.key] ?? 0)) bad.add('${e.key}: धुंध ${e.value} जगह (मंज़ूर ${_blur[e.key] ?? 0}); लाइट में बंद करके गिनती बढ़ाएँ');
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('वेब वाले पन्ने (AI पाठ, Study Bot, माइंड मैप): पैकेज बदला तो सादा रूप दोबारा बना; केवल मंज़ूर रंग', () {
    kPlainWebSrc.forEach((f, n) => expect(File(f).lengthSync(), n, reason: '$f बदली है: python3 tools/plain_web.py'));
    for (final css in [kPlainWebLesson, kPlainWebBot, kPlainWebMap]) {
      final bare = css.replaceAll(RegExp(r'\[[^\]]*\]'), '');
      for (final m in RegExp(r'#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})(?=[;}! ,)])').allMatches(bare)) {
        final h = m[1]!.toUpperCase();
        expect(_palette, contains(h.length == 3 ? h.split('').map((c) => '$c$c').join() : h));
      }
      expect(RegExp(r'gradient\(|polygon\(').hasMatch(bare), isFalse, reason: 'ढाल या कटा कोना');
      expect(bare, isNot(contains('infinite')), reason: 'दोहराता एनिमेशन');
    }
  });

  test('रंग की नाप: मंज़ूर रंग पास, सुनहरा/बैंगनी/आसमानी फ़ेल', () {
    for (final h in _palette) {
      final v = int.parse(h, radix: 16);
      expect(okColor(v >> 16, v >> 8 & 255, v & 255), isTrue, reason: h);
    }
    for (final v in [0xF5C451, 0x8A6A1E, 0x7C5CFF, 0x22D3EE, 0xFF7A2F, 0xEC4899, 0x84CC16]) {
      expect(okColor(v >> 16, v >> 8 & 255, v & 255), isFalse, reason: v.toRadixString(16));
    }
  });

  testWidgets('आकार की नाप: कटा कोना, चमक, ढाल, बड़ी गोलाई पकड़े; सादा डिब्बा छोड़े', (t) async {
    addTearDown(() => Duo.light = Duo.simple = false);
    Widget box(Decoration d) => Directionality(textDirection: TextDirection.ltr, child: Center(child: DecoratedBox(decoration: d, child: const SizedBox(width: 100, height: 30))));
    Future<List<String>> faults(Decoration d) async {
      await t.pumpWidget(box(d));
      return plainShapeFaults(WidgetsBinding.instance.rootElement!);
    }

    expect(await faults(const ShapeDecoration(shape: BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8))), color: Color(0xFFFFFFFF))), isNotEmpty);
    expect(await faults(const BoxDecoration(borderRadius: BorderRadius.all(Radius.circular(14)))), isNotEmpty);
    expect(await faults(const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x55FFCC00), blurRadius: 8)])), isNotEmpty);
    expect(await faults(const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFF5C451), Color(0xFFB8860B)]))), isNotEmpty);
    // साझा आकार: डार्क में कटे, लाइट में सीधे
    Duo.light = Duo.simple = false;
    expect(await faults(const ShapeDecoration(shape: SlantBorder(), color: Color(0xFF1457B8))), isNotEmpty);
    await t.pumpWidget(const SizedBox());
    Duo.light = Duo.simple = true;
    expect(await faults(const ShapeDecoration(shape: SlantBorder(), color: Color(0xFF1457B8))), isEmpty);
    expect(await faults(ShapeDecoration(shape: ChamferShape(cut: 12), color: const Color(0xFFFFFFFF))), isEmpty);
  });
}
