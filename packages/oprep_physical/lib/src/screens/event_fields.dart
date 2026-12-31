import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';

/// एक नापी जाने वाली स्पर्धा के खाने (दौड़ = मिनट+सेकंड, कूद = फ़ीट+इंच, गोला = फ़ीट+इंच (दारोगा के नियम में केवल पूरे फ़ीट), पुल-अप = गिनती)।
/// पूरे टेस्ट और एक-स्पर्धा वाली शीट, दोनों यही इस्तेमाल करते हैं।
class EventFields {
  EventFields(EventRule rule, VoidCallback onChanged, {num? initial})
      : event = rule.event,
        wholeFeet = rule.wholeFeet {
    if (initial != null) {
      final v = initial.ceil();
      final (a, b) = switch (event) {
        PetEvent.run => (v ~/ 60, v % 60),
        PetEvent.highJump || PetEvent.longJump => (v ~/ 12, v % 12),
        PetEvent.shotPut => (v ~/ 12, wholeFeet ? null : v % 12),
        _ => (v, null),
      };
      _a.text = '$a';
      if (b != null) _b.text = '$b';
    }
    _a.addListener(onChanged);
    _b.addListener(onChanged);
  }

  final PetEvent event;
  final bool wholeFeet;
  final _a = TextEditingController(), _b = TextEditingController();

  void dispose() {
    _a.dispose();
    _b.dispose();
  }

  static int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  /// null = ख़ाली; ग़लत संख्या पर FormatException। (असंभव जैसी नाप पर रोक नहीं, सवाल: practice_result.dart)
  num? value() {
    final a = _int(_a), b = _int(_b);
    if (a == null && b == null) return null;
    final x = a ?? 0, y = b ?? 0;
    switch (event) {
      case PetEvent.run:
        if (y > 59 || x > 60 || x * 60 + y < 60) throw const FormatException();
        return x * 60 + y;
      case PetEvent.shotPut when wholeFeet:
        // Director: daroga shot put is entered and counted in whole feet only.
        if (x <= 0) throw const FormatException();
        return x * 12;
      case PetEvent.highJump || PetEvent.longJump || PetEvent.shotPut:
        if (y > 11 || x * 12 + y <= 0) throw const FormatException();
        return x * 12 + y;
      case PetEvent.pullUps:
        return x;
      case PetEvent.ditch || PetEvent.zigzag:
        throw StateError('$event is yes/no');
    }
  }

  Widget _num(TextEditingController c, String label, bool autofocus) => Expanded(
        child: TextField(
          controller: c,
          autofocus: autofocus,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          textAlign: TextAlign.center,
          style: numStyle(nLead),
          decoration: InputDecoration(labelText: label),
        ),
      );

  /// कितने खाने हैं (1 या 2)
  int get boxes => event == PetEvent.pullUps || event == PetEvent.shotPut && wholeFeet ? 1 : 2;

  Widget row(PStrings s, {bool autofocus = false}) {
    final (l1, l2) = switch (event) {
      PetEvent.run => (s.t('minutes'), s.t('seconds')),
      PetEvent.shotPut when wholeFeet => (s.t('feet'), null),
      PetEvent.highJump || PetEvent.longJump || PetEvent.shotPut => (s.t('feet'), s.t('inches')),
      _ => (s.t('count'), null),
    };
    return Row(children: [
      _num(_a, l1, autofocus),
      if (l2 != null) ...[const SizedBox(width: 8), _num(_b, l2, false)],
    ]);
  }
}
